extends SceneTree
const Network=preload("res://scripts/frontier/industry/network.gd")
const View=preload("res://scripts/frontier/industry/view.gd")
func _init()->void:call_deferred("exercise")

func check_feeds(view:Node)->void:
	var n=Network.new()
	var sites:={}
	var origin:=Vector3(3.5,24,-3.)
	var id:=0
	for kind in ["hearth","station","terminal","air_plant","hopper","pad","telemetry","assembly_hall"]:
		id+=1
		var size:Vector3={"pad":Vector3(26,15.46,26),"hopper":Vector3(8,3,8),
			"air_plant":Vector3(2,2.4,1)}.get(kind,Vector3(8,4,12))
		sites[id]={"kind":kind,"yaw":1}
		n.consumer(id,origin,2.,0,size,sites[id])
		var socket:Vector3=n.port(id,"power",true)
		var machine:Dictionary=n.machines[id]
		if kind in ["pad","hopper","assembly_hall","telemetry"]:
			assert(absf(socket.x-origin.x)>2. and absf(socket.z-origin.z)>2.)
			assert(socket.x<origin.x)
		else:
			assert(view.tools.mounting_height(machine)>=2.)
			assert(view.tools.mounting_height(machine)<socket.y-origin.y-.45)
		n.consumer(id,origin,.2,0,size)
		assert(n.port(id,"power",false)==socket)
	var saved:Dictionary=n.snapshot()
	for m in saved.machines.values():
		# Legacy consumer saves predate both mounting metadata and
		# dedicated Hearth reservoirs. Today's .life requires a Hearth.
		m.erase("site_kind")
		m.erase("life")
		m.yaw=0.
	var restored=Network.new()
	assert(restored.restore(saved,sites))
	for key in sites:
		assert(restored.port(key,"power",true)==n.port(key,"power",true))
		assert(restored.machines[key].site_kind==sites[key].kind)
		assert(restored.machines[key].has("life")==(sites[key].kind=="hearth"))

func exercise()->void:
	var net=Network.new()
	var view=View.new()
	root.add_child(view)
	check_feeds(view)
	view.setup(net)
	var i:=0
	var by_kind:={}
	for key:String in net.cards:
		i+=1
		by_kind[key]=i
		var ore:="frost" if key=="oxy_station" else "ore"
		assert(net.add(i,key,Vector3((i%6)*20.,0.,floori(i/6.)*20.),0.,ore),"Failed to create "+key)
	# Machines and lines share one ID space. Reserve IDs after every installed card.
	var belt_id:=i+1
	for connection in [["belt","digger","press"],["lift","press","depot"],
			["pipe","tank","pump"],["power","solar","digger"]]:
		i+=1
		var error:String=net.wire(i,connection[0],by_kind[connection[1]],by_kind[connection[2]])
		if error!="":
			push_error("Cannot wire %s %d: %s"%[connection[0],i,error])
			quit(1)
			return
	net.step(10.)
	for mode:String in ["power","belt","pipe","lift",""]:
		view.ports(mode)
		view.refresh(Vector3.ZERO)
		await process_frame
	if net.links.size()!=4 or view.stations.size()!=net.cards.size() or net.links[belt_id].packets.is_empty():
		push_error("Missing view members")
		quit(1)
		return
	view.refresh(Vector3.ONE*2000.)
	assert(view.stations.is_empty())
	view.queue_free()
	await process_frame
	print("Industry view OK")
	quit()
