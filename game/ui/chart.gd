extends Control
const Fleet=preload("res://fleet.gd")
const Rules=preload("res://rules.gd")
const INK=Color("081b31")
const GLASS=Color("092441eb")
const EDGE=Color("5c899b")
const PAPER=Color("fff5d6")
const MUTE=Color("b3d6dc")
const GOLD=Color("ffd06e")
const ORANGE=Color("e58e3b")
const CYAN=Color("65f2ff")
const RED=Color("ff7560")
const PALETTE=[CYAN,RED,GOLD]
const MARKS=["星","鲸","潮","鹰","鲨","帆"]
const NAMES=["巡卫","飞鱼","潮炮"]
const LABELS={"h":"主港","b":"烽火台","a":"突击营","m":"均衡营","d":"壁垒营"}
var font=preload("res://art/deck.otf")
var serif=preload("res://art/flag.otf")
var master
var regions=[]
var W
var H
var B
var g
var time
var ratio
var box
var mx
var my
var editor_rect
var radar_box=Rect2()
var credits=[]

func find_hit(at):
	for i in range(regions.size()-1,-1,-1):
		if regions[i][0].has_point(at): return regions[i][1]
	return ""

func rect(x,y,w,h,col):
	draw_rect(Rect2(x,y,w,h),col)

func poly(points,c):
	draw_colored_polygon(PackedVector2Array(points),c)

func line(a,b,c,w=1.4):
	if a.is_finite() and b.is_finite() and a.length_squared()<1e9 and b.length_squared()<1e9:
		draw_line(a,b,c,w,true)

func txt(s,x,y,px=22,c=PAPER,align=0,f=font):
	var p=Vector2(roundf(x),roundf(y))
	if align>0: p.x-=roundf(f.get_string_size(str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*align)
	draw_string(f,p,str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func plate(x,y,w,h,c=GLASS,edge=EDGE,b=10.):
	var a=PackedVector2Array([Vector2(x+b,y),Vector2(x+w,y),Vector2(x+w,y+h-b),Vector2(x+w-b,y+h),Vector2(x,y+h),Vector2(x,y+b)])
	var back=a.duplicate()
	for i in back.size(): back[i]+=Vector2(0,4)
	draw_colored_polygon(back,Color(INK,.5))
	draw_colored_polygon(a,c)
	if edge.a>0:
		a.append(a[0])
		draw_polyline(a,edge,1.45,true)

func jewel(p,r,c):
	poly([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)],c)

func coin(p):
	draw_circle(p,11,ORANGE)
	draw_circle(p-Vector2(0,2),11,GOLD)
	draw_circle(p-Vector2(0,2),7,ORANGE)
	jewel(p-Vector2(0,2),5,GOLD)

func arrow(x,y,r=9,c=PAPER,d=1):
	draw_polyline(PackedVector2Array([Vector2(x-r*d,y-r),Vector2(x,y),Vector2(x-r*d,y+r)]),c,3,true)

func btn(id,title,x,y,w,h=56,hot=false,px=22):
	var bound=Rect2(x,y,w,h)
	var over=bound.has_point(master.pointer) and not master.touch_input
	var down=master.button!=0 and master.target==id and bound.has_point(master.pointer)
	var color=INK if hot else (PAPER if over or down else MUTE)
	var mid=Vector2(x+w*.5,y+h*.5)
	if hot:
		# A signal flag, rather than every control wearing another bordered card.
		var fill=GOLD.darkened(.17) if down else GOLD
		poly([Vector2(x+14,y+4),Vector2(x+w,y+4),Vector2(x+w-14,y+h-4),Vector2(x,y+h-4)],fill)
		line(Vector2(x+19,y+9),Vector2(x+w-10,y+9),Color(PAPER,.62),1.3)
		line(Vector2(x+9,y+h-8),Vector2(x+w-18,y+h-8),ORANGE,2.1)
	else:
		if over or down: rect(x,y+6,w,h-11,Color("2d7a8e42") if over else Color("0a213faf"))
		var tint=Color(CYAN,.92) if over or down else Color(EDGE,.72)
		line(Vector2(x+7,y+h-6),Vector2(x+w-7,y+h-6),tint,2.0 if over else 1.15)
		line(Vector2(x+7,y+h-6),Vector2(x+17,y+h-6),GOLD if over else EDGE,2.2)
		if over: jewel(Vector2(x+w-12,y+h-6),3.4,GOLD)
	if title=="−":
		line(mid-Vector2(7,0),mid+Vector2(7,0),color,2.7)
	else: txt(title,mid.x,mid.y+px*.32,px,color,.5)
	regions.append([bound.grow(2.),id])

func vertical_fade(y,h,top,bottom):
	draw_polygon(PackedVector2Array([Vector2(0,y),Vector2(W,y),Vector2(W,y+h),Vector2(0,y+h)]),PackedColorArray([top,top,bottom,bottom]))

func fitting(p,extra=85.):
	return p.is_finite() and p.x>-extra and p.y>-extra and p.x<W+extra and p.y<H+extra

func sight(p,col):
	for i in 4:
		var a=Vector2.UP.rotated(i*PI*.5)
		var b=a.orthogonal()
		line(p+a*12+b*6,p+a*12-b*6,col,2.)
		line(p+a*12+b*6,p+a*8+b*6,col,2.)

func icon(id,p,c):
	match id:
		"home":
			sight(p,c)
			draw_circle(p,3.,c)
			draw_arc(p,7.,0,TAU,23,Color(c,.71),1.25,true)
		"cancel":
			line(p-Vector2(8,8),p+Vector2(8,8),c,2.9)
			line(p-Vector2(-8,8),p+Vector2(-8,8),c,2.9)
		"all":
			for i in 3:
				var q=p+Vector2((i-1)*9,2 if i!=1 else -4)
				poly([q+Vector2(0,-8),q+Vector2(4,5),q+Vector2(0,2),q+Vector2(-4,5)],c)
		"box": sight(p,c)
		"pause":
			line(p+Vector2(-4,-8),p+Vector2(-4,8),c,3.)
			line(p+Vector2(4,-8),p+Vector2(4,8),c,3.)
		"help":
			draw_arc(p+Vector2(0,-4),5.1,PI*.88,TAU+PI*.54,20,c,2.4,true)
			line(p+Vector2(0,1),p+Vector2(0,4),c,2.4)
			draw_circle(p+Vector2(0,9),1.8,c)
		"speed":
			arrow(p.x-5,p.y,6,c)
			arrow(p.x+4,p.y,6,c)
		_: jewel(p,5,c)

func dial(id,p,r,label="",hot=false,accent=CYAN):
	var hz=Rect2(p-Vector2.ONE*(r+9),Vector2.ONE*(r+9)*2.)
	var over=hz.has_point(master.pointer) and not master.touch_input
	var active=hot or over
	var led=accent if active else Color(MUTE,.88)
	var glass=Color("16415aef") if active else Color("071c32ed")
	if master.button and master.target==id: glass=glass.darkened(.3)
	draw_circle(p+Vector2(0,3),r+1.5,Color("020e20a6"))
	draw_circle(p,r,glass)
	draw_arc(p,r,0,TAU,48,Color(led,.58),1.55,true)
	draw_arc(p,r-4,-PI*.93,-PI*.11,30,Color(led,.72),2.25,true)
	draw_arc(p,r+4,PI*.82,PI*1.3,24,Color(led,.44),1.25,true)
	for i in [-1,1]:
		draw_circle(p+Vector2(i*(r-4),0),1.65,led)
	icon(id,p,led)
	if label!="": txt(label,p.x,p.y+r+18,16,led,.5)
	regions.append([hz,id])

func fade(x,y,w,h,left,right):
	draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),PackedColorArray([left,right,right,left]))

func crest(pt,s,col=GOLD):
	for i in 6:
		var a=Vector2.UP.rotated(TAU*i/6)
		var b=Vector2.UP.rotated(TAU*(i+1)/6)
		line(pt+a*s,pt+b*s,col,2)
	poly([pt+Vector2(-.06,-.69)*s,pt+Vector2(-.06,.12)*s,pt+Vector2(-.55,.22)*s],PAPER)
	poly([pt+Vector2(.04,-.45)*s,pt+Vector2(.04,.12)*s,pt+Vector2(.52,.2)*s],col)
	for i in 2:
		var q=pt+Vector2(0,.26+i*.17)*s
		draw_polyline(PackedVector2Array([q+Vector2(-.53,0)*s,q+Vector2(-.21,.084)*s,q+Vector2(.22,-.034)*s,q+Vector2(.51,.019)*s]),[CYAN,PAPER][i],maxf(1.6,s*.076),true)

func menu():
	fade(0,0,W*.75,H,Color("04182cfb"),Color("06203b00"))
	var left=W*.092+minf(0.,master.fade* -60)
	var y=H*.5-234
	var a=Vector2(left+116,H*.5)
	for radius in [274,285,321]:
		draw_arc(a,radius,0,TAU,120,Color(GOLD,.095),1.35,true)
	for i in 90:
		var n=Vector2.UP.rotated(TAU*i/90+time*.025)
		line(a+n*285,a+n*(305 if i%5==0 else 293),Color(PAPER,.17),1.42)
	crest(Vector2(left+28,y+5),30)
	txt("T  I  D  E  F  R  O  N  T",left+75,y+12,20,GOLD)
	for i in 4:
		var q=left+95*i
		txt("潮汐战线"[i],q+4,y+129,94,Color(INK,.7),0,serif)
		txt("潮汐战线"[i],q,y+122,94,PAPER if i!=2 else GOLD,0,serif)
	line(Vector2(left+8,y+150),Vector2(left+371,y+150),Color(GOLD,.71))
	jewel(Vector2(left+379,y+150),6,GOLD)
	var m=master
	btn("solo","单 人 出 击",left+7,y+198,315,72,true,30)
	arrow(left+296,y+233,11,INK)
	btn("net","联 机 大 厅",left+7,y+285,315,66,false,27)
	arrow(left+296,y+318,11,GOLD)
	btn("atlas","海图工坊",left+7,y+371,150,55,false,21)
	btn("rules","沙盘规则",left+171,y+371,151,55,false,21)
	dial("help",Vector2(W-66,65),24)
	btn("mute","静音" if m.muted else "音效",W-193,38,94,57,false,20)
	txt("海域   /   "+m.chart.name.left(16),left+11,H-47,19,MUTE)
	txt("TF    0.10    /    ARCHIPELAGO",W-42,H-44,14,Color(PAPER,.81),1.)

func ring(p,r,color,width=2,part=1.):
	if part<=0.: return
	var points=PackedVector2Array()
	for i in 41:
		var a=TAU*i*part/40.
		var world=p+Vector3(sin(a),.025,cos(a))*r
		if not B.in_front(world):
			if points.size()>1: draw_polyline(points,color,width,true)
			points.clear()
			continue
		var q=B.cam.unproject_position(world)
		if not q.is_finite() or q.length_squared()>1e8:
			if points.size()>1: draw_polyline(points,color,width,true)
			points.clear()
		else: points.append(q)
	if points.size()>1: draw_polyline(points,color,width,true)

func bar(p,w,percent,col):
	draw_rect(Rect2(p.x-w*.5-2,p.y-2,w+4,8),INK)
	draw_rect(Rect2(p.x-w*.5,p.y,w*clampf(percent,0,1),4),col)

func in_world():
	var m=master
	for f in g.forts:
		var q=B.pos(f.p)
		var t=PALETTE[f.side if f.side>=0 else 2]
		var c=Color(t,.84 if f.side>=0 else .39)
		var size=f.radius*.001
		ring(q,size+.07,c,2.6 if f.side>=0 else 1.55)
		if m.picked==f.id:
			var reach=g.r[f.kind+"rng"]
			if f.kind in ["a","m","d"]: reach=maxf(reach,g.r[f.kind+"wall"])
			ring(q,reach,Color(t,.75),2.1)
			ring(q,size+.095,GOLD,3.6)
		if f.kind=="d": ring(q,g.r.dwall,Color(t,.73),3.)
		for side in 2:
			if f.progress[side]>0:
				ring(q,size+.135+.101*side,PALETTE[side],4,float(f.progress[side])/maxi(1,g.cap_ticks(f)))
		var h=1.27 if f.id<2 else (.99 if f.kind=="b" else .7)
		var island_top=B.pos(f.p,h)
		if not B.in_front(island_top): continue
		var anchor=B.cam.unproject_position(island_top)-Vector2(0,19)
		if not fitting(anchor): continue
		if f.pending and f.side==m.side and m.mode!="replay" and m.picked!=f.id:
			var x=anchor.x-35
			btn("fort:"+str(f.id),"建营",x,anchor.y-28,70,43,true,16)
		elif f.progress.max()>0:
			var secs=ceili((g.cap_ticks(f)-f.progress.max())*.1)
			draw_circle(anchor+Vector2(0,-8),17,Color(INK,.91))
			draw_arc(anchor+Vector2(0,-8),17,PI,TAU,28,t,1.6,true)
			txt(str(secs),anchor.x,anchor.y-2,15,t,.5)
		elif f.side>=0 and f.hp<f.max:
			bar(anchor,77 if f.id<2 else 52,float(f.hp)/f.max,t)
		elif f.side<0 and f.kind=="b":
			jewel(anchor,10,INK)
			jewel(anchor,6,GOLD)
	for u in g.units.values():
		var c=PALETTE[u.side]
		var p=B.unit_pos(u)
		if not B.in_front(p): continue
		var loc=B.cam.unproject_position(p)
		if not fitting(loc): continue
		var scale=B.pixels_at(p)
		if u.id in m.selected:
			ring(p,.237,c,2.45)
			if u.path.size()>0:
				var a=loc
				var cnt=0
				for dest in u.path:
					var p3=B.pos(dest,.015)
					if not B.in_front(p3): break
					var end=B.cam.unproject_position(p3)
					if cnt%2==0: line(a,end,Color(c,.53),1.66)
					cnt+=1
					a=end
				if fitting(a): jewel(a,4,c)
		if u.hp<u.max: bar(loc-Vector2(0,clampf(scale*.29,13,55)),clampf(scale*.335,17,49),float(u.hp)/u.max,c)
		if u.p!=u.prev:
			var dir=Vector3(u.face.x,0,u.face.y).normalized()
			for i in [-1,1]:
				var wake=p-dir*.43+dir.cross(Vector3.UP)*.217*i
				if B.in_front(wake):
					line(B.cam.unproject_position(p-dir*.13+dir.cross(Vector3.UP)*.09*i),B.cam.unproject_position(wake),Color(PAPER,.47),1.7)
			var bubble=p-dir*(.33+fmod(time*1.1,.34))
			if B.in_front(bubble): draw_circle(B.cam.unproject_position(bubble),2.3,Color(PAPER,.41))
	for s in g.shots:
		var f=clampf((g.tick+B.fractions-s.time)/float(s.hit-s.time),0,1)
		var flight=B.pos(s.from).lerp(B.pos(s.to),f)+Vector3.UP*(.25+sin(f*PI)*.76)
		if B.in_front(flight):
			var p=B.cam.unproject_position(flight)
			if fitting(p):
				draw_circle(p,11,Color(CYAN,.38))
				draw_circle(p,5,PAPER)
		ring(B.pos(s.to),g.r.blast,Color(ORANGE,.6),1.8)
	for fx in m.effects:
		var e=fx.e
		var v=fx.life
		var center=B.pos(e[1],.08)
		if not B.in_front(center): continue
		var pos=B.cam.unproject_position(center)
		if not fitting(pos,220.): continue
		var c=PALETTE[e[2]]
		var fadeout=1-v
		if e[0]=="beam":
			var from=B.screen(e[1],1.051 if e[4]=="h" else (.473 if e[4] in ["a","m"] else .146))
			if not B.in_front(B.pos(e[3],.134)): continue
			var to=B.screen(e[3],.134)
			if not fitting(to,250.): continue
			line(from,to,Color(c,.51*fadeout),6.1)
			line(from,to,Color(PAPER,fadeout),2.1)
			draw_circle(from,8*fadeout,Color(PAPER,fadeout))
			draw_circle(to,9*fadeout,Color(GOLD,fadeout))
			for i in 5:
				var d=Vector2.UP.rotated(i*TAU/5+.42)
				line(to+d*(3+9*v),to+d*(10+12*v),Color(PAPER,fadeout),1.9)
		elif e[0] in ["capture","build","supply","buy","move","pulse"]:
			var rad=.53
			if e[0]=="pulse": rad=e[3]*.001
			if e[0]=="capture": rad=1.05
			ring(B.pos(e[1]),.03+rad*v,Color(c,fadeout),2+3*fadeout)
			if e[0]=="capture" or e[0]=="supply":
				var label="占领成功" if e[0]=="capture" else "+"+str(e[3])
				txt(label,pos.x+1,pos.y-26-v*47,22,Color(INK,fadeout),.5)
				txt(label,pos.x,pos.y-28-v*47,22,Color(GOLD,fadeout),.5)
		elif e[0] in ["burst","splash"]:
			ring(B.pos(e[1]),.06+v*.65,Color(PAPER,fadeout),4*fadeout)
			for i in 12:
				var p=pos+Vector2.RIGHT.rotated(i*2.399)*ratio*(.19+i*.032)*v
				p.y-=sin(v*PI)*ratio*.38
				draw_circle(p,1+6*fadeout,Color([PAPER,CYAN,GOLD][i%3],fadeout))
	if m.select_drag:
		var region=Rect2(m.origin,m.pointer-m.origin).abs()
		draw_rect(region,Color(CYAN,.135))
		draw_rect(region,CYAN,false,2)
func hull_gauge(x,y,w,fraction,c):
	var q=Vector2(x,y)
	line(q,q+Vector2(w,0),Color("567e90a5"),3.2)
	line(q,q+Vector2(clampf(fraction,0,1)*w,0),c,3.2)
	for i in 7:
		var at=q+Vector2(w*i/6.,0)
		line(at+Vector2(0,2),at+Vector2(0,6),Color(MUTE,.7 if i%3==0 else .3),1.)
	jewel(q,3.5,c)
	jewel(q+Vector2(w,0),3.5,c)

func scope():
	var m=master
	var c=Vector2(105,196)
	var r=70.
	var span=88.
	radar_box=Rect2(c-Vector2.ONE*span*.5,Vector2.ONE*span)
	draw_circle(c+Vector2(0,4),r,Color("020e2099"))
	draw_circle(c,r,Color("051f32ec"))
	draw_arc(c,r,0,TAU,64,Color(MUTE,.64),1.4,true)
	draw_arc(c,r-5,-PI*.92,-PI*.09,38,Color(GOLD,.58),2.,true)
	for i in 24:
		var d=Vector2.UP.rotated(i*TAU/24)
		line(c+d*(r-3),c+d*(r-8 if i%6==0 else r-5),Color(MUTE,.56),1.)
	var b=radar_box.position
	for i in range(0,5):
		var u=i*span/4.
		line(b+Vector2(u,0),b+Vector2(u,span),Color(EDGE,.25))
		line(b+Vector2(0,u),b+Vector2(span,u),Color(EDGE,.25))
	for f in g.forts:
		var q=b+Vector2(f.p)*(span/13000.)
		jewel(q,4.5 if f.kind=="h" else 2.6,PALETTE[f.side if f.side>=0 else 2])
	for u in g.units.values():
		var q=b+Vector2(u.p)*(span/13000.)
		draw_circle(q,1.8,PALETTE[u.side])
	var landing=Vector2(B.focus.x,B.focus.z).clamp(Vector2.ZERO,Vector2.ONE*13.)
	var q=b+landing*(span/13.)
	sight(q,Color(PAPER,.94))
	txt("航图",c.x,c.y+r+16,15,MUTE,.5)
	regions.append([radar_box,"radar"])

func view_gauge():
	var p=Vector2(W-72,H*.53)
	var low=-PI*.52
	var high=PI*.33
	var r=38.
	var angle=lerpf(low,high,(B.TOP_PITCH-B.pitch)/(B.TOP_PITCH-B.MIN_PITCH))
	draw_circle(p,r,Color("041c31be"))
	draw_arc(p,r,low,high,37,Color(MUTE,.54),1.5,true)
	draw_arc(p,r,low,angle,37,CYAN,2.1,true)
	for i in 7:
		var a=lerpf(low,high,i/6.)
		var d=Vector2.RIGHT.rotated(a)
		line(p+d*(r-6),p+d*(r+2),Color(MUTE,.68),1.15)
	var d=Vector2.RIGHT.rotated(angle)
	jewel(p+d*r,4.4,GOLD)
	txt("%d°"%roundi(rad_to_deg(B.pitch)),p.x,p.y+7,19,PAPER,.5)
	txt(String.num(B.zoom,1)+" m",p.x,p.y+22,12,MUTE,.5)

func fleet_slot(x,y,i):
	var m=master
	var q=Vector2(x-41,y)
	var hz=Rect2(x-79,y-33,158,65)
	var price=int(g.r[Rules.KEYS[5+i]+"price"])
	var can=g.funds[m.side]>=price and g.count(m.side)<g.r.limit
	var over=hz.has_point(m.pointer) and not m.touch_input
	var down=m.button!=0 and m.target=="buy:"+str(i)
	var c=[CYAN,GOLD,Color("b9b4fa")][i] if can else MUTE.darkened(.47)
	draw_circle(q,24,Color("112f4b") if (over or down) and can else Color("071a32"))
	draw_arc(q,24,0,TAU,42,Color(c,.62),1.15,true)
	draw_arc(q,27,-PI*.9,-PI*.07,27,Color(c,.9),2.2,true)
	draw_arc(q,27,PI*.12,PI*.54,20,Color(c,.52),1.15,true)
	if i==0:
		poly([q+Vector2(-14,3),q+Vector2(15,3),q+Vector2(8,10),q+Vector2(-8,10)],c)
		poly([q+Vector2(-8,-1),q+Vector2(4,-13),q+Vector2(4,-1)],PAPER if can else c)
	elif i==1:
		for j in [-6,4]: arrow(q.x+j,q.y,8,c)
	else:
		draw_circle(q,8,c)
		draw_arc(q,14,-PI*.54,PI*.67,28,PAPER if can else c,1.7,true)
		line(q-Vector2(0,15),q-Vector2(0,21),c)
	txt(NAMES[i],x-6,y-4,23,PAPER if can else MUTE)
	txt(str(price),x-6,y+19,17,c)
	if not m.touch_input:
		var key=Vector2(x+54,y-12)
		draw_circle(key,9.,Color("14374e"))
		txt(str(i+1),key.x,key.y+4,12,MUTE,.5)
	if over or down:
		line(Vector2(x-8,y+27),Vector2(x+59,y+27),c,1.8)
		jewel(Vector2(x+59,y+27),3.8,c)
	regions.append([hz,"buy:"+str(i)])

func battle():
	var m=master
	in_world()
	var x=W*.5
	vertical_fade(0,105,Color("06162dec"),Color("06162d00"))
	vertical_fade(H-154,154,Color("03152a00"),Color("03152ade"))
	regions.append([Rect2(22,12,234,58),"block"])
	regions.append([Rect2(x-269,3,538,64),"block"])
	coin(Vector2(48,37))
	txt(str(g.funds[m.side]),72,46,26,GOLD)
	var remain=ceili(g.r.period-fmod(g.tick*.1,g.r.period))
	txt("+%ds"%remain,229,43,16,CYAN,1.)
	line(Vector2(33,59),Vector2(236,59),Color(EDGE,.61),1.05)
	var clockp=Vector2(x,30)
	draw_arc(clockp,30,PI*.08,PI*.91,32,Color(GOLD,.68),1.75,true)
	draw_arc(clockp,30,-PI*.94,-PI*.08,29,Color(MUTE,.36),1.15,true)
	txt("%02d:%02d"%[floori(g.tick/600.),floori(g.tick*.1)%60],x,37,20,PAPER,.5)
	for i in 2:
		var team=[m.side,1-m.side][i]
		var f=g.forts[team]
		var p=x-235 if i==0 else x+51
		var c=PALETTE[team]
		jewel(Vector2(p+4,24),5.5,c)
		txt(m.names[team].left(6),p+16,30,18,c)
		txt(str(maxi(0,f.hp)),p+184,30,17,PAPER,1.)
		hull_gauge(p,42,184,float(f.hp)/f.max,c)
	dial("help",Vector2(W-130,39),22)
	dial("pause",Vector2(W-66,39),24)
	if m.mode!="live":
		dial("speed",Vector2(51,90),21,str(m.speed)+"×",m.speed>1,GOLD)
	if m.picked<0 and (B.zoom<13. or B.pitch<1.2): scope()
	view_gauge()
	dial("home",Vector2(W-55,H-64),26,"全图",false,GOLD)
	if m.mode=="replay":
		txt("战局回放    /    "+g.chart.name.left(14),x,H-49,21,GOLD,.5)
		return
	var y=H-63
	var lip=PackedVector2Array([Vector2(x-271,H+4),Vector2(x-258,H-64),Vector2(x-213,H-106),Vector2(x+213,H-106),Vector2(x+258,H-64),Vector2(x+271,H+4)])
	draw_colored_polygon(lip,Color("041a31e3"))
	draw_polyline(lip,Color(EDGE,.87),1.45,true)
	line(Vector2(x-206,H-102),Vector2(x+207,H-102),Color(GOLD,.35),1.2)
	for k in [-1,1]:
		line(Vector2(x+79*k,y-26),Vector2(x+79*k,y+24),Color(MUTE,.19),1.)
		jewel(Vector2(x+79*k,y-26),2.1,Color(GOLD,.51))
	for i in 3:
		fleet_slot(x+(i-1)*158,y,i)
	dial("all",Vector2(53,y),26,"舰队 "+str(g.count(m.side)))
	dial("box",Vector2(137,y),26,"框选",m.box_mode)
	if m.selected.size()>0 or m.picked>=0 or m.box_mode:
		dial("cancel",Vector2(W-136,y),25,"取消")
	var hint="双指下滑放低视角   /   捏合缩放" if m.touch_input else "WASD 平移   ·   Q / E 抬降   ·   滚轮 缩放   ·   Tab 全选"
	if m.selected.size()>0:
		hint=("已选 %d 艘    点海面或据点下令" if m.touch_input else "已选 %d 艘    右键或回车下令   ·   X 取消")%m.selected.size()
	var hint_w=minf(620.,font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+50)
	fade(x-hint_w*.5,H-147,hint_w*.5,31,Color(INK,0.),Color(INK,.86))
	fade(x,H-147,hint_w*.5,31,Color(INK,.86),Color(INK,0.))
	txt(hint,x,H-125,19,PAPER,.5)
	if m.picked>=0:
		var f=g.forts[m.picked]
		var yy=H*.48-121
		var bh=253 if f.pending and f.side==m.side else 146
		regions.append([Rect2(22,yy,252,bh),"block"])
		plate(22,yy,252,bh,Color("081d32e9"),Color(EDGE,.71),19)
		txt("营地" if f.kind=="m" and f.side<0 else LABELS[f.kind],40,yy+40,25,GOLD)
		dial("cancel",Vector2(246,yy+24),17)
		var owner="中立" if f.side<0 else ("我方" if f.side==m.side else "对手")
		txt(owner+"   "+str(maxi(0,f.hp))+" / "+str(f.max),40,yy+74,17,PAPER)
		hull_gauge(42,yy+87,205,float(f.hp)/f.max,GOLD)
		if f.pending and f.side==m.side:
			for i in 3: btn("build:"+str(i),["突击   /   强攻","均衡   /   稳固","壁垒   /   封锁"][i],36,yy+96+i*49,222,45,i==1,18)
		elif f.side<0:
			txt("驻守 %d 秒占领"%roundi(g.cap_ticks(f)*.1),40,yy+120,18,MUTE)
		else:
			txt("伤害 %d   射程 %.1fm"%[g.r[f.kind+"atk"],g.r[f.kind+"rng"]],40,yy+120,17,MUTE)
	if m.choice.size():
		var q=m.choice.at
		var cx=clampf(q.x-146,24,W-316)
		var cy=clampf(q.y-110,79,H-219)
		plate(cx-8,cy-19,304,93,Color("06182cec"),Color(GOLD,.78),22)
		regions.append([Rect2(cx-8,cy-19,304,93),"block"])
		txt("选择目标",cx+14,cy+4,15,MUTE)
		btn("choiceFort","查看据点" if m.selected.is_empty() else "前往据点",cx,cy+12,126,48,false,18)
		btn("choiceUnit",NAMES[g.units[m.choice.unit].type],cx+133,cy+12,100,48,true,18)
		dial("cancel",Vector2(cx+264,cy+34),17)

func panel(title,w,h,back="back"):
	rect(0,0,W,H,Color(INK,.55))
	box=Rect2((W-w)*.5,(H-h)*.5,w,h)
	mx=box.position.x
	my=box.position.y
	plate(mx,my,w,h,Color("09233cf9"),GOLD,26)
	crest(Vector2(mx+56,my+54),30)
	txt(title,mx+107,my+65,32,PAPER)
	line(Vector2(mx+39,my+101),Vector2(mx+w-38,my+101),Color(EDGE,.74))
	if back!="": btn(back,"返回",mx+w-129,my+26,93,54,false,20)

func sheets():
	var m=master
	match m.page:
		"help":
			panel("舰长手册",882,600)
			btn("licenses","制作与许可",mx+541,my+26,158,54,false,18)
			var entries=[
				["胜负","摧毁敌方主港。起点在对角，先抢邻岛拿奖励。"],
				["招募","巡卫均衡，飞鱼抢点，潮炮溅射会伤友军。按 1 / 2 / 3。"],
				["调度","点舰后选目的地。Tab 全选，右键或回车下令，X 取消。"],
				["占岛","紧贴边缘驻守；双方分别计时，一方清空则该方归零。"],
				["营地","占领后点建营选型。壁垒阻挡敌舰，友舰在附近自动修理。"],
				["键鼠","WASD / 中拖平移，滚轮对准光标，Q / E 抬降。空格全图。"],
				["触屏","单指平移，双指下滑压低、上滑俯视；捏合围绕指间缩放。"]]
			for i in entries.size():
				var y=my+154+i*61
				jewel(Vector2(mx+51,y-8),6,GOLD)
				txt(entries[i][0],mx+83,y,22,CYAN)
				txt(entries[i][1],mx+184,y,21,PAPER)
		"licenses":
			panel("制作与许可",1024,650)
			if credits.is_empty():
				var content="TIDEFRONT   /   潮汐战线   ·   3D tower & fleet strategy\nGodot Engine   ·   https://godotengine.org/license/\nNoto CJK (subset)   ·   SIL Open Font License 1.1\n\n"
				content+=FileAccess.get_file_as_string("res://art/engine-licenses.txt")
				content+="\n"+FileAccess.get_file_as_string("res://art/OFL.txt")
				for row in content.split("\n"):
					while row.length()>92:
						credits.append(row.left(92))
						row=row.substr(92)
					credits.append(row)
			for i in 17:
				if m.license_offset+i>=credits.size(): break
				txt(credits[m.license_offset+i],mx+43,my+139+i*24,15,MUTE)
			btn("licenseBack","上一页",mx+43,my+550,188,56,false,19)
			txt("%d / %d"%[floori(m.license_offset/17.)+1,ceili(credits.size()/17.)],W*.5,my+585,21,GOLD,.5)
			btn("licenseNext","下一页",mx+789,my+550,188,56,false,19)
		"pause":
			panel("单机暂停" if m.mode=="solo" else ("回放暂停" if m.mode=="replay" else "联机中 · 对战仍在继续"),602,452,"")
			for i in 4:
				btn(["back","help","mute","leave"][i],["返回战局","舰长手册","开启声音" if m.muted else "关闭声音","离开战局"][i],mx+102,my+126+i*75,396,60,i==0)
		"result":
			var won=g.winner==m.side
			panel("战局终报",704,481,"")
			txt("胜利" if won else "败北",W*.5,my+231,93,GOLD if won else RED,.5,serif)
			txt("%s   /   %02d:%02d   /   %s 胜"%( [g.chart.name.left(10),floori(g.tick/600.),floori(g.tick*.1)%60,m.names[g.winner].left(10)] ),W*.5,my+309,21,MUTE,.5)
			if m.mode=="solo": btn("solo","再次出击",mx+88,my+365,241,68,true)
			btn("leave","返回港口",mx+375 if m.mode=="solo" else mx+232,my+365,240,68,m.mode!="solo")
		"rules":
			panel("沙盘规则",1030,662)
			var top=my+118
			for i in Rules.GROUPS.size():
				btn("group:"+str(i),Rules.GROUPS[i],mx+31,top+51*i,184,45,m.group==i,19)
			var row=0
			for i in m.prefs.specs.size():
				var spec=m.prefs.specs[i]
				if spec[0]!=m.group: continue
				var x=mx+253+381*floori(row/6.)
				var y=top+row%6*72.
				txt(spec[2],x,y+33,18,MUTE)
				btn("dec:"+str(i),"−",x+154,y,52,50,false,21)
				btn("inc:"+str(i),"+",x+291,y,52,50,false,22)
				txt(String.num(m.prefs.values[spec[1]],3),x+249,y+33,18,PAPER,.5)
				row+=1
			if row<=6:
				var q=Vector2(mx+797,my+280)
				for rr in [95,103,115]: draw_arc(q,rr,0,TAU,72,Color(EDGE,.37),1.55,true)
				for i in 48:
					var d=Vector2.UP.rotated(i*TAU/48.+time*.057)
					line(q+d*103,q+d*(123 if i%6==0 else 111),Color(GOLD,.55),1.5)
				crest(q,73)
				txt(Rules.GROUPS[m.group],q.x,q.y+172,26,GOLD,.5)
				txt(["摧毁主港即胜利","范围伤害，夺取可获高额奖励","单体高伤","自动建营的默认类型","封锁敌方航道","","","","","只影响单人模式"][m.group],q.x,q.y+213,18,MUTE,.5)
			btn("reset","恢复默认",mx+252,my+563,199,57)
			btn("back","保存规则",mx+763,my+563,220,57,true)
		"atlas": atlas()
		_: online()
func atlas():
	var m=master
	panel("海图工坊",1030,674)
	var q=Vector2(mx+43,my+124)
	var u=39.
	editor_rect=Rect2(q,Vector2.ONE*u*13)
	draw_rect(editor_rect,Color("145573"))
	for i in 14:
		line(q+Vector2(i*u,0),q+Vector2(i*u,u*13),Color(MUTE,.21))
		line(q+Vector2(0,i*u),q+Vector2(u*13,i*u),Color(MUTE,.21))
	for i in 2:
		var corner=q if i else q+Vector2.ONE*13*u
		var length=1.414*u*(1 if i else -1)
		poly([corner,corner+Vector2(length,0),corner+Vector2(0,length)],PALETTE[i])
	for p in m.chart.points:
		var at=q+Vector2(p[0],p[1])*u
		draw_circle(at,.5*u,INK)
		if p[2]==0: draw_circle(at,.4*u,MUTE)
		else: jewel(at,.41*u,GOLD)
	regions.append([editor_rect,"place"])
	var x=mx+592
	for i in 3: btn("tool:"+str(i),["营地","烽火台","移除"][i],x+i*133,my+209,122,55,m.tool==i,20)
	txt("半格吸附    /    "+str(m.chart.points.size())+"  个据点",x,my+305,19,MUTE)
	btn("default","双潮海峡",x,my+336,187,59,false,20)
	btn("clear","清空海域",x+202,my+336,188,59,false,20)
	btn("save","保存到本机",x,my+417,390,59,false,21)
	btn("publish","发布到大厅",x,my+496,390,59,false,21)
	btn("solo","单人试航",x,my+575,390,59,true,21)

func online():
	var m=master
	match m.page:
		"auth":
			panel("舰长登录",650,510)
			txt(m.status,mx+70,my+153,20,MUTE)
			btn("register","注册",mx+70,my+376,244,66)
			btn("login","登录",mx+337,my+376,244,66,true)
		"profile":
			panel("个人资料    #"+str(m.user.get("id","")),744,493)
			txt("呼号",mx+61,my+167,21,MUTE)
			for i in 6:
				btn("badge:"+str(i),MARKS[i],mx+63+104*i,my+222,93,68,m.badge==i,24)
			btn("logout","退出登录",mx+63,my+354,274,65)
			btn("profileSave","修改资料",mx+377,my+354,302,65,true)
		"host","join":
			panel("创建房间" if m.page=="host" else "加入房间",694,429)
			txt("海图    /    "+(m.chart.name if m.page=="host" else m.room.map).left(18),mx+62,my+156,22,CYAN)
			btn("confirm","创建" if m.page=="host" else "加入",mx+63,my+302,568,64,true)
		"waiting":
			panel("等待对手",676,372,"")
			txt("房间  "+m.wait_id,W*.5,my+166,28,GOLD,.5)
			txt("对手加入后自动开战",W*.5,my+208,20,MUTE,.5)
			btn("leave","撤销房间",mx+174,my+252,326,64)
		"lobby":
			panel("联机大厅",1074,638)
			var x=mx+42
			var top=my+118
			btn("profile",MARKS[int(m.user.badge)]+"    "+m.user.nick.left(9),mx+579,my+26,310,54,false,20)
			for i in 3:
				btn("tab:"+str(i),["公开房间","共享海图","战局回放"][i],x+i*182,top,168,52,m.tab==i,19)
			btn("refresh","刷新",mx+891,top,139,52,false,19)
			var data=m.lists[m.tab]
			if data.size()==0: txt(["还没有房间","还没有发布的海图","还没有完成的战局"][m.tab],W*.5,my+359,24,MUTE,.5)
			for i in range(m.offset,mini(data.size(),m.offset+5)):
				var a=data[i]
				var row=my+214+63*(i-m.offset)
				match m.tab:
					0:
						txt(a.name.left(12),x+13,row,22,PAPER)
						txt(a.map.left(13),x+306,row,20,MUTE)
						txt("需口令" if a.locked else "开放",x+665,row,18,GOLD if a.locked else MUTE)
					1:
						txt(a.name.left(20),x+13,row,22,PAPER)
						txt(str(a.points.size())+"  个据点",x+471,row,20,MUTE)
					2:
						txt(a.names[0].left(11)+"   /   "+a.names[1].left(11),x+13,row,21,PAPER)
						txt("胜者   "+a.names[int(a.winner)].left(9),x+512,row,19,GOLD)
				btn("open:"+str(i),["加入","选用","回看"][m.tab],x+849,row-32,139,48,false,19)
				line(Vector2(x,row+21),Vector2(x+989,row+21),Color(EDGE,.5))
			btn("prev","<",x,my+542,61,56)
			btn("next",">",x+74,my+542,61,56)
			txt("当前  /  "+m.chart.name.left(12),x+176,my+578,18,MUTE)
			btn("solo","单人",x+606,my+542,128,56,false,20)
			btn("host","创建房间",x+750,my+542,240,56,true,20)

func _draw():
	if not master or not master.board.game: return
	W=size.x
	H=size.y
	B=master.board
	g=B.game
	time=B.clock
	ratio=H/B.vertical_span()
	regions=[]
	if master.page=="menu":
		# Slow rotating lantern ray and sea-glass highlights over the harbour.
		var origin=B.cam.unproject_position(B.pos(g.forts[0].p,1.38)+Vector3(.086,0,.036))
		var theta=time*.93
		var delta=Vector2(cos(theta),sin(theta)*.45)
		draw_polygon(PackedVector2Array([origin,origin+delta.rotated(.136)*490,origin+delta.rotated(-.136)*490]),PackedColorArray([Color(CYAN,.29),Color(CYAN,0),Color(CYAN,0)]))
		for i in 7:
			draw_circle(origin,(7-i)*4.8,Color(CYAN,.042+i*.006))
		draw_circle(origin,5+sin(time*3.),PAPER)
		for i in 3:
			var p=Vector2(fposmod(time*64.+i*46.+293.,W+180)-90,81+sin(time*.74+i)*13.+i*19.)
			for sign_id in [-1,1]:
				var wing=Vector2(sign_id,-.5*sin(time*4.2+i*.69))
				var arc=PackedVector2Array([p,p+Vector2(sign_id*7,-5),p+wing*16.])
				draw_polyline(arc,Color(PAPER,.91),2.3,true)
		for i in 13:
			var q=Vector2(fposmod(time*(17+i)+i*91.,W),H*.78+sin(i*138.+time*.8)*H*.08)
			var k=maxf(0.,sin(i*15.+time*2.7))
			line(q-Vector2(0,7)*k,q+Vector2(0,7)*k,Color(PAPER,k*.71),2)
			line(q-Vector2(4,0)*k,q+Vector2(4,0)*k,Color(PAPER,k*.71),1.6)
		menu()
	elif master.page=="battle": battle()
	else: sheets()
	for entry in master.fields:
		if not entry.visible: continue
		var bounds=entry.get_rect()
		var p=bounds.position
		var bottom=p+Vector2(0,bounds.size.y-3.)
		var tone=GOLD if entry.has_focus() else Color(EDGE,.81)
		fade(p.x,p.y,bounds.size.x,bounds.size.y,Color("1f4a62ba"),Color("102c42ac"))
		line(bottom+Vector2(6,0),bottom+Vector2(bounds.size.x-6,0),tone,1.7)
		jewel(bottom+Vector2(6,0),3.4,tone)
	if master.tip_time>0:
		var span=minf(W-74,maxf(262,font.get_string_size(master.tip,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+72))
		plate((W-span)*.5,H*.168,span,53,INK,GOLD)
		txt(master.tip,W*.5,H*.168+35,21,PAPER,.5)
	if W<H:
		rect(0,0,W,H,Color(INK,.82))
		txt("请横屏指挥舰队",W*.5,H*.5,50,PAPER,.5)
