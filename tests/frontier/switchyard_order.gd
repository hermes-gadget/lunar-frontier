extends "res://tests/frontier/harrier.gd"
## Build a pair of bulk stations, a train, one local depot, a signal and a
## three-pylon traction supply before the last two tanker orders.
const SWITCHBILL:={"design/station":2,"design/depot":1,"design/signal":1,"design/pylon":3,
	"item/railstock":15,"item/frame":4,"item/cable":8,"item/motor":2,"item/plate":5,"item/wire":56}

func leave_cold_plant()->bool:
	if not await stroll(32,-28) or not await stroll(30,-21):return false
	if not await pipe_walk(24,-21.5) or not await pipe_walk(18,-21):return false
	if not await back_to_air() or not await rest("1"):return false
	if not verify(w.pilot.reserve>2300.,"Start the west line with a full suit"):return false
	return await out_to_work()

func switchyard()->bool:
	rig()
	if not await leave_cold_plant():return false
	if not await yard_order(SWITCHBILL,"117-switchback",["ore","basalt","silica"]):return false
	if not await queue_at(furnace,"118-rail-steel"):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await queue_at(press_id,"119-stamp"):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(10,-11) or not await stroll(18,-12) or not await stroll(18,-21):return false
	if not await queue_at(mill,"120-rolling-stock"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await switchyard())
