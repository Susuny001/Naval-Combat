extends RefCounted
# Faceted, hand-authored meshes. Each structure or ship becomes one batched
# surface; vertex colours contain the warm key and cool sky fill.
const DEEP=Color("#102840")
const TRIM=Color("#254862")
const CREAM=Color("#fff1ca")
const GOLD=Color("#ffc24e")
const GLASS=Color("#87edee")
const OAK=Color("#cb814a")
const TEAM=[Color("#168aff"),Color("#ff4738"),Color("#2b8b87")]
const ACCENT=[Color("#56f6ff"),Color("#ffbd64"),Color("#ffe28c")]
var verts=PackedVector3Array()
var cols=PackedColorArray()
var material
var seed_id=0

func _init():
	material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED

func tri(a,b,c,col):
	verts.append_array(PackedVector3Array([a,b,c]))
	cols.append_array(PackedColorArray([col,col,col]))

func quad(a,b,c,d,col):
	tri(a,b,c,col)
	tri(c,d,a,col)

func tint(c,light):
	return (c*light).lerp(Color("315273"),maxf(0,(1-light)*.22))

func panel(p,size,c,angle=0.0):
	var x=Vector3(cos(angle),0,-sin(angle))*size.x*.5
	var z=Vector3(sin(angle),0,cos(angle))*size.z*.5
	prism([p-x-z,p+x-z,p+x+z,p-x+z],size.y,c)

func prism(points,h,c,top=1.0):
	var mid=Vector3.ZERO
	for a in points: mid+=a
	mid/=points.size()
	var center=mid+Vector3.UP*h
	for i in points.size():
		var a=points[i]
		var b=points[(i+1)%points.size()]
		var u=center+(a-mid)*top
		var v=center+(b-mid)*top
		var sun=(a+b-mid*2).normalized().dot(Vector3(-.8,0,.5))
		quad(a,b,v,u,tint(c,.72+.24*sun))
		if top>0: tri(u,v,center,c)
		tri(a,b,mid,tint(c,.5))

func drum(p,r,h,c,n=12,top=1.0,theta=0.0):
	var pts=[]
	for i in n:
		var t=theta+TAU*i/n
		pts.append(p+Vector3(r*cos(t),0,r*sin(t)))
	prism(pts,h,c,top)

func finish():
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_COLOR]=cols
	var out=ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	out.surface_set_material(0,material)
	verts=PackedVector3Array()
	cols=PackedColorArray()
	return out

func pole(p,s,c):
	drum(p,.014*s,.52*s,DEEP,5)
	drum(p+Vector3.UP*.515*s,.028*s,.044*s,GOLD,6,0)
	p+=Vector3.UP*.49*s
	var a=p+Vector3(.15,.013,.042)*s
	var b=p+Vector3(.317,-.02,-.013)*s
	var down=Vector3.DOWN*.15*s
	quad(p,a,a+down,p+down,c)
	quad(a,b,b+down,a+down,tint(c,.87))
	tri(p+Vector3(.007,-.01,.008)*s,p+Vector3(.007,-.141,.008)*s,p+Vector3(.097,-.065,.036)*s,CREAM)

func palm(p,s):
	for i in 6:
		drum(p,.028*s,.081*s,OAK,6,.83)
		p+=Vector3(.014,.074,0)*s
	for i in 8:
		var v=Vector3(.28,0,0).rotated(Vector3.UP,.785*i)*s
		var side=v.cross(Vector3.UP)*.25
		var m=p+v*.52+Vector3.UP*.068*s
		var tip=p+v+Vector3.DOWN*(.05+.1*(i%2))*s
		var color=[Color("50be77"),Color("a5d552"),Color("309b7c")][i%3]
		quad(p,m-side,tip,m,color)
		quad(p,m,tip,m+side,tint(color,.76))

func lantern(p,s,team):
	var c=TEAM[team]
	for level in [[.0,.24,.10,DEEP,.91],[.10,.213,.26,CREAM,.82],[.36,.181,.17,c,.9],
			[.53,.16,.19,CREAM,.92],[.72,.147,.10,c,.96],[.82,.20,.039,DEEP,1],
			[.859,.20,.028,GOLD,1],[.887,.127,.159,ACCENT[team],1],[1.046,.16,.04,DEEP,1],[1.086,.172,.125,c,0]]:
		drum(p+Vector3.UP*level[0]*s,level[1]*s,level[2]*s,level[3],10,level[4])
	for i in 8:
		var dir=Vector3(cos(i*PI/4),0,sin(i*PI/4))
		drum(p+(dir*.132+Vector3.UP*.884)*s,.012*s,.17*s,TRIM,4)
		drum(p+(dir*.166+Vector3.UP*.588)*s,.026*s,.067*s,DEEP,6)
	drum(p+Vector3.UP*1.20*s,.016*s,.113*s,GOLD,6,.1)

func platform(p,s,y,c):
	prism([p+Vector3(-s/3,0,-s/3),p+Vector3(2*s/3,0,-s/3),p+Vector3(-s/3,0,2*s/3)],y,c)

func port(team):
	var c=TEAM[team]
	platform(Vector3(0,-.04,0),1.51,.165,DEEP)
	platform(Vector3(0,.125,0),1.49,.052,GOLD)
	platform(Vector3(0,.177,0),1.47,.116,c)
	platform(Vector3(0,.293,0),1.45,.054,CREAM)
	platform(Vector3(0,.347,0),1.32,.012,Color("d3ae72"))
	# Three reinforced corners, striped harbour steps and an observation deck.
	for a in [Vector3(-.36,.349,-.36),Vector3(.706,.349,-.36),Vector3(-.36,.349,.706)]:
		drum(a,.137,.145,TRIM,8,.82)
		drum(a+Vector3.UP*.145,.131,.042,CREAM,8)
		drum(a+Vector3.UP*.187,.096,.06,c,8,.9)
		drum(a+Vector3.UP*.247,.068,.032,ACCENT[team],8)
	for i in 6:
		panel(Vector3(.161+.038*i,.293-.041*i,.161+.038*i),Vector3(.338,.047,.076),OAK.lerp(CREAM,.37),PI*.25)
	for i in 4:
		for j in 2:
			var d=Vector3(.37,0,-.37) if j else Vector3(-.37,0,.37)
			panel(d+Vector3(.047*i,.182,.047*i),Vector3(.151,.16,.037),GOLD if i%2==0 else CREAM,PI*.25)
	for i in 2:
		panel(Vector3(-.26+.305*i,.354,-.328),Vector3(.27,.202,.216),CREAM)
		panel(Vector3(-.26+.305*i,.553,-.328),Vector3(.31,.048,.267),c)
		for j in 3: panel(Vector3(-.344+.305*i+.079*j,.401,-.214),Vector3(.045,.105,.02),DEEP)
	lantern(Vector3(-.086,.36,-.036),1.06,team)
	pole(Vector3(-.322,.57,.10),1.22,c)
	palm(Vector3(.232,.35,-.285),.813)
	return finish()

func outpost(type,team):
	var s=2 if team<0 else team
	var c=TEAM[s]
	var fire=type=="b"
	drum(Vector3(0,-.05,0),.52,.159,TRIM,10,.94)
	drum(Vector3(0,.109,0),.485,.065,c,10,.98)
	drum(Vector3(0,.174,0),.491,.055,CREAM,10,.95)
	drum(Vector3(0,.229,0),.427,.012,Color("e8bf76"),10)
	for i in 5:
		var a=i*TAU/5
		drum(Vector3(.462*cos(a),.064,.462*sin(a)),.053,.205,DEEP,6)
		drum(Vector3(.462*cos(a),.259,.462*sin(a)),.061,.037,GOLD,6)
	for i in 3:
		panel(Vector3(.04,.115,.39+i*.068),Vector3(.27,.055,.061),OAK.lerp(CREAM,.41))
	for i in 2:
		drum(Vector3(-.102+i*.284,0,.513),.027,.207,TRIM,6)
	if fire:
		lantern(Vector3(0,.236,0),.84,s)
		pole(Vector3(-.287,.216,.095),.654,GOLD if team<0 else c)
	elif team<0:
		palm(Vector3(-.19,.228,-.146),.91)
		panel(Vector3(.093,.236,-.035),Vector3(.26,.139,.27),CREAM)
		panel(Vector3(.093,.364,-.035),Vector3(.284,.04,.282),c)
		drum(Vector3(.093,.404,-.035),.193,.113,c,4,0,PI*.25)
		pole(Vector3(-.09,.236,.178),.83,CREAM)
	else:
		drum(Vector3(0,.238,0),.289,.174,TRIM,8,.878)
		drum(Vector3(0,.412,0),.273,.044,GOLD,8)
		if type=="a":
			for j in [-1,1]:
				panel(Vector3(j*.084,.498,.095),Vector3(.091,.087,.389),DEEP)
				panel(Vector3(j*.084,.494,.249),Vector3(.10,.099,.056),ACCENT[s])
			drum(Vector3(0,.455,-.052),.208,.17,c,8,.73)
		elif type=="m":
			drum(Vector3(0,.456,0),.204,.193,CREAM,8,.92)
			drum(Vector3(0,.649,0),.247,.166,c,8,.28)
		else:
			for i in 8:
				var a=i*PI/4
				panel(Vector3(.235*cos(a),.375,.235*sin(a)),Vector3(.103,.25,.131),c,a*-1)
			drum(Vector3(0,.458,0),.16,.236,GLASS,6,.45)
		pole(Vector3(-.293,.238,.116),1.03,c)
	return finish()

func vessel(type,team):
	var c=TEAM[team]
	var stripe=ACCENT[team]
	var w=[.132,.088,.159][type]
	var l=[.236,.225,.254][type]
	# Muted contact footprint under the hull.
	var footprint=[]
	for i in 14:
		var a=i*TAU/14
		footprint.append(Vector3(.016+cos(a)*w*1.16,.003,-.024+sin(a)*l*1.12))
	prism(footprint,.002,Color("12546b"))
	var hull=[]
	for v in [[0,-1.22],[.92,-.53],[1,.39],[.72,.88],[-.72,.88],[-1,.39],[-.92,-.53]]:
		hull.append(Vector3(w*v[0],-.02,l*v[1]))
	for a in [[DEEP,.069],[c,.043],[CREAM,.018]]:
		prism(hull,a[1],a[0],1.04)
		for i in hull.size(): hull[i]+=Vector3.UP*a[1]
	panel(Vector3(0,.106,.015),Vector3(w*1.62,.017,l*1.12),OAK)
	if type==0:
		panel(Vector3(0,.115,.037),Vector3(.157,.085,.137),CREAM)
		panel(Vector3(0,.149,.029),Vector3(.161,.036,.158),DEEP)
		panel(Vector3(0,.202,.034),Vector3(.184,.029,.174),c)
		drum(Vector3(0,.117,-.118),.062,.049,TRIM,8,.77)
		panel(Vector3(0,.144,-.18),Vector3(.036,.034,.142),GOLD)
		pole(Vector3(-.025,.208,.065),.249,c)
	elif type==1:
		for i in [-1,1]:
			panel(Vector3(i*.095,.002,.042),Vector3(.052,.065,.278),c)
			panel(Vector3(i*.095,.065,.059),Vector3(.045,.013,.186),stripe)
		drum(Vector3(0,.121,.032),.069,.066,DEEP,6,.531)
		panel(Vector3(0,.117,-.111),Vector3(.055,.021,.124),GOLD)
		tri(Vector3(0,.12,.06),Vector3(0,.284,.144),Vector3(0,.12,.186),c)
	else:
		drum(Vector3(0,.119,-.033),.135,.077,TRIM,10,.92)
		drum(Vector3(0,.196,-.033),.112,.064,c,10,.84)
		drum(Vector3(0,.26,-.033),.081,.018,GOLD,10)
		drum(Vector3(0,.278,-.033),.058,.01,DEEP,10)
		drum(Vector3(0,.288,-.033),.047,.021,GLASS,8,.425)
		for i in [-1,1]:
			panel(Vector3(.083*i,.121,.125),Vector3(.076,.061,.096),CREAM)
	return finish()

func archipelago():
	# Beyond the chart: little islands and sea stacks. No decorative mesh in playable water.
	var rng=RandomNumberGenerator.new()
	rng.seed=289
	for i in 23:
		var a=TAU*i/23
		var d=rng.randf_range(9.4,12.4)
		var p=Vector3(6.5+cos(a)*d,0,6.5+sin(a)*d)
		var size=rng.randf_range(.46,1.4)
		drum(p+Vector3.DOWN*.067,size,.135,Color("f8d487"),9,.872,a)
		drum(p+Vector3.UP*.068,size*.71,.03,Color("9bbc62"),10,.882,a)
		for j in 5:
			var offset=Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))*size*.46
			var h=rng.randf_range(.18,.83)*size
			drum(p+offset,size*.324,h,Color("667a7c"),7,.662,a)
			drum(p+offset+Vector3.UP*h,size*.226,.036,Color("8bba62"),7,.854,a)
			if j%2: palm(p+offset+Vector3.UP*h,size*1.52)
	return finish()

func boundary_buoys():
	for i in range(0,14):
		for j in 4:
			var p=[Vector3(i,0,0),Vector3(13,0,i),Vector3(i,0,13),Vector3(0,0,i)][j]
			drum(p,.054,.071,DEEP,6,.8)
			drum(p+Vector3.UP*.071,.044,.045,GOLD,6,.7)
	return finish()
