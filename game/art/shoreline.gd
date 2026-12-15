extends RefCounted
## Decorative only: all terrain is outside the original 13×13 battle chart.
## near selects detail level for the same islands; callers should not stack both.
const Builder=preload("res://art/detail_mesh.gd")
const WET=Color("475351")
const BAND=Color("656762")
const SAND=Color("9c947c")
const ROCK=Color("79786e")
const GRASS=Color("667351")
const TRUNK=Color("725d48")
const GREEN=[Color("4f694a"),Color("61774b"),Color("718355"),Color("485e42")]

func terrain(near:bool)->ArrayMesh:
	var b=Builder.new()
	var old=RandomNumberGenerator.new()
	old.seed=289
	for i in 23:
		var a=TAU*i/23.
		var d=old.randf_range(9.4,12.4)
		var size=old.randf_range(.46,1.4)
		var direction=Vector3(cos(a),0,sin(a))
		# Leave a clear gap even in the two corner approaches. These are
		# decorative rocks, but no silhouette should cut into the chart.
		d=maxf(d,(6.6+size*1.28)/maxf(absf(direction.x),absf(direction.z)))
		var p=Vector3(6.5,0,6.5)+direction*d
		# Consume the same draws as the original terrain so the camera still
		# recognizes the original island locations and scale distribution.
		for j in 15: old.randf()
		_island(b,p,size,a,i,near)
	return b.finish()

func _rim(p:Vector3,r:float,y:float,sides:int,angle:float,kind:int,phase:float,ox:float=0.,oz:float=0.)->Array:
	var ring=[]
	for j in sides:
		var th=TAU*j/sides
		var deformation=1.+.102*sin(th*3.+phase)+.055*cos(th*5.-phase*.61)+.037*sin(th*8.+phase)
		var elongation=[.86,1.10,.66][kind]
		var x=cos(th)*r*deformation
		var z=sin(th)*r*deformation*elongation
		var h=y+minf(.082,r*.18)*sin(th*2.+phase)*smoothstep(.01,.18,maxf(y,0.))
		ring.append(p+Vector3(x+ox,h,z+oz).rotated(Vector3.UP,angle))
	return ring

func _strip(b,low:Array,high:Array,c:Color,tag:String="concrete",smooth:bool=true):
	b.loft([low,high],c,tag,smooth,false)

func _cap(b,ring:Array,c:Color,tag:String="leaf"):
	var mid=Vector3.ZERO
	for p in ring: mid+=p
	mid/=ring.size()
	mid.y+=.022
	for j in ring.size():
		b.triangle(mid,ring[j],ring[(j+1)%ring.size()],c,tag,Vector3.UP)

func _island(b,p:Vector3,s:float,angle:float,id:int,near:bool):
	var kind=id%3
	var sides=18 if near else 10
	var f=sin(id*12.67)*PI
	var yaw=angle+.49*sin(id*5.)
	var h=s*[.30,.53,.72][kind]
	# Compound low water shelf -> dark splash zone -> worn ledge -> crown.
	var lower=_rim(p,s*1.04,-.025,sides,yaw,kind,f)
	var waterline=_rim(p,s*.99,.024,sides,yaw,kind,f)
	var beach=_rim(p,s*.88,.079,sides,yaw,kind,f)
	var foot=_rim(p,s*[.69,.78,.57][kind],.113,sides,yaw,kind,f)
	var ledge=_rim(p,s*[.60,.56,.43][kind],h*.54+.035,sides,yaw,kind,f,.07*s,-.04*s)
	var ridge=_rim(p,s*[.52,.49,.34][kind],h*.76+.068,sides,yaw,kind,f,.081*s,-.05*s)
	var crown=_rim(p,s*[.43,.42,.27][kind],h+.061,sides,yaw,kind,f,.136*s,-.07*s)
	_strip(b,lower,waterline,WET.darkened(.10))
	_strip(b,waterline,beach,WET.lerp(SAND,.41))
	_strip(b,beach,foot,SAND.darkened(.13 if kind==2 else .02))
	_strip(b,foot,ledge,ROCK.darkened(.11 if kind==1 else .03), "concrete",kind==0)
	_strip(b,ledge,ridge,BAND.lerp(ROCK,.66))
	_strip(b,ridge,crown,ROCK.lerp(GRASS,.18))
	_cap(b,crown,GRASS.lerp(ROCK,.3 if kind==2 else .05))
	if not near: return
	var rng=RandomNumberGenerator.new()
	rng.seed=907+id*139
	for n in (2 if kind==1 else 1):
		var a=rng.randf_range(0.,TAU)
		var offset=Vector3(cos(a)*.61,0,sin(a)*.50)*s
		var origin=p+offset
		var radius=s*rng.randf_range(.129,.25)
		var low=_rim(origin,radius,-.018,7,a,kind,f)
		var middle=_rim(origin,radius*.83,h*.22,7,a,kind,f,.022*s)
		var upper=_rim(origin,radius*.64,h*.39,7,a,kind,f,.04*s)
		_strip(b,low,middle,WET.lerp(ROCK,.41))
		_strip(b,middle,upper,ROCK.darkened(.08),"concrete",false)
		_cap(b,upper,ROCK,"concrete")
	var count=2 if s>.93 and kind!=2 else 1
	for n in count:
		var u=Vector3((.08+n*.19)*s,h+.047,-.07*s).rotated(Vector3.UP,yaw)+p
		_palm(b,u,clampf(s*.86,.49,1.03),rng.randf_range(0.,TAU))

func _palm(b,p:Vector3,s:float,azimuth:float):
	var lean=Vector3(cos(azimuth),0,sin(azimuth))
	var crown=p+Vector3.UP*.65*s+lean*.20*s
	var r=PackedVector3Array([p,p+Vector3.UP*.19*s+lean*.013*s,
		p+Vector3.UP*.40*s+lean*.074*s,crown])
	for i in 3:
		b.rod(r[i],r[i+1],(.028-.004*i)*s,TRUNK,"wood",6,(.024-.004*i)*s)
	for f in 5:
		var phi=azimuth+f*TAU/5.
		var d=Vector3(cos(phi),0,sin(phi))
		var across=Vector3(-d.z,0,d.x)
		var length=s*(.29+.075*sin(f*5.+azimuth))
		var node=[crown,crown+d*length*.29+Vector3.UP*s*.084,
			crown+d*length*.56+Vector3.UP*s*.084,
			crown+d*length*.80+Vector3.UP*s*.041,
			crown+d*length+Vector3.DOWN*s*.044]
		for j in 4:
			var width=s*[.014,.057,.047,.031][j]
			var next_width=s*[.057,.047,.031,.002][j]
			var a=node[j]
			var z=node[j+1]
			var c=GREEN[(f+j/3)%GREEN.size()]
			b.triangle(a,a+across*width-Vector3.UP*width*.28,z+across*next_width,c,"leaf",Vector3.UP)
			b.triangle(a,z+across*next_width,z,c,"leaf",Vector3.UP)
			b.triangle(a,z,z-across*next_width,c.darkened(.13),"leaf",Vector3.UP)
			b.triangle(a,z-across*next_width,a-across*width-Vector3.UP*width*.28,c.darkened(.13),"leaf",Vector3.UP)

func _mark_rim(p:Vector3,y:float,r:float,sides:int)->Array:
	var ring=[]
	for j in sides:
		var a=TAU*j/sides
		ring.append(p+Vector3(cos(a)*r,y,sin(a)*r))
	return ring

func marks()->ArrayMesh:
	var b=Builder.new()
	var seen={}
	for i in range(14):
		for q in [Vector2i(i,0),Vector2i(13,i),Vector2i(i,13),Vector2i(0,i)]:
			if seen.has(q): continue
			seen[q]=true
			var p=Vector3(q.x,0,q.y)
			var hull=Color("36565c") if i%2==0 else Color("49676a")
			var bottom=_mark_rim(p,-.024,.047,6)
			var belt=_mark_rim(p,.012,.055,6)
			var shoulder=_mark_rim(p,.044,.038,6)
			var crown=_mark_rim(p,.077,.019,6)
			b.loft([bottom,belt,shoulder],hull,"paint",true,false)
			_strip(b,shoulder,crown,Color("b39156"),"paint")
			for j in 6:
				b.triangle(p+Vector3.UP*.077,crown[j],crown[(j+1)%6],Color("b39156"),"paint",Vector3.UP)
			if i%4==0 or i==13:
				b.rod(p+Vector3.UP*.064,p+Vector3.UP*.117,.009,Color("5a615e"),"steel",5,.006)
				b.lathe(p,[[.117,.016],[.129,.010]],Color("c3af77"),"glow",5,true)
	return b.finish()
