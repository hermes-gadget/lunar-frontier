extends "res://tests/frontier/settler.gd"
## Pilot's industrial district, manual slot 02 before the first cold run.
func exercise()->void:
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	await wait(80)
	var id:int=w.works.nearest("cold",w.actor.position)
	if not verify(id and w.career.era==6,"Arrival at the pilot's cryoplant"):finish();return
	var state:Dictionary=w.net.cold_reading(w.net.machines[id])
	var sun:Dictionary=w.daylight.forecast(w,id)
	print("TRIAL   ",state,"   ",w.daylight.explain(w,id))
	verify(state.reason=="Ridge shadow" and w.career.industrial.reason==state.reason,"Operational and campaign readings agree")
	verify(sun.lit==0 and sun.panels==23 and sun.stable>sun.first and sun.first>0.,"Brief and sustained illumination have different start times")
	if not await inspect_station(id):finish();return
	var card:Dictionary=w.book.current()
	verify(card.id=="config" and card.description.contains("Sustained Sun in") and not card.description.contains("Add 75."),"Wait for the Sun, no additional generators required")
	await capture("01-trial")
	finish()
