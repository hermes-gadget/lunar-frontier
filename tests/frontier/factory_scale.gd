extends "res://tests/frontier/refit.gd"
const Sheet:=preload("res://scripts/frontier/ui/refit_sheet.gd")
## Synthetic 64 × 64 × 12 m shed on a fixed datum for large-job testing.
## Only the preexisting structure, depot stock and generation are seeded.
## All 224 upgrades, debit, air transfer and undo use normal simulation.

func large_hall()->bool:
	foundation=Vector3(128.,48.,96.)
	var entrance:=0
	for x in 8:
		for z in 8:
			works._install(piece("deck",Vector3(8*x,0.,8*z)))
			works._install(piece("roof",Vector3(8*x,12.,8*z)))
		for y in 3:
			for edge in [-4.,60.]:
				var id:int=works._install(piece("wall",Vector3(x*8,y*4,edge)))
				if x==3 and not y and edge<0.:entrance=id
				works._install(piece("wall",Vector3(edge,y*4,x*8),1))
	w.actor.position=works.sites[entrance].pos+Vector3.FORWARD*6.
	var air:int=works._install(piece("air_plant",Vector3(16.,0.,16.)))
	var loads:=[{"seal":235},{"seal":235},{"seal":236},{"plate":240},{"plate":15,"motor":1},{"plate":10}]
	var stores:=[]
	for i in loads.size():
		var id:int=works._install(piece("depot",Vector3(12.+6.*i,0.,-13. if i<5 else -65.)))
		w.net.machines[id].stock=loads[i].duplicate()
		stores.append(id)
	w.pilot.cargo.clear()
	var started:=Time.get_ticks_usec()
	var memo:={}
	var scan:=Sheet.projection(w,entrance,memo)
	var estimate:=Refit.quote(w,entrance,"room",scan)
	print("SCALE   ",scan.volume," m³   ",scan.load," kW holding   ",scan.peak," kW peak   ",scan.seconds," s   ",(Time.get_ticks_usec()-started)/1000.," ms to survey")
	started=Time.get_ticks_usec()
	for i in 8:
		var again:=Sheet.projection(w,entrance,memo)
		verify(is_same(again,scan) and Refit.quote(w,entrance,"room",again)==estimate,"Recheck price without a flood fill")
	print("WARM    ",(Time.get_ticks_usec()-started)/8000.," ms / quote")
	if not verify(scan.issue=="" and scan.volume==49152. and scan.dock==entrance and scan.targets.size()==224,"Hall size and hatch"):return false
	verify(scan.plants==1 and scan.gap==61440. and scan.reserve==12288.,"Exact 25 percent buffer")
	verify(is_equal_approx(scan.seconds,1966.08) and is_equal_approx(scan.peak,344.814) and is_equal_approx(scan.load,197.108),"Timing and pumping cost")
	var parts:={"seal":706,"plate":255,"motor":1}
	verify(estimate.order.cost==parts and not estimate.missing,"Whole hall credits the converted docking wall")
	verify(estimate.order.receipt.lines.size()==5,"Use the five local depots")
	w.net.machines[stores[4]].stock.plate-=1
	reject_fit(estimate,"changed")
	var shorted:=Refit.quote(w,entrance,"room")
	verify(shorted.missing=={"plate":1},"Do not use stock outside the construction site")
	reject_fit(shorted,"need")
	w.net.machines[stores[4]].stock.plate+=1
	started=Time.get_ticks_usec()
	if not fit(entrance):return false
	print("SCALE   ",(Time.get_ticks_usec()-started)/1000.," ms to validate, exchange and refresh views")
	verify(not is_same(Sheet.projection(w,entrance,memo),scan),"Invalidate after a structural change")
	for i in 5:verify(w.net.machines[stores[i]].stock.is_empty(),"Exactly charge local store "+str(i))
	verify(w.net.machines[stores[5]].stock=={"plate":10},"Remote inventory unchanged")
	var h=w.hab
	verify(h.supply(entrance,"air",615)==615,"Charge breathing air")
	verify(is_equal_approx(h.demand()[air],scan.peak),"Initial power")
	h.tick(1900.,{air:true})
	verify(is_equal_approx(h.inspect(air).air,47500.),"Physical throughput after 1900 s")
	h.tick(67.,{air:true})
	var result:Dictionary=h.inspect(entrance)
	verify(result.safe and result.air==49152. and result.reserve==12348. and is_equal_approx(result.kw,scan.load),"Circulation and remaining reserve after filling")
	verify(works.undo().contains("Live"),"No accidental vent")
	verify(Recovery.set_hold(h,entrance,true,[])=="","Isolate works")
	h.tick(1967.,{air:true})
	verify(h.inspect(entrance).reserve==61500. and h.vented==0.,"Full recovery")
	if not verify(works.undo()=="","Restore the shed after recovering the air"):return false
	var stock:Dictionary=w.pilot.cargo.duplicate()
	for cache in w.caches.values():Supply.add(stock,cache.stock)
	verify(stock==parts and not w.caches.is_empty(),"Overflow paid back in local cases")
	verify(h.state[air].reserve==61500. and h.vented==0.,"Keep recovered air at the installed plant")
	return true

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	if not large_hall():verify(false,"Finish large enclosure case")
	finish()
