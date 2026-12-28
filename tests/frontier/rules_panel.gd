extends "res://tests/frontier/field_drawings.gd"
## A live console, first held above a reserve, then resumed from storage.
## Only the two battery charges, process queue and feedstock are seeded.
const ControlsPlate:=preload("res://scripts/frontier/ui/load_control.gd")
var mill_id:=0
var banks:Array[int]=[]

func build_circuit()->bool:
	await look(-.85,-.252)
	if not await catalogue("press"):return false
	await wait(16)
	if not await commit_projection("press"):return false
	mill_id=last_id
	var pos:Vector3=w.works.sites[mill_id].pos
	for delta in [Vector3(9,0,0),Vector3(0,0,-9)]:
		var uid:int=w.next_id
		var piece:Dictionary=w.works.snap("battery",surface(pos+delta),0,false,0)
		var err:String=w.works.place([piece])
		if not verify(err=="","Install bank "+err):return false
		banks.append(uid)
		err=w.works.connect_line({"kind":"power","a":uid,"b":mill_id,"via":[],"filter":"","tier":1})
		if not verify(err=="","Link bank "+err):return false
	var mill:Dictionary=w.net.machines[mill_id]
	if not verify(w.net.enqueue(mill_id,"press",1,8)=="","Order one frame"):return false
	mill.stock.ore=2
	w.net.machines[banks[0]].charge=.94
	w.net.machines[banks[1]].charge=.12
	await wait(80)
	if not verify(mill.running and mill.progress>0. and mill.batch=={"ore":2},"Working press"):return false
	var share:=ControlsPlate.ledger(w,mill,50)
	print("BANKS   ",share,"  ",mill.progress)
	verify(share.banks==2 and share.stored<1.4 and share.free>.22 and share.free<.24,"Only the first bank can supply above half")
	return true

func choose()->bool:
	if not await target(mill_id):return false
	var b=w.book
	var m:Dictionary=w.net.machines[mill_id]
	await pad(JOY_BUTTON_X)
	if not verify(b.visible and b.page=="station","Inspect a running press"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(b.tab==2 and b.current().id=="toggle","Service tab"):return false
	await capture("10-contact")
	if not await _row("rules"):return false
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="rules" and b.current().id=="floor/0","Normal by default"):return false
	if not await _row("floor/75"):return false
	await _sheet("11-preview")
	verify(not m.has("power_floor"),"Preview leaves policy unchanged")
	await pad(JOY_BUTTON_A)
	await wait(60)
	if not verify(m.get("hold_reason")=="reserve" and not m.running and m.power_floor==75,"Automatic pause"):return false
	var margin:=ControlsPlate.ledger(w,m,75)
	verify(margin.threshold==80 and ControlsPlate.ledger(w,m,50).threshold==50,"A paused drive shows restart headroom only on the active rule")
	var held:float=m.progress
	await capture("12-reserve")
	if not await _row("heat"):return false
	await _sheet("13-guard")
	await pad(JOY_BUTTON_A)
	await wait(43)
	verify(m.heat_watch and m.hold_reason=="reserve","Keep both controls active")
	if not await _row("forecast"):return false
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="grid" and w.net.machines[int(b.current().id)].bus==m.bus,"Forecast follows the active circuit"):return false
	await capture("14-outlook")
	verify("HELD" in b.current().readout,"Held drive is distinct from a deficit")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="loads","Grid equipment"):return false
	if not await _row(str(mill_id)):return false
	await capture("15-load")
	verify("Automatic pause" in b.current().description,"Explain intended standby")
	await close_pages()
	if not await inspect_station(mill_id):return false
	verify(b.current().readout=="HELD","Operation status")
	await capture("16-held")
	for i in 7:await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(b.context.get("face_focus")==7 and b.context.get("face_zone")==2,"Reach the output tray's Transfer control"):return false
	var face:=preload("res://scripts/frontier/ui/press_face.gd").new()
	var tray:Dictionary=face._blocks(w,m,w.net.recipes[m.recipe],w.net.drive_estimate(m))[2]
	verify("2 reserved" in str(tray.lines),"Two ore slots reserved")
	await capture("17-escrow")
	await close_pages()
	if not await reload():return false
	m=w.net.machines[mill_id]
	verify(m.progress==held and m.batch=={"ore":2} and m.heat_watch and m.power_floor==75,"Restore a reserved batch")
	return true

func resume_drive()->bool:
	if not await inspect_station(mill_id):return false
	var b=w.book
	var m:Dictionary=w.net.machines[mill_id]
	if not await pick("rules"):return false
	if images:
		await wait(6)
		if not await click("row/floor/50") or not await click("apply"):return false
	else:
		if not await pick("floor/50"):return false
	await wait(56)
	if not verify(m.powered and m.power_floor==50 and m.running,"Draw above the first bank's floor"):return false
	await capture("18-resumed")
	if not await pick("floor/100"):return false
	await wait(40)
	verify(m.hold_reason=="surplus" and not m.powered,"Surplus mode uses no bank")
	await capture("19-wait")
	if not await pick("floor/0"):return false
	if not await pick("heat"):return false
	await close_pages()
	verify(not m.has("power_floor") and not m.has("heat_watch"),"Manual supply restored")
	await wait(1140)
	verify(m.stock=={"frame":1} and m.jobs.is_empty() and m.batch.is_empty(),"No duplication across policy and save boundaries")
	if not await inspect_station(mill_id):return false
	await capture("20-arrival")
	return true

func exercise():
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	if "--large" in OS.get_cmdline_user_args():w.book.interface_scale=1.25
	await wait(87)
	if not await build_circuit() or not await choose() or not await resume_drive():
		verify(false,"Complete protection and restart sequence")
	finish()
