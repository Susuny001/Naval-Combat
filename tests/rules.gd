extends SceneTree
# Run using godot --headless --path game --script ../tests/rules.gd
const Fleet=preload("res://fleet.gd")
var failures=0
func check(ok,title):
	if not ok:
		failures+=1
		push_error(title)
	else: print("PASS ",title)

func _initialize():
	var g=Fleet.new()
	check(g.Rules.new().specs.size()>=70 and g.forts.size()==11,"rules and 13x13 layout")
	for i in 10: g.order(0,["buy",0])
	check(g.funds[0]==0 and not g.spawn(0,1),"no overdraft")
	g.order(0,["move",g.units.keys(),2,2,1])
	var infringements=0
	for n in 1500:
		g.advance()
		for u in g.units.values():
			if g.invalid(u.p,u.side,u.radius): infringements+=1
		if g.winner>=0: break
	check(g.winner==0 and g.tick<800,"10-ship column passes intervening islands and wins")
	check(infringements==0,"solid ports and islands")
	var h=Fleet.new()
	h.order(0,["buy",1])
	h.order(0,["move",[1],10.5,10.5,2])
	for i in 200: h.advance()
	check(h.forts[2].side==0 and h.forts[2].pending>0 and h.funds[0]==55000,"edge occupation and reward")
	h.order(0,["build",2,2])
	check(h.forts[2].kind=="d" and h.invalid(Vector2i(9500,10500),1,0) and not h.invalid(Vector2i(9500,10500),0,0),"defence perimeter blocks enemies only")
	var k=Fleet.new()
	k.spawn(0,0)
	k.spawn(1,0)
	k.units[1].p=Vector2i(5880,6500)
	k.units[2].p=Vector2i(7120,6500)
	for i in 30: k.advance()
	check(k.forts[4].progress==[30,30],"contested capture ticks independently")
	k.units[1].hp=0
	k.advance()
	check(k.forts[4].progress==[0,31],"losing a squad resets only its own progress")
	var splash=Fleet.new()
	splash.spawn(0,2)
	splash.spawn(1,0)
	splash.spawn(0,0)
	splash.units[1].p=Vector2i(7900,6600)
	splash.units[2].p=Vector2i(9000,6600)
	splash.units[3].p=Vector2i(9000,7100)
	splash.units[2].ready=100
	splash.units[3].ready=100
	for i in 9: splash.advance()
	check(splash.units[3].hp==850 and splash.units[2].hp<1000,"area splash affects both teams")
	var income=Fleet.new()
	for i in 300: income.advance()
	check(income.funds==[62000,62000],"unconditional 30-second supply")
	var game_a=Fleet.new(g.chart,g.r,true)
	var game_b=Fleet.new(g.chart,JSON.parse_string(JSON.stringify(g.r)),true)
	for i in 1850:
		game_a.advance()
		game_b.advance()
		if game_a.winner>=0: break
	check(game_a.units==game_b.units and game_a.forts==game_b.forts and game_a.winner==game_b.winner,"reproducible lockstep with JSON round trip")
	check(game_a.winner==1,"AI can defeat idle player")
	quit(1 if failures else 0)

