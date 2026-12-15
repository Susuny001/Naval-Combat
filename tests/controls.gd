extends SceneTree

const Helm=preload("res://helm.gd")
var app
var failures=0

func check(ok,label):
	if ok: print("PASS ",label)
	else:
		failures+=1
		push_error(label)

func _initialize():
	call_deferred("run")

func mouse_button(pos,down,b=MOUSE_BUTTON_LEFT):
	var e=InputEventMouseButton.new()
	e.button_index=b
	e.pressed=down
	e.position=pos
	app._input(e)

func mouse_motion(pos):
	var e=InputEventMouseMotion.new()
	e.position=pos
	app._input(e)

func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	app._input(e)

func touch(id,pos,down):
	var e=InputEventScreenTouch.new()
	e.pressed=down
	e.index=id
	e.position=pos
	app._input(e)

func motion(id,pos):
	var e=InputEventScreenDrag.new()
	e.index=id
	e.position=pos
	app._input(e)

func pair(a,b):
	motion(0,a)
	motion(1,b)
	app.flush_touch_camera()

func close_enough(a,b,epsilon=.075):
	return a is Vector3 and b is Vector3 and a.distance_to(b)<epsilon

func camera_reach():
	var bd=app.board
	var center=app.ui.size*.5
	check(bd.cam.projection==Camera3D.PROJECTION_PERSPECTIVE,"camera uses perspective")
	for point in [Vector2i(0,0),Vector2i(13000,0),Vector2i(0,13000),Vector2i(13000,13000),
			Vector2i(0,6500),Vector2i(13000,6500),Vector2i(6500,0),Vector2i(6500,13000),Vector2i(6500,6500)]:
		bd.home()
		var hit=bd.ground_at(bd.screen(point))
		var expected=bd.pos(point)
		check(close_enough(hit,expected),"water projection round trip at "+str(point))
		bd.pan(bd.screen(point),center)
		bd.scale_at(center,.01)
		bd.tick_camera(.3)
		check(is_equal_approx(bd.zoom,bd.MIN_ZOOM) and bd.zoom<1.25 and close_enough(bd.ground_at(center),expected,.15),"reach at deepest zoom "+str(point))
	bd.home()
	bd.pitch=bd.MIN_PITCH
	bd.apply()
	check(bd.ground_at(Vector2(center.x,-10000))==null,"sky ray does not produce a water target")
	bd.home()

func gestures():
	var bd=app.board
	var center=app.ui.size*.5
	var old_focus=bd.focus
	touch(0,center,true)
	motion(0,center+Vector2(92,20))
	touch(0,center+Vector2(92,20),false)
	check(bd.focus.distance_to(old_focus)>.01 and app.choice.is_empty() and app.selected==[1] and app.queue.is_empty(),
		"one-finger pan preserves selection and sends no order")

	bd.home()
	bd.pitch=.85
	bd.apply()
	var old_pitch=bd.pitch
	var old_zoom=bd.zoom
	var old_yaw=bd.yaw
	var a=center-Vector2(100,30)
	var b=center+Vector2(100,-30)
	var dy=Vector2(0,64)
	touch(0,a,true)
	touch(1,b,true)
	pair(a+dy,b+dy)
	check(bd.pitch<old_pitch-.02 and is_equal_approx(bd.zoom,old_zoom) and is_equal_approx(bd.yaw,old_yaw),
		"parallel down changes only pitch")
	pair(a,b)
	check(absf(bd.pitch-old_pitch)<.04 and is_equal_approx(bd.zoom,old_zoom),"parallel up restores pitch")
	touch(1,b,false)
	touch(0,a,false)
	check(app.selected==[1] and app.picked<0 and app.queue.is_empty(),"two-finger tilt and release send no order")

	var midpoint=(a+b)*.5
	var anchor=bd.ground_at(midpoint)
	old_pitch=bd.pitch
	touch(0,a,true)
	touch(1,b,true)
	var wide=Vector2(58,0)
	pair(a-wide,b+wide)
	check(bd.zoom<old_zoom-.05 and is_equal_approx(bd.pitch,old_pitch) and is_equal_approx(bd.yaw,old_yaw),
		"pinch changes zoom without tilt or yaw")
	check(close_enough(bd.ground_at(midpoint),anchor),"pinch anchors water under the midpoint")
	pair(a-wide+dy,b+wide+dy)
	check(is_equal_approx(bd.pitch,old_pitch) and is_equal_approx(bd.yaw,old_yaw),"pinch remains locked during parallel drift")
	touch(0,a-wide+dy,false)
	touch(1,b+wide+dy,false)
	check(app.selected==[1] and app.picked<0 and app.queue.is_empty(),"pinch and release send no order")
	bd.home()

func desktop():
	var bd=app.board
	var center=app.ui.size*.5
	var cursor=center+Vector2(87,-42)
	var anchor=bd.ground_at(cursor)
	var old_zoom=bd.zoom
	mouse_button(cursor,true,MOUSE_BUTTON_WHEEL_UP)
	bd.tick_camera(.3)
	check(bd.zoom<old_zoom and close_enough(bd.ground_at(cursor),anchor),"smooth wheel zoom follows cursor anchor")

	bd.home()
	var old_focus=bd.focus
	mouse_button(center,true,MOUSE_BUTTON_MIDDLE)
	mouse_motion(center+Vector2(95,30))
	mouse_button(center+Vector2(95,30),false,MOUSE_BUTTON_MIDDLE)
	check(bd.focus.distance_to(old_focus)>.01 and app.queue.is_empty(),"middle drag pans without orders")

	bd.pitch=.85
	bd.apply()
	var old_pitch=bd.pitch
	var old_yaw=bd.yaw
	mouse_button(center,true,MOUSE_BUTTON_RIGHT)
	mouse_motion(center+Vector2(46,42))
	mouse_button(center+Vector2(46,42),false,MOUSE_BUTTON_RIGHT)
	check(absf(bd.pitch-old_pitch)>.02 and is_equal_approx(bd.yaw,old_yaw) and app.queue.is_empty(),"right drag tilts without yaw or orders")

	bd.home()
	app.select_ship(1)
	var target=bd.screen(Vector2i(10800,2800))
	mouse_button(target,true,MOUSE_BUTTON_RIGHT)
	mouse_button(target,false,MOUSE_BUTTON_RIGHT)
	check(app.queue.size()==1 and app.queue[0][1][0]=="move","right click emits exactly one move")

	app.queue=[]
	app.select_ship(1)
	mouse_motion(target)
	key(KEY_ENTER)
	check(app.queue.size()==1 and app.queue[0][1][0]=="move","Enter issues one move at the cursor")
	app.queue=[]
	app.select_ship(1)
	key(KEY_X)
	check(app.selected.is_empty() and app.picked<0 and app.queue.is_empty(),"X cancels selection without ordering")

func run():
	app=Helm.new()
	root.add_child(app)
	app.muted=true
	app.music.stop()
	app.launch("solo",app.Rules.DEFAULT_MAP,{},0,["A","B"])
	app.game.spawn(0,0)
	if not app.board.has_method("ground_at") or not app.board.has_method("tick_camera") or not app.has_method("flush_touch_camera"):
		check(false,"perspective and touch camera API is unavailable")
		app.queue_free()
		await process_frame
		quit(1)
		return
	camera_reach()
	var ship=app.game.units[1]
	var port=app.game.forts[2]
	# Position the ship on the fort's vertical screen segment, not on an arbitrary nearby pixel.
	ship.p=port.p+Vector2i(0,120)
	ship.prev=ship.p
	var tap=app.board.screen(ship.p,.095)
	check(app.world_hit(tap)==[1,2],"detected projected ship / island overlap")
	mouse_button(tap,true)
	mouse_button(tap,false)
	check(not app.choice.is_empty() and app.selected.is_empty() and app.picked<0 and app.queue.is_empty(),"mouse overlap holds both actions")
	app.action("choiceUnit")
	check(app.selected==[1] and app.picked<0 and app.queue.is_empty(),"ship choice never selects tower or moves")
	app.action("cancel")
	touch(0,tap,true)
	touch(0,tap,false)
	check(not app.choice.is_empty() and app.selected.is_empty() and app.picked<0 and app.queue.is_empty(),"touch overlap holds both actions")
	app.action("choiceFort")
	check(app.selected.is_empty() and app.picked==2 and app.queue.is_empty(),"tower choice only")
	app.action("cancel")
	app.select_ship(1)
	gestures()
	desktop()
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
