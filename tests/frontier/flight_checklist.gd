extends "res://tests/frontier/port.gd"
## Two real launch pads share a paid depot and reservoirs. The dish and
## orbital director run normally. Only walking and factory inputs are staged.
const Ledger:=preload("res://scripts/frontier/ui/ledger.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")

class LiveWatch extends RefCounted:
	var roster:={0:6,1:6,2:9}
	var issue:=""
	func watch_issue()->String:return issue
	func duration(id:int)->float:return 20. if id==6 else 480.
	func name(id:int)->String:return "Hearth %03d"%id
	func hold(_id:int)->String:return ""

class Base extends Fixture:
	var comfortable:=false
	var districts:LiveWatch
	var survey:={"landings":[]}
	var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new()
	var sites:={}
	var source_names:={1:"Field pack"}
	var wait_for:=[]
	func _ready()->void:
		super._ready()
		port.install({"id":7,"kind":"pad","pos":Vector3(33,0,-35),"yaw":0})
		net.machines[7].powered=true
		for id:int in net.machines:
			var m:Dictionary=net.machines[id]
			sites[id]={"id":id,"kind":m.kind,"pos":m.pos}
	func site_name(id:int)->String:return "Site %03d"%id
	func item(key:String)->String:return net.items[key].name
	func goods(stock:Dictionary)->String:return str(stock)
	func sources(_at:Vector3)->Array:return [{"id":1,"stock":pilot.cargo}]
	func available(_at:Vector3)->Dictionary:return pilot.cargo.duplicate()
	func set_pointer(_active:bool)->void:pass
	func advance(seconds:int,tracked:bool,guarded:bool,id:int,target:String)->void:
		wait_for=[seconds,tracked,guarded,id,target]

class Book extends Ledger:
	func subject()->int:return context.get("id",0)
	func child(id:String,args:Dictionary={})->void:open(id,args,true)
	func populate()->void:
		if page=="port":w.port.populate(self)
	func pick(key:String,aux:=false)->bool:
		for i in rows.size():
			if rows[i].id!=key:continue
			choose(i)
			if (current().aux if aux else current().verb)=="":return false
			w.port.invoke(self,key,aux)
			if visible:rebuild()
			return true
		return false

func _review(w:Base,b:Book)->void:
	var port:=w.port
	var quote:=port.flight_status()
	check(quote.pad==1 and quote.facility_hold=="" and not quote.ready and quote.required==Port.PARTS,"Infrastructure does not imply launch clearance")
	b.open("port")
	check(b.pick("select") and b.subject()==7 and port.flight_status().pad==7,"Select the second pad for subsequent reviews")
	check(b.pick("select",true) and w.pilot.pin.site==7,"Mark the selected location")
	b.open("orders")
	port.open_checklist(b)
	check(b.subject()==7 and b.current().id=="refill","Orders opens actual hold at selected pad")
	check(b.pick("stock_oxygen_liquid",true) and w.pilot.pin.site==5,"Mark a powered reservoir from the checklist")
	check(b.pick("refill") and b.current().id=="load" and not port.in_flight(),"Go to the correct pad's controls")
	check(b.pick("load") and port.manifests[7].loading and not port.manifests[1].loading,"Manual load only on selected pad")
	var before:=port.snapshot()
	var selected:Dictionary=port.Service.manifest(port,7)
	var shared:Dictionary=port.Service.manifest(port,1)
	check(selected.oxygen_liquid.shared==0 and shared.oxygen_liquid.shared==7 and "pad 007" in shared.oxygen_liquid.advice,
		"Only an enabled competing loader counts, including before enabling this pad")
	check(before==port.snapshot(),"Inspecting shared reservoirs cannot book cargo")
	w.net.machines[5].powered=false
	check(port.Service.manifest(port,1).oxygen_liquid.shared==0,"Offline reservoirs cannot be counted twice")
	w.net.machines[5].powered=true
	var position:Vector3=w.net.machines[5].pos
	w.net.machines[5].pos=port.stations[1].pos+Vector3(-109.,0.,0.)
	var exclusive:Dictionary=port.Service.manifest(port,1)
	check(exclusive.oxygen_liquid.shared==0 and exclusive.hydrogen_liquid.shared==7,"Only stores in range of both pads are shared")
	w.net.machines[5].pos=position
	w.net.machines[2].powered=false
	b.rebuild()
	check(b.pick("launch") and b.current().id=="service/assembly_hall0" and not port.in_flight(),"Link live fault to the integration hall")
	check(b.pick("service/assembly_hall0",true) and w.pilot.pin.site==2,"Mark the failed facility")
	w.net.machines[2].powered=true
	w.obstruction=96
	b.rebuild()
	check(b.pick("sky") and w.pilot.pin.site==7,"Mark the pad below blocked ascent terrain")
	w.obstruction=0
	port.step(11.)
	b.rebuild()
	var q:=port.flight_status()
	check(q.stock=={"tanker":1,"oxygen_liquid":11,"hydrogen_liquid":11} and "11 / 24" in q.hold,"Tanker and cryogens measured on the pad")
	q.stock.clear()
	check(port.manifests[7].stock.tanker==1,"Readiness quotes cannot mutate stock")
	check(b.pick("refill",true) and b.current().details.goal=="fuel","Review service watch for this step")
	b.context.id=1
	port.invoke(b,"watch",false)
	check(w.wait_for.is_empty(),"Reject a clock request after the pad changes")
	b.context.id=7
	b.rebuild()
	# The suit can reach its cutoff while the operator is reading the pad checklist.
	var before_air:float=w.pilot.reserve
	w.pilot.reserve=w.pilot.capacity()*.30
	check(b.pick("watch") and w.wait_for.is_empty() and b.visible and "Low air" in b.message,"Refuse an exposed watch at the air cutoff and keep the checklist open")
	w.pilot.reserve=before_air
	check(b.pick("watch") and w.wait_for==[1800,false,true,7,"fuel"],"Use Grid watch with a 30 minute ceiling")
	b.open("port")
	port.step(13.)
	b.rebuild()
	check(b.pick("launch") and not port.in_flight() and b.current().verb=="Launch","Live clearance cannot turn Check hold into a launch")
	check(b.pick("launch",true) and b.current().id=="refill" and not port.in_flight(),"Cleared flight checks remain read-only")
	check(b.pick("refill") and b.current().id=="launch" and not port.in_flight(),"Return to explicit authorisation")
	check(port.ready_site() and not port.flight_status(1).ready and port.flight_status(7).ready,"Never borrow another pad's cargo")
	var save:Dictionary=bytes_to_var(var_to_bytes(port.snapshot()))
	var legacy:=save.duplicate(true)
	legacy.erase("selected_pad")
	port.restore(legacy)
	check(port.flight_status().pad==1 and port.loaded(7),"Legacy saves use proximity without losing payment")
	port.restore(save)
	check(port.flight_status().pad==7 and port.manifests[7].paid==Port.PARTS,"Retain selected pad and payment on restore")
	port.manifests[1].loading=true
	port.step(24.)
	b.context.id=1
	port.invoke(b,"launch",false)
	check(not port.in_flight() and port.loaded(1) and port.loaded(7),"Reject a stale command even if both pads are loaded")
	b.open("port",{"id":7})
	check(b.pick("launch") and port.live_voyage(),"Explicit launch authority")
	w.elapsed=90.
	port.skip()
	check(port.flights==1 and port.history[0].pad==7 and port.history[0].spent==Port.PARTS,"Exactly one paid qualification flight")

func _missions(w:Base,b:Book)->void:
	var p:=w.port
	w.career.era=8
	check(not p.flight_status(1).ready and "automatic" in p.flight_status(1).hold,"Flight two needs verified turnaround")
	p.manifests[1].automatic=true
	p.step(1.)
	w.career.staff_ok=false
	check(not p.flight_status(1).ready and "specialists" in p.flight_status(1).hold,"Crew requirement remains independent of cargo")
	w.career.staff_ok=true
	check(p.launch(1)=="","Verified automatic turnaround on preloaded pad")
	w.elapsed+=110.
	p.skip()
	p.step(24.)
	w.career.stable=259.
	check("259 / 300" in p.flight_status(1).hold and p.launch(1)!="","Remaining continuous crew watch")
	p.open_checklist(b,1)
	check(b.current().id=="crew" and b.pick("crew") and b.current().details.goal=="crew","Link the remaining countdown to a bounded watch")
	w.career.stable=300.
	check(b.pick("watch") and not p.in_flight() and b.current().details.goal=="ready","Recheck a stale countdown without authorising flight")
	w.districts=LiveWatch.new()
	check(p.flight_status(1).ready and "20 s of kits for a 106 s flight" in p.Desk.clearance(p,1),"Warn about the first rack to run out while allowing live freight")
	w.districts.issue="Restore water and power at Hearth 006"
	check(not p.flight_status(1).ready and p.launch(1)==w.districts.issue and not p.in_flight(),"Check live services just before launch, even between career polls")
	check(p.Desk.crew_advice(p)==w.districts.issue and p.loaded(1),"Show the actual crew fault and keep all paid cargo")
	w.districts=null
	check(p.launch(1)=="","Third flight cleared")
	w.elapsed+=106.
	w.career.staff_ok=false
	w.career.stable=0.
	p.skip()
	check(p.needs_watch_after_flight() and "crew watch" in w.message and "Service trials" not in w.message,
		"An interrupted flight 03 watch leaves a delivery and one crew goal")
	check("life support" in p.Desk.crew_advice(p),"Explain failed support before showing the timer")
	w.career.staff_ok=true
	w.career.stable=121.
	for page:Dictionary in [{"id":1},{"id":1,"checklist":true},{"id":1,"turnaround":true}]:
		b.open("port",page)
		var row:int=b.rows.find_custom(func(r):return r.id=="crew")
		check(row>=0 and "121 / 300 s" in b.rows[row].note and "free play" in b.rows[row].description,
			"Every crew row shows remaining duty after delivery")
	w.career.stable=300.
	w.career.era=9
	check(not p.needs_watch_after_flight() and "free play" not in p.Desk.crew_advice(p),"Clear recovery advice in free play")
	check(p.flights==3 and p.Trials.earned(p.history).is_empty(),"Mars departure awards no optional trial")
	var supply:Dictionary=w.net.machines[4].stock
	w.net.deposit(4,"tanker",2)
	w.net.deposit(5,"oxygen_liquid",48)
	w.net.deposit(6,"hydrogen_liquid",48)
	p.manifests[1].automatic=false
	for pad in [7,1,1]:
		p.manifests[pad].loading=true
		p.step(24.)
		check(p.flight_status(pad).ready and p.launch(pad)=="","Additional paid load at pad %d"%pad)
		w.elapsed+=1200.
		p.skip()
	check(p.flights==6 and not supply.get("tanker",0) and p.Trials.valid_log(p.snapshot(),w.elapsed),"Six full paid receipts, no duplicate consumptions")
	check(p.Trials.earned(p.history)==[0,1,2],"Earn all three trials from actual deliveries")
	b.open("port",{"id":1})
	p.remove(1)
	b.rebuild()
	check(b.current().id=="reselect" and not p.in_flight(),"Removed pad never silently redirects a launch")
	p.open_checklist(b,1)
	check(b.current().id=="back" and b.subject()==1,"Stale checklist stays on the removed pad")
	w.sandbox=true
	w.unlimited=true
	p.manifests[7].automatic=true
	p.step(1.)
	check(not p.flight_status(7).ready and p.flight_status(7).stock.oxygen_liquid==1,"Unlimited supply retains physical loading time")
	p.step(23.)
	check(p.loaded(7) and p.manifests[7].paid.is_empty(),"Unlimited loading creates no paid cargo")
	p.remove(7)
	p.open_checklist(b)
	check(b.current().id=="plan_pad" and not p.flight_status().ready,"No launch pad links to construction planning")

func _surface(w:Base)->void:
	var history:=w.port.history.duplicate(true)
	w.sandbox=false
	w.unlimited=false
	w.position=w.sites[4].pos
	var c:=Career.new()
	c.restore({"era":9})
	for i in Career.SURFACE.size():
		var due:=c.outstanding()
		var first:String=due.keys()[0]
		w.pilot.cargo={first:1}
		w.pilot.checklist={"shipment":9}
		c.deliver(w,4,c.shipment(w,4))
		check(c.contract==i and c.deliveries=={first:1},"Partial surface contract %d"%i)
		var save:Dictionary=bytes_to_var(var_to_bytes(c.snapshot()))
		c=Career.new()
		c.restore(save)
		w.pilot.cargo=c.outstanding().duplicate()
		c.deliver(w,4,c.shipment(w,4))
		check(c.contract==i+1 and w.pilot.cargo.is_empty() and w.pilot.checklist.is_empty(),"Settle surface contract %d after restore"%i)
	check(c.surface_slot==0 and c.era==9 and w.port.history==history,"Surface rotation and orbital receipts remain independent")

func run()->void:
	var w:=Base.new()
	root.add_child(w)
	var b:=Book.new()
	b.w=w
	_review(w,b)
	await process_frame
	_missions(w,b)
	_surface(w)
	b.free()
	w.queue_free()
	await process_frame
	print("Flight checklist   %d checks   %d failures"%[checks,failed])
	quit(int(failed>0 or checks<40))
