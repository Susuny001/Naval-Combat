extends RefCounted

# The rules never read wall time, rendering transforms or random numbers.
# Millimetres and 100 ms ticks are the wire-independent units.
const Rules=preload("res://rules.gd")
const SIDE=13000
const GRID=250
var r
var chart
var forts=[]
var units={}
var funds=[]
var tick=0
var uid=0
var winner=-1
var events=[]
var shots=[]
var routes=[]
var cpu=false
var plan=0

static func metres(p):
	return Vector2(p)*.001

static func dist2(a,b):
	var v=a-b
	return v.x*v.x+v.y*v.y

static func direction(v,n):
	var length=roundi(sqrt(dist2(v,Vector2i.ZERO)))
	if length==0: return Vector2i(0,n)
	return Vector2i(roundi(float(v.x*n)/length),roundi(float(v.y*n)/length))

func _init(map=Rules.DEFAULT_MAP,settings={},ai=false):
	r=Rules.new(settings).values
	chart=map.duplicate(true)
	cpu=ai
	funds=[int(r.start),int(r.start)]
	var mid=roundi(r.hsize*333.333)
	fort(Vector2i(SIDE-mid,SIDE-mid),"h",0)
	fort(Vector2i(mid,mid),"h",1)
	for a in map.points:
		fort(Vector2i(roundi(a[0]*1000),roundi(a[1]*1000)),"b" if int(a[2])==1 else "m",-1)
	rebuild()

func fort(pos,kind,team):
	var radius=roundi(1000*(r.hsize*.47 if kind=="h" else (r.bsize if kind=="b" else r.radius)))
	forts.append({"id":forts.size(),"p":pos,"kind":kind,"side":team,"radius":radius,
	"hp":int(r[kind+"hp"]),"max":int(r[kind+"hp"]),"progress":[0,0],"ready":0,"pending":0})

func cap_ticks(f):
	return roundi(10*(r.bcap if f.kind=="b" else (r.hcap if f.kind=="h" else r.capture)))

func count(side):
	var n=0
	for u in units.values():
		if u.side==side: n+=1
	return n

func blocked_radius(f,side):
	if f.side==1-side and f.kind in ["a","m","d"]:
		return maxi(f.radius,roundi(1000*r[f.kind+"wall"]))
	return f.radius

func invalid(p,side,pad):
	if mini(p.x,p.y)<pad or maxi(p.x,p.y)>SIDE-pad: return true
	for f in forts:
		if f.kind=="h":
			if (p.x+p.y if f.id==1 else SIDE*2-p.x-p.y)<r.hsize*1000+pad*1.415:
				return true
		else:
			var rr=blocked_radius(f,side)+pad
			if dist2(f.p,p)<rr*rr: return true
	return false

func rebuild():
	routes.clear()
	for side in 2:
		var g=AStarGrid2D.new()
		g.region=Rect2i(1,1,51,51)
		g.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		g.update()
		for x in range(1,52):
			for y in range(1,52):
				var v=Vector2i(x,y)
				if invalid(v*GRID,side,203): g.set_point_solid(v)
		routes.append(g)
	for u in units.values():
		if u.goal!=null: navigate(u,u.goal,u.target)

func cell(p,grid):
	var at=Vector2i(roundi(float(p.x)/GRID),roundi(float(p.y)/GRID)).clamp(Vector2i.ONE,Vector2i(51,51))
	if not grid.is_point_solid(at): return at
	var d=1e10
	var best=at
	for k in range(1,15):
		for x in range(-k,k+1):
			for y in range(-k,k+1):
				if maxi(abs(x),abs(y))!=k: continue
				var c=at+Vector2i(x,y)
				if grid.region.has_point(c) and not grid.is_point_solid(c) and dist2(p,c*GRID)<d:
					d=dist2(p,c*GRID)
					best=c
		if d<k*k*GRID*GRID: break
	return best

func navigate(u,goal,target):
	u.target=target
	u.goal=goal
	var grid=routes[u.side]
	var a=cell(u.p,grid)
	var d=goal
	if target>=0:
		var f=forts[target]
		d=goal+direction(u.p-goal,blocked_radius(f,u.side)+u.radius+15)
	var b=cell(d,grid)
	var path=grid.get_id_path(a,b,true)
	u.path=[]
	for c in path:
		if c==a and dist2(c*GRID,u.p)<36000: continue
		u.path.append(c*GRID)
	if not invalid(d,u.side,u.radius): u.path.append(d)
	u.stuck=0

func spawn(side,type):
	var k=Rules.KEYS[type+5]
	if funds[side]<r[k+"price"] or count(side)>=r.limit: return false
	var rad=roundi(500*r[k+"size"])
	var pos
	for row in 12:
		for col in range(7+row):
			var width=int(r.hsize*500)+rad+30+row*215
			var bias=(col-(6+row)*.5)*210
			var p=Vector2i(width+bias,width-bias)
			if side==0: p=Vector2i(SIDE,SIDE)-p
			if invalid(p,side,rad): continue
			var free=true
			for v in units.values():
				var rr=rad+v.radius+18
				if dist2(p,v.p)<rr*rr: free=false; break
			if free: pos=p; break
		if pos!=null: break
	if pos==null: return false
	uid+=1
	units[uid]={"id":uid,"side":side,"kind":k,"type":type,"radius":rad,"p":pos,"prev":pos,
	"face":Vector2i(-1,-1) if side==0 else Vector2i.ONE,"hp":mini(r[k+"hp"],r[k+"max"]),
	"max":int(r[k+"max"]),"goal":null,"target":-1,"path":[],"ready":tick+3,"stuck":0}
	funds[side]-=int(r[k+"price"])
	events.append(["buy",pos,side,uid])
	return true

func order(side,cmd):
	if winner>=0: return
	match cmd[0]:
		"buy": spawn(side,int(cmd[1]))
		"move":
			var dest=Vector2i(roundi(float(cmd[2])*1000),roundi(float(cmd[3])*1000))
			var tgt=int(cmd[4])
			if tgt>=forts.size(): return
			var chosen=[]
			for value in cmd[1]:
				var u=units.get(int(value))
				if u and u.side==side and not (u in chosen): chosen.append(u)
			var columns=ceili(sqrt(chosen.size()))
			for i in chosen.size():
				var u=chosen[i]
				var offset=Vector2i((i%columns-.5*(columns-1))*r.formation*1000,(floori(float(i)/columns)-.5*(columns-1))*r.formation*1000)
				var to=(dest+offset).clamp(Vector2i(220,220),Vector2i(12780,12780))
				navigate(u,forts[tgt].p if tgt>=0 else to,tgt)
		"build":
			var index=int(cmd[1])
			if index<2 or index>=forts.size(): return
			var f=forts[index]
			if f.side!=side or f.pending==0: return
			f.kind=["a","m","d"][int(cmd[2])]
			f.pending=0
			f.hp=int(r[f.kind+"hp"]*clampf(float(f.hp)/f.max,0,1))
			f.max=int(r[f.kind+"hp"])
			events.append(["build",f.p,side])
			if r[f.kind+"wall"]>0: rebuild()

func travel(u):
	u.prev=u.p
	if u.target>=0:
		var f=forts[u.target]
		var space=blocked_radius(f,u.side)+u.radius+58
		if dist2(u.p,f.p)<space*space: u.path.clear()
	if u.path.is_empty(): return
	var speed=roundi(r[u.kind+"speed"]*100)
	# A waypoint denotes a passage, not a rendezvous. Ships in a column
	# can skip a point once there is clearance to the next cell.
	while u.path.size()>1 and dist2(u.p,u.path[0])<93025:
		var next=u.path[1]
		if invalid((u.p+next)/2,u.side,u.radius+10): break
		u.path.pop_front()
	var target=u.path[0]
	var dir=target-u.p
	var step=direction(dir,speed)
	if dist2(target,u.p)<=speed*speed: step=dir; u.path.pop_front()
	if not invalid(u.p+step,u.side,u.radius):
		u.p+=step
		u.stuck=0
	else:
		u.stuck+=1
		var turn=Vector2i(-step.y,step.x)
		if invalid(u.p+turn,u.side,u.radius): turn=-turn
		if not invalid(u.p+turn,u.side,u.radius): u.p+=turn
		if u.stuck>8: navigate(u,u.goal,u.target)
	if step!=Vector2i.ZERO: u.face=step

func separate(list):
	for i in list.size():
		var u=list[i]
		for j in range(i+1,list.size()):
			var v=list[j]
			var min_sep=u.radius+v.radius
			var d=dist2(u.p,v.p)
			if d>=min_sep*min_sep: continue
			var delta=direction(u.p-v.p,ceili((min_sep-sqrt(d))*.5)+1)
			var ok1=not invalid(u.p+delta,u.side,u.radius)
			var ok2=not invalid(v.p-delta,v.side,v.radius)
			if ok1: u.p+=delta
			if ok2: v.p-=delta
			if ok1!=ok2:
				if ok1 and not invalid(u.p+delta,u.side,u.radius): u.p+=delta
				if ok2 and not invalid(v.p-delta,v.side,v.radius): v.p-=delta

func shoot(src,tower):
	if src.side<0 or tick<src.ready or src.hp<=0: return
	var k=src.kind
	if r[k+"atk"]<=0: return
	var reach=roundi(r[k+"rng"]*1000)
	var victim=null
	var nearest=1e12
	for v in units.values():
		if v.side==src.side or v.hp<=0: continue
		var d=dist2(v.p,src.p)
		if d<=reach*reach and d<nearest:
			nearest=d
			victim=v
	if not tower:
		for f in forts:
			if f.side!=1-src.side or f.hp<=0: continue
			var rr=reach+f.radius
			var d=dist2(f.p,src.p)
			if d<=rr*rr and ((victim==null or d<nearest) or f.id==src.target):
				nearest=d
				victim=f
				if f.id==src.target: break
	if victim==null: return
	var damage=int(r[k+"atk"])
	src.ready=tick+roundi(10*r[k+"cd"])
	if k=="c":
		var duration=maxi(2,roundi(sqrt(nearest)*.01/r.shell))
		shots.append({"from":src.p,"to":victim.p,"time":tick,"hit":tick+duration,"damage":damage,"side":src.side})
		events.append(["shot",src.p,src.side])
	elif k=="b":
		for v in units.values():
			if v.side!=src.side and dist2(v.p,src.p)<=reach*reach:
				v.hp-=damage
		events.append(["pulse",src.p,src.side,reach])
	else:
		victim.hp-=damage
		events.append(["beam",src.p,src.side,victim.p,k])

func impact():
	for q in shots.duplicate():
		if q.hit>tick: continue
		shots.erase(q)
		events.append(["burst",q.to,q.side])
		for v in units.values()+forts:
			if v.side<0: continue
			var reach=roundi(r.blast*1000)+(v.radius if v.has("progress") else 0)
			if dist2(v.p,q.to)<=reach*reach: v.hp-=q.damage

func capture(f):
	if f.hp<=0 and f.side>=0:
		events.append(["burst",f.p,1-f.side])
		if f.kind=="h":
			winner=1-f.side
			return
		var wall=r.get(f.kind+"wall",0)>0
		f.side=-1
		f.pending=0
		f.kind="b" if f.kind=="b" else "m"
		f.hp=int(r[f.kind+"hp"])
		f.max=f.hp
		if wall: rebuild()
	if f.side>=0 and f.kind!="h":
		if f.pending>0 and (tick>=f.pending or (cpu and f.side==1)):
			order(f.side,["build",f.id,(f.id%3 if f.side==1 and cpu else 1)])
		return
	var limit=cap_ticks(f)
	if limit<=0: return
	var inside=[false,false]
	for u in units.values():
		if u.side==f.side: continue
		var rad=f.radius+u.radius+155
		if dist2(u.p,f.p)<=rad*rad:
			inside[u.side]=true
	for side in 2:
		f.progress[side]=f.progress[side]+1 if inside[side] else 0
		if f.progress[side]<limit: continue
		if f.kind=="h": winner=side; return
		f.side=side
		f.progress=[0,0]
		funds[side]+=int(r.beacon if f.kind=="b" else r.camp)
		f.pending=tick+roundi(r.decide*10) if f.kind!="b" else 0
		events.append(["capture",f.p,side,f.id])
		return

func think():
	if tick%roundi(10*r.buy)==1:
		spawn(1,[1,0,0,2,0,1,0,2][plan%8])
		plan+=1
	if tick%roundi(10*r.react)!=2: return
	var crew=[]
	var home=false
	for u in units.values():
		if u.side==1: crew.append(u.id)
		elif dist2(u.p,forts[1].p)<12000000: home=true
	var reserve=ceili(crew.size()*r.guard*.01) if crew.size()>=5 else 0
	if home: reserve=crew.size()
	if reserve>0:
		order(1,["move",crew.slice(0,reserve),1.45,1.45,-1])
		crew=crew.slice(reserve)
	var goals=[]
	for f in forts:
		if f.id>1 and f.side!=1:
			goals.append(f)
	goals.sort_custom(func(a,b): return dist2(a.p,forts[1].p)<dist2(b.p,forts[1].p))
	if crew.size()>=r.assault and tick>r.delay*10:
		order(1,["move",crew.slice(0,int(r.assault)),12,12,0])
		crew=crew.slice(int(r.assault))
	while not crew.is_empty():
		var f=forts[0] if goals.is_empty() else goals.pop_front()
		var n=int(r.scouts if f.side<0 else r.assault)
		order(1,["move",crew.slice(0,n),0,0,f.id])
		crew=crew.slice(n)

func advance(cmds=[]):
	events=[]
	if winner>=0: return
	tick+=1
	for pair in cmds: order(int(pair[0]),pair[1])
	if cpu: think()
	var all=units.values()
	for v in all: travel(v)
	for pass_id in 3: separate(all)
	for f in forts: shoot(f,true)
	for u in all: shoot(u,false)
	impact()
	for u in all:
		if u.hp<=0:
			events.append(["splash",u.p,u.side])
			units.erase(u.id)
		elif tick%10==0 and u.hp<u.max:
			for f in forts:
				if f.side==u.side and dist2(f.p,u.p)<pow(r.repair_dist*1000,2):
					u.hp=mini(u.max,u.hp+int(r.repair))
					break
	for f in forts: capture(f)
	if tick%roundi(10*r.period)==0:
		for side in 2:
			var gain=int(r.income)
			for f in forts:
				if f.id>1 and f.side==side: gain+=int(r.tax)
			funds[side]+=gain
			events.append(["supply",forts[side].p,side,gain])

