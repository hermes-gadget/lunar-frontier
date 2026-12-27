extends "res://tests/frontier/transactions.gd"
## Disposable sandbox. A single powered shift serves an operating press
## and a loaded pad. The separate campaign route has no fixture supplies.

func capture(label:String):
	RenderingServer.render_loop_enabled=images
	await super.capture(label)
	RenderingServer.render_loop_enabled=false

func flight_works()->bool:
	at(42,15)
	var stations:={}
	var layout:={"fission":Vector2(-33,-18),"radiator":Vector2(-34,4),"press":Vector2(-22,3),
			"pad":Vector2(26,-22),"assembly_hall":Vector2(0,-26),"telemetry":Vector2(6,4),
			"depot":Vector2(16,-5),"tank":Vector2(17,-12),"second":Vector2(30,-5)}
	for name:String in layout:
		var key:String="tank" if name=="second" else name
		var pos:Vector3=foundation+Vector3(layout[name].x,0,layout[name].y)
		pos.y=w.geo.floor_at(pos+Vector3.UP*8.)
		var id:int=w.allocate()
		stations[name]=id
		if key in w.port.cards:w.port.install({"id":id,"kind":key,"pos":pos,"yaw":1})
		elif not verify(w.net.add(id,key,pos,0.),"Station "+key):return false
		if key!="fission":
			var issue:String=w.net.wire(w.allocate(),"power",stations.fission,id)
			if not verify(issue.is_empty(),"Supply "+key+" "+issue):return false
	var pad_id:int=stations.pad
	var press:int=stations.press
	w.net.deposit(stations.depot,"tanker",1)
	w.net.deposit(stations.tank,"oxygen_liquid",24)
	w.net.deposit(stations.second,"hydrogen_liquid",24)
	await wait(90)
	if not verify(w.port.ready_site(),"Live complex "+w.port._block(pad_id)):return false
	var tower:Dictionary=w.net.machines[pad_id]
	tower.heat=86.
	tower.tripped=true
	await wait(40)
	w.book.open("port",{"id":pad_id})
	await wait(6)
	var advisory:Dictionary=w.book.current()
	if not verify(advisory.id=="select" and advisory.note.contains("45 °C") and advisory.description.contains("Thermal trip"),"Read the cooling hold remotely"):return false
	await capture("00-thermal")
	w.book.close()
	tower.heat=44.8
	await wait(70)
	if not verify(w.port.ready_site(),"Automatic recovery after the reset threshold"):return false
	w.port.manifests[pad_id].loading=true
	w.port.step(24.)
	if not verify(w.port.loaded(pad_id),"Paid load"):return false
	w.net.deposit(press,"ore",4)
	if not verify(w.net.enqueue(press,"press",2,9)=="","Queue open"):return false
	var before:float=w.elapsed
	var air:float=w.pilot.reserve
	var result:String=w.port.launch(pad_id)
	if not verify(result=="" and w.port.live_voyage(),"Start real flight "+result):return false
	await wait(120)
	await tap(KEY_V)
	verify(w.port.snapshot().voyage.view==1,"Camera shortcut selects the ground camera")
	await wait(1048)
	verify(is_equal_approx(air,w.pilot.reserve),"Protect the stationary operator")
	verify(absf(w.elapsed-before-19.5)<.21,"Shift runs once while watching launch")
	var m:Dictionary=w.net.machines[press]
	print("LIVE  ",w.elapsed-before,"   ",m.status,"   ",m.stock,"   ",m.progress)
	verify(m.stock.get("frame",0)>0,"Machine delivered during flight")
	await capture("01-production")
	await tap(KEY_E)
	await wait(12)
	if not verify(not w.port.in_flight() and w.port.flights==1 and w.port.history.size()==1,"End flight once"):return false
	verify(w.port.history[0].spent==w.port.PARTS,"Charge the confirmed manifest exactly once")
	var endstock:Dictionary=m.stock.duplicate()
	var receipts:Array=w.port.history.duplicate(true)
	before=w.elapsed
	var power:float=w.net.clock
	if not verify(w.port.launch(pad_id,true)=="" and not w.port.live_voyage(),"Archive opens"):return false
	await wait(199)
	verify(w.net.clock==power and w.elapsed==before and m.stock==endstock,"Archive freezes shift")
	await capture("02-archive")
	w.port.skip()
	verify(w.port.history==receipts and w.port.flights==1 and w.port.manifests[pad_id].paid.is_empty(),"Replay spends nothing")
	return true

func exercise()->void:
	await cold()
	seed(48211)
	if await fresh(1):
		w=shell.world
		works=w.works
		await flight_works()
	finish()
