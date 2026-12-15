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

func mouse_button(pos,down,b=1):
	var e=InputEventMouseButton.new()
	e.button_index=b
	e.pressed=down
	e.position=pos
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

func run():
	app=Helm.new()
	root.add_child(app)
	app.muted=true
	app.launch("solo",app.Rules.DEFAULT_MAP,{},0,["A","B"])
	app.game.spawn(0,0)
	var ship=app.game.units[1]
	var port=app.game.forts[2]
	ship.p=port.p+Vector2i(0,-630)
	ship.prev=ship.p
	app.board.pitch=.55
	app.board.apply()
	var tap=app.board.screen(ship.p,.095)
	var hits=app.world_hit(tap)
	check(hits==[1,2],"detected projected ship / island overlap")
	mouse_button(tap,true)
	mouse_button(tap,false)
	check(not app.choice.is_empty() and app.selected.is_empty() and app.picked<0 and app.queue.is_empty(),"mouse tap holds both actions")
	app.action("choiceUnit")
	check(app.selected==[1] and app.picked<0 and app.queue.is_empty(),"ship choice never selects tower or moves")
	app.action("cancel")
	touch(0,tap,true)
	touch(0,tap,false)
	check(not app.choice.is_empty() and app.selected.is_empty() and app.picked<0 and app.queue.is_empty(),"touch tap holds both actions")
	app.action("choiceFort")
	check(app.selected.is_empty() and app.picked==2 and app.queue.is_empty(),"tower choice only")
	app.action("cancel")
	var origin=app.board.focus
	touch(0,Vector2(420,288),true)
	motion(0,Vector2(512,308))
	touch(0,Vector2(512,308),false)
	check(app.board.focus!=origin and app.choice.is_empty(),"single-finger pan does not select")
	var old=app.board.zoom
	touch(0,Vector2(300,300),true)
	touch(1,Vector2(500,300),true)
	motion(1,Vector2(635,375))
	touch(1,Vector2(635,375),false)
	touch(0,Vector2(300,300),false)
	check(app.board.zoom<old and app.board.yaw!=0 and app.picked<0,"pinch, twist and release without issuing orders")
	app.action("home")
	mouse_button(Vector2(700,348),true,4)
	check(app.board.zoom<14.55,"mouse wheel zoom")
	app.select_ship(1)
	app.click(app.board.screen(app.game.forts[3].p))
	check(app.queue.size()==1 and app.queue[0][1][4]==3,"one order for a click on an unambiguous target")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)

