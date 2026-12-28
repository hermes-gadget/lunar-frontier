extends "res://tests/frontier/transit.gd"
## Real Kestrel recorder, ledger rows and dispatcher in the flat freight yard.
const Freight:=preload("res://scripts/frontier/play/freight.gd")
const Carrier:=preload("res://scripts/frontier/sim/carrier_record.gd")
const Drive:=preload("res://scripts/frontier/ui/drive_review.gd")
const Ledger:=preload("res://scripts/frontier/ui/ledger.gd")

class RoadYard extends Node:
	var net:=Net.new()
	var works:=Works.new()
	var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new(net.items)
	var freight:=Freight.new()
	var actor:={"position":Vector3.ZERO}
	var hab:={"catalog":{}}
	var unlimited:=true
	var serial:=1000
	var ridge:=false
	var geo:
		get:return self
	func allocate()->int:
		serial+=1
		return serial
	func floor_at(p:Vector3)->float:return 10. if ridge and p.x>22. else 0.
	func item(key:String)->String:return key
	func goods(stock:Dictionary)->String:return str(stock)
	func report(_title:String,_body:String)->void:pass
	func set_pointer(_enabled:bool)->void:pass
	func era()->int:return 4

class Sheet extends Ledger:
	var stores:=preload("res://scripts/frontier/ui/stores.gd").new()
	func child(id:String,args:Dictionary={})->void:open(id,args,true)
	func populate()->void:stores.populate(self)
	func invoke(id:String,aux:bool)->void:stores.invoke(self,id,aux)
	func pick(id:String,aux:=false)->bool:
		for i in rows.size():
			if rows[i].id==id:
				choose(i)
				if aux and current().aux=="":return false
				if not aux and current().verb=="":return false
				invoke(id,aux)
				if visible:rebuild()
				return true
		return false

func _run()->void:
	w=RoadYard.new()
	root.add_child(w)
	w.works.w=w
	var f:Freight=w.freight
	w.add_child(f)
	f.setup(w)
	d=f.transit
	f.vehicle=9
	f.rover=Freight.Vehicle.new()
	f.driving=true
	var cut:=f.stretch
	var panel:=Sheet.new()
	panel.w=w
	for i in 2:
		station(5+i,"depot",Vector3(70*i,0,10))
		station(7+i,"terminal",Vector3(70*i,0,0))
	w.net.deposit(5,"ice",8)
	w.net.deposit(6,"ice",40)
	f.cargo={"ice":2}
	w.pilot.cargo={"ice":3}
	panel.open("vehicle",{"id":9})
	expect(panel.pick("trip"),"Trip preparation from driver seat")
	expect(panel.rows[1].note=="2 aboard   ·   3 pack   ·   8 depot" and panel.rows[1].description.contains("kWh"),"Vehicle, pack and local depot separate")
	expect(f.trail.is_empty() and not f.recording,"No automatic recording")
	panel.back()
	expect(panel.pick("record") and f.recording,"Deliberate start from Kestrel")
	for i in range(1,11):f.trace.survey(Vector3.RIGHT*i*7.)
	f.rover.position=Vector3.RIGHT*70
	expect(d.proposal(7,8).error!="","Cannot dispatch a moving recording")
	f.record()
	var source:=f.trail.duplicate()
	expect(f.has_recording() and source.size()==11,"Stop explicitly")
	expect(d.create(7,8,"ice")=="","Install first service")
	var line:Dictionary=d.lines[1001]
	var car:Dictionary=d.fleet[1002]
	var path:PackedVector3Array=line.path.duplicate()
	w.ridge=true
	panel.open("vehicle",{"id":9})
	expect(panel.pick("inspect_drive"),"Inspect recording from vehicle")
	expect(panel.context.point.is_finite() and panel.context.span.x<4 and panel.rows[0].verb=="Mark problem","Grade fault selects the affected stretch")
	w.ridge=false
	expect(panel.pick("stretch_last") and panel.pick("anchor/5") and panel.pick("stretch_first") and panel.pick("anchor/2"),"Choose both ends in the field book")
	expect(panel.pick("stretch_go",true) and w.pilot.pin.pos==source[2] and cut.last==5,"Keep markers when closing the book")
	expect(cut.begin(f)!="" and not f.recording,"Reject remote start")
	f.rover.position=source[2]+Vector3.UP*2.
	expect(cut.begin(f)!="","Reject different deck")
	f.rover.position=source[2]
	panel.rebuild()
	expect(panel.pick("stretch_go") and f.recording and w.pilot.pin.pos==source[5],"Begin selected re-drive")
	f.rover.position=source[3]
	f.record()
	expect(cut.apply(f)!="" and f.trail==source and f.trail_id==1,"Reject missed end without touching original")
	f.rover.position=source[2]
	expect(cut.begin(f)=="","Retry")
	for p in [Vector3(18,0,5),Vector3(24.5,0,5),Vector3(31,0,5)]:cut.trace.survey(p)
	var saved:=f.snapshot()
	expect(Carrier.valid(saved),"Save during recording")
	cut.clear()
	cut.restore(saved.stretch)
	expect(cut.trace.points.size()==4 and cut.last==5,"Restore distinct recording and anchors")
	saved.stretch.last=source.size()
	expect(not Carrier.valid(saved),"Reject out-of-range splice")
	f.rover.position=source[5]+Vector3.RIGHT*.2
	f.record()
	expect(d.proposal(7,8).error!="" and f.trail==source,"Pending review cannot leak into service")
	w.ridge=true
	expect(cut.apply(f)!="" and f.trail==source,"Reject steep replacement")
	w.ridge=false
	panel.open("vehicle",{"id":9})
	expect(panel.pick("inspect_drive"),"Reopen draft")
	expect(panel.rows[0].verb=="Accept" and panel.rows[0].readout=="JOINED","Review prior to acceptance")
	expect(panel.pick("stretch_apply") and f.trail_id==2 and not cut.active(),"Accept edited recording")
	expect(f.trail.slice(0,3)==source.slice(0,3) and f.trail.slice(6)==source.slice(5) and f.trace.points==f.trail,"Keep outside samples and both original anchors")
	var quoted:Dictionary=d.proposal(7,8)
	expect(quoted.error=="" and d.reroute(line.id)!="" and line.path==path,"Active service remains unchanged")
	panel.context={"line":line.id,"stage":"reroute","proposal":quoted}
	panel.rows=[]
	d.populate(panel)
	var message:String=panel.rows[0].description
	expect(panel.rows[0].id=="recall" and message.contains("Tern 7") and message.contains("Tern 8") and message.contains("ice") and message.contains("Wh") and message.contains("Kestrel"),"Show holds, road obstacle, cargo, endpoints and charge")
	car.mode="out"
	d.recall(line.id)
	expect(d.reroute(line.id)!="" and line.path==path,"Wait for return")
	car.mode="home"
	car.load=1
	expect(d.reroute(line.id)!="" and line.path==path,"Wait for unloading")
	car.load=0
	f.trail[3]+=Vector3.BACK
	expect(d.reroute(line.id,[],quoted)!="" and line.path==path,"Reject stale road review")
	expect(d.create(7,8,"ice",[],quoted)!="" and d.lines.size()==1,"Reject stale commission")
	f.trail[3]-=Vector3.BACK
	f.rover.position=source[0]
	expect(d.reroute(line.id,[],quoted).contains("bay") and line.path==path,"Recheck occupied bay at acceptance")
	f.rover.position=source[5]
	expect(d.reroute(line.id,[],quoted)=="" and line.path==quoted.path and line.path!=path and not line.enabled,"Confirm once parked, stay paused")
	panel.free()
	f.rover.free()
	w.queue_free()
	await process_frame
	print("%d drive stretch checks · %d failed"%[checks,faults])
	quit(1 if faults else 0)
