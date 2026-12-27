extends "res://tests/frontier/stone_delivery.gd"
## The autonomous pit is now the source for the vacuum jackets and seals.
const CHILL_LINE:={"design/cold":1,"design/tank":2,"design/radiator":1,"item/tube":3,"item/wire":4}

func order_chiller()->bool:
	rig()
	if not await stroll(6,-10):return false
	for key in ["wire","plate"]:
		var count:int=w.pilot.cargo.get(key,0)
		if count>0 and not await cargo(store,key,count,false):return false
	# Permanent feeders can crowd out intermediate goods. Reserve more
	# room by letting the workshop work down its buffer of raw ore.
	if not await intake("ore",24) or not await intake("ice",24):return false
	if not await yard_order(CHILL_LINE,"59-cold-chain"):return false
	if not await queue_at(furnace,"60-metal"):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await queue_at(press_id,"61-seals"):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(13,-12) or not await stroll(18,-12) or not await stroll(18,-21):return false
	var wash_id:int=w.works.nearest("purifier",origin)
	stack_id=w.works.nearest("electrolyser",origin)
	if not await order_batch(wash_id,"purifier",4):return false
	if not await queue_at(mill,"62-jackets"):return false
	if not await pipe_walk(24,-21.5) or not await order_batch(stack_id,"electrolyser",1):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await order_chiller())
