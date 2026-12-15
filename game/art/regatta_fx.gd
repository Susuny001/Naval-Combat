extends Node3D
const FOAM=preload("res://art/surface_signals.gdshader")
const GRAIN=preload("res://art/grain.png")
const SKIN=[Color("8dd5dc"),Color("f8cc9d")]
const MAX_SURFACE=108
const MAX_TRACES=30
const MAX_MOTES=122
var water:MultiMesh
var traces:MultiMesh
var motes:MultiMesh
var foam_material=ShaderMaterial.new()
var p_surface=0
var p_traces=0
var p_motes=0

func _ready():
	var plane=PlaneMesh.new()
	plane.size=Vector2.ONE
	foam_material.shader=FOAM
	foam_material.set_shader_parameter("grain_atlas",GRAIN)
	plane.material=foam_material
	water=pool(plane,MAX_SURFACE,true)
	var line=CylinderMesh.new()
	line.top_radius=.5
	line.bottom_radius=.5
	line.height=1.
	line.radial_segments=5
	line.rings=0
	line.material=light_material()
	traces=pool(line,MAX_TRACES,false)
	var dot=SphereMesh.new()
	dot.radius=.5
	dot.height=1.
	dot.radial_segments=6
	dot.rings=4
	dot.material=light_material()
	motes=pool(dot,MAX_MOTES,false)

func light_material():
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

func pool(mesh:Mesh,limit:int,custom:bool)->MultiMesh:
	var group=MultiMesh.new()
	group.transform_format=MultiMesh.TRANSFORM_3D
	group.use_colors=true
	group.use_custom_data=custom
	group.mesh=mesh
	group.instance_count=limit
	group.visible_instance_count=0
	var node=MultiMeshInstance3D.new()
	node.multimesh=group
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb=AABB(Vector3(-8.,-1.,-8.),Vector3(29.,11.,29.))
	add_child(node)
	return group

func flat_patch(p:Vector3,span:Vector2,yaw:float,c:Color,kind:float,at:float):
	if p_surface>=MAX_SURFACE: return
	var basis=Basis(Vector3.UP,yaw)*Basis.from_scale(Vector3(span.x,1.,span.y))
	water.set_instance_transform(p_surface,Transform3D(basis,p))
	water.set_instance_color(p_surface,c)
	water.set_instance_custom_data(p_surface,Color(kind,at,0.,1.))
	p_surface+=1

func bright_dot(pos:Vector3,r:float,c:Color):
	if p_motes>=MAX_MOTES: return
	motes.set_instance_transform(p_motes,Transform3D(Basis.from_scale(Vector3.ONE*r),pos))
	motes.set_instance_color(p_motes,c)
	p_motes+=1

func filament(a:Vector3,z:Vector3,diam:float,c:Color):
	if p_traces>=MAX_TRACES: return
	var diff=z-a
	if diff.length_squared()<.00001: return
	var y=diff.normalized()
	var x=(Vector3.RIGHT if absf(y.dot(Vector3.UP))>.94 else Vector3.UP).cross(y).normalized()
	var b=Basis(x*diam,diff,x.cross(y)*diam)
	traces.set_instance_transform(p_traces,Transform3D(b,(a+z)*.5))
	traces.set_instance_color(p_traces,c)
	p_traces+=1

func visible(board,pt):
	if not board.in_front(pt): return false
	var box=board.get_viewport().get_visible_rect().grow(135.)
	return box.has_point(board.cam.unproject_position(pt))

func paint(board,fxs):
	p_surface=0
	p_traces=0
	p_motes=0
	if not board.game:
		water.visible_instance_count=0
		traces.visible_instance_count=0
		motes.visible_instance_count=0
		return
	var g=board.game
	foam_material.set_shader_parameter("phase",board.clock)
	for unit in g.units.values():
		var pt=board.unit_pos(unit)
		if not visible(board,pt): continue
		var speed=unit.p.distance_to(unit.prev)*.001
		var forward=Vector3(unit.face.x,0,unit.face.y).normalized()
		if forward.length_squared()<.01: forward=Vector3.FORWARD
		var heading=atan2(-forward.x,-forward.z)
		var dim=clampf(unit.radius*.001,.09,.19)
		flat_patch(pt+Vector3.UP*.013,Vector2(dim*3.38,.57),heading,Color("072d438d"),.91,0.)
		if speed>.001:
			var len=clampf(.43+speed*11.,.46,1.52)
			var base=pt+Vector3.UP*.017-forward*(.20+len*.28)
			flat_patch(base,Vector2(dim*2.4+speed*1.12,len),heading,Color(.77,.94,.95,.69),.11,0.)
	for fx in fxs:
		var e=fx.e
		if e.size()<3: continue
		var age=clampf(fx.life,0.,1.)
		if age>=1.: continue
		var pt=board.pos(e[1],.022)
		if not visible(board,pt): continue
		var c=SKIN[clampi(int(e[2]),0,1)]
		match e[0]:
			"burst","splash":
				var size=lerpf(.23,1.39 if e[0]=="splash" else 1.95,age)
				flat_patch(pt,Vector2.ONE*size,0.,Color(.79,.93,.91,.87),.42,age)
				for i in (9 if e[0]=="burst" else 7):
					var angle=float(i)*2.39996+float(e[1].x)*.001
					var vector=Vector3(cos(angle),0.,sin(angle))
					var height=sin(age*PI)*(.16+.051*i)
					var delta=vector*age*(.26+.069*i)+Vector3.UP*height
					bright_dot(pt+delta,.013+(.035 if i%3==0 else .014)*(1.-age),Color(.91,.97,.92,(1.-age)*.87))
			"beam":
				if e.size()<5: continue
				var from=board.pos(e[1],1.051 if e[4]=="h" else (.47 if e[4] in ["a","m","d"] else .16))
				var to=board.pos(e[3],.11)
				if not board.in_front(to): continue
				filament(from,to,.015,Color(c,(1.-age)*.55))
				filament(from,to,.006,Color(.99,.94,.78,(1.-age)*.81))
				bright_dot(to,.11*(1.-age),Color(c,.85*(1.-age)))
				bright_dot(from,.066*(1.-age),Color(.95,.86,.63,.82*(1.-age)))
			"pulse":
				var size=age*2.*(float(e[3])*.001 if e.size()>3 else .64)
				flat_patch(pt,Vector2.ONE*maxf(.08,size),0.,Color(c,.66),.67,age)
			"move","capture","build":
				var size=lerpf(.16,1.5 if e[0]!="move" else .87,age)
				flat_patch(pt,Vector2.ONE*size,0.,Color(c,.82),.67,age)
	for shot in g.shots:
		var step=clampf((g.tick+board.fractions-shot.time)/float(maxi(1,shot.hit-shot.time)),0.,1.)
		var p=board.pos(shot.from,.30).lerp(board.pos(shot.to,.08),step)+Vector3.UP*.58*sin(step*PI)
		if not visible(board,p): continue
		var previous=clampf(step-.12,0.,1.)
		var tail=board.pos(shot.from,.30).lerp(board.pos(shot.to,.08),previous)+Vector3.UP*.58*sin(previous*PI)
		filament(tail,p,.019,Color(.98,.79,.54,.59))
		bright_dot(p,.061,Color(1.,.91,.71,.94))
	water.visible_instance_count=p_surface
	traces.visible_instance_count=p_traces
	motes.visible_instance_count=p_motes
