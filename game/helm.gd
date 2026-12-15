extends Node3D
const Board=preload("res://board.gd")
const Fleet=preload("res://fleet.gd")
const Rules=preload("res://rules.gd")
const HUD=preload("res://ui/chart.gd")
const PROFILE="user://tidefront.cfg"
const HOST="wss://hzgame.traesite.cn/play"
var board=Board.new()
var ui=HUD.new()
var prefs=Rules.new()
var config=ConfigFile.new()
var chart=Rules.DEFAULT_MAP.duplicate(true)
var page="menu"
var mode=""
var fade=1.
var tip=""
var tip_time=.0
var effects=[]
var muted=false
var music=AudioStreamPlayer.new()
var sounds={}
var last_sound={}
var routes=[]
var group=0
var tool=0
var fields=[]
var side=0
var names=["蔚蓝舰队","赤潮舰队"]
var game
var selected=[]
var picked=-1
var choice={}
var select_drag=false
var origin=Vector2.ZERO
var pointer=Vector2.ZERO
var fingers={}
var dragging=false
var button=0
var target=""
var orbit=false
var box_mode=false
var multi=false
var speed=1
var elapsed=0.
var queue=[]
var since_tap=-5.
var last_id=-1
var conn
var status="正在连接服务器…"
var user={}
var login_key=""
var reconnect=0.
var linked=false
var lists=[[],[],[]]
var room={}
var wait_id=""
var tab=0
var offset=0
var badge=0
var frames={}
var until=0
var publish_after=false
var license_offset=0

func _ready():
	config.load(PROFILE)
	prefs=Rules.new(config.get_value("run","rules",{}))
	chart=config.get_value("run","map",chart)
	muted=config.get_value("run","mute",false)
	login_key=config.get_value("user","session","")
	add_child(board)
	var canvas=CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(ui)
	ui.master=self
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.resized.connect(layout)
	add_child(music)
	music.stream=preload("res://audio/music.ogg")
	music.stream.loop=true
	music.volume_db=-9.4
	for id in ["tap","buy","move","select","shot","splash","burst","capture","supply","win","loss"]:
		var sound=AudioStreamPlayer.new()
		add_child(sound)
		sound.stream=load("res://audio/"+id+".wav")
		sound.volume_db=-7. if id not in ["shot","burst"] else -11.
		sounds[id]=sound
	if not muted and DisplayServer.get_name()!="headless": music.play()
	menu()

func save():
	config.set_value("run","rules",prefs.values)
	config.set_value("run","mute",muted)
	config.set_value("run","map",chart)
	config.set_value("user","session",login_key)
	config.save(PROFILE)

func play(id):
	if muted or not sounds.has(id): return
	if board.clock-last_sound.get(id,-1)<.095: return
	last_sound[id]=board.clock
	sounds[id].play()

func notify_text(msg,duration=2.5):
	tip=msg
	tip_time=duration

func _exit_tree():
	if conn: conn.close()
	music.stop()
	for fx in sounds.values(): fx.stop()

func menu():
	mode=""
	routes=[]
	change("menu")
	effects.clear()
	choice={}
	selected=[]
	picked=-1
	game=Fleet.new()
	for i in 3:
		game.spawn(0,i)
		var u=game.units[i+1]
		u.p=[Vector2i(11410,11780),Vector2i(11010,12350),Vector2i(11865,11465)][i]
		u.prev=u.p
		u.face=Vector2i(-1,-2)
	board.start(game,true)

func change(next):
	for entry in fields:
		entry.visible=false
		entry.queue_free()
	fields=[]
	page=next
	fade=1.
	choice={}
	tip_time=0
	select_drag=false
	button=0
	target=""
	match next:
		"auth":
			field("用户名",config.get_value("user","name",""))
			field("密码","",true)
		"host","join":
			field("房间口令（留空即开放）" if next=="host" else "输入房间口令","",true)
		"profile":
			badge=int(user.badge)
			field("昵称",user.nick)
		"atlas": field("海图名称",chart.name)
	layout()

func push(next):
	routes.append(page)
	change(next)

func field(hint,value,secret=false):
	var edit=LineEdit.new()
	edit.placeholder_text=hint
	edit.text=value
	edit.secret=secret
	edit.max_length=32 if not secret else 64
	edit.virtual_keyboard_enabled=true
	edit.add_theme_font_override("font",ui.font)
	edit.add_theme_font_size_override("font_size",23)
	edit.add_theme_color_override("font_color",HUD.PAPER)
	edit.add_theme_color_override("font_placeholder_color",HUD.MUTE)
	edit.add_theme_color_override("caret_color",HUD.GOLD)
	for id in ["normal","focus"]:
		var style=StyleBoxFlat.new()
		style.bg_color=HUD.INK
		style.border_width_bottom=3
		style.border_color=HUD.GOLD if id=="focus" else HUD.EDGE
		style.content_margin_left=16
		style.content_margin_right=16
		edit.add_theme_stylebox_override(id,style)
	ui.add_child(edit)
	fields.append(edit)

func layout():
	var center=ui.size*.5
	for i in fields.size():
		var entry=fields[i]
		match page:
			"auth": entry.position=center+Vector2(-255,-72+86*i); entry.size=Vector2(510,64)
			"profile": entry.position=center+Vector2(-222,-125); entry.size=Vector2(530,62)
			"atlas": entry.position=center+Vector2(77,-212); entry.size=Vector2(390,61)
			"host","join": entry.position=center+Vector2(-284,-23); entry.size=Vector2(568,64)

func back():
	if page=="menu": return
	if page=="battle":
		push("pause")
		return
	if page=="result" or page=="waiting":
		action("leave")
		return
	if page=="rules": save()
	if page=="atlas" and not keep_chart(): chart=Rules.DEFAULT_MAP.duplicate(true)
	if page=="auth": publish_after=false
	if routes.is_empty(): menu()
	else: change(routes.pop_back())

func keep_chart():
	var title=fields[0].text.strip_edges()
	chart.name=title.left(24) if title!="" else "我的海图"
	if chart.points.is_empty():
		notify_text("至少放置一个据点")
		return false
	save()
	return true

func launch(kind,map,options,team,roster):
	game=Fleet.new(map,options,kind=="solo")
	mode=kind
	names=roster
	side=team
	picked=-1
	selected=[]
	last_id=-1
	choice={}
	box_mode=false
	orbit=false
	speed=1
	elapsed=0
	frames={}
	until=0
	queue=[]
	effects=[]
	board.start(game)
	routes=[]
	change("battle")

func emit_cmd(cmd):
	if mode=="live": transmit({"t":"play","cmd":cmd})
	elif mode=="solo": queue.append([side,cmd])

func effect(event):
	var id=event[0]
	if id=="beam": play("shot")
	elif id not in ["supply","buy","capture"] or event[2]==side: play(id)
	effects.append({"e":event,"life":0.,"len":.19 if id=="beam" else (1.2 if id in ["supply","capture"] else .5)})

func advance(commands,quiet=false):
	game.advance(commands)
	if not quiet:
		for e in game.events:
			effect(e)
			if e[2]!=side: continue
			if e[0]=="buy" and mode!="replay" and game.units.has(e[3]):
				if not selected.has(e[3]): selected.append(e[3])
				picked=-1
			elif e[0]=="capture" and game.forts[e[3]].pending and mode!="replay":
				if selected.is_empty(): picked=e[3]
	var still=[]
	for id in selected:
		if game.units.has(id): still.append(id)
	selected=still
	if choice and not game.units.has(choice.unit): choice={}
	if game.winner>=0 and page!="result":
		if mode=="live": transmit({"t":"end","winner":game.winner})
		play("win" if game.winner==side else "loss")
		change("result")

func _process(dt):
	network(dt)
	if not game: return
	elapsed+=dt*speed
	tip_time-=dt
	fade=maxf(0,fade-dt*3.7)
	var active=page=="battle"
	if mode=="live":
		var quota=80
		while game.tick<until and game.winner<0 and quota>0:
			var index=game.tick+1
			advance(frames.get(index,[]),until-index>2)
			frames.erase(index)
			quota-=1
			elapsed=0.
	elif active:
		while elapsed>=.1 and game.winner<0 and (mode!="replay" or game.tick<until):
			advance(frames.get(game.tick+1,[]) if mode=="replay" else queue)
			queue=[]
			elapsed-=.1
	else: elapsed=.1
	if active:
		var keys=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
		board.focus+=keys.rotated(Vector3.UP,board.yaw)*dt*board.zoom*.59
		board.yaw+=(int(Input.is_key_pressed(KEY_E))-int(Input.is_key_pressed(KEY_Q)))*dt*1.68
	for fx in effects.duplicate():
		fx.life+=dt/fx.len
		if fx.life>=1.: effects.erase(fx)
	board.update_world(dt,elapsed*10.)
	ui.queue_redraw()

func select_ship(id,group_all=false):
	choice={}
	if not game.units.has(id): return
	picked=-1
	if group_all:
		selected=[]
		for u in game.units.values():
			if u.side==side and u.type==game.units[id].type: selected.append(u.id)
	elif Input.is_key_pressed(KEY_SHIFT):
		if id in selected: selected.erase(id)
		else: selected.append(id)
	else: selected=[id]
	play("select")
	since_tap=board.clock
	last_id=id

func choose_fort(id):
	choice={}
	selected=[]
	picked=id
	play("select")

func send_to(at,fort):
	var q=board.flat(at)
	if fort<0 and (minf(q.x,q.z)<0 or maxf(q.x,q.z)>13):
		notify_text("航线不能超出浮标边界")
		return
	if fort>=0: q=board.pos(game.forts[fort].p)
	emit_cmd(["move",selected.duplicate(),snappedf(q.x,.001),snappedf(q.z,.001),fort])
	effect(["move",Vector2i(roundi(q.x*1000),roundi(q.z*1000)),side])
	selected=[]
	picked=-1
	choice={}

func world_hit(at):
	var scale=ui.size.y/board.cam.size
	var f_id=-1
	var nearest=1e8
	for f in game.forts:
		var h=1.25 if f.kind=="h" else (.89 if f.kind=="b" else .49)
		var top=board.screen(f.p,h)
		var bottom=board.screen(f.p)
		var d=Geometry2D.get_closest_point_to_segment(at,top,bottom).distance_to(at)
		if d<maxf(27.,scale*f.radius*.001) and d<nearest:
			f_id=f.id; nearest=d
	var unit=-1
	nearest=maxf(23.,scale*.182)
	for u in game.units.values():
		if u.side!=side: continue
		var d=board.cam.unproject_position(board.unit_pos(u)+Vector3.UP*.095).distance_to(at)
		if d<nearest:
			unit=u.id
			nearest=d
	return [unit,f_id]

func click(at,right=false):
	if mode=="replay": return
	var hit=world_hit(at)
	var unit=hit[0]
	var fort=hit[1]
	if choice:
		choice={}
		return
	if right and selected.size():
		send_to(at,fort)
	elif unit>=0 and fort>=0:
		choice={"unit":unit,"fort":fort,"at":at}
	elif unit>=0:
		select_ship(unit,last_id==unit and board.clock-since_tap<.37)
	elif not selected.is_empty():
		send_to(at,fort)
	elif fort>=0: choose_fort(fort)
	else: action("cancel")

func press(at,key):
	if ui.size.x<ui.size.y: return
	for entry in fields:
		if entry.get_rect().has_point(at):
			entry.grab_focus()
			if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
				DisplayServer.virtual_keyboard_show(entry.text,entry.get_global_rect(),DisplayServer.KEYBOARD_TYPE_PASSWORD if entry.secret else DisplayServer.KEYBOARD_TYPE_DEFAULT,entry.max_length)
			return
		if entry.has_focus(): entry.release_focus()
	pointer=at
	origin=at
	button=key
	dragging=false
	target=ui.find_hit(at)

func drag(at):
	var diff=at-pointer
	var old=pointer
	pointer=at
	if not button or target!="" or page!="battle": return
	if not dragging and origin.distance_to(at)<9: return
	if not dragging:
		dragging=true
		choice={}
		select_drag=(button==1 and (box_mode or (not orbit and not multi and Input.is_key_pressed(KEY_SHIFT))))
	if select_drag: return
	if button==2 or orbit:
		board.yaw-=diff.x*.006
		board.pitch+=diff.y*.0047
		board.apply()
	else: board.pan(old,at)

func release(at):
	if not button: return
	var end=ui.find_hit(at)
	var code=button
	button=0
	pointer=at
	if select_drag:
		var area=Rect2(origin,at-origin).abs()
		selected=[]
		for u in game.units.values():
			if u.side==side and area.has_point(board.cam.unproject_position(board.unit_pos(u))): selected.append(u.id)
		picked=-1
		select_drag=false
		box_mode=false
		if selected.size(): play("select")
	elif target!="" and target==end and at.distance_to(origin)<19:
		action(target)
	elif target=="" and end=="" and page=="battle" and not dragging and origin.distance_to(at)<12:
		click(at,code==2)
	target=""

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE: back()
		elif page=="battle":
			match event.keycode:
				KEY_1,KEY_2,KEY_3: action("buy:"+str(event.keycode-KEY_1))
				KEY_SPACE: action("home")
				KEY_TAB: action("all")
				KEY_X: action("cancel")
				KEY_F: action("box")
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index]=event.position
			if fingers.size()==1:
				multi=false
				press(event.position,1)
			else:
				multi=true
				button=0
				choice={}
				select_drag=false
		else:
			fingers.erase(event.index)
			if not multi: release(event.position)
			if fingers.is_empty(): multi=false
	elif event is InputEventScreenDrag:
		if not fingers.has(event.index): return
		var old=fingers.values()
		fingers[event.index]=event.position
		if not multi: drag(event.position)
		elif fingers.size()==2 and page=="battle":
			var now=fingers.values()
			var v1=old[1]-old[0]
			var v2=now[1]-now[0]
			if v2.length()<12 or v1.length()<12: return
			board.yaw-=v1.angle_to(v2)
			board.pitch+=(now[0].y+now[1].y-old[0].y-old[1].y)*.0024
			board.scale_at((now[0]+now[1])*.5,v1.length()/v2.length())
	elif event is InputEventMouse and event.device!=InputEvent.DEVICE_ID_EMULATION and fingers.is_empty():
		if event is InputEventMouseMotion: drag(event.position)
		elif event is InputEventMouseButton:
			if event.button_index in [4,5]:
				if event.pressed and page=="battle": board.scale_at(event.position,.847 if event.button_index==4 else 1.18)
			elif event.pressed: press(event.position,event.button_index)
			else: release(event.position)
func action(code):
	if code=="" or code=="block": return
	play("tap")
	var a=code.get_slice(":",0)
	var n=int(code.get_slice(":",1))
	match a:
		"solo":
			if page=="atlas" and not keep_chart(): return
			if chart.points.is_empty(): chart=Rules.DEFAULT_MAP.duplicate(true)
			launch("solo",chart,prefs.values,0,["蔚蓝舰队","赤潮舰队"])
		"net":
			routes=["menu"]
			if linked and user:
				change("lobby")
				transmit({"t":"list"})
			else:
				change("auth")
				dial()
		"rules","atlas","pause","help","host","profile": push(a)
		"licenses": license_offset=0; push(a)
		"licenseBack": license_offset=maxi(0,license_offset-17)
		"licenseNext":
			if license_offset+17<ui.credits.size(): license_offset+=17
		"mute":
			muted=not muted
			if muted: music.stop()
			else: music.play()
			save()
		"leave":
			if mode=="live" or page=="waiting":
				transmit({"t":"leave"})
			menu()
		"back": back()
		"buy":
			if mode=="replay": return
			if game.funds[side]<game.r[Rules.KEYS[5+n]+"price"]: notify_text("金币不足，等待下一轮补给")
			elif game.count(side)>=game.r.limit: notify_text("舰队已满员")
			else: emit_cmd(["buy",n])
		"all":
			selected=[]
			for u in game.units.values():
				if u.side==side: selected.append(u.id)
			picked=-1
			choice={}
			if selected.is_empty(): notify_text("先招募舰船")
		"cancel":
			selected=[]
			picked=-1
			choice={}
			box_mode=false
			orbit=false
		"radar":
			board.focus=Vector3(clampf((pointer.x-30)/10,0,13),0,clampf((pointer.y-187)/10,0,13))
			board.apply()
		"home": board.home(); orbit=false; box_mode=false
		"plus","minus": board.scale_at(ui.size*.5,.78 if a=="plus" else 1.29)
		"turn": orbit=not orbit; box_mode=false
		"box": box_mode=not box_mode; orbit=false
		"choiceUnit":
			if choice: select_ship(choice.unit)
		"choiceFort":
			if choice:
				if selected.is_empty(): choose_fort(choice.fort)
				else: send_to(choice.at,choice.fort)
		"fort": choose_fort(n)
		"build":
			if picked>=2: emit_cmd(["build",picked,n])
			picked=-1
		"speed":
			speed=1 if speed==4 else speed*2
		"group": group=n
		"inc","dec":
			var p=prefs.specs[n]
			prefs.values[p[1]]=clampf(snappedf(prefs.values[p[1]]+p[4]*(1 if a=="inc" else -1),.001),p[5],p[6])
		"reset": prefs=Rules.new()
		"tool": tool=n
		"default":
			chart=Rules.DEFAULT_MAP.duplicate(true)
			fields[0].text=chart.name
		"clear": chart.points=[]; fields[0].text="我的海图"
		"place":
			var loc=(pointer-ui.editor_rect.position)/39.
			var x=snappedf(loc.x,.5)
			var z=snappedf(loc.y,.5)
			if tool==2:
				for item in chart.points:
					if Vector2(item[0]-x,item[1]-z).length()<.79:
						chart.points.erase(item)
						break
			elif chart.points.size()<15 and Rules.valid_point(chart.points,x,z):
				chart.points.append([x,z,tool])
			else: notify_text("靠岸过近、距离不足或据点已满",1.45)
		"save":
			if keep_chart(): notify_text("海图已保存在本机")
		"publish":
			if not keep_chart(): return
			if linked and user: publish()
			else: publish_after=true; action("net")
		"login","register":
			if not linked: dial(); return
			var name_text=fields[0].text.strip_edges()
			if name_text=="" or fields[1].text=="": notify_text("请输入用户名和密码"); return
			config.set_value("user","name",name_text)
			transmit({"t":a,"name":name_text,"pass":fields[1].text})
		"badge": badge=n
		"profileSave": transmit({"t":"profile","nick":fields[0].text,"badge":badge})
		"logout":
			login_key=""
			save()
			user={}
			if conn: conn.close()
			conn=null
			linked=false
			menu()
		"refresh": transmit({"t":"list"})
		"next":
			if offset+5<lists[tab].size(): offset+=5
		"prev": offset=maxi(0,offset-5)
		"tab": tab=n; offset=0
		"open":
			if n>=lists[tab].size(): return
			var data=lists[tab][n]
			if tab==0:
				room=data
				if room.locked: push("join")
				else: transmit({"t":"join","id":room.id,"pass":""})
			elif tab==1:
				chart=data.duplicate(true)
				save()
				notify_text("已选用 "+chart.name.left(15))
			else: transmit({"t":"replay","id":data.id})
		"confirm":
			if page=="host":
				transmit({"t":"host","pass":fields[0].text,"map":chart,"rules":prefs.values})
			else: transmit({"t":"join","pass":fields[0].text,"id":room.id})

func publish():
	publish_after=false
	transmit({"t":"publish","map":chart})
	routes=["menu"]
	change("lobby")
	tab=1
	offset=0

func transmit(data):
	if not linked or not conn or conn.get_ready_state()!=WebSocketPeer.STATE_OPEN:
		notify_text("未连接服务器")
		return
	conn.send_text(JSON.stringify(data))

func dial():
	if conn and conn.get_ready_state() in [WebSocketPeer.STATE_CONNECTING,WebSocketPeer.STATE_OPEN]: return
	conn=WebSocketPeer.new()
	conn.inbound_buffer_size=2097152
	conn.outbound_buffer_size=131072
	conn.max_queued_packets=8192
	var address=HOST
	if OS.has_feature("web"):
		var loc=JavaScriptBridge.get_interface("window").location
		address=("wss://" if loc.protocol=="https:" else "ws://")+str(loc.host)+"/play"
	elif OS.is_debug_build() and OS.get_environment("TIDE_LOCAL")=="1":
		address="ws://127.0.0.1:37123/play"
	var err=conn.connect_to_url(address)
	linked=false
	status="正在连接服务器…" if err==OK else "服务器连接失败"
	reconnect=0.

func network(dt):
	if conn==null: return
	conn.poll()
	match conn.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not linked:
				linked=true
				status="已连接 · 登录后可在线对战"
				if login_key!="": transmit({"t":"auth","token":login_key})
			while conn.get_available_packet_count()>0:
				var data=JSON.parse_string(conn.get_packet().get_string_from_utf8())
				if data is Dictionary: handle(data)
		WebSocketPeer.STATE_CLOSED:
			if linked:
				linked=false
				user={}
				notify_text("与服务器断开，正在重连")
			status="服务器不可用，点登录重试"
			if conn.get_close_code()==4000:
				login_key=""
				save()
				conn=null
				menu()
				notify_text("账号已在其他设备登录")
			elif mode=="live" or page in ["waiting","lobby","host","profile","join"]:
				reconnect+=dt
				if reconnect>=3: dial()

func handle(data):
	match data.t:
		"error":
			if data.message=="登录已失效":
				login_key=""
				save()
				if mode=="live" or page=="waiting":
					menu()
					action("net")
			notify_text(data.message)
		"user":
			user=data
			login_key=user.token
			save()
			if (mode=="live" and game.winner<0 or page=="waiting") and data.get("inRoom",true)==false:
				menu()
				notify_text("房间已关闭")
			elif publish_after:
				publish()
			elif page in ["auth","profile"]:
				routes=["menu"]
				change("lobby")
		"list":
			lists=[data.rooms,data.maps,data.replays]
			if offset>=lists[tab].size(): offset=0
		"waiting": wait_id=data.id; change("waiting")
		"start":
			launch("replay" if data.replay else "live",data.map,data.rules,int(data.side),data.names)
			until=int(data.tick)
			for row in data.history:
				var i=int(row[0])
				if not frames.has(i): frames[i]=[]
				frames[i].append([int(row[1]),row[2]])
		"frame":
			if mode=="live":
				until=int(data.tick)
				frames[until]=data.cmds
		"left":
			if mode=="live" or page=="waiting":
				menu()
				notify_text("房间已关闭")
		"over":
			if mode=="live": notify_text("双方战果已确认 · 回放已保存")

