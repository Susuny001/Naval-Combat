extends RefCounted
# On-device mesh building, no physics geometry. Materials are shared across
# every faction, building and ship. Mesh surfaces are batched by finish.
const SHADER=preload("res://art/marine_material.gdshader")
const GRAIN=preload("res://art/grain.png")
const CONTACT=preload("res://art/contact.gdshader")
const FINISH={"paint":0,"steel":1,"concrete":2,"wood":3,"window":4,"brass":5,"rubber":6,"rope":7,"glow":8,"leaf":9}
static var materials={}
var buckets={}

static func get_material(tag:String):
	if materials.has(tag): return materials[tag]
	if tag=="contact":
		var shadow=ShaderMaterial.new()
		shadow.shader=CONTACT
		materials[tag]=shadow
	elif tag=="glazing":
		var glass=StandardMaterial3D.new()
		glass.albedo_color=Color(.65,.92,1.,.42)
		glass.vertex_color_use_as_albedo=true
		glass.vertex_color_is_srgb=true
		glass.roughness=.18
		glass.metallic=.12
		glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.cull_mode=BaseMaterial3D.CULL_DISABLED
		materials[tag]=glass
	else:
		var finish=ShaderMaterial.new()
		finish.shader=SHADER
		finish.set_shader_parameter("grain_atlas",GRAIN)
		finish.set_shader_parameter("finish",int(FINISH.get(tag,0)))
		materials[tag]=finish
	return materials[tag]

func triangle(a:Vector3,b:Vector3,c:Vector3,tint:Color,tag:String="paint",outward:Vector3=Vector3.ZERO):
	var calc=(b-a).cross(c-a)
	if calc.length_squared()<1e-15: return
	var n=calc.normalized() if outward.length_squared()<.01 else outward.normalized()
	_triangle(a,b,c,n,n,n,tint,tag)

func _triangle(a:Vector3,b:Vector3,c:Vector3,na:Vector3,nb:Vector3,nc:Vector3,tint:Color,tag:String):
	var calc=(b-a).cross(c-a)
	if calc.length_squared()<1e-15: return
	if not buckets.has(tag): buckets[tag]=[PackedVector3Array(),PackedVector3Array(),PackedColorArray()]
	var bucket=buckets[tag]
	# Godot's front face winding is clockwise (normals point outward).
	if calc.dot(na+nb+nc)>0.:
		bucket[0].append_array([a,c,b])
		bucket[1].append_array([na,nc,nb])
	else:
		bucket[0].append_array([a,b,c])
		bucket[1].append_array([na,nb,nc])
	bucket[2].append_array([tint,tint,tint])

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,tag:String="paint"):
	triangle(a,b,c,tint,tag)
	triangle(a,c,d,tint,tag)

func box(center:Vector3,size:Vector3,tint:Color,tag:String="paint",yaw:float=0.):
	var h=size*.5
	var ring=[]
	for xz in [Vector2(-h.x,-h.z),Vector2(h.x,-h.z),Vector2(h.x,h.z),Vector2(-h.x,h.z)]:
		ring.append(Vector3(xz.x,0,xz.y).rotated(Vector3.UP,yaw)+center)
	var low=[]
	var high=[]
	for p in ring:
		low.append(p-Vector3.UP*h.y)
		high.append(p+Vector3.UP*h.y)
	for i in 4:
		var j=(i+1)%4
		var n=((low[i]+low[j])*.5-center).normalized()
		n.y=0.
		n=n.normalized()
		triangle(low[i],low[j],high[j],tint,tag,n)
		triangle(low[i],high[j],high[i],tint,tag,n)
	triangle(low[0],low[1],low[2],tint,tag,Vector3.DOWN)
	triangle(low[0],low[2],low[3],tint,tag,Vector3.DOWN)
	triangle(high[0],high[1],high[2],tint,tag,Vector3.UP)
	triangle(high[0],high[2],high[3],tint,tag,Vector3.UP)

func bevel_box(center:Vector3,size:Vector3,bevel:float,tint:Color,tag:String="paint",yaw:float=0.):
	var h=size*.5
	var v=minf(bevel,minf(h.y*.86,minf(h.x,h.z)*.43))
	if v<.0032:
		box(center,size,tint,tag,yaw)
		return
	var rings=[]
	for rim in [[-h.y,v],[-h.y+v,0.],[h.y-v,0.],[h.y,v]]:
		var x=h.x-rim[1]
		var z=h.z-rim[1]
		var q=maxf(.0002,v-rim[1]*.43)
		var r=[]
		for corner in [Vector2(-x+q,-z),Vector2(x-q,-z),Vector2(x,-z+q),Vector2(x,z-q),
				Vector2(x-q,z),Vector2(-x+q,z),Vector2(-x,z-q),Vector2(-x,-z+q)]:
			r.append(center+Vector3(corner.x,rim[0],corner.y).rotated(Vector3.UP,yaw))
		rings.append(r)
	loft(rings,tint,tag,false,true)

func axis_basis(n:Vector3):
	var x=(Vector3.FORWARD if absf(n.dot(Vector3.UP))>.89 else Vector3.UP).cross(n).normalized()
	return [x,n.cross(x).normalized()]

func rod(a:Vector3,b:Vector3,radius:float,tint:Color,tag:String="steel",segments:int=8,radius_end:float=-1.):
	if a.distance_squared_to(b)<.00000001: return
	var axis=(b-a).normalized()
	var basis=axis_basis(axis)
	var end=maxf(.0001,radius if radius_end<0. else radius_end)
	var radius_slope=(radius-end)/a.distance_to(b)
	for i in segments:
		var phi=TAU*i/segments
		var psi=TAU*(i+1)/segments
		var d0=basis[0]*cos(phi)+basis[1]*sin(phi)
		var d1=basis[0]*cos(psi)+basis[1]*sin(psi)
		var n0=(d0+axis*radius_slope).normalized()
		var n1=(d1+axis*radius_slope).normalized()
		var q=a+d0*radius
		var r=a+d1*radius
		var s=b+d1*end
		var t=b+d0*end
		_triangle(q,r,s,n0,n1,n1,tint,tag)
		_triangle(q,s,t,n0,n1,n0,tint,tag)
		triangle(a,r,q,tint,tag,-axis)
		triangle(b,t,s,tint,tag,axis)

func lathe(center:Vector3,levels:Array,tint:Color,tag:String="paint",segments:int=24,smooth=true,caps=true):
	var rings=[]
	for row in levels:
		var ring=[]
		for i in segments:
			var phi=TAU*i/segments
			ring.append(center+Vector3(cos(phi)*maxf(.00015,row[1]),row[0],sin(phi)*maxf(.00015,row[1])))
		rings.append(ring)
	loft(rings,tint,tag,smooth,caps)

func torus(center:Vector3,axis:Vector3,radius:float,thickness:float,tint:Color,tag:String="rope",segments:int=16,cross_segments:int=5):
	var direction=axis.normalized()
	var base=axis_basis(direction)
	for i in segments:
		var a=TAU*i/segments
		var b=TAU*(i+1)/segments
		var d0=base[0]*cos(a)+base[1]*sin(a)
		var d1=base[0]*cos(b)+base[1]*sin(b)
		for j in cross_segments:
			var s=TAU*j/cross_segments
			var t=TAU*(j+1)/cross_segments
			var a0=d0*cos(s)+direction*sin(s)
			var a1=d0*cos(t)+direction*sin(t)
			var b0=d1*cos(s)+direction*sin(s)
			var b1=d1*cos(t)+direction*sin(t)
			var p=center+d0*radius+a0*thickness
			var q=center+d1*radius+b0*thickness
			var r=center+d1*radius+b1*thickness
			var spt=center+d0*radius+a1*thickness
			_triangle(p,q,r,a0,b0,b1,tint,tag)
			_triangle(p,r,spt,a0,b1,a1,tint,tag)

func loft(rings:Array,tint:Color,tag:String="paint",smooth=true,caps=true):
	if rings.size()<2 or rings[0].size()<3: return
	var size=rings[0].size()
	var centers=[]
	var normals=[]
	var strip=[]
	for ring in rings:
		var center=Vector3.ZERO
		var radial=[]
		for v in ring:
			center+=v
			radial.append(Vector3.ZERO)
		centers.append(center/size)
		normals.append(radial)
	for k in range(rings.size()-1):
		var faces=[]
		var center=(centers[k]+centers[k+1])*.5
		for j in size:
			var z=(j+1)%size
			var a=rings[k][j]
			var b=rings[k][z]
			var c=rings[k+1][z]
			var d=rings[k+1][j]
			var n=((b-a).cross(c-a)+(c-a).cross(d-a)).normalized()
			if n.dot((a+b+c+d)*.25-center)<0.: n=-n
			faces.append(n)
			normals[k][j]+=n
			normals[k][z]+=n
			normals[k+1][j]+=n
			normals[k+1][z]+=n
		strip.append(faces)
	for k in range(rings.size()-1):
		for j in size:
			var z=(j+1)%size
			var a=rings[k][j]
			var b=rings[k][z]
			var c=rings[k+1][z]
			var d=rings[k+1][j]
			var n=strip[k][j]
			var na=normals[k][j].normalized() if smooth else n
			var nb=normals[k][z].normalized() if smooth else n
			var nc=normals[k+1][z].normalized() if smooth else n
			var nd=normals[k+1][j].normalized() if smooth else n
			_triangle(a,b,c,na,nb,nc,tint,tag)
			_triangle(a,c,d,na,nc,nd,tint,tag)
	if caps:
		for k in [0,rings.size()-1]:
			var direction=(centers[0]-centers[1]) if k==0 else (centers[k]-centers[k-1])
			for j in size:
				triangle(centers[k],rings[k][j],rings[k][(j+1)%size],tint,tag,direction)

func soft_shadow(p:Vector3,size:Vector2,opacity:float):
	# Baked contact footprint in the deck plane. Stable at miniature scale
	# without a high-resolution dynamic shadow atlas on Web or Android.
	if not buckets.has("contact"): buckets["contact"]=[PackedVector3Array(),PackedVector3Array(),PackedColorArray()]
	var bucket=buckets["contact"]
	var shades=[Color(.056,.066,.069,opacity),Color(.056,.066,.069,opacity*.68),Color(.056,.066,.069,opacity*.24),Color(.056,.066,.069,0.)]
	var radii=[.001,.46,.78,1.]
	for j in 3:
		for i in 20:
			var a=TAU*i/20.
			var z=TAU*(i+1)/20.
			var na=Vector3(size.x*cos(a),0.,size.y*sin(a))
			var nb=Vector3(size.x*cos(z),0.,size.y*sin(z))
			for row in [[na*radii[j],shades[j]],[nb*radii[j+1],shades[j+1]],[nb*radii[j],shades[j]],
					[na*radii[j],shades[j]],[na*radii[j+1],shades[j+1]],[nb*radii[j+1],shades[j+1]]]:
				bucket[0].append(p+row[0])
				bucket[1].append(Vector3.UP)
				bucket[2].append(row[1])

func finish()->ArrayMesh:
	var mesh=ArrayMesh.new()
	for tag in buckets:
		var batch=buckets[tag]
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=batch[0]
		arrays[Mesh.ARRAY_NORMAL]=batch[1]
		arrays[Mesh.ARRAY_COLOR]=batch[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(mesh.get_surface_count()-1,get_material(tag))
	buckets.clear()
	return mesh
