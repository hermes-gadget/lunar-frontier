extends "res://tests/frontier/interface.gd"
## Use a disposable LF_PROFILE. Add --large for 125% controls. All captures
## use the field book and the same pointer/keyboard/controller paths as play.

func _picture(name:String)->void:
	await wait(4)
	await capture(name)
	if not images or not w.book.visible:return
	var b=w.book
	var sheet:=Rect2(Vector2.ZERO,b.span)
	var fit:=true
	for item in b.areas:fit=fit and sheet.encloses(item.rect)
	verify(fit,name+" controls fit the sheet")
	if b.Shortcuts.editor(b) and not b.lettering.active:
		verify(not b.note_count and b.capacity==10,name+" no clipped slots or instructions")
		for i in 10:
			verify(find_box("row/quick/"+str((i+1)%10)).has_area(),name+" visible slot "+str(i))
			verify(find_box("bar/focus/"+str(i)).has_area(),name+" clickable dial "+str(i))

func _click(id:String)->bool:
	if images:return await click(id)
	var b=w.book
	if b.lettering.active:b.lettering._press(b,id)
	else:
		if id.begins_with("row/"):
			for i in b.rows.size():
				if b.rows[i].id==id.substr(4):b.choose(i);break
		b.accept(id)
	await wait(2)
	return true

func _type(text:String)->void:
	for letter in text:
		var e:=InputEventKey.new()
		e.keycode=OS.find_keycode_from_string(letter.to_upper())
		e.physical_keycode=e.keycode
		e.unicode=letter.unicode_at(0)
		e.pressed=true
		event(e)
		await wait()
		key(e.keycode,false)

func _rename()->bool:
	var b=w.book
	var bars=w.pilot.bars
	await pad(JOY_BUTTON_Y)
	if not verify(b.lettering.active,"Controller name entry"):return false
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_Y)
	if not verify(b.lettering.active and b.lettering.warning!="" and bars.names[1]=="Structures","No empty name"):return false
	await _picture("40-required")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await _picture("13-name")
	await pad(JOY_BUTTON_Y)
	if not verify(not b.lettering.active and bars.names[1]=="AB","Save pad letters"):return false
	await tap(KEY_R)
	await _type("field")
	await tap(KEY_ENTER)
	if not verify(b.lettering.active and b.lettering.warning!="","No duplicate name"):return false
	await _picture("41-duplicate")
	await tap(KEY_ESCAPE)
	if not verify(not b.lettering.active and bars.names[1]=="AB","Cancel name draft"):return false
	if not await _click("bar/rename"):return false
	for key in ["char/2","char/0","char/1","edit/save"]:
		if not await _click(key):return false
	if not verify(bars.names[1]=="CAB","Mouse-only rename"):return false
	await tap(KEY_R)
	await _type("West gantry 02")
	await tap(KEY_ENTER)
	return verify(bars.names[1]=="West gantry 02","Name with spaces and numbers")

func _catalogue()->bool:
	var b=w.book
	var pilot=w.pilot
	await tap(KEY_B)
	if not verify(b.page=="build" and b.current().id=="hearth","Open catalogue"):return false
	await tap(KEY_1)
	if not await _click("slot/0"):return false
	if not verify(pilot.hotbar=={1:"hearth",0:"hearth"},"Existing assignment controls"):return false
	await _picture("10-catalogue")
	if not await _click("bar/turn/1"):return false
	if not verify(pilot.bars.active==1 and pilot.hotbar.is_empty(),"New bar starts empty"):return false
	await tap(KEY_BRACKETLEFT)
	if not verify(pilot.bars.active==0 and pilot.hotbar.size()==2,"Previous bar"):return false
	await type_query("deck")
	if not verify(b.current().id=="deck","Search result"):return false
	await pad(JOY_BUTTON_LEFT_STICK)
	if not verify(b.page=="hotbar" and b.current().details.candidate=="deck","Open assignment with stick click"):return false
	await _picture("11-overwrite")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(pilot.bars.active==1 and b.current().details.slot==1,"Keep slot when changing bars"):return false
	await _picture("12-new")
	if not await _rename():return false
	if not await _click("bar/focus/5"):return false
	if not verify(b.current().details.slot==6,"Dial picks number 6"):return false
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="build" and b.query=="deck" and b.current().id=="deck","Return to same search result"):return false
	if not verify(pilot.hotbar=={6:"deck"} and not w.work.tool,"Saving a shortcut does not equip it"):return false
	await tap(KEY_H)
	await tap(KEY_0)
	if not verify(b.page=="build" and pilot.hotbar.get(0)=="deck","Choose numbered slot directly"):return false
	await tap(KEY_ESCAPE)
	await type_query("press")
	if not await _click("bar/edit"):return false
	if not await _click("row/quick/6"):return false
	await _picture("14-replace")
	if not await _click("apply"):return false
	if not verify(b.page=="build" and pilot.hotbar=={6:"press",0:"deck"},"Replace exactly one slot"):return false
	await _picture("15-selected")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	if not verify(not b.visible,"Close catalogue"):return false
	await tap(KEY_6)
	if not verify(w.work.kind=="press","Active numbered shortcut"):return false
	await tap(KEY_Q)
	await tap(KEY_E)
	if not verify(b.page=="tools" and b.tab==1 and b.current().id=="quick/1","Hotbars inside Tool options"):return false
	await tap(KEY_0)
	await _picture("16-projection")
	await pad(JOY_BUTTON_X)
	if not verify(pilot.hotbar=={6:"press",0:"press"} and b.visible,"Save held projection"):return false
	if not await _click("bar/clear"):return false
	if not verify(pilot.hotbar=={6:"press"} and w.work.kind=="press","Clear a slot without losing the projection"):return false
	await pad(JOY_BUTTON_B)
	await tap(KEY_ESCAPE)
	return verify(not b.visible and not w.work.tool,"Stow the tool")

func _manager()->bool:
	var b=w.book
	var pilot=w.pilot
	await tap(KEY_H)
	await wait(3)
	if not verify(b.visible and b.page=="hotbar","Open manager directly from the field"):return false
	if not await _click("bar/select/2"):return false
	if not verify(pilot.bars.active==2,"Select a named bar by mouse"):return false
	await _picture("17-empty")
	await tap(KEY_ENTER)
	if not verify(b.page=="build" and b.context.get("assign_slot")==1 and b.context.return_to_bar,"Pick from the catalogue"):return false
	await type_query("digger")
	await _picture("18-pick")
	await tap(KEY_ENTER)
	if not verify(b.page=="hotbar" and pilot.hotbar=={1:"digger"} and not w.work.tool,"Assign without leaving the editor"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	await type_query("depot")
	await pad(JOY_BUTTON_A)
	if not verify(pilot.hotbar=={1:"digger",2:"depot"} and b.current().id=="quick/2","Assign another slot"):return false
	await _picture("19-stored")
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(pilot.hotbar=={1:"digger"},"Clear from controller"):return false
	await tap(KEY_1)
	await pad(JOY_BUTTON_X)
	await type_query("junction")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	if not verify(b.page=="hotbar" and pilot.hotbar=={1:"digger"},"Cancel replacement"):return false
	await tap(KEY_ENTER)
	if not verify(w.work.kind=="digger" and not b.visible,"Equip saved design"):return false
	await tap(KEY_ESCAPE)
	return true

func _campaign()->bool:
	var b=w.book
	var p=w.pilot
	var cargo:Dictionary=p.cargo.duplicate()
	await tap(KEY_B)
	await type_query("fission")
	for action in ["number","slot/2","H","stick","bar/edit"]:
		match action:
			"number":await tap(KEY_2)
			"H":await tap(KEY_H)
			"stick":await pad(JOY_BUTTON_LEFT_STICK)
			_:
				if not await _click(action):return false
		if not verify(p.hotbar.is_empty() and b.page=="build" and b.message=="That design is locked","Campaign lock via "+action):return false
	await _picture("42-locked")
	await tap(KEY_ESCAPE)
	await tap(KEY_1)
	await tap(KEY_H)
	if not verify(b.current().verb=="Keep assignment" and p.hotbar=={1:"hearth"},"Current shortcut is identified"):return false
	await _picture("43-same")
	await tap(KEY_ENTER)
	await tap(KEY_Q)
	if not verify(b.tabs[b.tab]=="Utilities","Leave the catalogue on Utilities"):return false
	await tap(KEY_H)
	await tap(KEY_2)
	await tap(KEY_ENTER)
	if not verify(b.page=="build" and b.tab==0 and b.current().id=="hearth" and not b.tabs.has("Utilities"),"Picker starts at available designs"):return false
	await _picture("44-picker")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	if not verify(not b.visible and not w.work.tool,"Cancel picker without projecting"):return false
	# Simulate a migrated save which still names retired or locked items.
	p.hotbar[2]="fission"
	p.hotbar[0]="retired"
	await tap(KEY_2)
	await tap(KEY_0)
	if not verify(not w.work.tool and w.visor.headline=="Slot unavailable","No stale shortcut can equip"):return false
	await tap(KEY_H)
	await tap(KEY_0)
	if not verify(b.current().name=="Missing design" and b.current().verb=="Choose design","Retired item is editable"):return false
	await _picture("45-retired")
	await tap(KEY_DELETE)
	await tap(KEY_2)
	if not verify(b.current().verb=="Choose design","Locked item cannot equip from manager"):return false
	await _picture("46-locked-slot")
	await pad(JOY_BUTTON_RIGHT_STICK)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not await _rename():return false
	await tap(KEY_ESCAPE)
	return verify(p.hotbar.is_empty() and p.bars.slots[0]=={1:"hearth"} and p.cargo==cargo and not w.work.tool,"Only intended changes survive")

func exercise()->void:
	await cold()
	seed(48211)
	var campaign:="--campaign" in OS.get_cmdline_user_args()
	if not await fresh(0 if campaign else 2):finish();return
	w=shell.world
	if "--large" in OS.get_cmdline_user_args():
		for ui in [w.book,w.visor,w.wheel]:ui.interface_scale=1.25
	await wait(45)
	if campaign:
		w.survival.select_project("hearth")
		await close_leg(await _campaign(),false)
		return
	if not await _catalogue():finish();return
	if not await _manager():finish();return
	var saved:Dictionary=w.pilot.snapshot()
	if not await reload():finish();return
	var data:Dictionary=w.pilot.snapshot()
	verify(data.hotbar==saved.hotbar and data.hotbars==saved.hotbars and w.pilot.bars.active==2,"Archive restores all names, assignments and active bar")
	verify(w.works.sites.is_empty() and data.cargo==saved.cargo,"No installation or inventory changes")
	finish()
