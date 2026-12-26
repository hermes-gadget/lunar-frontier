extends SceneTree
## Open the final quicksave of each leg, without fallback to a backup.
## The Python runner has already verified their hashes and ordering.
const Archive:=preload("res://scripts/storage/archive.gd")


func _initialize() -> void:
	var paths:=OS.get_cmdline_user_args()
	if paths.size()<2:
		push_error("Use tools/campaign.py --audit with a step folder.")
		quit(1)
		return
	var final:=paths[0]=="final"
	paths.remove_at(0)
	var archive:=Archive.new()
	var last:={}
	for path in paths:
		var record:=archive._decode(path)
		if record.is_empty():
			push_error("Unreadable primary save "+path)
			quit(1)
			return
		var data:Dictionary=record.state
		var yard:Dictionary=data.yard
		var orders:Dictionary=data.orders
		var here:={"elapsed":data.seconds,"shift":yard.clock,"km":data.map.km,
			"phase":yard.phase,"receipts":orders.history.size(),"crew":orders.crew,
			"loads":orders.consignments,"facilities":yard.units.size(),"postflight":orders.post}
		if data.sandbox or data.unlimited:
			push_error("Campaign ran with sandbox options "+path)
			quit(1)
			return
		for key in ["elapsed","shift","km","phase","receipts"]:
			if here[key]<last.get(key,0):
				push_error("Campaign "+key+" regressed at "+path)
				quit(1)
				return
		last=here
		print("RECEIPT ",JSON.stringify(here))
	if final and (last.receipts!=5 or last.crew!=3 or last.loads<1 or not last.postflight):
		push_error("Missing a signed order, crew, hauler delivery or return to free play")
		quit(1)
		return
	print("Audited %d campaign saves."%paths.size())
	quit()
