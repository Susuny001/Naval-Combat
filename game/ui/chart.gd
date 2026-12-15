extends Control
const Fleet=preload("res://fleet.gd")
const Rules=preload("res://rules.gd")
const INK=Color("081b31")
const GLASS=Color("092441eb")
const EDGE=Color("5c899b")
const PAPER=Color("fff5d6")
const MUTE=Color("b3d6dc")
const GOLD=Color("ffd06e")
const ORANGE=Color("e58e3b")
const CYAN=Color("65f2ff")
const RED=Color("ff7560")
const PALETTE=[CYAN,RED,GOLD]
const MARKS=["星","鲸","潮","鹰","鲨","帆"]
const NAMES=["巡卫","飞鱼","潮炮"]
const LABELS={"h":"主港","b":"烽火台","a":"突击营","m":"均衡营","d":"壁垒营"}
var font=preload("res://art/deck.otf")
var serif=preload("res://art/flag.otf")
var master
var regions=[]
var W
var H
var B
var g
var time
var ratio
var box
var mx
var my
var editor_rect
var credits=[]

func find_hit(at):
	for i in range(regions.size()-1,-1,-1):
		if regions[i][0].has_point(at): return regions[i][1]
	return ""

func rect(x,y,w,h,col):
	draw_rect(Rect2(x,y,w,h),col)

func poly(points,c):
	draw_colored_polygon(PackedVector2Array(points),c)

func line(a,b,c,w=1.4):
	draw_line(a,b,c,w,true)

func txt(s,x,y,px=22,c=PAPER,align=0,f=font):
	var p=Vector2(roundf(x),roundf(y))
	if align>0: p.x-=roundf(f.get_string_size(str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*align)
	draw_string(f,p,str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func plate(x,y,w,h,c=GLASS,edge=EDGE,b=10.):
	var a=PackedVector2Array([Vector2(x+b,y),Vector2(x+w,y),Vector2(x+w,y+h-b),Vector2(x+w-b,y+h),Vector2(x,y+h),Vector2(x,y+b)])
	var back=a.duplicate()
	for i in back.size(): back[i]+=Vector2(0,4)
	draw_colored_polygon(back,Color(INK,.5))
	draw_colored_polygon(a,c)
	if edge.a>0:
		a.append(a[0])
		draw_polyline(a,edge,1.45,true)

func jewel(p,r,c):
	poly([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)],c)

func coin(p):
	draw_circle(p,11,ORANGE)
	draw_circle(p-Vector2(0,2),11,GOLD)
	draw_circle(p-Vector2(0,2),7,ORANGE)
	jewel(p-Vector2(0,2),5,GOLD)

func arrow(x,y,r=9,c=PAPER,d=1):
	draw_polyline(PackedVector2Array([Vector2(x-r*d,y-r),Vector2(x,y),Vector2(x-r*d,y+r)]),c,3,true)

func btn(id,title,x,y,w,h=56,hot=false,px=22):
	var bound=Rect2(x,y,w,h)
	var hover=bound.has_point(master.pointer)
	var c=GOLD if hot else (Color("255570") if hover else GLASS)
	if master.button and hover and master.target==id: c=c.darkened(.19)
	plate(x,y,w,h,c,GOLD if hot else (CYAN if hover else EDGE))
	if hot:
		poly([Vector2(x+2,y+h),Vector2(x+w-10,y+h),Vector2(x+w-2,y+h-8),Vector2(x+11,y+h-8)],Color(ORANGE,.67))
		line(Vector2(x+13,y+2),Vector2(x+w-3,y+2),PAPER,2)
		if hover: line(Vector2(x+10,y+h-3),Vector2(x+w-11,y+h-3),PAPER,3)
	if title=="−":
		line(Vector2(x+w*.5-px*.36,y+h*.5),Vector2(x+w*.5+px*.36,y+h*.5),INK if hot else PAPER,3.1)
	else:
		txt(title,x+w*.5,y+h*.5+px*.36,px,INK if hot else PAPER,.5)
	regions.append([bound.grow(3.),id])

func fade(x,y,w,h,left,right):
	draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),PackedColorArray([left,right,right,left]))

func crest(pt,s,col=GOLD):
	for i in 6:
		var a=Vector2.UP.rotated(TAU*i/6)
		var b=Vector2.UP.rotated(TAU*(i+1)/6)
		line(pt+a*s,pt+b*s,col,2)
	poly([pt+Vector2(-.06,-.69)*s,pt+Vector2(-.06,.12)*s,pt+Vector2(-.55,.22)*s],PAPER)
	poly([pt+Vector2(.04,-.45)*s,pt+Vector2(.04,.12)*s,pt+Vector2(.52,.2)*s],col)
	for i in 2:
		var q=pt+Vector2(0,.26+i*.17)*s
		draw_polyline(PackedVector2Array([q+Vector2(-.53,0)*s,q+Vector2(-.21,.084)*s,q+Vector2(.22,-.034)*s,q+Vector2(.51,.019)*s]),[CYAN,PAPER][i],maxf(1.6,s*.076),true)

func menu():
	fade(0,0,W*.75,H,Color("04182cfb"),Color("06203b00"))
	var left=W*.092+minf(0.,master.fade* -60)
	var y=H*.5-234
	var a=Vector2(left+116,H*.5)
	for radius in [274,285,321]:
		draw_arc(a,radius,0,TAU,120,Color(GOLD,.095),1.35,true)
	for i in 90:
		var n=Vector2.UP.rotated(TAU*i/90+time*.025)
		line(a+n*285,a+n*(305 if i%5==0 else 293),Color(PAPER,.17),1.42)
	crest(Vector2(left+28,y+5),30)
	txt("T  I  D  E  F  R  O  N  T",left+75,y+12,20,GOLD)
	for i in 4:
		var q=left+95*i
		txt("潮汐战线"[i],q+4,y+129,94,Color(INK,.7),0,serif)
		txt("潮汐战线"[i],q,y+122,94,PAPER if i!=2 else GOLD,0,serif)
	line(Vector2(left+8,y+150),Vector2(left+371,y+150),Color(GOLD,.71))
	jewel(Vector2(left+379,y+150),6,GOLD)
	var m=master
	btn("solo","单 人 出 击",left+7,y+198,315,72,true,30)
	arrow(left+296,y+233,11,INK)
	btn("net","联 机 大 厅",left+7,y+285,315,66,false,27)
	arrow(left+296,y+318,11,GOLD)
	btn("atlas","海图工坊",left+7,y+371,150,55,false,21)
	btn("rules","沙盘规则",left+171,y+371,151,55,false,21)
	btn("help","?",W-97,39,59,54,false,26)
	btn("mute","静音" if m.muted else "音效",W-196,39,88,54,false,20)
	txt("海域   /   "+m.chart.name.left(16),left+11,H-47,19,MUTE)
	txt("TF    0.9    /    ARCHIPELAGO",W-42,H-44,14,Color(PAPER,.81),1.)

func ring(p,r,color,width=2,part=1.):
	if part<=0.: return
	var points=PackedVector2Array()
	for i in 39:
		var a=TAU*i*part/38
		points.append(B.cam.unproject_position(p+Vector3(sin(a),.025,cos(a))*r))
	draw_polyline(points,color,width,true)

func bar(p,w,percent,col):
	draw_rect(Rect2(p.x-w*.5-2,p.y-2,w+4,8),INK)
	draw_rect(Rect2(p.x-w*.5,p.y,w*clampf(percent,0,1),4),col)

func in_world():
	var m=master
	for f in g.forts:
		var q=B.pos(f.p)
		var t=PALETTE[f.side if f.side>=0 else 2]
		var c=Color(t,.84 if f.side>=0 else .39)
		var size=f.radius*.001
		ring(q,size+.07,c,2.6 if f.side>=0 else 1.55)
		if m.picked==f.id:
			var reach=g.r[f.kind+"rng"]
			if f.kind in ["a","m","d"]: reach=maxf(reach,g.r[f.kind+"wall"])
			ring(q,reach,Color(t,.75),2.1)
			ring(q,size+.095,GOLD,3.6)
		if f.kind=="d": ring(q,g.r.dwall,Color(t,.73),3.)
		for side in 2:
			if f.progress[side]>0:
				ring(q,size+.135+.101*side,PALETTE[side],4,float(f.progress[side])/maxi(1,g.cap_ticks(f)))
		var h=1.27 if f.id<2 else (.99 if f.kind=="b" else .7)
		var anchor=B.screen(f.p,h)-Vector2(0,19)
		if f.pending and f.side==m.side and m.mode!="replay" and m.picked!=f.id:
			var x=anchor.x-35
			btn("fort:"+str(f.id),"建营",x,anchor.y-28,70,39,true,17)
		elif f.progress.max()>0:
			var secs=ceili((g.cap_ticks(f)-f.progress.max())*.1)
			plate(anchor.x-29,anchor.y-24,58,34,INK,t,6)
			txt(str(secs)+"s",anchor.x,anchor.y,18,t,.5)
		elif f.side>=0 and f.hp<f.max:
			bar(anchor,77 if f.id<2 else 52,float(f.hp)/f.max,t)
		elif f.side<0 and f.kind=="b":
			jewel(anchor,10,INK)
			jewel(anchor,6,GOLD)
	for u in g.units.values():
		var c=PALETTE[u.side]
		var p=B.unit_pos(u)
		var loc=B.cam.unproject_position(p)
		if u.id in m.selected:
			ring(p,.237,c,2.45)
			if u.path.size()>0:
				var a=loc
				var cnt=0
				for dest in u.path:
					if cnt%2==0: line(a,B.screen(dest),Color(c,.53),1.66)
					cnt+=1
					a=B.screen(dest)
				jewel(a,4,c)
		if u.hp<u.max: bar(loc-Vector2(0,clampf(ratio*.29,13,55)),clampf(ratio*.335,17,49),float(u.hp)/u.max,c)
		if u.p!=u.prev:
			var dir=Vector3(u.face.x,0,u.face.y).normalized()
			for i in [-1,1]:
				var tip=B.cam.unproject_position(p-dir*.43+dir.cross(Vector3.UP)*.217*i)
				line(B.cam.unproject_position(p-dir*.13+dir.cross(Vector3.UP)*.09*i),tip,Color(PAPER,.47),1.7)
				var bubble=B.cam.unproject_position(p-dir*(.33+fmod(time*1.1,.34)))
				draw_circle(bubble,2.3,Color(PAPER,.41))
	for s in g.shots:
		var f=clampf((g.tick+B.fractions-s.time)/float(s.hit-s.time),0,1)
		var p=B.cam.unproject_position(B.pos(s.from).lerp(B.pos(s.to),f)+Vector3.UP*(.25+sin(f*PI)*.76))
		draw_circle(p,11,Color(CYAN,.38))
		draw_circle(p,5,PAPER)
		ring(B.pos(s.to),g.r.blast,Color(ORANGE,.6),1.8)
	for fx in m.effects:
		var e=fx.e
		var v=fx.life
		var pos=B.screen(e[1],.08)
		var c=PALETTE[e[2]]
		var fadeout=1-v
		if e[0]=="beam":
			var from=B.screen(e[1],1.051 if e[4]=="h" else (.473 if e[4] in ["a","m"] else .146))
			var to=B.screen(e[3],.134)
			line(from,to,Color(c,.51*fadeout),6.1)
			line(from,to,Color(PAPER,fadeout),2.1)
			draw_circle(from,8*fadeout,Color(PAPER,fadeout))
			draw_circle(to,9*fadeout,Color(GOLD,fadeout))
			for i in 5:
				var d=Vector2.UP.rotated(i*TAU/5+.42)
				line(to+d*(3+9*v),to+d*(10+12*v),Color(PAPER,fadeout),1.9)
		elif e[0] in ["capture","build","supply","buy","move","pulse"]:
			var rad=.53
			if e[0]=="pulse": rad=e[3]*.001
			if e[0]=="capture": rad=1.05
			ring(B.pos(e[1]),.03+rad*v,Color(c,fadeout),2+3*fadeout)
			if e[0]=="capture" or e[0]=="supply":
				var label="占领成功" if e[0]=="capture" else "+"+str(e[3])
				txt(label,pos.x+1,pos.y-26-v*47,22,Color(INK,fadeout),.5)
				txt(label,pos.x,pos.y-28-v*47,22,Color(GOLD,fadeout),.5)
		elif e[0] in ["burst","splash"]:
			ring(B.pos(e[1]),.06+v*.65,Color(PAPER,fadeout),4*fadeout)
			for i in 12:
				var p=pos+Vector2.RIGHT.rotated(i*2.399)*ratio*(.19+i*.032)*v
				p.y-=sin(v*PI)*ratio*.38
				draw_circle(p,1+6*fadeout,Color([PAPER,CYAN,GOLD][i%3],fadeout))
	if m.select_drag:
		var region=Rect2(m.origin,m.pointer-m.origin).abs()
		draw_rect(region,Color(CYAN,.135))
		draw_rect(region,CYAN,false,2)
func battle():
	var m=master
	in_world()
	regions.append([Rect2(18,17,231,68),"block"])
	regions.append([Rect2(W*.5-276,0,552,68),"block"])
	# Top rail is the match clock and both home-port gauges.
	plate(18,17,231,68)
	coin(Vector2(46,52))
	txt(str(g.funds[m.side]),69,57,25,GOLD)
	var remain=ceili(g.r.period-fmod(g.tick*.1,g.r.period))
	txt("+%ds"%remain,230,55,17,CYAN,1.)
	var x=W*.5
	plate(x-276,0,552,68,Color("071f39ed"),Color(EDGE,.74))
	for i in 2:
		var team=[m.side,1-m.side][i]
		var f=g.forts[team]
		var loc=x-165 if i==0 else x+165
		txt(m.names[team].left(5),loc-85,29,19,PALETTE[team])
		txt(str(maxi(0,f.hp)),loc+85,29,18,PAPER,1.)
		bar(Vector2(loc,42),170,float(f.hp)/f.max,PALETTE[team])
	txt("%02d:%02d"%[floori(g.tick/600.),floori(g.tick*.1)%60],x,41,22,PAPER,.5)
	btn("help","?",W-157,17,56,54,false,24)
	btn("pause","菜单",W-93,17,76,54,false,19)
	btn("home","全景",W-92,H*.5-122,71,56,false,19)
	btn("plus","+",W-92,H*.5-56,71,56,false,29)
	btn("minus","−",W-92,H*.5+10,71,56,false,29)
	btn("turn","旋转",W-92,H*.5+76,71,56,m.orbit,19)
	var by=H-86
	var mode=m.mode
	if mode!="live":
		btn("speed",str(m.speed)+"×",21,101,75,54,m.speed>1,20)
	if mode=="replay":
		plate(x-221,by,442,61)
		txt("战局回放    /    "+g.chart.name.left(12),x,by+38,22,GOLD,.5)
		return
	var baseX=x-270
	for i in 3:
		var px=baseX+i*181
		var price=int(g.r[Rules.KEYS[5+i]+"price"])
		var can=g.funds[m.side]>=price and g.count(m.side)<g.r.limit
		plate(px,by,168,73,GLASS,Color(GOLD if can else EDGE,.86),13)
		var q=Vector2(px+34,by+37)
		var accent=[CYAN,GOLD,Color("a699ff")][i] if can else EDGE
		draw_circle(q,24,Color(INK,.9))
		draw_arc(q,24,0,TAU,32,accent,1.5,true)
		if i==0:
			poly([q+Vector2(-15,3),q+Vector2(15,3),q+Vector2(9,11),q+Vector2(-9,11)],accent)
			poly([q+Vector2(-11,-1),q+Vector2(4,-15),q+Vector2(4,-1)],PAPER)
		elif i==1:
			for j in [-5,5]: arrow(q.x+5+j,q.y,12,accent)
		else:
			draw_circle(q,10,accent)
			draw_arc(q,16,0,PI*1.45,21,PAPER,2,true)
		txt(NAMES[i],px+72,by+31,22,PAPER if can else MUTE)
		txt(str(price),px+73,by+58,18,GOLD if can else EDGE)
		txt(str(i+1),px+154,by+25,14,EDGE,1.)
		regions.append([Rect2(px,by,168,73),"buy:"+str(i)])
	btn("all","全选   "+str(g.count(m.side)),21,by+7,133,60,false,20)
	btn("box","框选",165,by+7,88,60,m.box_mode,20)
	btn("cancel","取消",W-126,by+7,104,60,false,20)
	if m.selected.size()>0:
		plate(22,by-63,220,51,GLASS,CYAN)
		txt("已选  %d  艘"%m.selected.size(),38,by-30,20,CYAN)
		txt("点选目的地",231,by-30,15,PAPER,1.)
	elif g.tick<210 and m.picked<0:
		var s="点舰种招募" if g.count(m.side)==0 else "选舰后点岛屿"
		plate(22,by-55,222,42,Color(INK,.82),Color(EDGE,.42))
		txt(s,133,by-27,18,PAPER,.5)
	if (B.zoom<12 or absf(B.yaw)>.01) and m.picked<0:
		var base=Vector2(22,179)
		plate(base.x,base.y,146,146,Color(INK,.83),EDGE)
		for f in g.forts:
			var q=base+Vector2(8,8)+Vector2(f.p)*.01
			jewel(q,6 if f.kind=="h" else 4,PALETTE[f.side if f.side>=0 else 2])
		for u in g.units.values():
			draw_circle(base+Vector2(8,8)+Vector2(u.p)*.01,2.2,PALETTE[u.side])
		var center=base+Vector2(8,8)+Vector2(B.focus.x,B.focus.z)*10
		draw_arc(center,13,0,TAU,24,PAPER,1.7,true)
		line(center,center+Vector2.UP.rotated(-B.yaw)*22,PAPER,2.3)
		regions.append([Rect2(base,Vector2(146,146)),"radar"])
	if m.picked>=0:
		var f=g.forts[m.picked]
		var yy=H*.5-129
		regions.append([Rect2(20,yy,246,277 if f.pending and f.side==m.side else 160),"block"])
		plate(20,yy,246,277 if f.pending and f.side==m.side else 160)
		txt("营地" if f.kind=="m" and f.side<0 else LABELS[f.kind],40,yy+40,26,GOLD)
		btn("cancel","×",209,yy+8,46,44,false,23)
		var owner="中立" if f.side<0 else ("我方" if f.side==m.side else "对手")
		txt(owner+"    "+str(maxi(0,f.hp))+" / "+str(f.max),40,yy+78,18,PAPER)
		if f.pending and f.side==m.side:
			for i in 3: btn("build:"+str(i),["突击   /   强攻","均衡   /   稳固","壁垒   /   封锁"][i],37,yy+92+i*59,211,52,i==1,19)
		elif f.side<0:
			txt("驻守 %d 秒占领"%roundi(g.cap_ticks(f)*.1),40,yy+118,18,MUTE)
		else:
			txt("伤害 %d   射程 %.1fm"%[g.r[f.kind+"atk"],g.r[f.kind+"rng"]],40,yy+119,18,MUTE)
	if m.choice.size():
		var q=m.choice.at
		var cx=clampf(q.x-151,25,W-340)
		var cy=clampf(q.y-102,82,H-190)
		plate(cx-10,cy-9,331,80,INK,GOLD)
		btn("choiceFort","据点" if m.selected.is_empty() else "前往",cx,cy,111,60,false,20)
		btn("choiceUnit",NAMES[g.units[m.choice.unit].type],cx+120,cy,118,60,true,20)
		btn("cancel","×",cx+247,cy,61,60)

func panel(title,w,h,back="back"):
	rect(0,0,W,H,Color(INK,.55))
	box=Rect2((W-w)*.5,(H-h)*.5,w,h)
	mx=box.position.x
	my=box.position.y
	plate(mx,my,w,h,Color("09233cf9"),GOLD,26)
	crest(Vector2(mx+56,my+54),30)
	txt(title,mx+107,my+65,32,PAPER)
	line(Vector2(mx+39,my+101),Vector2(mx+w-38,my+101),Color(EDGE,.74))
	if back!="": btn(back,"返回",mx+w-129,my+26,93,54,false,20)

func sheets():
	var m=master
	match m.page:
		"help":
			panel("舰长手册",882,600)
			btn("licenses","制作与许可",mx+541,my+26,158,54,false,18)
			var entries=[
				["胜负","摧毁敌方主港。起点在对角，先抢邻岛拿奖励。"],
				["招募","巡卫均衡，飞鱼抢点，潮炮溅射会伤友军。按 1 / 2 / 3。"],
				["调度","点舰再点目的地；右键可直接下令。双击同类、拖框编队。"],
				["占岛","紧贴边缘驻守；双方分别计时，一方清空则该方归零。"],
				["营地","占领后点建营选型。壁垒阻挡敌舰，友舰在附近自动修理。"],
				["视角","拖海面平移，滚轮缩放，右键拖动旋转；空格复位。"],
				["触屏","双指缩放、扭转、上下拖动调俯仰。点旋转可单指转动。"]]
			for i in entries.size():
				var y=my+154+i*61
				jewel(Vector2(mx+51,y-8),6,GOLD)
				txt(entries[i][0],mx+83,y,22,CYAN)
				txt(entries[i][1],mx+184,y,21,PAPER)
		"licenses":
			panel("制作与许可",1024,650)
			if credits.is_empty():
				var content="TIDEFRONT   /   潮汐战线   ·   3D tower & fleet strategy\nGodot Engine   ·   https://godotengine.org/license/\nNoto CJK (subset)   ·   SIL Open Font License 1.1\n\n"
				content+=FileAccess.get_file_as_string("res://art/engine-licenses.txt")
				content+="\n"+FileAccess.get_file_as_string("res://art/OFL.txt")
				for row in content.split("\n"):
					while row.length()>92:
						credits.append(row.left(92))
						row=row.substr(92)
					credits.append(row)
			for i in 17:
				if m.license_offset+i>=credits.size(): break
				txt(credits[m.license_offset+i],mx+43,my+139+i*24,15,MUTE)
			btn("licenseBack","上一页",mx+43,my+550,188,56,false,19)
			txt("%d / %d"%[floori(m.license_offset/17.)+1,ceili(credits.size()/17.)],W*.5,my+585,21,GOLD,.5)
			btn("licenseNext","下一页",mx+789,my+550,188,56,false,19)
		"pause":
			panel("单机暂停" if m.mode=="solo" else ("回放暂停" if m.mode=="replay" else "联机中 · 对战仍在继续"),602,452,"")
			for i in 4:
				btn(["back","help","mute","leave"][i],["返回战局","舰长手册","开启声音" if m.muted else "关闭声音","离开战局"][i],mx+102,my+126+i*75,396,60,i==0)
		"result":
			var won=g.winner==m.side
			panel("战局终报",704,481,"")
			txt("胜利" if won else "败北",W*.5,my+231,93,GOLD if won else RED,.5,serif)
			txt("%s   /   %02d:%02d   /   %s 胜"%( [g.chart.name.left(10),floori(g.tick/600.),floori(g.tick*.1)%60,m.names[g.winner].left(10)] ),W*.5,my+309,21,MUTE,.5)
			if m.mode=="solo": btn("solo","再次出击",mx+88,my+365,241,68,true)
			btn("leave","返回港口",mx+375 if m.mode=="solo" else mx+232,my+365,240,68,m.mode!="solo")
		"rules":
			panel("沙盘规则",1030,662)
			var top=my+118
			for i in Rules.GROUPS.size():
				btn("group:"+str(i),Rules.GROUPS[i],mx+31,top+51*i,184,45,m.group==i,19)
			var row=0
			for i in m.prefs.specs.size():
				var spec=m.prefs.specs[i]
				if spec[0]!=m.group: continue
				var x=mx+253+381*floori(row/6.)
				var y=top+row%6*72.
				txt(spec[2],x,y+33,18,MUTE)
				btn("dec:"+str(i),"−",x+154,y,52,50,false,21)
				btn("inc:"+str(i),"+",x+291,y,52,50,false,22)
				txt(String.num(m.prefs.values[spec[1]],3),x+249,y+33,18,PAPER,.5)
				row+=1
			if row<=6:
				var q=Vector2(mx+797,my+280)
				for rr in [95,103,115]: draw_arc(q,rr,0,TAU,72,Color(EDGE,.37),1.55,true)
				for i in 48:
					var d=Vector2.UP.rotated(i*TAU/48.+time*.057)
					line(q+d*103,q+d*(123 if i%6==0 else 111),Color(GOLD,.55),1.5)
				crest(q,73)
				txt(Rules.GROUPS[m.group],q.x,q.y+172,26,GOLD,.5)
				txt(["摧毁主港即胜利","范围伤害，夺取可获高额奖励","单体高伤","自动建营的默认类型","封锁敌方航道","","","","","只影响单人模式"][m.group],q.x,q.y+213,18,MUTE,.5)
			btn("reset","恢复默认",mx+252,my+563,199,57)
			btn("back","保存规则",mx+763,my+563,220,57,true)
		"atlas": atlas()
		_: online()
func atlas():
	var m=master
	panel("海图工坊",1030,674)
	var q=Vector2(mx+43,my+124)
	var u=39.
	editor_rect=Rect2(q,Vector2.ONE*u*13)
	draw_rect(editor_rect,Color("145573"))
	for i in 14:
		line(q+Vector2(i*u,0),q+Vector2(i*u,u*13),Color(MUTE,.21))
		line(q+Vector2(0,i*u),q+Vector2(u*13,i*u),Color(MUTE,.21))
	for i in 2:
		var corner=q if i else q+Vector2.ONE*13*u
		var length=1.414*u*(1 if i else -1)
		poly([corner,corner+Vector2(length,0),corner+Vector2(0,length)],PALETTE[i])
	for p in m.chart.points:
		var at=q+Vector2(p[0],p[1])*u
		draw_circle(at,.5*u,INK)
		if p[2]==0: draw_circle(at,.4*u,MUTE)
		else: jewel(at,.41*u,GOLD)
	regions.append([editor_rect,"place"])
	var x=mx+592
	for i in 3: btn("tool:"+str(i),["营地","烽火台","移除"][i],x+i*133,my+209,122,55,m.tool==i,20)
	txt("半格吸附    /    "+str(m.chart.points.size())+"  个据点",x,my+305,19,MUTE)
	btn("default","双潮海峡",x,my+336,187,59,false,20)
	btn("clear","清空海域",x+202,my+336,188,59,false,20)
	btn("save","保存到本机",x,my+417,390,59,false,21)
	btn("publish","发布到大厅",x,my+496,390,59,false,21)
	btn("solo","单人试航",x,my+575,390,59,true,21)

func online():
	var m=master
	match m.page:
		"auth":
			panel("舰长登录",650,510)
			txt(m.status,mx+70,my+153,20,MUTE)
			btn("register","注册",mx+70,my+376,244,66)
			btn("login","登录",mx+337,my+376,244,66,true)
		"profile":
			panel("个人资料    #"+str(m.user.get("id","")),744,493)
			txt("呼号",mx+61,my+167,21,MUTE)
			for i in 6:
				btn("badge:"+str(i),MARKS[i],mx+63+104*i,my+222,93,68,m.badge==i,24)
			btn("logout","退出登录",mx+63,my+354,274,65)
			btn("profileSave","修改资料",mx+377,my+354,302,65,true)
		"host","join":
			panel("创建房间" if m.page=="host" else "加入房间",694,429)
			txt("海图    /    "+(m.chart.name if m.page=="host" else m.room.map).left(18),mx+62,my+156,22,CYAN)
			btn("confirm","创建" if m.page=="host" else "加入",mx+63,my+302,568,64,true)
		"waiting":
			panel("等待对手",676,372,"")
			txt("房间  "+m.wait_id,W*.5,my+166,28,GOLD,.5)
			txt("对手加入后自动开战",W*.5,my+208,20,MUTE,.5)
			btn("leave","撤销房间",mx+174,my+252,326,64)
		"lobby":
			panel("联机大厅",1074,638)
			var x=mx+42
			var top=my+118
			btn("profile",MARKS[int(m.user.badge)]+"    "+m.user.nick.left(9),mx+579,my+26,310,54,false,20)
			for i in 3:
				btn("tab:"+str(i),["公开房间","共享海图","战局回放"][i],x+i*182,top,168,52,m.tab==i,19)
			btn("refresh","刷新",mx+891,top,139,52,false,19)
			var data=m.lists[m.tab]
			if data.size()==0: txt(["还没有房间","还没有发布的海图","还没有完成的战局"][m.tab],W*.5,my+359,24,MUTE,.5)
			for i in range(m.offset,mini(data.size(),m.offset+5)):
				var a=data[i]
				var row=my+214+63*(i-m.offset)
				match m.tab:
					0:
						txt(a.name.left(12),x+13,row,22,PAPER)
						txt(a.map.left(13),x+306,row,20,MUTE)
						txt("需口令" if a.locked else "开放",x+665,row,18,GOLD if a.locked else MUTE)
					1:
						txt(a.name.left(20),x+13,row,22,PAPER)
						txt(str(a.points.size())+"  个据点",x+471,row,20,MUTE)
					2:
						txt(a.names[0].left(11)+"   /   "+a.names[1].left(11),x+13,row,21,PAPER)
						txt("胜者   "+a.names[int(a.winner)].left(9),x+512,row,19,GOLD)
				btn("open:"+str(i),["加入","选用","回看"][m.tab],x+849,row-32,139,48,false,19)
				line(Vector2(x,row+21),Vector2(x+989,row+21),Color(EDGE,.5))
			btn("prev","<",x,my+542,61,56)
			btn("next",">",x+74,my+542,61,56)
			txt("当前  /  "+m.chart.name.left(12),x+176,my+578,18,MUTE)
			btn("solo","单人",x+606,my+542,128,56,false,20)
			btn("host","创建房间",x+750,my+542,240,56,true,20)

func _draw():
	if not master or not master.board.game: return
	W=size.x
	H=size.y
	B=master.board
	g=B.game
	time=B.clock
	ratio=H/B.cam.size
	regions=[]
	if master.page=="menu":
		# Slow rotating lantern ray and sea-glass highlights over the harbour.
		var origin=B.cam.unproject_position(B.pos(g.forts[0].p,1.38)+Vector3(.086,0,.036))
		var theta=time*.93
		var delta=Vector2(cos(theta),sin(theta)*.45)
		draw_polygon(PackedVector2Array([origin,origin+delta.rotated(.136)*490,origin+delta.rotated(-.136)*490]),PackedColorArray([Color(CYAN,.29),Color(CYAN,0),Color(CYAN,0)]))
		for i in 7:
			draw_circle(origin,(7-i)*4.8,Color(CYAN,.042+i*.006))
		draw_circle(origin,5+sin(time*3.),PAPER)
		for i in 3:
			var p=Vector2(fposmod(time*64.+i*46.+293.,W+180)-90,81+sin(time*.74+i)*13.+i*19.)
			for sign_id in [-1,1]:
				var wing=Vector2(sign_id,-.5*sin(time*4.2+i*.69))
				var arc=PackedVector2Array([p,p+Vector2(sign_id*7,-5),p+wing*16.])
				draw_polyline(arc,Color(PAPER,.91),2.3,true)
		for i in 13:
			var q=Vector2(fposmod(time*(17+i)+i*91.,W),H*.78+sin(i*138.+time*.8)*H*.08)
			var k=maxf(0.,sin(i*15.+time*2.7))
			line(q-Vector2(0,7)*k,q+Vector2(0,7)*k,Color(PAPER,k*.71),2)
			line(q-Vector2(4,0)*k,q+Vector2(4,0)*k,Color(PAPER,k*.71),1.6)
		menu()
	elif master.page=="battle": battle()
	else: sheets()
	if master.tip_time>0:
		var span=minf(W-74,maxf(262,font.get_string_size(master.tip,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+72))
		plate((W-span)*.5,H*.168,span,53,INK,GOLD)
		txt(master.tip,W*.5,H*.168+35,21,PAPER,.5)
	if W<H:
		rect(0,0,W,H,Color(INK,.82))
		txt("请横屏指挥舰队",W*.5,H*.5,50,PAPER,.5)

