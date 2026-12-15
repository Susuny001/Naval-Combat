extends RefCounted
## Low-poly marine display miniatures. Engine scale is metres and -Z is forward.
const Builder = preload("res://art/detail_mesh.gd")
const TEAMS := [Color("#168aff"), Color("#ff4738")]
const IVORY := Color("#e5e9e3")
const INK := Color("#193447")
const DECK := Color("#6e8588")
const GLASS := Color("#274b61")
const LIT_GLASS := Color("#4c859c")
const METAL := Color("#8eacb3")
const SAFETY := Color("#df9b36")
const LINE := Color("#d6e0d9")
const WATER := Color("#dbe7df")
const RUBBER := Color("#24313b")

func vessel(type: int, team: int, detailed: bool) -> ArrayMesh:
	var b = Builder.new()
	var side: Color = TEAMS[clampi(team, 0, 1)]
	if not detailed:
		_far(b, type, side)
		return b.finish()
	match type:
		1: _skimmer(b, side, detailed)
		2: _gunboat(b, side, detailed)
		_: _cutter(b, side, detailed)
	return b.finish()

## Screen-size LOD: subdued material count and eight points per hull ring.
func _far_ring(w: float, l: float, y: float, factor: float, shift: Vector3) -> Array:
	var points := []
	for q in [Vector2(0.,-1.), Vector2(.78,-.70), Vector2(1.,0.),
		Vector2(.83,.73), Vector2(.50,.94), Vector2(-.50,.94),
		Vector2(-.83,.73), Vector2(-1.,0.), Vector2(-.78,-.70)]:
		points.append(shift + Vector3(q.x*w*factor,y,q.y*l*factor))
	return points

func _far_hull(b, w: float, l: float, lift: float, team_color: Color, shift: Vector3 = Vector3.ZERO) -> void:
	var lower := _far_ring(w,l,-.019,.70,shift)
	var mid := _far_ring(w,l,lift*.40,1.,shift)
	var upper := _far_ring(w,l,lift,1.02,shift)
	b.loft([lower,mid],INK,"paint",false,false)
	b.loft([mid,upper],team_color,"paint",false,true)
	b.box(shift+Vector3(0,lift+.001,l*.085),Vector3(w*1.48,.004,l*1.35),DECK,"rubber")

func _far(b, type: int, color: Color) -> void:
	match type:
		1:
			_far_hull(b,.078,.265,.070,color)
			for s in [-1.,1.]:
				_far_hull(b,.024,.155,.040,color,Vector3(s*.09,-.006,.052))
				b.box(Vector3(s*.069,.052,.068),Vector3(.074,.017,.064),IVORY)
			b.box(Vector3(0,.082,.018),Vector3(.107,.026,.108),IVORY)
			b.box(Vector3(0,.105,.020),Vector3(.094,.027,.091),GLASS,"window")
			b.box(Vector3(0,.126,.136),Vector3(.012,.067,.040),color)
		2:
			_far_hull(b,.155,.294,.087,color)
			b.rod(Vector3(0,.087,-.022),Vector3(0,.124,-.022),.113,INK,"paint",9)
			b.rod(Vector3(0,.124,-.022),Vector3(0,.181,-.022),.104,color,"paint",9,.079)
			b.box(Vector3(0,.191,-.035),Vector3(.100,.021,.071),IVORY)
			for s in [-1.,1.]:
				b.box(Vector3(s*.074,.117,.139),Vector3(.071,.049,.084),IVORY)
		_:
			_far_hull(b,.136,.292,.087,color)
			b.box(Vector3(0,.119,.016),Vector3(.177,.056,.181),IVORY)
			b.box(Vector3(0,.155,.019),Vector3(.180,.037,.173),GLASS,"window")
			b.box(Vector3(0,.179,.017),Vector3(.198,.016,.198),IVORY)
			b.box(Vector3(0,.190,.026),Vector3(.147,.009,.137),color)
			b.rod(Vector3(-.017,.191,.055),Vector3(-.017,.266,.055),.005,INK,"paint",5)
			b.box(Vector3(-.017,.267,.055),Vector3(.034,.008,.011),IVORY)

## Full rings include the bow shoulder and rounded transom corners.
func _outline(w: float, l: float, y: float, stretch: float = 1., base: Vector3 = Vector3.ZERO) -> Array:
	var shape := [[0., -1.], [.40,-.92], [.75,-.73], [.94,-.38], [1.,.10],
		[.96,.60], [.80,.88], [.54,.94], [-.54,.94], [-.80,.88], [-.96,.60],
		[-1.,.10], [-.94,-.38], [-.75,-.73], [-.40,-.92]]
	var points := []
	for k in shape:
		var sheer: float = 0.010 * maxf(0., -k[1]) + 0.003 * maxf(0., k[1])
		points.append(base + Vector3(k[0]*w*stretch, y + sheer, k[1]*l*stretch))
	return points

func _hull(b, w: float, l: float, color: Color, detailed: bool, base: Vector3 = Vector3.ZERO, profile: float = 1.) -> void:
	var keel := _outline(w,l,-0.030*profile,.61,base)
	var chine := _outline(w,l,.005*profile,.88,base)
	var belt := _outline(w,l,.042*profile,1.0,base)
	var belt_top := _outline(w,l,.052*profile,1.01,base)
	var shoulder := _outline(w,l,.083*profile,1.02,base)
	var lip := _outline(w,l,.092*profile,1.00,base)
	var inner := _outline(w,l,.094*profile,.94,base)
	b.loft([keel,chine,belt],INK,"paint",true,true)
	if detailed:
		b.loft([belt,belt_top],WATER,"paint",true,false)
		b.loft([belt_top,shoulder],color,"paint",true,false)
		b.loft([shoulder,lip,inner],color.darkened(.19),"paint",true,false)
	else:
		b.loft([belt,shoulder,lip,inner],color,"paint",true,false)
	b.loft([_outline(w,l,.092*profile,.93,base),inner], DECK,"rubber",false,true)

func _post(b, pos: Vector3, height: float = .020) -> void:
	b.rod(pos,pos+Vector3.UP*height,.0035,METAL,"steel",5)
	b.box(pos+Vector3.UP*.001,Vector3(.012,.004,.010),RUBBER,"rubber")

func _railing(b, points: Array, height: float = .033) -> void:
	var up := Vector3.UP*height
	for p in points:
		b.rod(p,p+up,.0021,METAL,"steel",5)
	for i in range(points.size()-1):
		b.rod(points[i]+up,points[i+1]+up,.0025,LINE,"steel",6)
		b.rod(points[i]+up*.50,points[i+1]+up*.50,.0015,METAL,"steel",5)

func _tread(b, x: float, z: float, width: float, length: float, y: float, detailed: bool) -> void:
	b.bevel_box(Vector3(x,y,z),Vector3(width,.005,length),.002,RUBBER,"rubber")
	if detailed:
		for j in range(4):
			b.box(Vector3(x,y+.003,z+length*(j-1.5)*.195),Vector3(width*.76,.0015,.002),DECK,"rubber")

func _hatch(b, at: Vector3, w: float, l: float, detailed: bool) -> void:
	b.bevel_box(at,Vector3(w,.008,l),.003,INK,"paint")
	b.bevel_box(at+Vector3.UP*.006,Vector3(w*.84,.008,l*.80),.002,IVORY,"paint")
	if detailed:
		b.rod(at+Vector3(-.009,.012,l*.17),at+Vector3(.009,.012,l*.17),.002,INK,"steel",6)

func _life_ring(b, center: Vector3, f: float = 1.) -> void:
	for i in 12:
		var a := TAU * i / 12.
		var z := TAU * (i + 1) / 12.
		var p := center + Vector3(0.,sin(a),cos(a))*.015*f
		var q := center + Vector3(0.,sin(z),cos(z))*.015*f
		b.rod(p,q,.004*f, IVORY if i%4==0 else SAFETY,"paint",5)

func _cleat(b, base: Vector3) -> void:
	b.bevel_box(base,Vector3(.021,.004,.011),.002,INK,"steel")
	b.rod(base+Vector3(-.005,.002,0),base+Vector3(-.005,.009,0),.0027,METAL,"steel",5)
	b.rod(base+Vector3(.005,.002,0),base+Vector3(.005,.009,0),.0027,METAL,"steel",5)
	b.rod(base+Vector3(-.010,.010,0),base+Vector3(.010,.010,0),.0028,METAL,"steel",6)

func _cutter(b, color: Color, detailed: bool) -> void:
	_hull(b,.136,.292,color,detailed)
	_tread(b,0.,-.167,.102,.129,.101,detailed)
	_tread(b,0.,.198,.129,.092,.100,detailed)
	# Raised bridge: narrower base, darker wraparound glass, pale overhanging roof.
	b.bevel_box(Vector3(0,.124,.014),Vector3(.177,.050,.187),.012,IVORY,"paint")
	b.bevel_box(Vector3(0,.162,.019),Vector3(.179,.041,.181),.011,INK,"paint")
	b.bevel_box(Vector3(0,.186,.017),Vector3(.203,.016,.197),.006,IVORY,"paint")
	b.bevel_box(Vector3(0,.197,.026),Vector3(.160,.010,.144),.004,color,"paint")
	b.bevel_box(Vector3(0,.158,-.069),Vector3(.119,.035,.018),.005,GLASS,"window")
	b.bevel_box(Vector3(0,.179,-.077),Vector3(.117,.006,.010),.001,IVORY,"paint")
	for s in [-1.,1.]:
		b.bevel_box(Vector3(s*.083,.161,.019),Vector3(.016,.030,.122),.007,GLASS,"window")
		b.bevel_box(Vector3(s*.088,.171,-.008),Vector3(.008,.005,.054),.001,LIT_GLASS,"window")
		b.bevel_box(Vector3(s*.100,.137,.021),Vector3(.007,.012,.104),.002,color.darkened(.22),"paint")
		b.bevel_box(Vector3(s*.106,.110,.116),Vector3(.028,.011,.065),.004,RUBBER,"rubber")
		b.bevel_box(Vector3(s*.090,.124,.148),Vector3(.044,.036,.059),.007,IVORY,"paint")
		b.bevel_box(Vector3(s*.090,.145,.146),Vector3(.038,.010,.044),.003,METAL,"steel")
		b.box(Vector3(s*.063,.186,-.053),Vector3(.010,.008,.009),Color("#82dba2") if s>0 else Color("#ff785d"),"glow")
		if detailed:
			b.bevel_box(Vector3(s*.090,.132,.070),Vector3(.006,.024,.029),.002,LINE,"paint")
			b.box(Vector3(s*.094,.136,.077),Vector3(.004,.004,.009),SAFETY,"brass")
			for z in [-.022,.034,.067]:
				b.box(Vector3(s*.091,.161,z),Vector3(.007,.033,.005),IVORY,"paint")
			_railing(b,[Vector3(s*.024,.106,-.264),Vector3(s*.064,.104,-.238),
				Vector3(s*.094,.101,-.196),Vector3(s*.113,.099,-.145)])
			_railing(b,[Vector3(s*.125,.097,.101),Vector3(s*.115,.098,.191),Vector3(s*.084,.099,.240)])
			_life_ring(b,Vector3(s*.100,.141,.106))
			_cleat(b,Vector3(s*.059,.105,.218))
			_cleat(b,Vector3(s*.035,.109,-.229))
			for z in [.142,.163,.183]:
				b.box(Vector3(s*.132,.069,z),Vector3(.004,.012,.008),INK,"rubber")
	var visor := Color("#7cacc0")
	if detailed:
		for x in [-.041,0.,.041]:
			b.box(Vector3(x,.170,-.079),Vector3(.027,.004,.001),visor,"window")
		for x in [-.022,.022]:
			b.box(Vector3(x,.157,-.079),Vector3(.004,.032,.003),IVORY,"paint")
		_hatch(b,Vector3(0.,.106,-.151),.050,.065,true)
		_hatch(b,Vector3(0.,.104,.158),.047,.035,true)
		_rail_end(b)
	else:
		_hatch(b,Vector3(0.,.106,-.151),.050,.065,false)
	b.rod(Vector3(-.017,.20,.051),Vector3(-.017,.270,.055),.005,INK,"steel",6,.003)
	b.bevel_box(Vector3(-.017,.274,.055),Vector3(.039,.007,.010),.002,IVORY,"paint")
	if detailed:
		b.rod(Vector3(-.018,.250,.055),Vector3(-.040,.202,.068),.0022,METAL,"steel",5)
		b.rod(Vector3(.040,.195,.080),Vector3(.043,.242,.081),.0018,INK,"steel",5)
		b.rod(Vector3(-.017,.276,.055),Vector3(-.017,.287,.054),.002,INK,"steel",5)
		b.box(Vector3(-.017,.287,.054),Vector3(.005,.005,.005),Color("#f7ddaa"),"glow")

func _rail_end(b) -> void:
	_railing(b,[Vector3(-.083,.100,.245),Vector3(-.046,.100,.255)])
	_railing(b,[Vector3(.046,.100,.255),Vector3(.083,.100,.245)])
	b.rod(Vector3(0,.102,-.251),Vector3(0,.119,-.251),.006,INK,"steel",8)
	b.rod(Vector3(-.012,.121,-.251),Vector3(.012,.121,-.251),.003,METAL,"steel",6)

func _skimmer(b, color: Color, detailed: bool) -> void:
	_hull(b,.078,.265,color,detailed,Vector3.ZERO,.76)
	for s in [-1.,1.]:
		_hull(b,.024,.155,color,detailed,Vector3(s*.090,-.006,.052),.58)
		b.bevel_box(Vector3(s*.068,.056,.071),Vector3(.079,.021,.076),.008,IVORY,"paint")
		b.bevel_box(Vector3(s*.092,.063,.125),Vector3(.038,.013,.042),.004,INK,"paint")
		if detailed:
			b.rod(Vector3(s*.096,.040,.145),Vector3(s*.097,.040,.204),.009,RUBBER,"rubber",7)
			_railing(b,[Vector3(s*.036,.080,-.120),Vector3(s*.058,.078,-.055),Vector3(s*.070,.077,.008)],.020)
			_cleat(b,Vector3(s*.041,.079,.174))
	b.bevel_box(Vector3(0,.094,.015),Vector3(.106,.032,.109),.010,IVORY,"paint")
	b.bevel_box(Vector3(0,.121,.024),Vector3(.092,.029,.096),.011,GLASS,"window")
	b.bevel_box(Vector3(0,.137,.042),Vector3(.095,.010,.058),.004,color,"paint")
	b.bevel_box(Vector3(0,.089,.121),Vector3(.068,.018,.063),.004,RUBBER,"rubber")
	b.bevel_box(Vector3(0,.103,-.082),Vector3(.034,.012,.061),.003,SAFETY,"paint")
	b.bevel_box(Vector3(0,.127,.136),Vector3(.012,.077,.039),.005,color,"paint")
	if detailed:
		b.rod(Vector3(0,.164,.147),Vector3(0,.191,.163),.0019,INK,"steel",5)
		b.box(Vector3(0,.192,.163),Vector3(.006,.006,.006),IVORY,"glow")
		b.box(Vector3(0,.125,-.026),Vector3(.055,.005,.006),LIT_GLASS,"window")
		_tread(b,0.,-.154,.035,.062,.080,true)

func _gunboat(b, color: Color, detailed: bool) -> void:
	_hull(b,.155,.294,color,detailed)
	_tread(b,0.,-.175,.143,.100,.104,detailed)
	b.rod(Vector3(0,.095,-.022),Vector3(0,.133,-.022),.118,RUBBER,"rubber",12)
	b.rod(Vector3(0,.133,-.022),Vector3(0,.179,-.022),.108,color,"paint",12,.086)
	b.rod(Vector3(0,.178,-.022),Vector3(0,.190,-.022),.086,IVORY,"paint",12,.081)
	b.bevel_box(Vector3(0,.200,-.041),Vector3(.107,.023,.081),.007,INK,"paint")
	b.bevel_box(Vector3(0,.212,-.060),Vector3(.085,.009,.045),.003,GLASS,"window")
	for s in [-1.,1.]:
		b.bevel_box(Vector3(s*.074,.126,.138),Vector3(.077,.059,.093),.008,IVORY,"paint")
		b.bevel_box(Vector3(s*.074,.153,.133),Vector3(.069,.011,.065),.004,INK,"paint")
		b.bevel_box(Vector3(s*.074,.159,.151),Vector3(.056,.006,.027),.002,color,"paint")
		if detailed:
			_railing(b,[Vector3(s*.025,.108,-.266),Vector3(s*.098,.105,-.207),
				Vector3(s*.133,.099,-.145)],.028)
			_railing(b,[Vector3(s*.140,.101,.087),Vector3(s*.132,.10,.163),Vector3(s*.093,.100,.238)],.029)
			_cleat(b,Vector3(s*.055,.102,.222))
			_life_ring(b,Vector3(s*.116,.137,.149),.82)
	if detailed:
		_hatch(b,Vector3(0.,.107,.203),.055,.047,true)
		b.rod(Vector3(.025,.159,.150),Vector3(.025,.228,.155),.003,INK,"steel",5,.0021)
		b.box(Vector3(.025,.229,.155),Vector3(.014,.005,.012),IVORY,"paint")
