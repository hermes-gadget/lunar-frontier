extends "res://tests/frontier/front_panel.gd"
## Two fresh campaigns in one disposable profile. Follow a physical pointer
## across the list to the action and verify the bytes in both manual slots.
## Use --fixed-fps 60 --disable-render-loop -- --keep-window --quality=low.
var m
var profile:=OS.get_environment("LF_PROFILE")

func capture(label:String):
	RenderingServer.render_loop_enabled=images
	await super.capture(label)
	RenderingServer.render_loop_enabled=false

func motion(p:Vector2,frames_to_wait:=2):
	var move:=InputEventMouseMotion.new()
	move.position=p
	move.global_position=p
	move.relative=Vector2(3.,7.)
	move.screen_relative=move.relative
	event(move)
	await wait(frames_to_wait)

func contents(slot:String,suffix:="")->PackedByteArray:
	return FileAccess.get_file_as_bytes(m.archive.path_for(slot)+suffix)

func arrive(site:int)->bool:
	await click("new")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await click("site"+str(site))
	if not verify(m.district==site and m._tabs[m.selected]=="launch","Select district on map"):return false
	await pad(JOY_BUTTON_A)
	if not await settle():return false
	await tap(KEY_E)
	await wait(96)
	return verify(shell.world.district==site and not shell.world.sandbox,"Campaign at selected district")

func save_list():
	await pad(JOY_BUTTON_START)
	await click("save")
	verify(m.page=="save" and paused,"Open manual slots")

func selected(slot:String)->bool:
	return m._tabs[m.selected]==slot and m._entries[m.selected].key==slot

func cross(slot:String,label:String)->Vector2:
	# Travel from the footer up through the rows, inspect one deliberately,
	# then travel back through the same rows and wait on the action itself.
	var start:String=m._tabs[m.selected]
	await motion(target(start,-1,true))
	var i:int=m._tabs.find(slot)
	for row in range(m._tabs.size()-1,i,-1):await motion(target(m._tabs[row]))
	verify(selected(start),"Upward pointer travel preserves "+start)
	await motion(target(slot),21)
	if not verify(selected(slot),"Settled hover previews "+slot):return Vector2.ZERO
	await inspect(label+"a-target")
	var action:=target(slot,-1,true)
	for row in range(i+1,m._tabs.size()):await motion(target(m._tabs[row]))
	await motion(action,21)
	await capture(label+"b-cross")
	verify(selected(slot) and m.hovered==slot,"Travelling to the action preserves "+slot)
	verify(target(slot,-1,true).is_equal_approx(action),"Same visible action at pointer")
	return action

func confirm_target(slot:String,saving:bool,label:String)->bool:
	var id:="save" if saving else "load"
	var yes:bool=m._confirm_type==id and m._arg==slot and m.selected==0
	if not verify(yes,"Safe "+id+" on "+slot):return false
	var victim:Dictionary=m._entries[m._before_dialog]
	verify(victim.key==slot and m.Archive.NAMES[slot] in m.Landing.slot_action(m,victim,saving),"Confirmation names the command target")
	await inspect(label)
	return true

func archives()->bool:
	if not await arrive(1):return false
	var first:int=shell.world.world_seed
	await save_list()
	var at:=await cross("slot2","10")
	press_at(at)
	await wait(3)
	if not verify(not paused and FileAccess.file_exists(m.archive.path_for("slot2")) and not FileAccess.file_exists(m.archive.path_for("slot6")),"Save to 02, never the crossed row 06"):return false
	var original:=contents("slot2")
	var one:Dictionary=m.archive.read("slot2").state
	verify(one.seed==first and one.district==1,"Manual 02 stores the first campaign")
	await pad(JOY_BUTTON_START)
	await click("title")
	await click("yes")
	if not await arrive(4):return false
	var second:int=shell.world.world_seed
	await save_list()
	await click("slot6")
	if not verify(not paused and FileAccess.file_exists(m.archive.path_for("slot6")),"Direct row saves immediately"):return false
	var sixth:=contents("slot6")
	var two:Dictionary=m.archive.read("slot6").state
	verify(two.seed==second and two.district==4 and contents("slot2")==original,"Slot 06 holds a separate campaign")
	await wait(180)
	await save_list()
	at=await cross("slot2","11")
	press_at(at)
	if not await confirm_target("slot2",true,"12-overwrite"):return false
	await pad(JOY_BUTTON_B)
	verify(selected("slot2") and contents("slot2")==original and contents("slot6")==sixth,"Cancel preserves both campaigns")
	# A pending hover must never steal the row after a keyboard or pad step.
	await motion(target("slot5"))
	await pad(JOY_BUTTON_DPAD_DOWN)
	await wait(21)
	verify(selected("slot3"),"Pad cancels a pending preview")
	await motion(target("slot6"))
	await tap(KEY_UP)
	await wait(21)
	verify(selected("slot2"),"Arrow cancels a pending preview")
	await motion(at)
	press_at(at)
	if not await confirm_target("slot2",true,"13-repeat"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	if not verify(not paused,"Confirmed overwrite resumes"):return false
	var replacement:=contents("slot2")
	var saved:Dictionary=m.archive.read("slot2").state
	verify(saved.seed==second and saved.district==4 and saved.seconds>two.seconds+2.,"Updated only the intended checkpoint")
	verify(contents("slot2",".previous")==original and contents("slot6")==sixth,"Original 02 survives as backup and 06 is unchanged")
	await pad(JOY_BUTTON_START)
	await click("load")
	at=await cross("slot2","14")
	press_at(at)
	if not await confirm_target("slot2",false,"15-load"):return false
	await click("cancel")
	verify(selected("slot2") and contents("slot2")==replacement and contents("slot6")==sixth,"Cancel load retains both files")
	await motion(target("slot6"))
	await tap(KEY_DOWN)
	await wait(21)
	verify(selected("slot6"),"Keyboard changes the load target")
	await pad(JOY_BUTTON_A)
	if not await confirm_target("slot6",false,"16-other"):return false
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_DPAD_UP)
	await motion(at)
	press_at(at)
	if not await confirm_target("slot2",false,"17-restore"):return false
	await click("yes")
	if not await settle():return false
	verify(shell.world.world_seed==second and shell.world.district==4 and absf(shell.world.elapsed-saved.seconds)<.5,"Restored Manual 02 clock and seed")
	return verify(contents("slot2")==replacement and contents("slot6")==sixth,"Loading untouched slot files")

func exercise():
	if not images or not profile.begins_with("/tmp/lf-") or FileAccess.file_exists("user://flight-options.json"):
		printerr("Use a graphical display and a fresh LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	await cold()
	m=shell.menu
	if not verify(m.archive.list_slots().is_empty(),"Use an empty profile"):
		finish()
		return
	await click("settings")
	await click("tab:4")
	await click("range",0,false,.998)
	await click("apply")
	verify(not shell.settings.visible and m.interface_scale>1.24,"Large interface applied")
	await archives()
	finish()
