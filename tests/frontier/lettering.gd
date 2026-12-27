extends "res://tests/frontier/interface.gd"
## Controlled sandbox platform. Input events edit all labels and drive
## search, cancellation and the library. The save goes through F5 and F9.
var sign_id:=0

func write_text(value:String)->void:
	for letter in value:
		var e:=InputEventKey.new()
		e.keycode=OS.find_keycode_from_string(letter)
		e.physical_keycode=e.keycode
		e.unicode=letter.unicode_at(0)
		e.pressed=true
		event(e)
		await wait()
		key(e.keycode,false)
	await wait(2)

func labels()->bool:
	var deck:Dictionary=w.works.snap("deck",Vector3(0.,0.,-21.),0,false,0)
	var sign:Dictionary={"kind":"sign","pos":deck.pos+Vector3(0.,0.,-1.),"yaw":2,"color":0}
	sign_id=w.next_id+1
	var reason:String=w.works.place([deck,sign])
	if not verify(reason=="","Sandbox sign fixture "+reason):return false
	w.actor.warp(deck.pos+Vector3(0.,.1,2.),0.,0.)
	await wait(25)
	await face(sign.pos+Vector3.UP*1.23)
	await wait(14)
	await tap(KEY_E)
	if not verify(w.book.page=="station" and w.book.subject()==sign_id and w.book.current().id=="rename","Inspect physical sign"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.book.lettering.active,"Open sign lettering"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.book.lettering.draft=="BL","Type via D-pad"):return false
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_DPAD_LEFT)
	await pad(JOY_BUTTON_A)
	await capture("sign-keyboard")
	if not verify(w.book.lettering.draft=="BA" and w.works.site_name(sign_id)=="FIELD WORKS","Draft isolated"):return false
	await pad(JOY_BUTTON_B)
	if not verify(not w.book.lettering.active and w.works.site_name(sign_id)=="FIELD WORKS","Cancel leaves site intact"):return false
	await tap(KEY_ENTER)
	await write_text("ICE  07")
	await tap(KEY_LEFT)
	await tap(KEY_LEFT)
	await tap(KEY_BACKSPACE)
	await tap(KEY_ENTER)
	if not verify(w.works.site_name(sign_id)=="ICE 07" and w.hab.pieces[sign_id].label=="ICE 07","Keyboard cursor and submit"):return false
	await tap(KEY_DOWN)
	await tap(KEY_X)
	verify(w.hab.pieces[sign_id].color==6,"Reverse accent wraps")
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	verify(w.hab.pieces[sign_id].color==1,"Change accent")
	await tap(KEY_ESCAPE)
	await wait(25)
	await capture("sign-installed")
	if not verify(w.prompt.contains("ICE 07"),"Sign and hover label agree"):return false
	var signs:Array=w.hab_view.models[sign_id].find_children("*","Label3D",true,false)
	verify(signs.size()==1 and signs[0].text=="ICE 07","Physical label updated")
	verify(w.works.record([sign_id-1,sign_id])=="" and w.works.templates[0].parts[1].label=="ICE 07","Snapshot colour and sign")
	await tap(KEY_B)
	await pad(JOY_BUTTON_Y)
	if not verify(w.book.lettering.active,"Open controller search"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_Y)
	if not verify(not w.book.lettering.active and w.book.query=="L" and not w.book.rows.is_empty(),"Apply controller search"):return false
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await tap(KEY_TAB)
	if not await pick("blueprints"):return verify(false,"Find library")
	await tap(KEY_DOWN)
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="template","Manage design"):return false
	await tap(KEY_ENTER)
	await write_text("North gate")
	await wait(4)
	await capture("library-name")
	if not await click("char/27"):return false
	if not await click("char/31"):return false
	if not await click("edit/save"):return false
	if not verify(w.works.templates[0].name=="North gate-2","Pointer lettering"):return false
	await tap(KEY_ESCAPE)
	await capture("library")
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(w.book.page=="plan" and w.book.context.get("template")==0,"Open design bill on controller"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.checklist.get("n")==2,"Pin a multi-copy order"):return false
	await pad(JOY_BUTTON_B)
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	if not await reload():return false
	verify(w.works.site_name(sign_id)=="ICE 07" and w.hab.pieces[sign_id].label=="ICE 07","Label persists through F9")
	verify(w.works.templates[0].name=="North gate-2" and w.hab.pieces[sign_id].color==1,"Design and accent restored")
	await tap(KEY_TAB)
	if not await pick("blueprints"):return false
	await tap(KEY_DOWN)
	await pad(JOY_BUTTON_X)
	await tap(KEY_UP)
	if not verify(w.book.current().id=="erase","Remove selected design"):return false
	await tap(KEY_ENTER)
	if not verify(w.works.templates.size()==1,"Remove requires confirmation"):return false
	await tap(KEY_ENTER)
	return verify(w.works.templates.is_empty() and w.works.sites.size()==2 and w.pilot.checklist.is_empty(),"Removal keeps installed structures and stops tracking")

func exercise():
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		if not await labels():
			print("LETTERING  ",w.book.page,"  ",w.book.current(),"  ",w.prompt,"  ",w.book.lettering.draft)
			await capture("failure")
			if not failures:verify(false,"Label replay")
	finish()
