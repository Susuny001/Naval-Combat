extends RefCounted
# An original coastal signal station: prestressed concrete quay, riveted
# fittings, working galleries and a glazed Fresnel lantern.
const MeshKit=preload("res://art/detail_mesh.gd")
const NAVY=Color("142634")
const STEEL=Color("435862")
const ZINC=Color("879598")
const BONE=Color("dfd6bd")
const LIMESTONE=Color("b9ac91")
const QUAY=Color("767d7a")
const TIMBER=Color("a1774b")
const BRASS=Color("bd9a57")
const RUBBER=Color("212a28")
const GLASS=Color("264751")
const LENS=Color("e5dbb5")
const GOLD=Color("d5ac59")
const TEAM=[Color("176399"),Color("a3342d"),Color("38756d")]
const TINT=[Color("518bb1"),Color("bd5b46"),Color("75a89a")]
const WHITE=Color("eee5cf")
const CENTRE=Vector3(-.083,0.,-.082)
var b

func palette(team:int)->int:
	return 2 if team<0 else team

func face_box(p:Vector3,size:Vector3,r:float,c:Color,tag:String,dir:Vector3):
	b.bevel_box(p,size,r,c,tag,atan2(dir.x,dir.z))

func tan_box(p:Vector3,size:Vector3,r:float,c:Color,tag:String,dir:Vector3):
	b.bevel_box(p,size,r,c,tag,atan2(-dir.z,dir.x))

func slab(points:Array,levels:Array,c:Color,tag:String):
	var rings=[]
	for level in levels:
		var line=[]
		for p in points:
			line.append(Vector3(p.x*level[1],level[0],p.z*level[1]))
		rings.append(line)
	b.loft(rings,c,tag,false,true)

func clipped_triangle(points:Array):
	var edges=[]
	for i in 3:
		var p=points[i]
		var prev=points[(i+2)%3]
		var after=points[(i+1)%3]
		edges.append(p.lerp(prev,.036))
		edges.append(p.lerp(after,.036))
	return edges

func quay(ink:Color,near:bool):
	var triangle=[Vector3(-.478,0.,-.478),Vector3(.956,0.,-.478),Vector3(-.478,0.,.956)]
	var shape=clipped_triangle(triangle)
	slab(shape,[[-.074,1.012],[-.03,1.026],[.068,1.026],[.079,1.0]],Color("474e47"),"concrete")
	slab(shape,[[.072,1.0],[.094,1.012],[.257,.995],[.278,1.0]],QUAY,"concrete")
	slab(shape,[[.254,.997],[.268,1.022],[.303,1.022],[.318,1.006]],LIMESTONE,"concrete")
	slab(shape,[[.313,.979],[.331,.976],[.341,.959]],Color("898477"),"concrete")
	for i in 3:
		var start:Vector3=triangle[i]
		var end:Vector3=triangle[(i+1)%3]
		var along=(end-start).normalized()
		var outward=Vector3(along.z,0.,-along.x)
		var len=start.distance_to(end)
		# Recessed caisson joints and stone caps are individual geometry.
		var divisions=(11 if i==1 else 8) if near else (9 if i==1 else 4)
		for j in range(1,divisions):
			var t=float(j)/divisions
			var p=start.lerp(end,t)
			if near:
				tan_box(p+outward*.007+Vector3.UP*.174,Vector3(.012,.146,.018),.002,Color("546261"),"concrete",along)
				if j%2==1:
					tan_box(p-outward*.032+Vector3.UP*.324,Vector3(.006,.012,.065),.001,Color("66685e"),"concrete",along)
				if j%3==0 and (i!=1 or j<4 or j>7):
					bollard(p-outward*.103+Vector3.UP*.333)
			if (j%2==1 if near else j%3==1) and (i!=1 or j<4 or j>7):
				var bumper=p+outward*.016+Vector3.UP*.145
				tan_box(bumper,Vector3(.064,.147,.042),.008 if near else 0.,RUBBER,"rubber",along)
				tan_box(bumper+outward*.027+Vector3.UP*.037,Vector3(.071,.012,.012),.002,STEEL,"steel",along)
				if near and j%3==1:
					b.torus(bumper+outward*.026-Vector3.UP*.008,outward,.024,.007,RUBBER,"rubber",12,5)
		for j in [1,4,7]:
			var p=start.lerp(end,j/8.) - outward*.061 + Vector3.UP*.344
			tan_box(p,Vector3(.09,.003,.007),.0007,GOLD if j%2 else WHITE,"paint",along)
		if near:
			tan_box((start+end)*.5-outward*.109+Vector3.UP*.343,Vector3(len*.77,.004,.004),.0007,Color("9b8962"),"paint",along)
	# Stair on the diagonal quay face: visible risers, intermediate landing,
	# metal nosing, hand rails and notches, with no game collision changes.
	var d=Vector3(1.,0.,1.).normalized()
	var t=Vector3(1.,0.,-1.).normalized()
	var landing=Vector3(.239,0.,.239)
	var cuts=8 if near else 5
	for i in cuts:
		var v=float(i)/maxi(1,cuts-1)
		var p=landing+d*lerpf(-.060,.235,v)+Vector3.UP*lerpf(.317,.028,v)
		tan_box(p,Vector3(.274,.042,.063 if near else .092),.008 if near else 0.,Color("9c9e8e") if i%2 else LIMESTONE,"concrete",t)
		if near:
			tan_box(p+d*.024+Vector3.UP*.02,Vector3(.278,.009,.014),.003,ZINC,"steel",t)
			for j in [-1,0,1]:
				tan_box(p+t*j*.066+d*.019+Vector3.UP*.025,Vector3(.034,.005,.009),.001,RUBBER,"rubber",t)
	for side in [-1.,1.]:
		var a=landing+t*(side*.153)-d*.053+Vector3.UP*.32
		var e=landing+t*(side*.153)+d*.242+Vector3.UP*.052
		for i in [0,1,2,3]:
			var p=a.lerp(e,i/3.)
			b.rod(p,p+Vector3.UP*.080,.0065,ZINC,"steel",6)
		b.rod(a+Vector3.UP*.081,e+Vector3.UP*.081,.006,STEEL,"steel",7)
		b.rod(a+Vector3.UP*.053,e+Vector3.UP*.053,.0037,STEEL,"steel",6)
	for p in [Vector3(-.409,.33,-.41),Vector3(.788,.33,-.416),Vector3(-.41,.33,.795)]:
		bollard(p)
		b.lathe(p,[[.003,.061],[.026,.061],[.111,.048],[.125,.054]],ink,"paint",16)
		b.lathe(p,[[.119,.048],[.14,.044],[.154,.029]],BRASS,"brass",15)

func bollard(p:Vector3):
	b.bevel_box(p+Vector3.UP*.007,Vector3(.045,.014,.030),.004,STEEL,"steel")
	for x in [-.014,.014]:
		b.rod(p+Vector3(x,.008,0),p+Vector3(x,.033,0),.008,NAVY,"steel",7,.009)
	b.rod(p+Vector3(-.028,.035,0),p+Vector3(.028,.035,0),.009,STEEL,"steel",8)

func frame(p:Vector3,w:float,h:float,dir:Vector3,near:bool):
	face_box(p,Vector3(w+.015,h+.016,.014),.004,STEEL,"steel",dir)
	face_box(p+dir*.008,Vector3(w,h,.010),.002,GLASS,"window",dir)
	if near:
		face_box(p+dir*.014,Vector3(.004,h,.005),.001,Color("8b9089"),"steel",dir)
		face_box(p+dir*.013+Vector3.DOWN*(h*.25),Vector3(w,.004,.005),.0008,ZINC,"steel",dir)
		face_box(p+dir*.011+Vector3.DOWN*(h*.5+.008),Vector3(w+.028,.007,.031),.002,LIMESTONE,"concrete",dir)

func tower(ink:Color,band:Color,near:bool):
	var p=CENTRE
	var seg=30 if near else 14
	b.lathe(p,[[.33,.227],[.346,.233],[.370,.233],[.39,.212],[.426,.208]],STEEL,"steel",seg)
	b.lathe(p,[[.398,.209],[.419,.217],[.438,.213],[.453,.200]],LIMESTONE,"concrete",seg,true,false)
	b.lathe(p,[[.44,.202],[.47,.197],[.56,.189],[.67,.181],[.72,.176]],BONE,"concrete",seg,true,false)
	b.lathe(p,[[.72,.176],[.79,.17],[.857,.163]],ink,"paint",seg,true,false)
	b.lathe(p,[[.857,.163],[.93,.153],[1.003,.143],[1.049,.138]],BONE,"concrete",seg,true,false)
	b.lathe(p,[[1.049,.138],[1.101,.134],[1.168,.131]],ink,"paint",seg,true,false)
	b.lathe(p,[[1.168,.131],[1.182,.153],[1.198,.154],[1.218,.147]],LIMESTONE,"concrete",seg,true,false)
	b.lathe(p,[[1.208,.139],[1.225,.166],[1.254,.200],[1.275,.207],[1.293,.198]],NAVY,"steel",seg,true,false)
	b.lathe(p,[[1.27,.196],[1.288,.200],[1.31,.188]],BRASS,"brass",seg,true,false)
	var door=(Vector3(1,0,1)).normalized()
	for i in range(0,4 if near else 3):
		var a=PI*.76+i*(PI*.5 if near else TAU/3.)
		var d=Vector3(cos(a),0.,sin(a))
		frame(p+d*.189+Vector3.UP*.61,.048,.086,d,near)
		frame(p+d*.155+Vector3.UP*.942,.045,.073,d,near)
		if near:
			face_box(p+d*.175+Vector3.UP*.747,Vector3(.123,.006,.005),.001,band,"paint",d)
	detail_door(p+door*.202+Vector3.UP*.495,door,ink,near)
	# Balcony and curved lens, lit by the same sky as the rest of the harbour.
	var rails=14 if near else 7
	for i in rails:
		var a=TAU*i/rails
		var z=TAU*(i+1)/rails
		var d0=Vector3(cos(a),0.,sin(a))
		var d1=Vector3(cos(z),0.,sin(z))
		var out=p+d0*.185+Vector3.UP*1.306
		b.rod(out,out+Vector3.UP*.093,.0052,STEEL,"steel",6)
		b.rod(out+Vector3.UP*.092,p+d1*.185+Vector3.UP*1.398,.0048,BRASS,"brass",6 if near else 4)
		if near:
			b.rod(out+Vector3.UP*.046,p+d1*.185+Vector3.UP*1.352,.0034,STEEL,"steel",5)
			if i%2==0:
				b.rod(p+d0*.132+Vector3.UP*1.155,p+d0*.184+Vector3.UP*1.262,.008,STEEL,"steel",6)
	b.lathe(p,[[1.303,.132],[1.317,.141],[1.34,.134]],STEEL,"steel",seg)
	# Individual flat glazing panels framed by tubular mullions.
	var count=12 if near else 9
	for i in count:
		var a=TAU*i/count
		var z=TAU*(i+1)/count
		var d0=Vector3(cos(a),0.,sin(a))
		var d1=Vector3(cos(z),0.,sin(z))
		var low0=p+d0*.118+Vector3.UP*1.335
		var low1=p+d1*.118+Vector3.UP*1.335
		var high0=low0+Vector3.UP*.146
		var high1=low1+Vector3.UP*.146
		b.quad(low0,low1,high1,high0,Color("618b9b"),"glazing" if near else "window")
		b.rod(low0,high0,.0051,NAVY,"steel",6)
		if near:
			b.rod(low0+Vector3.UP*.036,low1+Vector3.UP*.036,.0029,BRASS,"brass",5)
	b.lathe(p,[[1.331,.052],[1.368,.058],[1.38,.05]],ZINC,"steel",18)
	b.lathe(p,[[1.366,.053],[1.382,.072],[1.416,.077],[1.448,.067],[1.46,.046]],LENS,"glow",20)
	if near:
		for i in 5:
			b.torus(p+Vector3.UP*(1.377+i*.016),Vector3.UP,.07-.001*abs(i-2),.0031,WHITE,"glow",20,4)
	b.lathe(p,[[1.476,.127],[1.491,.148],[1.505,.153],[1.519,.142]],NAVY,"steel",seg)
	b.lathe(p,[[1.509,.146],[1.53,.159],[1.548,.149],[1.593,.1],[1.641,.054],[1.675,.021]],ink,"paint",seg)
	if near:
		for i in 16:
			var a=i*TAU/16.
			var d=Vector3(cos(a),0,sin(a))
			b.rod(p+d*.153+Vector3.UP*1.537,p+d*.097+Vector3.UP*1.597,.0039,band,"steel",5,.0029)
			b.rod(p+d*.097+Vector3.UP*1.597,p+d*.035+Vector3.UP*1.667,.0029,band,"steel",5,.0016)
	b.lathe(p,[[1.664,.031],[1.681,.034],[1.707,.019],[1.76,.004]],BRASS,"brass",15)
	if near:
		b.rod(p+Vector3.UP*1.748,p+Vector3.UP*1.802,.0038,ZINC,"steel",7,.0009)

func detail_door(p:Vector3,dir:Vector3,ink:Color,near:bool):
	face_box(p,Vector3(.124,.140,.022),.009,NAVY,"steel",dir)
	face_box(p+dir*.013,Vector3(.098,.125,.017),.007,ink,"paint",dir)
	if near:
		var tangent=Vector3(dir.z,0.,-dir.x)
		b.torus(p+dir*.026+Vector3.UP*.025,dir,.023,.004,BRASS,"brass",13,5)
		b.rod(p+dir*.027+Vector3.UP*.025,p+dir*.029+Vector3.UP*.025,.018,GLASS,"window",16)
		b.rod(p+tangent*.030+dir*.026-Vector3.UP*.019,p+tangent*.045+dir*.026-Vector3.UP*.019,.004,BRASS,"brass",7)
		for i in [-1.,1.]:
			face_box(p+dir*.027+tangent*.037+Vector3.UP*(i*.039),Vector3(.018,.011,.009),.003,STEEL,"steel",dir)

func shed(ink:Color,near:bool):
	var p=Vector3(.272,.35,-.258)
	var front=Vector3(0.,0.,1.)
	b.bevel_box(p+Vector3.UP*.09,Vector3(.41,.18,.314),.010,LIMESTONE,"concrete")
	b.bevel_box(p+Vector3.UP*.177,Vector3(.453,.048,.351),.008,NAVY,"steel")
	b.bevel_box(p+Vector3.UP*.205,Vector3(.434,.020,.332),.004,ink,"paint")
	if near:
		for i in range(-3,4):
			b.box(p+Vector3(i*.055,.218,0.),Vector3(.004,.007,.327),ink.lightened(.12),"paint")
		b.rod(p+Vector3(-.219,.184,.179),p+Vector3(.219,.184,.179),.0055,ZINC,"steel",7)
	frame(p+Vector3(-.104,.098,.159),.102,.064,front,near)
	detail_door(p+Vector3(.102,.065,.16),front,ink.darkened(.12),near)
	if near:
		b.bevel_box(p+Vector3(-.074,.221,.017),Vector3(.130,.008,.108),.004,STEEL,"steel")
		b.bevel_box(p+Vector3(.13,.23,-.075),Vector3(.064,.045,.061),.006,ZINC,"steel")
		for i in 5:
			b.box(p+Vector3(.103+i*.012,.255,-.074),Vector3(.003,.005,.049),NAVY,"steel")
		for i in [-1,1]:
			b.rod(p+Vector3(i*.203,.169,-.168),p+Vector3(i*.203,.022,-.168),.0061,ZINC,"steel",7)
			b.bevel_box(p+Vector3(i*.122,.19,.198),Vector3(.03,.020,.052),.005,STEEL,"steel")
			b.bevel_box(p+Vector3(i*.122,.18,.222),Vector3(.021,.011,.017),.003,LENS,"glow")
		for i in 4:
			b.box(p+Vector3(i*.017-.028,.091,-.159),Vector3(.013,.004,.008),NAVY,"steel")

func crate(p:Vector3,s:Vector3,near:bool,ink:Color,yaw:float=0.):
	b.bevel_box(p+Vector3.UP*s.y*.5,s,.004,TIMBER,"wood",yaw)
	var along=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	for i in [-1.,1.]:
		b.bevel_box(p+along*i*s.x*.3+Vector3.UP*(s.y+.001),Vector3(.008,.005,s.z+.002),.001,STEEL,"steel",yaw)
	if near:
		b.bevel_box(p+Vector3.UP*(s.y+.003),Vector3(s.x*.44,.004,s.z*.28),.001,ink,"paint",yaw)

func cable_and_flags(ink:Color,near:bool):
	var mast=Vector3(-.34,.332,.105)
	b.lathe(mast,[[0.,.032],[.025,.027],[.054,.018]],STEEL,"steel",14)
	b.rod(mast,mast+Vector3.UP*.638,.0065,NAVY,"steel",9,.0045)
	b.lathe(mast,[[.633,.011],[.648,.015],[.665,.009]],BRASS,"brass",10)
	if near:
		b.rod(mast+Vector3(.011,.025,0.),mast+Vector3(.011,.637,0.),.0018,BRASS,"rope",5)
	var flag_origin=mast+Vector3.UP*.58
	var extent=.157
	for i in range(8 if near else 4):
		var divisions=8. if near else 4.
		var a=i/divisions
		var q=(i+1.)/divisions
		var s=flag_origin+Vector3(a*extent,.012*sin(a*5.)-.021*a,.009*sin(a*6.))
		var t=flag_origin+Vector3(q*extent,.012*sin(q*5.)-.021*q,.009*sin(q*6.))
		var top=.033
		b.quad(s,t,t+Vector3.DOWN*top,s+Vector3.DOWN*top,BONE,"paint")
		b.quad(s+Vector3.DOWN*top,t+Vector3.DOWN*top,t+Vector3.DOWN*(.071-.012*q),s+Vector3.DOWN*(.071-.012*a),ink,"paint")
	if near:
		for i in 2:
			b.torus(Vector3(-.358+i*.041,.344,.414-i*.035),Vector3.UP,.034-i*.005,.0035,Color("ad9873"),"rope",19,5)
		b.torus(Vector3(.467,.412,-.074),Vector3(1,0,0),.027,.007,Color("c46b37"),"paint",18,6)

func palm(p:Vector3,s:float,near:bool):
	var c=Color("9b7650")
	var tops=[]
	for i in 7:
		var k=i/6.
		tops.append(p+Vector3(.085*k*k,.36*k,.091*k)*s)
	for i in 6:
		b.rod(tops[i],tops[i+1],(.019-.0015*i)*s,c.lerp(Color("575843"),(i%2)*.25),"wood",8,(.017-.0015*i)*s)
		if near and i<5:
			b.torus(tops[i+1],Vector3.UP,(.016-.0013*i)*s,.0018*s,Color("71634a"),"wood",10,4)
	var stem=tops.back()
	var fronds=10 if near else 6
	var foliage=[Color("56743a"),Color("658848"),Color("8fa95b")]
	for i in fronds:
		var a=(TAU/fronds)*i
		var forward=Vector3(cos(a),0,sin(a))
		var across=Vector3(-sin(a),0,cos(a))
		var lng=(.20+.07*fposmod(3.121*i,.93))*s
		var ribs=7 if near else 4
		var last=stem
		for j in range(1,ribs+1):
			var t=float(j)/ribs
			var joint=stem+forward*lng*t+Vector3.UP*(sin(PI*t)*.085-t*t*.089)*s
			b.rod(last,joint,.0029*s,foliage[i%3].darkened(.15),"leaf",5)
			var span=sin(PI*.91*t)*(.077-.046*t)*s
			for k in [-1.,1.]:
				var end=joint+across*(k*span)+forward*(.016+.021*t)*s-Vector3.UP*.014*s
				var accent=joint+across*(k*span*.7)+forward*.013*s+Vector3.UP*.004*s
				b.triangle(last,joint,end,foliage[(i+j)%3],"leaf",Vector3.UP)
				b.triangle(joint,accent,end,foliage[i%3].darkened(.16),"leaf",Vector3.UP)
			last=joint

func port(team:int,near:bool)->ArrayMesh:
	b=MeshKit.new()
	var ink=TEAM[palette(team)]
	var metal=TINT[palette(team)]
	quay(ink,near)
	b.soft_shadow(Vector3(-.031,.342,-.029),Vector2(.342,.298),.44)
	b.soft_shadow(Vector3(.311,.343,-.209),Vector2(.27,.205),.37)
	b.soft_shadow(Vector3(-.308,.343,.002),Vector2(.13,.10),.22)
	tower(ink,metal,near)
	shed(ink,near)
	cable_and_flags(ink,near)
	palm(Vector3(-.271,.339,-.232),.89,near)
	crate(Vector3(-.36,.34,.036),Vector3(.113,.077,.080),near,ink,.15)
	crate(Vector3(.423,.34,-.085),Vector3(.129,.062,.094),near,ink,-.14)
	if near:
		crate(Vector3(.426,.400,-.09),Vector3(.079,.050,.067),near,ink,-.14)
	return b.finish()

func outpost(kind:String,team:int,near:bool)->ArrayMesh:
	b=MeshKit.new()
	var shade=palette(team)
	var ink=TEAM[shade]
	var n=24 if near else 15
	b.lathe(Vector3.ZERO,[[-.058,.522],[.026,.526],[.12,.507],[.158,.495]],QUAY,"concrete",n)
	b.lathe(Vector3.ZERO,[[.137,.492],[.162,.503],[.204,.503],[.224,.474]],LIMESTONE,"concrete",n)
	b.lathe(Vector3.ZERO,[[.22,.468],[.234,.465],[.243,.446]],Color("a19478"),"concrete",n)
	for i in (7 if near else 4):
		var a=i*TAU/(7. if near else 4.)
		var d=Vector3(cos(a),0,sin(a))
		bollard(d*.403+Vector3.UP*.243)
		if near: tan_box(d*.474+Vector3.UP*.111,Vector3(.034,.102,.034),.005,RUBBER,"rubber",Vector3(d.z,0.,-d.x))
	var p=Vector3.ZERO
	b.soft_shadow(Vector3(.055,.244,.041),Vector2(.301,.26),.42)
	# The function of each post remains legible by its silhouette.
	if kind=="b":
		b.lathe(p,[[.22,.216],[.243,.231],[.277,.214]],STEEL,"steel",n)
		b.lathe(p,[[.27,.181],[.30,.169],[.522,.124],[.59,.115]],WHITE,"concrete",n)
		b.lathe(p,[[.44,.142],[.511,.126]],ink,"paint",n)
		b.lathe(p,[[.578,.11],[.603,.159],[.628,.162]],NAVY,"steel",n)
		b.lathe(p,[[.628,.105],[.744,.105]],LENS,"window",n)
		for i in 8:
			var a=i*TAU/8.
			var d=Vector3(cos(a),0.,sin(a))
			b.rod(d*.109+Vector3.UP*.635,d*.109+Vector3.UP*.753,.0044,STEEL,"steel",6)
		b.lathe(p,[[.745,.133],[.769,.147],[.802,.12],[.887,.022]],ink,"paint",n)
	elif team<0:
		var hut=Vector3(.105,.241,-.061)
		b.bevel_box(hut+Vector3.UP*.083,Vector3(.291,.164,.256),.009,LIMESTONE,"concrete")
		b.lathe(hut,[[.155,.205],[.184,.222],[.260,.07],[.278,.002]],ink,"paint",4,false)
		frame(hut+Vector3(0,.087,.134),.101,.060,Vector3(0.,0.,1.),near)
		palm(Vector3(-.187,.239,-.108),.78,near)
	else:
		b.lathe(p,[[.231,.27],[.261,.277],[.402,.233],[.416,.252]],STEEL,"steel",n)
		if kind=="d":
			b.lathe(p,[[.411,.205],[.557,.204],[.607,.166]],ink,"paint",n)
			for i in 8:
				var d=Vector3(cos(TAU*i/8.),0,sin(TAU*i/8.))
				b.rod(d*.222+Vector3.UP*.278,d*.206+Vector3.UP*.538,.016,ZINC,"steel",7,.011)
		else:
			b.lathe(p,[[.411,.187],[.523,.174],[.632,.131],[.657,.116]],ink,"paint",n)
			b.lathe(p,[[.642,.112],[.697,.11],[.716,.098]],GLASS,"window",n)
	if near:
		crate(Vector3(-.203,.24,.188),Vector3(.09,.063,.082),true,ink)
	return b.finish()
