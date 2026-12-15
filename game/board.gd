extends Node3D
const Shoreline=preload("res://art/shoreline.gd")
const WorldEffects=preload("res://art/regatta_fx.gd")
const Surfaces=preload("res://art/detail_mesh.gd")
const Dockyard=preload("res://art/dockyard.gd")
const Cutters=preload("res://art/cutters.gd")
const Fleet=preload("res://fleet.gd")
# A chart seen from directly above becomes a true perspective scene as the
# elevation falls. Zoom is the visible height at the focus point in metres.
const TOP_PITCH=1.449
const MIN_PITCH=.228
const HOME_ZOOM=15.25
const MIN_ZOOM=1.18
const MAX_ZOOM=19.5
const HAZE=Color("7fabb8")
var shoreline=Shoreline.new()
var vfx=WorldEffects.new()
var terrain=MeshInstance3D.new()
var shore_batches={}
var active_shore=[]
var shore_detail=false
var last_fade=-1.
var dockyard=Dockyard.new()
var cutters=Cutters.new()
var library={}
var close_structures={}
var close_ships={}
var art_tick=0.
var sun=DirectionalLight3D.new()
var cam=Camera3D.new()
var sea=ShaderMaterial.new()
var landmarks=[]
var ships={}
var focus=Vector3(6.5,0,6.5)
var yaw=0.
var pitch=TOP_PITCH
var zoom=HOME_ZOOM
var clock=0.
var game
var preview=false
var fractions=1.
var wheel_goal=0.
var wheel_anchor=Vector2.ZERO

func _ready():
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.keep_aspect=Camera3D.KEEP_HEIGHT
	cam.current=true
	cam.fov=39.
	cam.near=.055
	cam.far=145.
	add_child(cam)
	var sky=Sky.new()
	var gradient=ProceduralSkyMaterial.new()
	gradient.sky_top_color=Color("2f648a")
	gradient.sky_horizon_color=HAZE
	gradient.ground_horizon_color=HAZE
	gradient.ground_bottom_color=HAZE
	gradient.sky_curve=.23
	gradient.ground_curve=.2
	sky.sky_material=gradient
	var atmosphere=WorldEnvironment.new()
	atmosphere.environment=Environment.new()
	atmosphere.environment.background_mode=Environment.BG_SKY
	atmosphere.environment.sky=sky
	atmosphere.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.environment.ambient_light_color=Color("c7e1f7")
	atmosphere.environment.ambient_light_energy=.54
	add_child(atmosphere)
	sun.light_color=Color("fff0cd")
	sun.light_energy=.91
	sun.rotation_degrees=Vector3(-49.,-27.,0.)
	# The miniature deck uses hand-shaped contact occlusion; a dynamic atlas
	# at this scale causes self-shadow bands on Android and Web.
	sun.shadow_enabled=false
	add_child(sun)
	sea.shader=preload("res://art/water.gdshader")
	sea.set_shader_parameter("haze",HAZE)
	var ocean=PlaneMesh.new()
	ocean.size=Vector2(340,340)
	ocean.material=sea
	instance(ocean,Vector3(6.5,0,6.5))
	add_child(terrain)
	choose_shore(false)
	instance(shoreline.marks(),Vector3.ZERO)
	add_child(vfx)

func choose_shore(near):
	if not shore_batches.has(near):
		var model=shoreline.terrain(near)
		var copies=[]
		for i in model.get_surface_count():
			var original=model.surface_get_material(i)
			if original is ShaderMaterial:
				var distinct=original.duplicate()
				model.surface_set_material(i,distinct)
				copies.append(distinct)
		shore_batches[near]=[model,copies]
	terrain.mesh=shore_batches[near][0]
	active_shore=shore_batches[near][1]
	shore_detail=near
	last_fade=-1.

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

func in_front(p):
	return not cam.is_position_behind(p)

func pixels_at(p):
	if not in_front(p): return 0.
	var q=cam.unproject_position(p)
	var r=cam.unproject_position(p+cam.global_transform.basis.x*.1)
	return minf(6000.,q.distance_to(r)*10.)

func ground_at(at):
	var ray=cam.project_ray_origin(at)
	var dir=cam.project_ray_normal(at)
	if dir.y>=-.001: return null
	var distance=-ray.y/dir.y
	if distance<0. or distance>cam.far: return null
	return ray+dir*distance

func flat(at):
	var p=ground_at(at)
	return focus if p==null else p

func anchor_at(at):
	var p=ground_at(at)
	if p==null or p.distance_to(focus)>maxf(4.,zoom*1.45): return null
	return p

func home():
	focus=Vector3(6.5,0,6.5)
	yaw=0.
	pitch=TOP_PITCH
	zoom=HOME_ZOOM
	wheel_goal=0.
	apply()

func vertical_span():
	var extent=get_viewport().get_visible_rect().size
	return zoom*maxf(1.,(1.63 if not preview else 1.28)*extent.y/maxf(1.,extent.x))

func change_at(from,to,new_zoom,new_pitch):
	var anchor=anchor_at(from)
	zoom=clampf(new_zoom,MIN_ZOOM,MAX_ZOOM)
	pitch=clampf(new_pitch,MIN_PITCH,TOP_PITCH)
	apply()
	if anchor==null: return
	var current=anchor_at(to)
	if current!=null:
		focus+=anchor-current
		apply()

func scale_at(at,ratio):
	change_at(at,at,zoom*ratio,pitch)

func tilt_at(at,angle_delta):
	change_at(at,at,zoom,pitch+angle_delta)

func pinch_at(from,to,ratio):
	change_at(from,to,zoom*ratio,pitch)

func stop_wheel():
	wheel_goal=0.

func wheel_at(at,ratio):
	wheel_anchor=at
	wheel_goal=clampf((wheel_goal if wheel_goal>0. else zoom)*ratio,MIN_ZOOM,MAX_ZOOM)

func tick_camera(dt):
	if wheel_goal<=0.: return
	var eased=lerpf(zoom,wheel_goal,1.-exp(-dt*20.))
	if absf(wheel_goal-eased)<.005:
		eased=wheel_goal
		wheel_goal=0.
	scale_at(wheel_anchor,eased/zoom)

func pan(a,b):
	var old=anchor_at(a)
	var next=anchor_at(b)
	var step=Vector2(b-a)*vertical_span()/maxf(1.,get_viewport().get_visible_rect().size.y)
	var limit=step.length()*(2.25+.35*(1.-sin(pitch)))
	if limit<.000001: return
	if old!=null and next!=null:
		focus+=(old-next).limit_length(limit)
	else:
		focus-=Vector3(step.x,0,step.y/maxf(.44,sin(pitch))).rotated(Vector3.UP,yaw)
	apply()

func apply():
	if preview:
		# The harbour title retains its fixed cinematic scale; the gameplay
		# camera never yaws in response to controls.
		cam.projection=Camera3D.PROJECTION_ORTHOGONAL
		yaw=3.74+.24*sin(clock*.15)
		pitch=.44+.055*cos(clock*.16)
		zoom=3.31+.08*sin(clock*.28)
		focus=Vector3(12.29,.54,12.36)-Vector3.RIGHT.rotated(Vector3.UP,yaw)*1.15
	else:
		cam.projection=Camera3D.PROJECTION_PERSPECTIVE
		var margin=clampf(zoom*.46,.82,3.35)
		focus=Vector3(clampf(focus.x,-margin,13.+margin),0.,clampf(focus.z,-margin,13.+margin))
		pitch=clampf(pitch,MIN_PITCH,TOP_PITCH)
	cam.size=vertical_span()
	var distance=44. if preview else cam.size/(2.*tan(deg_to_rad(cam.fov*.5)))
	var arm=Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	cam.position=focus+arm*distance
	cam.look_at(focus)
	var near=preview or zoom < (6.9 if shore_detail else 6.4)
	if near!=shore_detail: choose_shore(near)
	var fade=0. if preview else 1.-smoothstep(.375,.72,pitch)
	if absf(fade-last_fade)>.008:
		for part in active_shore: part.set_shader_parameter("border_fade",fade)
		last_fade=fade

func start(g,attract=false):
	for n in landmarks+ships.values(): n.queue_free()
	ships.clear()
	landmarks.clear()
	close_structures.clear()
	close_ships.clear()
	art_tick=0.
	preview=attract
	game=g
	var shore=PackedVector4Array()
	shore.resize(17)
	for f in game.forts:
		landmarks.append(instance(null,pos(f.p)))
		shore[f.id]=Vector4(f.p.x*.001,f.p.y*.001,f.radius*.001,0.)
	sea.set_shader_parameter("slots",game.forts.size())
	sea.set_shader_parameter("preview_mode",1. if preview else 0.)
	sea.set_shader_parameter("islands",shore)
	home()
	update_world(0,1.)

func unit_pos(u):
	return pos(u.prev).lerp(pos(u.p),fractions)

func select_close():
	# Hysteresis plus a fixed detail budget keeps busy mobile fleet shots
	# independent of how many ships the rules allow.
	var screen_size=get_viewport().get_visible_rect().size
	var view=Rect2(Vector2(-80,-80),screen_size+Vector2.ONE*160.)
	var forts=[]
	var vessels=[]
	for f in game.forts:
		var pt=pos(f.p,.40)
		if not in_front(pt) or not view.has_point(cam.unproject_position(pt)): continue
		var pixels=pixels_at(pt)*f.radius*.0015
		if pixels>(74. if close_structures.has(f.id) else 86.):
			forts.append([f.id,pt.distance_squared_to(focus)])
	for u in game.units.values():
		var pt=unit_pos(u)+Vector3.UP*.13
		if not in_front(pt) or not view.has_point(cam.unproject_position(pt)): continue
		var pixels=pixels_at(pt)*.47
		if pixels>(58. if close_ships.has(u.id) else 72.):
			vessels.append([u.id,pt.distance_squared_to(focus)])
	forts.sort_custom(func(a,b): return a[1]<b[1])
	vessels.sort_custom(func(a,b): return a[1]<b[1])
	close_structures={}
	close_ships={}
	for i in mini(3,forts.size()): close_structures[forts[i][0]]=true
	for i in mini(8,vessels.size()): close_ships[vessels[i][0]]=true

func update_world(dt,alpha,fxs=[]):
	clock+=dt
	fractions=clampf(alpha,0,1)
	apply()
	sea.set_shader_parameter("clock",clock)
	sea.set_shader_parameter("chart_focus",Vector2(focus.x,focus.z))
	art_tick-=dt
	if art_tick<=0.:
		select_close()
		art_tick=.09
	for f in game.forts:
		var close=close_structures.has(f.id)
		var key=f.kind+str(f.side)+":"+str(close)
		if not library.has(key):
			library[key]=dockyard.port(f.side,close) if f.kind=="h" else dockyard.outpost(f.kind,f.side,close)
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
		var close=close_ships.has(u.id)
		var key="unit"+str(u.type)+str(u.side)+":"+str(close)
		if not library.has(key): library[key]=cutters.vessel(u.type,u.side,close)
		if not ships.has(u.id):
			ships[u.id]=instance(null,pos(u.p))
			ships[u.id].rotation.y=atan2(-u.face.x,-u.face.y)
			ships[u.id].scale=Vector3.ONE*clampf(u.radius/[120.,90.,140.][u.type],.66,1.48)
		var boat=ships[u.id]
		if boat.mesh!=library[key]:
			boat.mesh=library[key]
		boat.position=unit_pos(u)
		boat.position.y=.014*sin(clock*4+u.id)
		var target=atan2(-u.face.x,-u.face.y)
		boat.rotation=Vector3(.045*cos(clock*3.+u.id),lerp_angle(boat.rotation.y,target,minf(1,dt*12)),.067*sin(clock*4.5+u.id*5))
	vfx.paint(self,fxs)
func _exit_tree():
	library.clear()
	shore_batches.clear()
	active_shore.clear()
	Surfaces.materials.clear()
