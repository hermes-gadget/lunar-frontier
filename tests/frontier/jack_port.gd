extends "res://tests/frontier/settler.gd"
## The pilot saved on foot at a boulder completely between the wheels.
## Only operate on a disposable copy. No setup grants or pose changes.

func free_vehicle()->bool:
	var r=w.freight.rover
	var cargo:Dictionary=w.freight.cargo.duplicate()
	var pack:Dictionary=w.pilot.cargo.duplicate()
	var at:Vector3=r.position
	await wait(125)
	print("JACK ",at,"  ",r.jack_stroke,"  contact ",r.keel_on_rock,"  ",w.ops.keel_rock())
	if not verify(r.jacked and r.high_centered and r.keel_on_rock,"Raised, grounded on a boulder"):return false
	if not await inspect_station(w.freight.vehicle) or not await pick("board"):return false
	for pedal in [KEY_W,KEY_S]:
		key(pedal,true)
		await wait(310)
		key(pedal,false)
		if not verify(at.distance_to(r.position)<.15 and w.detail.contains("Split trapped"),"Report actual full travel after five seconds under power"):return false
	if not verify(w.ops.keel_rock().is_empty(),"Cannot operate cutter from the seat"):return false
	await capture("01-high-centred")
	await tap(KEY_E)
	await wait(92)
	if not verify(not w.freight.riding,"Dismount"):return false
	var rock:Dictionary=w.ops.keel_rock()
	if not verify(not rock.is_empty(),"Underbody contact restored at rest"):return false
	var before:float=w.pilot.charge
	var spoil:float=w.ops.spoil
	if not await inspect_station(w.freight.vehicle) or not await pick("keel"):return false
	if not verify(w.book.visible and w.book.current().verb=="Confirm cut" and is_equal_approx(w.pilot.charge,before),"Connect before paying"):return false
	await capture("02-coupling")
	await pad(JOY_BUTTON_A)
	await wait(240)
	if not verify(not w.book.visible and rock.id in w.geo.snapshot().cleared_rocks,"Cleared supporting stone only after confirmation"):return false
	var volume:=maxf(.01,snappedf(.22*pow(rock.width,3.),.01))
	if not verify(is_equal_approx(w.ops.spoil,spoil+volume) and is_equal_approx(w.pilot.charge,before-rock.cost*.01),"Recover real fill and charge cutter once"):return false
	if not verify(w.ops.keel_rock().is_empty() and not r.high_centered,"Vehicle now wheel supported"):return false
	await capture("03-cleared")
	if not await reload():return false
	r=w.freight.rover
	if not verify(rock.id in w.geo.snapshot().cleared_rocks and is_equal_approx(w.ops.spoil,spoil+volume),"No second claim on reload"):return false
	if not await inspect_station(w.freight.vehicle) or not await pick("board"):return false
	key(KEY_W,true)
	for i in 72:
		await wait(12)
		if r.position.distance_to(at)>15.:break
	key(KEY_W,false)
	await capture("04-driving")
	print("CLEAR  ",r.position.distance_to(at)," m   ",volume," m³ spoil   ",rock.cost,"%")
	return verify(r.position.distance_to(at)>12. and not r.jacked and w.freight.cargo==cargo and w.pilot.cargo==pack,"Drive away with original cargo and pack")

func exercise()->void:
	await cold()
	await tap(KEY_ENTER)
	if await settle():
		w=shell.world
		verify(await free_vehicle(),"Manual 03 overland recovery")
	finish()
