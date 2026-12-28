extends "res://tests/frontier/rules_panel.gd"
## A real physical press, wired by build_circuit, plus isolated dispatch
## cases. Only the charge and consumables are seeded in the playable run.
const Faults:=preload("res://scripts/frontier/industry/faults.gd")
const Diagnosis:=preload("res://scripts/frontier/ui/machine_check.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")

func _dispatch()->void:
	var net:=Network.new()
	net.add(1,"press",Vector3.ZERO,0.)
	net.add(2,"solar",Vector3.RIGHT*10.,0.)
	net.add(3,"digger",Vector3.LEFT*10.,0.,"ore")
	var press:Dictionary=net.machines[1]
	press.stock.ore=2
	verify(net.wire(21,"power",1,2)=="","Connect press")
	net.step(.5,0.)
	var bus:Dictionary=net.grid.networks[press.bus]
	verify(Faults.supply(net,bus).reason=="Ridge shadow","Temporary shade with adequate peak")
	net.set_pace(1,90)
	net.set_pace(1,100)
	net.step(4.,0.)
	verify(net.faults.failed(press)==0,"Undone before dispatch")
	net.set_pace(1,90)
	net.set_pace(1,75)
	net.step(4.,0.)
	verify(net.faults.failed(press)==1,"One actual dispatch trial for two rapid edits")
	net.set_pace(1,75)
	verify(not net.set_pace(1,17),"Reject impossible fix")
	net.step(10.,0.)
	verify(net.faults.failed(press)==1,"No-op and passive time do not count")
	net.set_pace(1,50)
	net.step(.5,0.)
	verify(net.faults.failed(press)==2 and net.faults.failed(net.machines[3])==0,"Independent same-fault history")
	net.step(.5,1.)
	verify(press.running and net.faults.failed(press)==0,"Powered run clears failures")
	net.consumer(4,Vector3.BACK*12.,8.)
	net.wire(22,"power",4,1)
	net.step(.5,0.)
	verify(Faults.supply(net,net.grid.networks[press.bus]).reason=="Installed power short","Shade cannot explain a structural shortage")
	net.set_pace(1,25)
	net.step(.5,0.)
	verify(net.faults.failed(press)==1,"Recurring failures start over")
	press.tripped=true
	press.heat=93.
	net.step(.5,0.)
	verify(Faults.symptom(press)=="heat" and net.faults.failed(press)==0,"Thermal trip supersedes a shortage")
	verify(net.restore(net.snapshot()),"Ordinary 2.0 save data remains valid")
	net=Network.new()
	net.add(1,"press",Vector3.ZERO,0.)
	net.add(2,"solar",Vector3.RIGHT*10.,0.)
	net.add(3,"digger",Vector3.LEFT*10.,0.,"ore")
	net.wire(21,"power",1,2)
	net.step(.5)
	press=net.machines[1]
	verify(Faults.symptom(press)=="feed","Starvation")
	verify(net.wire(22,"lift",3,1)=="","Feeder connected")
	net.step(.5)
	verify(Faults.Trace.find(net,1,"ore").why=="Source offline" and net.faults.failed(press)==1,"Offline feeder explains unresolved fault")
	press.stock={"ore":2,"frame":press.capacity}
	net.step(.5)
	verify(Faults.symptom(press)=="output" and net.faults.failed(press)==0,"Output hold supersedes starvation")

func _panel()->bool:
	var b=w.book
	var m:Dictionary=w.net.machines[mill_id]
	for bank in banks:w.net.machines[bank].charge=0.
	await wait(50)
	if not await inspect_station(mill_id):return false
	verify(Faults.symptom(m)=="power" and Diagnosis.caption(w,m)=="Diagnose","Offer quiet help on actual power loss")
	var progress:float=m.progress
	await capture("30-local")
	await tap(KEY_P)
	if not verify(b.current().id=="fault" and b.current().name=="Storage only","Keyboard opens local cause"):return false
	await capture("31-check")
	await tap(KEY_ESCAPE)
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(b.current().id=="fault","Pad opens same cause"):return false
	await pad(JOY_BUTTON_B)
	await wait(65)
	verify(w.net.faults.failed(m)==0 and m.progress==progress,"Inspection and time cannot earn a retry or spend the batch")
	await tap(KEY_Q)
	if not await _row("pace"):return false
	for count in [1,2]:
		await pad(JOY_BUTTON_A)
		await wait(36)
		verify(w.net.faults.failed(m)==count,"One failed lower setting per dispatch")
	await tap(KEY_E)
	if not verify(b._face_page() and Diagnosis.caption(w,m)=="Guide me","Two failures unlock optional guidance"):return false
	var previous:int=w.visor.guidance
	w.visor.guidance=0
	verify(Diagnosis.caption(w,m)=="Diagnose","Guidance preference suppresses the offer")
	w.visor.guidance=previous
	await capture("32-offer")
	if images:
		if not await click("review_path"):return false
	else:await tap(KEY_P)
	if not verify(b.current().note=="Guided check" and "Bank" in b.current().description,"Advice selects depleted bank"):return false
	await capture("33-guide")
	await tap(KEY_ENTER)
	if not verify(b.page=="grid","Open ordinary power instrument"):return false
	b.powerinst._cursor=mill_id
	b.child("loads",{"id":b.powerinst._anchor,"table":"timeline"})
	await wait(6)
	if not verify(b.rows.size()>1,"Forecast table"):return false
	for i in b.rows.size():
		if b.rows[i].details.idx==mill_id:b.choose(i)
	var idx:int=b.current().details.idx
	print("Forecast selection ",b.current().id,"  art ",b.view._picture(b,b.current().id))
	verify(idx==mill_id and b.current().id=="forecast_sample/"+str(idx) and b.view._picture(b,b.current().id).is_empty(),"Forecast time cannot impersonate a machine")
	await capture("34-sample")
	await tap(KEY_ENTER)
	verify(b.page=="grid" and b.powerinst._cursor==idx,"Selected sample moves cursor")
	await close_pages()
	w.net.machines[banks[0]].charge=.94
	await wait(40)
	return verify(m.running and m.progress>progress and m.batch=={"ore":2} and Diagnosis.caption(w,m)=="","Paid batch resumes once, help disappears")

func exercise():
	_dispatch()
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	if "--large" in OS.get_cmdline_user_args():w.book.interface_scale=1.25
	await wait(87)
	if not await build_circuit() or not await _panel():verify(false,"Complete fault and recovery sequence")
	finish()
