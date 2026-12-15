extends SceneTree

const Port=preload("res://art/dockyard.gd")
const Vessels=preload("res://art/cutters.gd")
const Coast=preload("res://art/shoreline.gd")
const Surfaces=preload("res://art/detail_mesh.gd")

var failures=0

func _initialize():
	report.call_deferred()

func probe(mesh:ArrayMesh,id:String,limit:int,batches:int,height_limit:float):
	var tris=0
	for i in mesh.get_surface_count():
		var a=mesh.surface_get_arrays(i)
		if a[Mesh.ARRAY_VERTEX].size()!=a[Mesh.ARRAY_NORMAL].size():
			failures+=1
			push_error(id+" is missing lighting normals")
		tris+=a[Mesh.ARRAY_VERTEX].size()/3
	var bounds=mesh.get_aabb().size
	print(id,"   ",tris," tris/",mesh.get_surface_count()," material batches   ",bounds)
	if tris<1 or tris>limit or mesh.get_surface_count()>batches or bounds.y>height_limit:
		failures+=1
		push_error(id+" exceeds its render budget")

func report():
	var dock=Port.new()
	var cutters=Vessels.new()
	var shore=Coast.new()
	for team in [0,1]:
		for close in [false,true]:
			var suffix=str(team)+"/"+("near" if close else "far")
			probe(dock.port(team,close),"principal port "+suffix,18000 if close else 6750,12,2.05)
			for ship in [0,1,2]:
				probe(cutters.vessel(ship,team,close),"ship "+str(ship)+"/"+suffix,6500 if close else 550,10,.61)
	for close in [false,true]:
		for kind in ["m","a","d","b"]:
			probe(dock.outpost(kind,0,close),"post "+kind+"/"+str(close),3700 if close else 2350,10,1.20)
		probe(dock.outpost("m",-1,close),"neutral camp/"+str(close),5500 if close else 2900,10,1.20)
		probe(shore.terrain(close),"shore/"+str(close),19000 if close else 4900,6,3.60)
	probe(shore.marks(),"boundary marks",3500,5,.30)
	quit(0 if failures==0 else 1)
