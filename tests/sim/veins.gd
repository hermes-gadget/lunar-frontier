extends "res://tests/sim/yard.gd"
## Find viable footings with the production survey and make a real cut.
func build_near(kind:String,at:Vector3) -> int:
	for radius in [0,8,12,16,20]:
		for i in (1 if radius==0 else 16):
			var p:Vector3=at+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/16.)*radius
			var plan:Dictionary=yard.survey.plan(kind,p,0.,yard.obstacles())
			if not plan.ok:continue
			var placed:=yard.construct(kind,p,0.)
			if placed>0:return placed
	return 0


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks,true,true)
	yard.phase=5
	var nodes:={}
	var all:=[]
	for k:String in Catalog.SEAMS:
		var group:=Catalog.deposits(terrain,k)
		check(group.size()==3,k+" gives three returns")
		for centre in group:
			rocks.refresh(centre)
			var title:=Catalog.outcrop_name(terrain,k,centre)
			for prior:Vector3 in all:check(centre.distance_to(prior)>Catalog.SEAM_RADIUS*2.,"Distinct deposits")
			all.append(centre)
			check(yard.survey.veins(centre)==k,"Correct centre "+title)
			for j in 16:
				var axis:=Vector3.FORWARD.rotated(Vector3.UP,TAU*j/16.)
				check(yard.survey.veins(centre+axis*25.95)==k,"Inside perimeter")
				check(yard.survey.veins(centre+axis*26.05)=="","Outside perimeter")
			var rig:=build_near("digger",centre)
			var bank:=build_near("battery",centre)
			check(rig>0 and bank>0,"Clear foundations for "+title)
			if not rig or not bank:continue
			# Isolate geology from the sun angle with a half-charged test bank.
			yard.units[bank].energy=.47
			check(yard.wire(bank,rig)>0,"Connect a portable bank at "+title)
			check(yard.units[rig].mineral==k,"Miner selects matching material")
			nodes[rig]=k
	yard.tick(85.)
	for rig:int in nodes:
		var u:Dictionary=yard.units[rig]
		check(u.stock.get(nodes[rig],0)>0,"Produce "+nodes[rig]+" at "+str(u.position)+"  "+str(u.duty))
	check(nodes.size()==15,"All scanner returns usable")
	print("Survey cuts ",nodes.size(),"  Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
