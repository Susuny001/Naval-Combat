extends SceneTree

# Instrumented in-engine capture, with purchase and order inputs only.
# The game clocks, damage, navigation and CPU opponent are live.
const Helm=preload("res://helm.gd")
var app
var index=0

func _initialize():
	call_deferred("run")

func mouse(p):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=down
		app._input(e)

func press(id):
	for pair in app.ui.regions:
		if pair[1]==id:
			mouse(pair[0].get_center())
			return
	push_error("Missing UI region: "+id)

func camera(at,span,pitch,yaw):
	var b=app.board
	b.focus=b.focus.lerp(Vector3(at.x,0,at.y),.14)
	b.zoom=lerpf(b.zoom,span,.14)
	b.pitch=lerpf(b.pitch,pitch,.11)
	b.yaw=lerpf(b.yaw,yaw,.11)
	b.apply()

func run():
	app=Helm.new()
	root.add_child(app)
	app.prefs=app.Rules.new()
	app.chart=app.Rules.DEFAULT_MAP.duplicate(true)
	for i in 425:
		index=i
		await process_frame
		if i==45: press("solo")
		if i==53 or i==61: press("speed")
		if i in [59,64,69,74,79,84]: press("buy:"+str([1,0,2,0,0,2][int((i-59)/5)]))
		if i==87: press("all")
		if i==92: mouse(app.board.screen(app.game.forts[2].p))
		if i>=47 and i<173:
			camera(Vector2(11.44,11.35),4.5,.65,.12-(i-47)*.005)
		if i==174 and app.game.forts[2].pending>0:
			app.choose_fort(2)
		if i==193 and app.game.forts[2].pending>0:
			press("build:0")
		if i>=173 and i<214: camera(Vector2(10.5,10.5),5.3,.59,-.56)
		if i==207: press("all")
		if i==214: app.send_to(Vector2.ZERO,1)
		if i>=214 and i<251: camera(Vector2(6.5,6.5),13.95,1.04,.0)
		if i>=251:
			var p=Vector2.ZERO
			var n=0
			for u in app.game.units.values():
				if u.side==0:
					p+=Vector2(u.p)*.001
					n+=1
			if n>0: camera(p/float(n),5.05,.699,.137+sin(i*.017)*.47)
			else: camera(Vector2(6.5,6.5),14.4,1.04,.0)
		if i%30==0: print("shot ",index," mode ",app.mode," tick ",app.game.tick," count ",app.game.units.size()," fort ",app.game.forts[2].side," winner ",app.game.winner)
	app.music.stop()
	quit()
