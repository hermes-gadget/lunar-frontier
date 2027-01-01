extends "res://tests/frontier/order_routes.gd"
## Isolate production thresholds for each Orders route, then process real
## furnace batches and cold-reload the quick save via the field controls.
const ManifestCheck:=preload("res://scripts/frontier/sim/manifest.gd")

func inspect_project(stage:int)->void:
	var b=w.book
	var c=w.career
	b.close()
	c.era=stage
	c.project=0
	c.deliveries={c.demand().keys()[0]:1}
	var paid:Dictionary=c.deliveries.duplicate()
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	w.net.produced={}
	var target:=stage+1
	var rule:Dictionary=c.EARLY[stage]
	var design:String=rule.design
	var costs:Dictionary=w.works.cards[design].cost.duplicate()
	c.refresh(w)
	b.open("orders")
	b.change_tab(2-b.tab)
	await wait(4)
	if not verify(b.tab==2 and b.current().id==str(target),"Open the early project for "+str(stage)):return
	verify(not c.start_project(w,target),"An empty store cannot prove production")
	verify(w.era()==stage and b.current().verb=="Price era","Estimate remains available")
	for key in rule.proof:
		w.net.produced[key]=rule.proof[key]-1
		verify(not c.start_project(w,target),"No short or partial output for "+key)
		w.net.produced[key]+=1
	if stage==2:
		var units:Dictionary=w.net.produced.duplicate()
		w.net.produced.iron=9
		b.rebuild()
		await wait(4)
		var early:=await read_goal("01-iron")
		verify(early.contains("9/10"),"Machine output shown before acceptance")
		w.net.produced=units
	b.rebuild()
	await wait(5)
	verify(b.current().verb=="Start early" and b.current().aux=="Price era","Separate signature and estimate")
	verify(not c.start_project(w,target+1),"Never stack licences or leapfrog a gate")
	if stage==2:
		await read_goal("02-ready")
		if not await click("aux"):return
		await wait(3)
		verify(b.page=="haul" and not c.project,"Review prices without accepting")
		b.back()
		await wait(5)
		verify(b.page=="orders" and b.current().id==str(target),"Return from estimate")
		w.net.produced.iron=9
		b.invoke(str(target),false)
		verify(c.project==0 and w.era()==stage,"Revalidate production at signature")
		w.net.produced.iron=10
		b.rebuild()
		await wait(6)
	if stage%2==0:
		if not await click("apply"):return
	else:await tap(KEY_ENTER)
	await wait(6)
	if not verify(c.project==target and w.era()==target and c.era==stage,"Open the design tier alongside the order"):return
	verify(c.staffing_era(w.era())==stage and c.deliveries==paid and c.receipts.is_empty(),"Handovers still control staffing and credit")
	verify(b.page=="orders" and b.current().verb=="Build","Review before placing")
	verify(w.pilot.cargo==cargo and w.works.cards[design].cost==costs and not c.start_project(w,target),"No free kit, charges or duplicate licence")
	var state:Dictionary=w.snapshot().duplicate(true)
	verify(ManifestCheck.valid(state),"Project survives a valid snapshot at "+str(stage))
	var clone=c.get_script().new()
	clone.restore(state.career)
	verify(clone.project==target and clone.era==stage and clone.deliveries==paid,"Restore both projects and paid quantity")
	state.career.erase("project")
	clone.restore(state.career)
	verify(clone.project==0 and ManifestCheck.valid(state),"Earlier saves inherit no licence")
	for forged in [true,-1,stage,target+1,7.0]:
		state.career.project=forged
		verify(not ManifestCheck.valid(state),"Reject a forged project")
	state.career.project=target
	state.industry.produced={}
	verify(not ManifestCheck.valid(state),"Reject a licence without witnessed output")
	if stage==2:
		verify(w.districts.invitation(0).note=="Opens in Water and Air","Inez waits for the official handover")
		verify(c.research_terms(w,"energy",{}).available and not c.has("energy"),"Open research without installing it")
		await read_goal("03-started")
		if not await click("unlocked/0/tank"):return
		await wait(5)
		verify(b.page=="build" and b.current().get("id")=="tank","Inspect a different design with the mouse")
		b.back()
		await wait(5)
		await tap(KEY_RIGHT)
		await tap(KEY_RIGHT)
		verify(b.detail_focus==1,"Enter the equipment shelf and move to the next drawing")
		await tap(KEY_ENTER)
		await wait(5)
		verify(b.page=="build" and b.current().get("id")=="electrolyser","Inspect by keyboard")
		b.back()
		await wait(5)
		await pad(JOY_BUTTON_DPAD_RIGHT)
		await pad(JOY_BUTTON_A)
		await wait(5)
		verify(b.page=="build" and b.current().get("id")=="purifier","Inspect by gamepad")
		b.back()
		await wait(5)
		b.accept("unlocked/1/tank")
		verify(b.page=="orders","Reject an old page target")
		b.accept("unlocked/0/cold")
		verify(b.page=="orders","Reject a locked design")
		b.message=""
		await wait(5)
	if not await click("apply"):return
	await wait(7)
	verify(b.page=="build" and b.current().get("id")==design,"Open "+design+" in Build   ·   "+b.page+" / "+str(b.current().get("id")))
	if stage==2:await read_goal("04-purifier")
	b.back()
	await wait(5)
	verify(b.page=="orders" and b.tab==2 and b.current().id==str(target),"Back retains the early project")
	if stage==2:
		b.close()
		w.works.sites[-20]={"kind":"kestrel"}
		c.deliveries=c.demand().duplicate()
		c.counts.drive=350
		w.net.produced.ice=12
		c.review(w)
		w.works.sites.erase(-20)
		verify(c.era==3 and not c.project and c.receipts.size()==1 and c.deliveries.is_empty(),"Hand over once, retire licence, keep next proof")
		verify(c.offer(w,4).ready and w.era()==3,"Previously mined ice counts without automatic acceptance")
		c.receipts.clear()

func operating_furnace()->void:
	w.career.era=2
	w.career.project=0
	w.career.deliveries={"steel":1}
	w.net.produced={}
	var furnace:int=w.allocate()
	if not verify(w.net.add(furnace,"smelter",Vector3.ZERO,0.),"Mount an ordinary furnace"):return
	var panels:=[]
	for site in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD]:
		var id:int=w.allocate()
		panels.append(id)
		if not verify(w.net.add(id,"solar",site*12.,0.),"Mount power"):return
		if not verify(w.net.wire(w.allocate(),"power",id,furnace)=="","Wire furnace"):return
	var recipe:Dictionary=w.net.recipes.smelter
	if not verify(w.net.enqueue(furnace,"smelter",10,w.era())=="","Order ten ingots"):return
	var m:Dictionary=w.net.machines[furnace]
	# Feed the real hopper one charge at a time. Its input allowance is
	# deliberately smaller than ten batches and shares space with output.
	for batch in 10:
		for key in recipe.inputs:
			var need:int=recipe.inputs[key]
			if not verify(w.net.deposit(furnace,key,need)==need,"Supply "+key+" · "+str(m.stock)):return
		if not batch:
			w.net.step(12.,0.)
			verify(not m.made and not w.career.offer(w,3).ready,"No credit during a blackout")
		for tick in 120:
			w.net.step(.5)
			if w.net.produced.get("iron",0)>batch:break
		if not verify(m.made.get("iron",0)==batch+1,"Complete charge "+str(batch+1)+" · "+m.status+" · "+str(w.net.grid.networks.get(m.bus,{}).get("generation"))):return
		verify(w.career.offer(w,3).ready==(batch==9),"Only the tenth charge opens water equipment")
	if not verify(w.career.offer(w,3).ready and m.made.get("iron",0)==10,"Open on finished output   ·   "+m.status+"   "+str(m.made)):return
	verify(w.net.withdraw(furnace,"iron",10)==10,"Clear local output for another job")
	for id in panels:w.net.remove(id)
	w.net.remove(furnace)
	if not verify(w.career.start_project(w,3),"Count the ingots after collection"):return
	var id_before:int=w.get_instance_id()
	await tap(KEY_F5)
	verify(shell.archive.read("quick").get("state",{}).get("career",{}).get("project")==3,"Quick save includes the project")
	await tap(KEY_F9)
	await tap(KEY_F9)
	if not await settle():return
	w=shell.world
	w.set_physics_process(false)
	verify(w.get_instance_id()!=id_before and w.era()==3 and w.career.era==2,"Load the colony with water equipment open")
	verify(w.career.deliveries=={"steel":1} and w.net.produced.get("iron")==10,"Keep actual output and partial shipment on restore")

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	w.set_physics_process(false)
	w.book.interface_scale=1. if "--standard" in OS.get_cmdline_user_args() else 1.25
	for stage in [2,3,4,5]:await inspect_project(stage)
	w.book.close()
	await operating_furnace()
	w.career.project=0
	for stage in [0,1,6,7,8,9]:
		w.career.era=stage
		verify(w.career.offer(w,stage+1).is_empty() and not w.career.start_project(w,stage+1),"Keep opening, flight and finale gates")
	w.career.era=2
	w.net.produced.iron=10
	w.sandbox=true
	verify(w.era()==8 and not w.career.start_project(w,3),"Sandbox keeps its complete catalogue")
	finish()
