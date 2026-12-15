extends SceneTree
## Run with --path <M> --script <absolute path to this script> --fixed-fps 24
## Add --write-movie <avi> for capture and put -- --touch last for touchscreen mode.
const FPS := 24.0
const LENGTH := 20.0
var app
var frame := 0
var mouse_pos := Vector2.ZERO
var touch_mode := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	touch_mode = "--touch" in OS.get_cmdline_user_args()
	var helm: Script = load("res://helm.gd")
	if helm == null:
		push_error("Run with --path pointing to the Naval-Combat game directory.")
		quit(1)
		return
	app = helm.new()
	root.add_child(app)
	current_scene = app
	await at(1.0)
	mark("play")
	app.action("solo")
	await at(2.5)
	if touch_mode:
		await touch_demo()
	else:
		await desktop_demo()
	await at(LENGTH)
	app.queue_free()
	await process_frame
	app = null
	quit()

func mark(label: String) -> void:
	print("HELM_DEMO %.2fs %s" % [frame / FPS, label])

func at(second: float) -> void:
	var deadline := roundi(second * FPS)
	while frame < deadline:
		await process_frame
		frame += 1

func wait_frames(count: int) -> void:
	await at((frame + count) / FPS)

func point(x: float, y: float) -> Vector2:
	return root.get_visible_rect().size * Vector2(x, y)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func keys(codes: Array, count: int) -> void:
	for code in codes:
		key(code, true)
	await wait_frames(count)
	for code in codes:
		key(code, false)

func move_mouse(pos: Vector2, mask: int = 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.global_position = pos
	event.relative = pos - mouse_pos
	event.screen_relative = event.relative
	event.button_mask = mask
	mouse_pos = pos
	app._input(event)

func mouse_button(code: MouseButton, pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = code
	event.position = pos
	event.global_position = pos
	event.pressed = down
	event.factor = 1.0
	app._input(event)

func click(code: MouseButton, pos: Vector2) -> void:
	move_mouse(pos)
	Input.flush_buffered_events()
	await wait_frames(1)
	mouse_button(code, pos, true)
	Input.flush_buffered_events()
	await wait_frames(2)
	mouse_button(code, pos, false)
	Input.flush_buffered_events()

func wheel(pos: Vector2, count: int) -> void:
	move_mouse(pos)
	for i in range(count):
		mouse_button(MOUSE_BUTTON_WHEEL_UP, pos, true)
		mouse_button(MOUSE_BUTTON_WHEEL_UP, pos, false)
		await wait_frames(4)

func middle_drag(start: Vector2, end: Vector2, count: int) -> void:
	move_mouse(start)
	mouse_button(MOUSE_BUTTON_MIDDLE, start, true)
	for i in range(1, count + 1):
		move_mouse(start.lerp(end, float(i) / count), MOUSE_BUTTON_MASK_MIDDLE)
		await wait_frames(1)
	mouse_button(MOUSE_BUTTON_MIDDLE, end, false)

func finger(index: int, pos: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = pos
	event.pressed = down
	app._input(event)

func drag(index: int, before: Vector2, after: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = after
	event.relative = after - before
	event.screen_relative = event.relative
	app._input(event)

func flush_gesture() -> void:
	Input.flush_buffered_events()
	if app.has_method("flush_touch_camera"):
		app.flush_touch_camera()

func gesture(starts: Array[Vector2], ends: Array[Vector2], count: int) -> void:
	for i in range(starts.size()):
		finger(i, starts[i], true)
	flush_gesture()
	for step in range(1, count + 1):
		for i in range(starts.size()):
			var before := starts[i].lerp(ends[i], float(step - 1) / count)
			var after := starts[i].lerp(ends[i], float(step) / count)
			drag(i, before, after)
		flush_gesture()
		await wait_frames(1)
	for i in range(starts.size()):
		finger(i, ends[i], false)
	flush_gesture()

func tap(pos: Vector2) -> void:
	finger(0, pos, true)
	flush_gesture()
	await wait_frames(2)
	finger(0, pos, false)
	flush_gesture()

func view_safe(pos: Vector2) -> bool:
	return Rect2(point(0.04, 0.09), point(0.90, 0.84)).has_point(pos)

func home_port() -> Vector2:
	for fort in app.game.forts:
		if fort.kind == "h" and fort.side == app.side:
			var pos: Vector2 = app.board.screen(fort.p, 0.5)
			if view_safe(pos):
				return pos
	return point(0.46, 0.57)

func target_island() -> Vector2:
	var chosen := Vector2.INF
	var nearest := INF
	for fort in app.game.forts:
		if fort.kind == "h":
			continue
		var pos: Vector2 = app.board.screen(fort.p, 0.10)
		if not view_safe(pos) or app.ui.find_hit(pos) != "":
			continue
		var hit: Array = app.world_hit(pos)
		if int(hit[0]) >= 0 or int(hit[1]) != int(fort.id):
			continue
		var ground = app.board.ground_at(pos)
		if ground == null or minf(ground.x, ground.z) < 0.2 or maxf(ground.x, ground.z) > 12.8:
			continue
		var rank: float = pos.distance_to(point(0.54, 0.52))
		if rank < nearest:
			nearest = rank
			chosen = pos
	return chosen

func visible_ship() -> Vector2:
	for ship in app.game.units.values():
		if ship.side != app.side:
			continue
		# Match real hit testing exactly, including interpolated position.
		var pos: Vector2 = app.board.cam.unproject_position(app.board.unit_pos(ship) + Vector3.UP * 0.095)
		if not view_safe(pos) or app.ui.find_hit(pos) != "":
			continue
		var hit: Array = app.world_hit(pos)
		if int(hit[0]) == int(ship.id):
			return pos
	return Vector2.INF

func center_fleet() -> void:
	var best := Vector2.INF
	var rank := INF
	for ship in app.game.units.values():
		if ship.side != app.side:
			continue
		var wp: Vector3 = app.board.unit_pos(ship)
		if not app.board.in_front(wp):
			continue
		var pos: Vector2 = app.board.cam.unproject_position(wp)
		var dist := pos.distance_to(point(0.50, 0.54))
		if dist < rank:
			best = pos
			rank = dist
	if best != Vector2.INF:
		var delta := point(0.50, 0.54) - best
		var center := point(0.49, 0.52)
		delta = delta.limit_length(point(0.21, 0.33).length())
		await gesture([center - delta * 0.5], [center + delta * 0.5], 9)

func hud_point(action: String) -> Vector2:
	for y in range(1, 64):
		for x in range(1, 100):
			var cursor := point(x / 100.0, y / 64.0)
			if app.ui.find_hit(cursor) == action:
				# Select a pixel inside the active rectangle, where possible.
				var inside := cursor + Vector2(4, 4)
				return inside if app.ui.find_hit(inside) == action else cursor
	return Vector2.INF

func tap_hud(action: String) -> bool:
	var pos := hud_point(action)
	if pos == Vector2.INF:
		return false
	await tap(pos)
	return true

func view_state(label: String) -> void:
	print("HELM_STATE %s pitch=%.1f zoom=%.2f selected=%s" % [
		label, rad_to_deg(float(app.board.pitch)), float(app.board.zoom), app.selected])

func desktop_demo() -> void:
	mark("desktop initial overview")
	await at(3.5)
	mark("hold Q then E/E")
	await keys([KEY_Q], 18)
	await wait_frames(8)
	await keys([KEY_E], 32)
	await wait_frames(6)
	await keys([KEY_E], 34)
	view_state("after E/E")
	await at(8.0)
	mark("WASD")
	await keys([KEY_W, KEY_D], 16)
	await wait_frames(4)
	await keys([KEY_A, KEY_S], 16)
	await at(10.0)
	mark("middle drag")
	await middle_drag(point(0.51, 0.61), point(0.58, 0.53), 22)
	await at(11.5)
	mark("wheel at port")
	await wheel(home_port(), 5)
	view_state("after focal zoom")
	await at(14.0)
	mark("keyboard recruit and Tab")
	await keys([KEY_1], 3)
	await wait_frames(12)
	await keys([KEY_TAB], 3)
	view_state("after keyboard recruit + Tab")
	await at(17.0)
	mark("right click island")
	var island := target_island()
	if island == Vector2.INF:
		await keys([KEY_SPACE], 3)
		await wait_frames(4)
		island = target_island()
	if island == Vector2.INF:
		push_warning("Desktop: no visible island to issue an order")
	else:
		await click(MOUSE_BUTTON_RIGHT, island)
		await wait_frames(3)
		if not app.selected.is_empty():
			await keys([KEY_SPACE], 2)
			await wait_frames(5)
			island = target_island()
			if island != Vector2.INF:
				await click(MOUSE_BUTTON_RIGHT, island)
				await wait_frames(3)
		view_state("after right-click order")
		print("HELM_ORDER desktop accepted=%s" % app.selected.is_empty())

func touch_demo() -> void:
	mark("touch initial overview")
	await at(2.63)
	await tap(point(0.48, 0.60))
	await at(2.85)
	var recruited := await tap_hud("buy:0")
	await wait_frames(4)
	print("HELM_TOUCH_RECRUIT button=%s units=%s" % [recruited, app.game.units.size()])
	await at(3.5)
	mark("single finger pan")
	await gesture([point(0.54, 0.52)], [point(0.62, 0.49)], 25)
	await at(5.5)
	mark("two fingers down")
	await gesture([point(0.40, 0.31), point(0.59, 0.31)],
		[point(0.40, 0.73), point(0.59, 0.73)], 45)
	view_state("two-finger down")
	await at(8.25)
	mark("two fingers up")
	await gesture([point(0.40, 0.72), point(0.59, 0.72)],
		[point(0.40, 0.30), point(0.59, 0.30)], 45)
	view_state("two-finger up")
	await at(11.0)
	mark("return to overview, pinch directly at home corner")
	await tap_hud("home")
	await wait_frames(5)
	var harbor: Vector2 = app.board.screen(app.game.forts[0].p)
	await gesture([harbor - Vector2(31, 0), harbor + Vector2(31, 0)],
		[harbor - Vector2(151, 0), harbor + Vector2(151, 0)], 28)
	view_state("corner zoom")
	await at(13.0)
	mark("slide the enlarged harbor into the center")
	harbor = app.board.screen(app.game.forts[0].p)
	var grab := point(0.59, 0.53)
	var shift := (point(0.52, 0.59) - harbor).limit_length(point(0.29, 0.30).length())
	await gesture([grab], [grab + shift], 30)
	await at(14.5)
	mark("inspect the centered harbor at a deeper scale")
	harbor = app.board.screen(app.game.forts[0].p)
	await gesture([harbor - Vector2(30, 0), harbor + Vector2(30, 0)],
		[harbor - Vector2(64, 0), harbor + Vector2(64, 0)], 23)
	view_state("harbor close-up")
	await at(16.5)
	mark("tap fleet")
	if visible_ship() == Vector2.INF:
		await center_fleet()
	if visible_ship() == Vector2.INF:
		await tap_hud("home")
		await wait_frames(3)
		var backup := await tap_hud("buy:0")
		print("HELM_TOUCH_BACKUP button=%s units=%s" % [backup, app.game.units.size()])
		await wait_frames(8)
		await center_fleet()
	var ship := visible_ship()
	if ship == Vector2.INF:
		push_warning("Touch: no unambiguous own ship visible")
	else:
		await tap(ship)
		if not app.choice.is_empty():
			await tap_hud("choiceUnit")
		view_state("after selecting ship")
	await at(18.1)
	mark("tap order target")
	var island := target_island()
	if island == Vector2.INF:
		# Looking at a single berth at max detail is intentionally too close
		# to see other islands. Use the visible overview dial to issue orders.
		await tap_hud("home")
		await wait_frames(6)
		island = target_island()
	if island == Vector2.INF:
		push_warning("Touch: no visible island to issue an order")
	else:
		await tap(island)
		await wait_frames(3)
		view_state("after tap order")
		print("HELM_ORDER touch accepted=%s" % app.selected.is_empty())
