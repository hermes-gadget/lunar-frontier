extends SceneTree
const Network=preload("res://scripts/frontier/industry/network.gd")
const View=preload("res://scripts/frontier/industry/view.gd")
func _init()->void:call_deferred("exercise")

func exercise()->void:
	var net=Network.new()
	var view=View.new()
	root.add_child(view)
	view.setup(net)
	var i:=0
	var by_kind:={}
	for key:String in net.cards:
		i+=1
		by_kind[key]=i
		net.add(i,key,Vector3((i%6)*20.,0.,floori(i/6.)*20.),0.,"ore")
	net.wire(50,"belt",by_kind.digger,by_kind.press)
	net.wire(51,"lift",by_kind.press,by_kind.depot)
	net.wire(52,"pipe",by_kind.tank,by_kind.pump)
	net.wire(53,"power",by_kind.solar,by_kind.digger)
	net.step(10.)
	for mode:String in ["power","belt","pipe","lift",""]:
		view.ports(mode)
		view.refresh(Vector3.ZERO)
		await process_frame
	if net.links.size()!=4 or view.stations.size()!=net.cards.size() or net.links[50].packets.is_empty():
		push_error("Missing view members")
		quit(1)
		return
	view.refresh(Vector3.ONE*2000.)
	assert(view.stations.is_empty())
	view.queue_free()
	await process_frame
	print("Industry view OK")
	quit()
