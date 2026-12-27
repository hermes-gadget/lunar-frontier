extends "res://tests/frontier/launch_bench.gd"
## A real flight set from the existing workshop. Keep one landing bench
## machine of each kind. The yard may keep receiving bulk deliveries.
func apron_to_store()->bool:
	if not await stroll(19,-54) or not await stroll(5,-54):return false
	if not await stroll(5,-40) or not await stroll(0,-36):return false
	return await behind_depot(true)

func load_workstations()->bool:
	if not await yard_order({"item/tanker":1},"105-rocket",["ore","silica","basalt"]):return false
	if not await queue_at(furnace,"106-blank"):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await queue_at(press_id,"107-bellows"):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(10,-11) or not await stroll(18,-12):return false
	var sorter:int=w.works.nearest("separator",origin)
	if not await order_batch(sorter,"argon",1,"108-gas"):return false
	if not await stroll(18,-21):return false
	if not await queue_at(mill,"109-engines"):return false
	var wash:int=w.works.nearest("purifier",origin)
	if not await queue_at(wash,"110-pure"):return false
	if not await pipe_walk(24,-21.5):return false
	var stack:int=w.works.nearest("electrolyser",origin)
	if not await order_batch(stack,"electrolyser",8,"111-electrolysis"):return false
	if not await pipe_walk(18,-21):return false
	machine_report()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	await close_leg(await load_workstations())
