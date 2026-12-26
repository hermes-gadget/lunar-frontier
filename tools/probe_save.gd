extends SceneTree
## Verify input reached the exported game through its ordinary player save.

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var departure:=args.size()==2 and args[1]=="--departure"
	var depot:=args.size()==2 and args[1]=="--depot"
	if args.size()!=1 and not departure and not depot:
		push_error("Expected the first exit save")
		quit(2)
		return
	var saves:=preload("res://scripts/storage/archive.gd").new()
	var quick:=saves.read("quick")
	var auto:=saves.read("auto1")
	if quick.is_empty() or (not depot and auto.is_empty()):
		push_error("Missing or corrupt campaign save from the packaged game")
		quit(1)
		return
	if quick.state.sandbox or not quick.state.arrival.visited or (not depot and not auto.state.arrival.visited):
		push_error("The packaged game did not reach the surface")
		quit(1)
		return
	var before:=saves._decode(args[0])
	if before.is_empty() or not before.state.arrival.visited or quick.state.seconds<=before.state.seconds \
			or quick.state.actor.p.distance_to(before.state.actor.p)>1.:
		push_error("The new process did not restore the same campaign on the surface")
		quit(1)
		return
	print("Resumed after process exit at ",before.state.actor.p,". Time ",before.state.seconds)
	if depot:
		var delivered:=saves._decode(args[0].get_base_dir().path_join("delivered.lfc"))
		if delivered.is_empty() or before.state.seconds<=delivered.state.seconds:
			push_error("Missing original delivery or the first visit never advanced")
			quit(1)
			return
		var original:Dictionary=delivered.state
		for data:Dictionary in [original,before.state,quick.state]:
			if data.sandbox or data.unlimited or data.orders.post or not data.yard.truck.is_empty() \
					or data.orders.history!=original.orders.history or data.orders.crew!=original.orders.crew \
					or data.yard.units.size()!=original.yard.units.size() or data.map.km!=original.map.km \
					or data.actor.p.distance_to(original.actor.p)>1.:
				push_error("The original delivery, settlement or position changed on restart")
				quit(1)
				return
		print("Native Linux. Unloaded Kestrel, ",original.orders.history.size()," receipts, ",
			original.orders.crew," residents and ",original.yard.units.size()," installations restored.")
	elif departure:
		var returned:=saves.read("auto2")
		if returned.is_empty() or auto.state.orders.post or auto.state.orders.history.size()!=4:
			push_error("Expected the automatic saves on each side of the flight")
			quit(1)
			return
		var ready:Dictionary=auto.state
		if returned.state.yard.clock-ready.yard.clock<105.:
			push_error("The flight did not run for its full duration")
			quit(1)
			return
		for data:Dictionary in [returned.state,before.state,quick.state]:
			if data.sandbox or data.unlimited or not data.orders.post or data.orders.crew!=3 \
					or data.orders.history.size()!=5 or data.orders.history.slice(0,4)!=ready.orders.history \
					or data.orders.history[4].goods!=ready.orders.delivered \
					or data.yard.units.size()!=ready.yard.units.size() or data.map.km!=ready.map.km:
				push_error("Departure lost the original colony, crew or flight receipts")
				quit(1)
				return
		print("Native Linux. Full flight, 5 receipts, 3 residents, ",ready.yard.units.size(),
			" installations. Free play restored after process exit.")
	else:
		print("Native Linux. Quick and automatic saves verified after EVA at ",quick.state.actor.p,". Time ",quick.state.seconds)
	quit()
