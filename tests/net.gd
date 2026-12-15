extends SceneTree

const HELM = preload("res://helm.tscn")
var red
var blue

func _initialize():
	call_deferred("run")

func wait_for(check: Callable, label: String) -> bool:
	var deadline = Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < deadline:
		if check.call():
			return true
		await create_timer(0.02).timeout
	push_error("Network integration failed at " + label)
	quit(1)
	return false

func same_world() -> bool:
	return red.game.tick == blue.game.tick and red.game.units == blue.game.units \
		and red.game.forts == blue.game.forts and red.game.funds == blue.game.funds \
		and red.game.winner == blue.game.winner

func run():
	red = HELM.instantiate()
	blue = HELM.instantiate()
	root.add_child(red)
	root.add_child(blue)
	red.muted = true
	blue.muted = true
	red.music.stop()
	blue.music.stop()
	red.dial()
	blue.dial()
	if not await wait_for(func(): return red.linked and blue.linked, "connect"): return
	red.transmit({"t":"register","name":"Red","pass":"isolated-red"})
	blue.transmit({"t":"register","name":"Blue","pass":"isolated-blue"})
	if not await wait_for(func(): return not red.user.is_empty() and not blue.user.is_empty(), "register"): return
	var ids = [int(red.user.id), int(blue.user.id)]
	ids.sort()
	if ids != [1, 2] or red.user.inRoom or blue.user.inRoom:
		push_error("Expected fresh accounts and no retained room")
		quit(1)
		return
	red.transmit({"t":"host","map":red.chart,"rules":red.prefs.values,"pass":"tide"})
	if not await wait_for(func(): return not red.wait_id.is_empty(), "host"): return
	blue.transmit({"t":"join","id":red.wait_id,"pass":"tide"})
	if not await wait_for(func(): return red.mode=="live" and blue.mode=="live" and red.side==0 and blue.side==1, "join"): return
	red.emit_cmd(["buy",0])
	blue.emit_cmd(["buy",0])
	if not await wait_for(func(): return red.game.units.size()==2 and same_world(), "synchronized purchase"): return
	var red_id = -1
	var blue_id = -1
	for u in red.game.units.values():
		if u.side == 0: red_id = u.id
		else: blue_id = u.id
	var red_before = red.game.units[red_id].p
	var blue_before = red.game.units[blue_id].p
	red.emit_cmd(["move",[red_id],9.0,10.0,-1])
	blue.emit_cmd(["move",[blue_id],4.0,3.0,-1])
	if not await wait_for(func(): return same_world() and red.game.units[red_id].p != red_before and red.game.units[blue_id].p != blue_before, "synchronized movement"): return
	var old = red.conn
	var before = red.game.tick
	red.conn.close()
	if not await wait_for(func(): return red.conn != old and red.linked and not red.user.is_empty() and red.user.inRoom and red.mode=="live" and red.game.tick>before and same_world(), "session reconnect and historical catch-up"): return
	print("Godot WebSocket integration passed at tick ", red.game.tick)
	red.conn.close()
	blue.conn.close()
	red.queue_free()
	blue.queue_free()
	await process_frame
	quit()
