extends Node3D
const Yard=preload("res://art/yard.gd")
const Fleet=preload("res://fleet.gd")
var kit=Yard.new()
var library={}
var cam=Camera3D.new()
var sea=ShaderMaterial.new()
var landmarks=[]
var ships={}
var focus=Vector3(6.5,0,6.5)
var yaw=0.
var pitch=1.045
var zoom=14.
var clock=0.
var game
var preview=false
var fractions=1.

func _ready():
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.current=true
	cam.near=.1
	cam.far=125
	add_child(cam)
	sea.shader=preload("res://art/water.gdshader")
	var ocean=PlaneMesh.new()
	ocean.size=Vector2(110,110)
	ocean.material=sea
	instance(ocean,Vector3(6.5,0,6.5))
	instance(kit.archipelago(),Vector3.ZERO)

func instance(item,p):
	var node=MeshInstance3D.new()
	node.mesh=item
	node.position=p
	add_child(node)
	return node

func pos(v,h=0.):
	return Vector3(v.x*.001,h,v.y*.001)

func screen(v,h=0.):
	return cam.unproject_position(pos(v,h))

func flat(at):
	var ray=cam.project_ray_origin(at)
	var dir=cam.project_ray_normal(at)
	return ray-dir*ray.y/dir.y

func home():
	focus=Vector3(6.5,0,6.5)
	yaw=0.
	pitch=1.045
	zoom=14.55
	apply()

func scale_at(at,ratio):
	var before=flat(at)
	zoom=clampf(zoom*ratio,2.5,18.0)
	apply()
	focus+=before-flat(at)
	apply()

func pan(a,b):
	focus+=flat(a)-flat(b)
	apply()

func apply():
	if preview:
		yaw=3.74+.24*sin(clock*.15)
		pitch=.44+.055*cos(clock*.16)
		zoom=3.31+.08*sin(clock*.28)
		focus=Vector3(12.29,.54,12.36)-Vector3.RIGHT.rotated(Vector3.UP,yaw)*1.15
	focus.x=clampf(focus.x,0,13)
	focus.z=clampf(focus.z,0,13)
	pitch=clampf(pitch,.34,1.475)
	var extent=get_viewport().get_visible_rect().size
	cam.size=zoom*maxf(1.,(1.6 if not preview else 1.28)*extent.y/extent.x)
	var arm=Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	cam.position=focus+arm*44
	cam.look_at(focus)

func start(g,attract=false):
	for n in landmarks+ships.values(): n.queue_free()
	ships.clear()
	landmarks.clear()
	preview=attract
	game=g
	var shore=PackedVector4Array()
	shore.resize(17)
	for f in game.forts:
		landmarks.append(instance(null,pos(f.p)))
		shore[f.id]=Vector4(f.p.x*.001,f.p.y*.001,f.radius*.001,0.)
	sea.set_shader_parameter("slots",game.forts.size())
	sea.set_shader_parameter("islands",shore)
	home()
	update_world(0,1.)

func unit_pos(u):
	return pos(u.prev).lerp(pos(u.p),fractions)

func update_world(dt,alpha):
	clock+=dt
	fractions=clampf(alpha,0,1)
	apply()
	sea.set_shader_parameter("clock",clock)
	for f in game.forts:
		var key=f.kind+str(f.side)
		if not library.has(key):
			library[key]=kit.port(f.side) if f.kind=="h" else kit.outpost(f.kind,f.side)
		var n=landmarks[f.id]
		if n.mesh!=library[key]:
			n.mesh=library[key]
			n.rotation.y=PI if f.id==0 else 0.
			n.scale=Vector3.ONE*f.radius/(665. if f.id<2 else 500.)
		n.position.y=.014*sin(clock*1.67+f.id*3.2)
	for id in ships.keys():
		if not game.units.has(id):
			ships[id].queue_free()
			ships.erase(id)
	for u in game.units.values():
		var key="unit"+str(u.type)+str(u.side)
		if not library.has(key): library[key]=kit.vessel(u.type,u.side)
		if not ships.has(u.id):
			ships[u.id]=instance(library[key],pos(u.p))
			ships[u.id].rotation.y=atan2(-u.face.x,-u.face.y)
			ships[u.id].scale=Vector3.ONE*clampf(u.radius/[120.,90.,140.][u.type],.66,1.48)
		var boat=ships[u.id]
		boat.position=unit_pos(u)
		boat.position.y=.014*sin(clock*4+u.id)
		var target=atan2(-u.face.x,-u.face.y)
		boat.rotation=Vector3(.045*cos(clock*3.+u.id),lerp_angle(boat.rotation.y,target,minf(1,dt*12)),.067*sin(clock*4.5+u.id*5))

