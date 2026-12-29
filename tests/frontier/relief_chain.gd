extends "res://tests/frontier/district_watch.gd"
## An isolated recovery starting with no kits or sterile water. Run the
## purifier's two connected orders, belt the kit and pay for one restart.
func run_chain()->void:
	var n=w.net
	var d=w.districts
	w.unlimited=false
	w.sandbox=false
	w.career.era=3
	w.actor.warp(w.hab.inside(home))
	var rack:Dictionary=n.machines[home]
	rack.stock.erase("life_kit")
	var post:Dictionary=d._entry(home)
	post.credit=0.
	post.refuge=true
	var wash:=install("purifier",centre+Vector3(13.,0.,24.),"purifier")
	var src:Dictionary=n.machines[wash]
	line(plant,wash,"power")
	var pipe:int=w.allocate()
	verify(n.wire(pipe,"pipe",wash,plant)=="","A coolant pipe between the same machines is possible")
	src.stock={"ice":1,"filter":1,"brine":1}
	var cell:Dictionary=n.machines[plant]
	cell.stock={"filter":2,"seal":2,"ceramic":1}
	var start:int=n.produced.get("life_kit",0)
	verify(d.console(home) and d.refuge(home) and d.owner(wash)==home,"Staffed district is sheltered and empty")
	verify(n.enqueue_list(plant,{"life_kit":2,"bearing":1},3)=="","Order two kits then unrelated paid work")
	verify(n.enqueue_list(wash,{"purifier":1,"clean_water":1,"nutrient":2,"salts":1},3)=="","Order a wash, a sterile batch and unrelated work")
	d.refresh()
	verify(wash in n.held and plant in n.held,"Preparing orders cannot bypass shelter")
	d.relief(home,plant)
	verify(wash in n.held and plant not in n.held,"A coolant pipe never authorises a solid supply route")
	n.unwire(pipe)
	# Both deliveries pass through the powered depot. A recipe can switch
	# before its last output reaches even the first intermediate site.
	for cable:Dictionary in n.links.values():
		if cable.kind=="belt" and cable.a==plant and cable.b==home:
			n.unwire(cable.id)
			w.works.bills.erase(cable.id)
			break
	line(wash,store,"belt")
	line(store,plant,"belt","clean_water")
	line(plant,store,"belt","life_kit")
	d.refresh()
	verify(wash not in n.held and plant not in n.held,"The queued water step is needed for the selected kit line")
	# The nutrient order reserves all three sterile parcels. A held
	# tray cannot take power for work it is not permitted to dispatch.
	for i in 120:
		d.step(1.)
		n.step(1.)
		if src.recipe=="nutrient":break
	d.step(1.)
	n.step(3.)
	verify(wash in n.held and src.stock.get("clean_water",0)==3 and src.recipe=="nutrient","Held nutrient order still owns all sterile water")
	verify(not src.powered and src.kw==0. and not src.status.contains("Unloading"),"A reserved tray draws no belt power")
	verify(n.cancel_order(wash,0)=="" and src.recipe=="salts","Cancelling the competing order makes the finished goods available")
	# An older unrelated parcel on a mixed belt freezes at the boundary.
	# Don't spend power or strand more sterile water behind that parcel.
	var conveyor:Dictionary=n._senders[wash].filter(func(q):return q.b==store)[0]
	conveyor.packets.append({"item":"salts","sent":n.clock,"duration":conveyor.transit})
	d.step(1.)
	n.step(6.)
	verify(src.stock.get("clean_water",0)==3 and conveyor.packets.size()==1 and not src.powered,"A mixed belt holds the old parcel without taking new supplies")
	# Remove the test obstruction and use the normal power and belt rules.
	conveyor.packets.clear()
	var unloading:=false
	for i in 240:
		d.step(1.)
		n.step(1.)
		if wash in n.held and src.powered and src.recipe=="salts" and src.kw>0. and src.kw<=.04:unloading=true
		if d.sealed(home)>=2:break
	d.step(1.)
	print("Relief   ",src.recipe," ",src.status," ",src.stock,"   ",cell.status," ",cell.stock,"   sealed ",d.sealed(home))
	verify(n.produced.get("life_kit",0)==start+2 and d.sealed(home)==2,"Produce two kits from the same wash and deliver both through a depot")
	verify(unloading,"The powered tray unloads at idle draw while the next job stays held")
	verify(src.recipe=="salts" and wash in n.held and not src.stock.has("ice") and src.stock.get("brine",0)==1 and src.batch.is_empty(),"The unrelated salt job stays held")
	verify(plant in n.held and cell.recipe=="bearing" and cell.stock.get("ceramic",0)==1 and cell.batch.is_empty(),"Paid downstream work stays held after kit dispatch")
	verify(d.refuge(home),"Restoring supplies requires a local restart")
	verify("Watch restored" in d.restart(home,1) and not d.refuge(home) and d.sealed(home)==1,"Spend one delivered kit once in person")

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	if not await build_house() or not stock_checks():finish();return
	w.set_physics_process(false)
	w.actor.set_physics_process(false)
	rig()
	run_chain()
	finish()
