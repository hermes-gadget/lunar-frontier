extends SceneTree
## Read the face between dispatch ticks, including the exact order boundary.
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Slip:=preload("res://scripts/frontier/ui/cargo_sheet.gd")
const Face:=preload("res://scripts/frontier/ui/press_face.gd")

class World extends Node:
	var net:=Network.new()
	func item(key:String)->String:return net.items[key].name
	func goods(stock:Dictionary)->String:
		var labels:=PackedStringArray()
		for key in stock:labels.append("%d × %s"%[stock[key],item(key)])
		return " · ".join(labels)

var checks:=0
var failed:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func _empty_take()->void:
	var w:=World.new()
	var n:=w.net
	check(n.add(1,"digger",Vector3.ZERO,0.,"ore") and n.add(2,"depot",Vector3.RIGHT*12.,0.),"Site the miner and receiver")
	check(n.add(3,"solar",Vector3.BACK*12.,0.),"Power for ore tests")
	for id in [1,2]:check(n.wire(10+id,"power",3,id)=="","Wire test grid")
	var m:Dictionary=n.machines[1]
	check(Slip.extraction(w,n.machines[2]).is_empty(),"No mine slip on an empty depot")
	n.step(n.TICK)
	var slip:=Slip.extraction(w,m)
	check(slip.active and slip.material=="ore" and "No outbound line" in slip.note,"Empty cutter has actual output, no invented route")
	check("8.5 s of powered work" in slip.note,"One tick completed at normal speed")
	check(n.set_pace(1,50),"Slow the cutter mid-run")
	check("17.0 s of powered work" in Slip.extraction(w,m).note,"Drive change reprices the remaining work only")
	check(n.set_pace(1,100),"Restore nominal drive")
	n.step(n.TICK,0.)
	slip=Slip.extraction(w,m)
	check(not slip.active and slip.state=="No power" and "powered work" not in slip.note and m.reserved==1,"Brownout retains the paid slot without a countdown")
	check(n.wire(14,"belt",1,2,"ore")=="","Directed filtered output")
	n.step(n.TICK)
	slip=Slip.extraction(w,m)
	check("Belt 014 to 002 Construction depot" in slip.note,"Identify the actual destination")
	check("Filter "+w.item("ore") in slip.note and "On line" not in slip.note,"A filter alone cannot establish a shipment")
	var receiver:Dictionary=n.machines[2]
	receiver.stock={"ore":receiver.capacity}
	check("Depot full" in Slip.extraction(w,m).note,"Downstream capacity is visible before the cutter finishes")
	receiver.stock={}
	check(n.set_limit(2,"ore",0) and "Intake limit" in Slip.extraction(w,m).note,"Show a closed intake even with no loose ore to dispatch")
	check(n.set_limit(2,"ore",-1) and n.enqueue(1,"ore",1,1)=="","Only the paid run remains")
	for i in 22:
		if n.links[14].packets:break
		n.step(n.TICK)
	var belt:Dictionary=n.links[14]
	check(m.stock.is_empty() and belt.packets.size()==1 and m.reserved==0,"One physical ore parcel left the tray")
	var machines:Dictionary=n.machines.duplicate(true)
	var links:Dictionary=n.links.duplicate(true)
	slip=Slip.extraction(w,m)
	check(not slip.active and "Order complete" in slip.state and "powered work" not in slip.note,"No countdown across a finite order boundary")
	check("On line 014 · 1 × "+w.item("ore") in slip.note and "In transit" in slip.note,"Show actual material, units and line number")
	check(machines==n.machines and links==n.links,"Reading does not reserve or move stock")
	belt.enabled=false
	slip=Slip.extraction(w,m)
	check("Closed" in slip.note and "On line 014" in slip.note and "In transit" not in slip.note,"Stopped belt keeps its parcel without promising movement")
	belt.enabled=true
	n.held[2]=true
	slip=Slip.extraction(w,m)
	check("District in refuge" in slip.note and "On line 014" in slip.note and "In transit" not in slip.note,"Held receiver freezes a real parcel")
	n.held.erase(2)
	n.step(belt.transit+1.)
	check("On line" not in Slip.extraction(w,m).note and n.machines[2].stock.get("ore")==1,"Arrivals disappear from the line ledger")
	belt.enabled=false
	check(n.enqueue(1,"ore",1,1)=="","Make one loose parcel")
	n.step(n.cycle_seconds(m))
	check(m.stock.get("ore")==1 and Slip.extraction(w,m).is_empty(),"No empty-tray advice over real transferable stock")
	check(n.add(4,"bore",Vector3.LEFT*12.,0.,"nickel"),"Install a gallery borer")
	slip=Slip.extraction(w,n.machines[4])
	check(slip.material=="nickel" and not slip.active and slip.state=="No power","Borer identifies its seam without promising a run")
	w.free()

func _init()->void:
	_empty_take()
	var w:=World.new()
	var n:=w.net
	var face:=Face.new()
	n.add(1,"depot",Vector3.ZERO,0.)
	n.add(2,"press",Vector3.RIGHT*8.,0.)
	n.add(3,"depot",Vector3.RIGHT*16.,0.)
	n.add(4,"solar",Vector3(4,0,10),0.)
	for id in [1,2,3]:check(n.wire(10+id,"power",4,id)=="","Power link")
	check(n.wire(17,"belt",1,2,"basalt")=="","Feed belt")
	check(n.wire(18,"belt",2,3,"tiles")=="","Output belt")
	check(n.enqueue_list(2,{"basalt_tiles":1,"press":1},1)=="","Two different recipes")
	var m:Dictionary=n.machines[2]
	var r:Dictionary=n.recipes.basalt_tiles
	n.machines[1].stock={"basalt":1}
	n.machines[3].stock={"tiles":n.machines[3].capacity}
	n.step(n.TICK)
	check(Face.state_line(w,m)=="In transit · "+w.item("basalt"),"Moving input is not a started run")
	var before:Dictionary=m.duplicate(true)
	var links:Dictionary=n.links.duplicate(true)
	var blocks:=face._blocks(w,m,r,n.drive_estimate(m))
	check("Belt 017 from 001" in str(blocks[0].lines) and "On line 017 · 1 × "+w.item("basalt") in str(blocks[0].lines),"Actual input cargo and source")
	check("2 × "+w.item("tiles") in str(blocks[0].lines),"Mounted recipe yield")
	check("Belt 018 to 003" in str(blocks[2].lines) and "017" not in str(blocks[2].lines),"Output direction")
	check(m==before and links==n.links,"Readings leave machine and manifests intact")
	n.links[17].enabled=false
	n.step(n.TICK)
	check(Face.state_line(w,m).begins_with("Waiting for") and "Closed" in str(Face._line_readings(w,m,true)),"Closed line retains cargo without promising delivery")
	n.links[17].enabled=true
	for tick in 60:
		n.step(n.TICK)
		if not m.batch.is_empty():break
	check(m.batch=={"basalt":1} and Face.state_line(w,m)=="Running · "+r.name,"Paid batch")
	m.enabled=false
	n.step(n.TICK)
	check(Face.state_line(w,m)=="Breaker open" and m.batch=={"basalt":1},"Held batch")
	m.enabled=true
	n.step(10.-2.*n.TICK)
	check(m.made.is_empty() and m.progress>0.,"No early output")
	n.step(n.TICK)
	check(m.recipe=="press" and m.made=={"tiles":2} and m.progress==0.,"Ten powered seconds to recipe rollover")
	check(Face.state_line(w,m)=="Waiting for "+w.item("ore"),"Previous running flag cannot start the next order")
	check("Receiving buffer full" in str(Face._line_readings(w,m,false)),"Downstream backpressure")
	blocks=face._blocks(w,m,n.recipes.press,n.drive_estimate(m))
	check("outside recipe" in str(blocks[0].lines),"Old filter cannot feed the new job")
	check(Face._tray_count(m,n.recipes.press)==2 and w.item("tiles")+" × 2" in blocks[2].lines[0],"Prior output remains visible after tool change")
	m.stock={"ore":2,"tiles":m.capacity-2}
	check(Face.state_line(w,m).begins_with("Ready"),"Full store can still make a frame")
	n.step(n.cycle_seconds(m))
	check(Face.state_line(w,m)=="Order complete · Powered idle" and m.made.frame==1,"Finite order ends once")
	n.enqueue(2,"basalt_tiles",1,1)
	m.stock={"basalt":1,"tiles":m.capacity-1}
	n.step(n.TICK)
	check(m.status=="Output blocked" and Face.state_line(w,m).begins_with("Output full"),"Expanding recipe needs space")
	check("Free 1 more" in face._blocks(w,m,r,n.drive_estimate(m))[2].qualifier,"Count only extra output slots")
	n.withdraw(2,"tiles",1)
	check(Face.state_line(w,m).begins_with("Ready"),"Transfer clears stale block before dispatch")
	# The first mine is a distinct machine. Low sunlight on a wired grid
	# must not send the player back out to lay a duplicate cable.
	check(n.add(5,"digger",Vector3(4,0,24),0.,"ore"),"Install the ore miner")
	var mine:Dictionary=n.machines[5]
	var op:Dictionary=n.recipes[mine.recipe]
	var overview:Array=face._blocks(w,mine,op,n.drive_estimate(mine))
	check(overview[0].name=="Ore hopper" and overview[1].name=="Auger drive","Miner has its own working parts")
	check(overview[0].action=="Start belt" and "No outbound line" in overview[0].lines,"Direct extraction offers a belt instead of tracing an impossible input")
	check(n.wire(26,"belt",5,3)=="","Install outbound belt")
	check("Belt 026 to 003" in str(face._blocks(w,mine,op,n.drive_estimate(mine))[0].lines),"Display destination at the hopper")
	check(blocks[0].action=="Trace supply","Press can still trace its feed")
	check(overview[3].action=="Connect power" and overview[3].priority,"Focus the unwired breaker")
	check(n.wire(25,"power",4,5)=="","Attach a real lead")
	n.step(.5,0.)
	overview=face._blocks(w,mine,op,n.drive_estimate(mine))
	check(not mine.powered and overview[3].action=="Inspect power" and not overview[3].priority,"Connected mine in shade offers the grid")
	check(Face.Equipment.part_names(m,"Tray")[1]=="Dies","Preserve press controls")
	w.free()
	print("Press operation · %d checks, %d failed"%[checks,failed])
	quit(1 if failed else 0)
