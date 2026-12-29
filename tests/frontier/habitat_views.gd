extends "res://tests/frontier/site_surveys.gd"
## Controlled sandbox inspection of installed parts and a blueprint.
## LF_UI_SCALE=1.25 and a fresh LF_FRAMES capture the same panel states.
const Study:=preload("res://scripts/frontier/ui/foundation_sheet.gd")
const Section:=preload("res://scripts/frontier/ui/habitat_section.gd")

func _check_layout(name:String,labels:Array)->void:
	var b=w.book
	var frame:=Rect2(Vector2.ZERO,b.span).grow(1.)
	var problems:=[]
	for a in b.areas:
		if not frame.encloses(a.rect):problems.append(a.id)
	for text in b.cap_texts:
		if text.x< -1. or text.x+text.w>frame.end.x or text.y>frame.end.y or text.y<0.:
			problems.append(text.s)
	for label in labels:
		if not b.cap_texts.any(func(t):return t.s==label):problems.append("Missing "+label)
	if b.note_count:problems.append("Unexpected paging")
	verify(not problems,"%s at %s / %.2f  %s"%[name,b.size,b.interface_scale,problems])

func _show(name:String,labels:Array)->void:
	var b=w.book
	b.capturing=true
	var original:Vector2=b.size
	var zoom:float=b.interface_scale
	if not images:
		for resolution:Vector2 in [Vector2(960,540),Vector2(1280,960),Vector2(1920,1080),Vector2(3440,1440)]:
			b.size=resolution
			for scale:float in [1.,1.25]:
				b.interface_scale=scale
				b.cap_texts.clear()
				b.queue_redraw()
				await wait(3)
				_check_layout(name,labels)
		b.size=original
		b.interface_scale=zoom
	b.queue_redraw()
	await wait(4)
	await capture(name)
	if images:_check_layout(name,labels)
	b.capturing=false

func _survey_panels()->void:
	var b=w.book
	at(-26.,-30.)
	foundation.y=snappedf(foundation.y+1.25,.25)
	var parts:=_shell(false)
	var broken:=parts.duplicate(true)
	broken.remove_at(23)
	broken.remove_at(8)
	b.open("tools")
	Study.study(b,"air",broken,[],0)
	var planned:=Section.section(b,"plan")
	verify(planned.gaps.size()==2 and planned.spans.size()==2,"Preview both storeys")
	await _show("10-openings",["Mark openings","Life support"])
	b.close()
	var anchor:int=w.next_id+12
	for part in parts:works._install(part)
	w.actor.position=works.sites[anchor].pos+Vector3.BACK*5.
	b.open("retrofit",{"id":anchor})
	var scan:Dictionary=b.current().details.scan
	verify(scan.volume==2048. and scan.dock==anchor,"Survey this wall for the entrance")
	var refit:=Section.section(b,"refit",anchor,scan)
	verify(refit.hatches.size()==1 and refit.hatches[0].id==anchor,"Draw the proposed docking wall")
	await _show("11-estimate",["Air to fill","8.69 kW","15.09 kW"])
	b.close()

func _live_panels()->void:
	var b=w.book
	var h=w.hab
	at(42.,24.)
	foundation.y=snappedf(foundation.y+1.25,.25)
	var parts:=_shell(true)
	parts[9].kind="pressure_port"
	parts[12].kind="bulkhead"
	for i in parts.size():
		if i not in [8,23]:works._install(parts[i])
	var plant:int=works._install(piece("air_plant",Vector3(2.,0.,2.)))
	h.supply(plant,"cell",3)
	h.tick(.1)
	var leak:Vector3=h.inspect(plant).leak
	b.open("station",{"id":plant})
	if not verify(b.current().id=="hull" and b.current().verb=="Track leak","Atmosphere opens on the breach"):return
	await _show("12-breach",["Open shell","Gaps","Track leak"])
	await tap(KEY_ENTER)
	verify(not b.visible and w.pilot.pin.get("pos")==leak,"Track the real solver position")
	works._install(parts[8])
	works._install(parts[23])
	h.tick(.1)
	b.open("station",{"id":plant})
	if not verify(b.current().id=="hull" and b.current().verb=="","Repaired shell has no stale tracking action"):return
	await _show("13-vacuum",["Vacuum","0%","Locks"])
	verify(h.supply(plant,"air",26)==26,"Supply gas from the test fixture")
	h.tick(24.)
	b.rebuild()
	await _show("14-filling",["Filling","Room pressure"])
	h.tick(60.)
	b.rebuild()
	verify(h.inspect(plant).commissioned,"Observe a working hall")
	await _show("15-breathable",["Breathable","100%","8.69 kW"])
	verify(Section.Recovery.set_hold(h,plant,true,[])=="","Select maintenance recovery")
	h.tick(82.)
	b.rebuild()
	await _show("16-isolated",["Vacuum hold","0%","0.05 kW"])
	b.close()

func _cabin_panel()->void:
	var b=w.book
	var h=w.hab
	at(-64.,37.)
	var home:int=works._install(piece("hearth",Vector3.ZERO,1))
	h.tick(7.)
	h.interact(home,h.entry(home))
	h.tick(1.)
	b.open("station",{"id":home})
	for i in b.rows.size():
		if b.current().id=="hull":break
		await tap(KEY_DOWN)
	if not verify(b.current().id=="hull" and h.state[home].outer>.95,"Inspect a rotated cabin during EVA entry"):return
	await _show("17-lock",["Breathable","100%","Lock 0% / Outer hatch open / Inner hatch closed"])
	h.state[home].charge=0.
	h.tick(.1)
	b.rebuild()
	await _show("18-power",["No power","100%"])
	# Recreate a newly paid cabin without advancing the campaign.
	b.close()
	home=works._install(piece("hearth",Vector3.RIGHT*40.))
	h.set_stage(home,0)
	w.commission.pending[home]=true
	b.open("station",{"id":home})
	await tap(KEY_DOWN)
	verify(b.current().id=="pressure","Pending inspection remains separate from the ramp action")
	await _show("19-pressure-test",["Liner","Regulator","Launch reserve","Backup","Test demand"])
	b.close()
	var room:int=works._install(piece("room",Vector3.RIGHT*24.))
	h.tick(.1)
	b.open("station",{"id":room})
	if not verify(b.current().id=="hull","An isolated living module opens on Atmosphere"):return
	await _show("20-quarters",["No supply","Pipes can’t fill this room. Start opposite Hearth’s ramp."])
	b.close()
	works._install(piece("bunk",Vector3(22.2,0.,1.8)))
	h.tick(.1)
	w.career.housing.survey(h,[])
	b.open("orders")
	b.change_tab(4-b.tab)
	verify(b.rows.any(func(row):return row.id=="design/bunk" and "Match floor heights" in row.description),"Crew diagnoses an isolated berth before recommending another")
	b.close()
	for step in 3:
		b.Manual.article(b,"crew",step)
		verify(b.current().id=="crew" and b.current().details.step==step,"Crew paths opens the requested illustration")
		await _show("21-crew-"+str(step),["Connect","Furnish","Walk through"])
		b.close()

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	var scale:=float(OS.get_environment("LF_UI_SCALE"))
	if scale>0.:w.book.interface_scale=scale
	await _survey_panels()
	await _live_panels()
	await _cabin_panel()
	finish()
