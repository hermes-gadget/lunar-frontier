extends SceneTree
## Verify input reached the exported game through its ordinary player save.

func _initialize() -> void:
	var saves:=preload("res://scripts/storage/archive.gd").new()
	var quick:=saves.read("quick")
	var auto:=saves.read("auto1")
	if quick.is_empty() or auto.is_empty():
		push_error("Missing or corrupt campaign save from the packaged game")
		quit(1)
		return
	if quick.state.sandbox or not quick.state.arrival.visited or not auto.state.arrival.visited:
		push_error("The packaged game did not reach the surface")
		quit(1)
		return
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		push_error("Expected the first exit save")
		quit(2)
		return
	var before:=saves._decode(args[0])
	if before.is_empty() or not before.state.arrival.visited or quick.state.seconds<=before.state.seconds \
			or quick.state.actor.p.distance_to(before.state.actor.p)>1.:
		push_error("The new process did not restore the same campaign on the surface")
		quit(1)
		return
	print("Resumed after process exit at ",before.state.actor.p,". Time ",before.state.seconds)
	print("Native Linux. Quick and automatic saves verified after EVA at ",quick.state.actor.p,". Time ",quick.state.seconds)
	quit()
