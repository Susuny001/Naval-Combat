extends RefCounted

# Configuration in metres / seconds. The simulation converts to mm and ticks.
const GROUPS=["主港","烽火台","突击营","均衡营","壁垒营","巡卫","飞鱼","潮炮","占领与经济","对手"]
const KEYS=["h","b","a","m","d","u","s","c"]
const DEFAULT_MAP={"name":"双潮海峡","points":[[10.5,10.5,0],[8.5,8.5,0],[6.5,6.5,0],[4.5,4.5,0],[2.5,2.5,0],[1.5,7.5,1],[7.5,1.5,1],[5.5,11.5,1],[11.5,5.5,1]]}
var specs=[]
var values={}

func prop(group,key,label,initial,step,lo,hi):
	specs.append([group,key,label,initial,step,lo,hi])
	values[key]=initial

func _init(overrides={}):
	for i in 5:
		var k=KEYS[i]
		prop(i,k+"hp","耐久",[9500,4200,2400,3900,4900][i],500,500,100000)
		prop(i,k+"atk","伤害",[85,28,82,48,0][i],5,0,500)
		prop(i,k+"rng","射程 (m)",[1.4,2.0,2.0,2.0,0.0][i],0.1,0,5)
		prop(i,k+"cd","攻击间隔 (s)",1.0,0.1,0.2,10)
		if i>1:
			prop(i,k+"wall","封锁半径 (m)",1.55 if i==4 else 0.0,0.1,0,2.5)
		else:
			prop(i,k+"size","直角边 (m)" if i==0 else "半径 (m)",1.414 if i==0 else 0.55,0.05,1.0 if i==0 else 0.3,1.8 if i==0 else 0.7)
			prop(i,k+"cap","攻占时间 (s)",0 if i==0 else 16,2,0 if i==0 else 2,120)
	for i in 3:
		var k=KEYS[i+5]
		prop(i+5,k+"price","造价",[5000,5000,8000][i],500,500,50000)
		prop(i+5,k+"speed","航速 (m/s)",[0.42,1,0.32][i],0.05,0.1,1.5)
		prop(i+5,k+"hp","初始生命",[1000,380,1600][i],100,100,8000)
		prop(i+5,k+"max","生命上限",[1000,380,1600][i],100,100,8000)
		prop(i+5,k+"atk","伤害",[60,32,150][i],5,5,1000)
		prop(i+5,k+"rng","射程 (m)",[2.0,1.25,2.3][i],0.1,0.5,5)
		prop(i+5,k+"cd","攻击间隔 (s)",[1.0,0.7,2][i],0.1,0.2,10)
		prop(i+5,k+"size","舰宽 (m)",[0.24,0.18,0.28][i],0.02,0.1,0.4)
	prop(7,"blast","溅射半径 (m)",0.75,0.05,0.1,2)
	prop(7,"shell","弹道速度 (m/s)",3,0.2,1,10)
	prop(8,"radius","营地半径 (m)",0.5,0.05,0.3,0.7)
	prop(8,"capture","夺营时间 (s)",12,1,2,120)
	prop(8,"limit","舰队上限",24,1,5,40)
	prop(8,"start","起始金币",50000,1000,10000,100000)
	prop(8,"income","补给金币",12000,1000,1000,50000)
	prop(8,"period","补给间隔 (s)",30,2,5,120)
	prop(8,"camp","夺营奖励",10000,1000,0,50000)
	prop(8,"beacon","烽火奖励",30000,1000,0,50000)
	prop(8,"tax","据点每期产金",2000,500,0,10000)
	prop(8,"repair","友港修理 / s",32,4,0,100)
	prop(8,"decide","自动建营 (s)",12,1,3,30)
	prop(9,"buy","招募间隔 (s)",3,0.5,1,12)
	prop(9,"scouts","夺营兵力",2,1,1,8)
	prop(9,"assault","进攻兵力",5,1,1,15)
	prop(9,"guard","守备比例 (%)",20,5,0,60)
	prop(9,"react","决策间隔 (s)",4,1,1,12)
	prop(9,"delay","主动进攻 (s)",60,10,10,200)
	prop(8,"formation","编队间隔 (m)",0.35,0.05,0.2,1)
	prop(8,"repair_dist","修理范围 (m)",1.34,0.1,0.6,3)
	for p in specs:
		if overrides.has(p[1]) and (overrides[p[1]] is int or overrides[p[1]] is float):
			values[p[1]]=clampf(float(overrides[p[1]]),p[5],p[6])

static func valid_point(points,x,z):
	if min(x,z)<1 or max(x,z)>12 or x+z<3 or x+z>23:
		return false
	for p in points:
		if Vector2(p[0]-x,p[1]-z).length_squared()<2.25:
			return false
	return true
