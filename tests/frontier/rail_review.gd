extends "res://tests/frontier/rail_ride.gd"
## Survey the actual upper and lower approaches to the western mine. These
## tests use an empty sandbox, independent of the real campaign track.
func route(post:int)->bool:
	w.book.open("dispatch",{"id":departure})
	if not await pick("new") or not await pick("goods/"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("via/%d"%post):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	return await pick("target/%d"%arrival)

func name_stop(id:int,value:String)->bool:
	w.book.open("dispatch",{"id":id})
	if not await pick("rename") or not verify(w.book.lettering.active,"Station lettering opens"):return false
	await write_text(value)
	await tap(KEY_ENTER)
	if not verify(w.freight.transit.label(id)==value,"Apply station name to dispatch"):return false
	w.book.close()
	return true

func compare()->bool:
	var p:=at(-2476.,185.)
	var q:=at(134.,60.)
	departure=site("station",p)
	arrival=site("station",q)
	var high:int=site("signal",at(-1280.,145.))
	var low:int=site("signal",at(-1280.,135.))
	if not (departure and arrival and high and low):return false
	if not await route(high):return false
	var book=w.book
	var proposal:Dictionary=book.context.proposal
	print("GRADE ",proposal.error)
	if not verify(book.current().id=="obstacle" and proposal.has("obstruction"),"Overhanging bank needs a cut"):return false
	var bad:Vector3=proposal.obstruction
	var survey:Dictionary=book.context.survey
	verify(survey.fault_metres>1000. and survey.fault_metres<1500.,"Marker chainage on the correct side of the signal")
	await capture("01-cut")
	await pad(JOY_BUTTON_X)
	if not verify(book.visible and book.context.get("stage")=="stops" and book.context.via==[high],"Reconsider without losing signals"):return false
	if not await pick("target/%d"%arrival):return false
	await pad(JOY_BUTTON_A)
	if not verify(not book.visible and w.pilot.pin.get("pos")==bad,"Pin goes to the shoulder, not the nearest stop"):return false
	if not await route(low):return false
	var profile:Dictionary=book.context.survey
	var valid:Dictionary=book.context.proposal
	if not verify(book.current().id=="confirm" and valid.error=="","Select the second alignment"):return false
	verify(valid.blocks.size()==3 and valid.signals.has(low),"Two blocks separated by a signal")
	verify(profile.grade<=14.01 and profile.height<29.01 and is_equal_approx(profile.length,valid.length),"Survey shares the service geometry")
	verify(profile.track.size()==valid.path.size() and profile.surface.size()==valid.path.size(),"One elevation per rail sample")
	verify(profile.track[0].x==0. and is_equal_approx(profile.track[-1].x,1.),"Station bounds")
	print("TRACK ",profile.length,"   slope ",profile.grade,"   span ",profile.height)
	book.interface_scale=1.5
	await capture("02-track")
	await pad(JOY_BUTTON_A)
	var lines:Dictionary=w.freight.transit.lines
	if not verify(lines.size()==1 and lines.values()[0].path==valid.path and not lines.values()[0].has("bed"),"Commission only the confirmed alignment"):return false
	book.close()
	if not await name_stop(departure,"West Quarry Transfer") or not await name_stop(arrival,"Hearth Receiving"):return false
	await tap(KEY_M)
	for i in 3:await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.map.visible and w.map.layer==3,"Controller opens freight atlas"):return false
	if not verify(w.map.rows.front().detail.contains("Both feeds offline") and w.map.rows.front().alarm,"Freight layer distinguishes unpowered endpoints"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	await capture("03-named-service")
	if not verify(w.pilot.pin.get("site")==departure and w.pilot.pin.name=="West Quarry Transfer","Track the named loading platform"):return false
	await pad(JOY_BUTTON_B)
	if not await name_stop(departure,"Crater West"):return false
	return verify(w.pilot.pin.name=="Crater West" and w.freight.transit.label(departure)=="Crater West","Dispatch and pin follow the station rename")

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	if not await compare() and not failures:verify(false,"Survey completed")
	finish()
