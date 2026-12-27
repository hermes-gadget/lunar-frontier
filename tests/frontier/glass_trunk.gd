extends "res://tests/frontier/northern_glass.gd"
## Walk the shoulder back, staying clear of outbound freight.
func long_belts()->bool:
	rig()
	var pit:int=w.works.nearest("digger",GLASS_PIT)
	var high:int=w.works.nearest("junction",HIGH_RELAY)
	var low:int=w.works.nearest("junction",LOW_RELAY)
	if not verify(pit!=miner and high!=low,"Three northern stations"):return false
	if not await span("belt",pit,high,[HIGH_RELAY+SHOULDER],"86-southbound"):return false
	if not await span("belt",high,low,[LOW_RELAY+SHOULDER]):return false
	var path:=[NORTH_GATE,WEST_GATE,yard(Vector3(-13,0,-13)),yard(Vector3(-4,0,-14)),yard(Vector3(-2,0,-10))]
	if not await span("belt",low,store,path,"87-collector"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await long_belts())
