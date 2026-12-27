extends "res://tests/frontier/settler.gd"
## Optional replay from the independent pilot's recorded 449 m Tern trail.
## Use the unchanged checkpoint with three units of ice parked in Kestrel.

func payload(key:String,kg:float,combined:=false)->bool:
	await wait(9)
	var car=w.freight.rover
	var art=car.art
	var gauge=art.gauge
	print("WEIGH ",w.freight.cargo," kg ",gauge.mass_kg," / ",gauge.rated_kg," · ",gauge.product," · ",gauge.state)
	if not verify(is_equal_approx(kg,car.load_kg) and is_equal_approx(kg,w.pilot.mass(w.freight.cargo)),"Suspension follows the hold"):return false
	if not verify(is_equal_approx(kg,gauge.mass_kg) and gauge.rated_kg==w.freight.capacity(),"Three physical scales"):return false
	for i in 3:
		if not verify(gauge.mass_labels[i].text.ends_with(" KG") and is_equal_approx(gauge.mass_labels[i].text.to_float(),kg) and gauge.stock_labels[i].text.ends_with("+")==combined,"Side and tailgate scales agree"):return false
	if key=="":return verify(gauge.bars==0 and not is_instance_valid(art.stowed),"Clear the rack")
	return verify(gauge.product==key and gauge.mixed==combined and gauge.bars>=1 and art.stowed.get_meta("product")==key,"Correct load on the rack")

func review()->bool:
	var id:int=w.freight.vehicle
	if not verify(id>0 and w.freight.cargo=={"ice":3},"Tern pilot cargo save"):return false
	var car=w.freight.rover
	var nearest=car.art.gauge.mass_labels[0]
	for plate in car.art.gauge.mass_labels:
		if plate.global_position.distance_to(w.actor.position)<nearest.global_position.distance_to(w.actor.position):nearest=plate
	if not await walk(surface(nearest.global_position+nearest.global_basis.z*2.8),.37,false):return false
	await face(nearest.global_position)
	if not await payload("ice",33.):return false
	await capture("01-loaded")
	print("RACK ",nearest.global_position," cargo ",w.pilot.cargo," at ",w.actor.position," car ",car.position)
	if not await inspect_station(id):return false
	await tap(KEY_DOWN)
	await capture("02-hold")
	for i in w.book.rows.size():
		if w.book.current().id=="record":break
		await tap(KEY_DOWN)
	var trail:int=w.freight.trail.size()
	if not verify(trail>0 and w.book.current().id=="record","Recorded trail"):return false
	await capture("02-recorder")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="plan" and w.book.context.get("item")=="hauler" and w.freight.trail.size()==trail,"Plan the drive kit without erasing a survey"):return false
	await capture("02-kit")
	await close_pages()
	if not await cargo(id,"ice",1):return false
	if not await payload("ice",22.):return false
	if not await cargo(id,"ice",2):return false
	if not await payload("",0.):return false
	await face(nearest.global_position)
	await capture("03-empty")
	if not await cargo(id,"tube",1,false):return false
	var kg:float=w.net.items.tube.kg
	if not await payload("tube",kg):return false
	await face(nearest.global_position)
	await capture("04-tube")
	if not await cargo(id,"ice",3,false):return false
	if not await payload("ice",33.+kg,true):return false
	await face(nearest.global_position)
	await capture("05-mixed")
	if not await cargo(id,"tube",1):return false
	if not await payload("ice",33.):return false
	if not await reload():return false
	return await payload("ice",33.)

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	verify(await review(),"The cargo manifest reaches physical instruments")
	finish()
