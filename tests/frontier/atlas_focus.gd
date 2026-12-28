extends "res://tests/frontier/field_journal.gd"
## Growing the archive and moving its map must never implicitly take over navigation.

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	chart=w.map
	reader=chart.journal
	w.pilot.pin=pin.duplicate()
	w.pilot.checklist=work_order.duplicate()
	_call("survey_industry")
	_call("survey_water")
	var journal:RefCounted=w.pilot.journal
	var here:Vector3=w.actor.position
	journal.mark(here,"West bend")
	journal.mark(here,"East bend")
	await tap(KEY_M)
	verify(chart._bearing(Vector3(1,0,-1))=="045° NE" and chart._bearing(Vector3.LEFT)=="270° W","Compass bearings")
	verify(chart._bearing(Vector3.UP)=="Above" and chart._bearing(Vector3.ZERO)=="Here","No false north at the destination")
	var start:Vector2=chart.origin
	await tap(KEY_J)
	await tap(KEY_F)
	await write_text("industry  harmonic")
	await tap(KEY_ENTER)
	verify(reader.current().get("key")=="survey_industry","Match words across transcript and title")
	await tap(KEY_X)
	await tap(KEY_Q)
	await pad(JOY_BUTTON_DPAD_DOWN)
	verify(reader.current().key=="1","Choose the older marker")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	verify(reader.current().key=="1","Keep marker selection across tabs")
	w.pilot.pin=journal.markers[1].duplicate()
	verify(reader._tracking(chart,reader.current()) and not reader._tracking(chart,reader.pages[J.MARKERS][0]),"Markers at one point have independent tracking")
	w.pilot.pin=pin.duplicate()
	await tap(KEY_G)
	chart._pan(Vector2(500,300))
	await tap(KEY_ESCAPE)
	verify(chart.origin==chart._xz(here),"Cancel placement restores preview")
	await tap(KEY_ESCAPE)
	verify(chart.origin==start,"Back restores atlas")
	_kept("Browsing")
	await tap(KEY_J)
	await tap(KEY_DOWN)
	var target:Dictionary=reader.current().pin.duplicate()
	chart._pan(Vector2(500,300))
	await tap(KEY_C)
	verify(chart.origin==chart._xz(target.pos),"Refocus the selected search area")
	chart._pan(Vector2(500,300))
	await _button("fit")
	verify(chart.origin==chart._xz(target.pos),"Click Focus returns to the same lead")
	_kept("Focusing lead")
	await pad(JOY_BUTTON_A)
	verify(w.pilot.pin==target and w.pilot.checklist==work_order,"Explicit switch keeps the order")
	await tap(KEY_UP)
	await tap(KEY_ESCAPE)
	verify(chart.origin==chart._xz(target.pos) and w.pilot.pin==target,"Atlas shows the committed lead after previewing another")
	chart.layer=0
	chart.rows=[{"pos":here+Vector3.RIGHT}]
	chart._fit(true)
	verify(chart.origin.distance_to(chart._xz(here))<2.,"New pulse stays local")
	chart._fit()
	verify(chart.area_map.has_point(chart._screen(target.pos)) and chart.area_map.has_point(chart._screen(here)),"Manual Fit includes the pin and the player")
	await tap(KEY_ESCAPE)
	finish()
