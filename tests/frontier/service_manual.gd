extends "res://tests/frontier/console_matrix.gd"
## Exercise the illustrated pages and their live contextual shortcuts.
## No stored colony is needed. The geometry is a disposable sandbox rig.
const Guide:=preload("res://scripts/frontier/ui/manual/field_manual.gd")
var lab_home:int
var drive:int

func review(id:String,index:int,save_image:bool):
	var b=w.book
	b.open("desk")
	Guide.article(b,id,index)
	await wait(3)
	var entry:Dictionary=b.current()
	if not verify(entry.get("id")==id and entry.details.step==index,"Reach %s · %d"%[id,index]):
		b.close()
		return
	var label:="guide-%s-%d%s"%[id,index,suffix]
	var report:Dictionary=await sample_panel(label)
	verify(report.surface=="book" and report.targets_offscreen==0 and report.texts_past_right==0,"On-page controls and text · "+label)
	verify(not b.note_count,"Read instructions without paging · "+label)
	for key in ["apply","aux","back"]:
		verify(b.areas.any(func(a):return a.id==key),"Reach "+key+" · "+label)
	if save_image:await capture(label)
	var dest:Dictionary=entry.details.destination
	await pad(JOY_BUTTON_X)
	if verify(b.page==dest.page,"Open the illustrated destination · "+label):
		if dest.tab:verify(b.tabs[b.tab]==dest.tab,"Show "+dest.tab+" · "+label)
		if dest.key:verify(b.current().get("id")==dest.key,"Select "+dest.key+" · "+label)
		match id:
			"programme","trial":verify(b.subject()==drive and b.page=="industry_panel","Meter shortcut on the local drive")
			"watch":verify(b.subject()==lab_home and b.page=="district","Watch shortcut inside the selected home")
		await pad(JOY_BUTTON_B)
		verify(b.page=="reference" and b.current().id==id and b.current().details.step==index,"Restore the diagram after Back · "+label)
	b.close()

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	w.set_physics_process(false)
	var at:Vector3=w.actor.position+Vector3.RIGHT*20.
	lab_home=w.works._install({"kind":"hearth","pos":at,"yaw":0,"color":0})
	drive=w.works._install({"kind":"press","pos":at+Vector3.RIGHT*17.,"yaw":0,"color":0,"recipe":"press"})
	w.works.revision+=1
	var before:Dictionary=w.pilot.cargo.duplicate()
	var pictures:={"watch":1,"programme":2,"trial":0,"food":1,"survey_team":1,"services":0,"coolant":2,"dispatch_rules":1}
	for s in scales:
		_size(s)
		for id in Guide.Systems.Papers:
			for i in 3:await review(id,i,s>1.2 and pictures[id]==i)
	verify(before==w.pilot.cargo and w.net.machines[drive].get("program",[]).is_empty(),"Reference never spends stock or programmes a drive")
	finish()
