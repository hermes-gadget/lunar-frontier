extends "res://tests/frontier/transit.gd"
const Record:=preload("res://scripts/frontier/industry/storage_record.gd")
const Mixed:=Dispatch.Mixed

func yard(kind:String)->void:
	w=Yard.new()
	root.add_child(w)
	w.works.w=w
	d=Dispatch.new()
	w.add_child(d)
	d.setup(w)
	w.transit=d
	w.net.grid.networks[0]={"cooling":0.,"dissipation":0.}
	for i in 2:
		station(i+1,"station",Vector3(300*i,0,0))
		station(i+5,kind,Vector3(300*i,0,12))
	expect(d.create(1,2,"ore")=="","Track")
	expect(Mixed.configure(d,d.lines[1001],5,6)=="","Configure from both local holds")
	expect(d.can_remove(6)!="","Protect the waiting bay")

func save()->void:
	var data:=d.snapshot()
	var industry:Dictionary=w.net.snapshot()
	expect(Dispatch.Returns.valid(data),"Valid trip record")
	expect(Record.valid(industry,data),"Archive conserves every box and its contents")
	var bad:=data.duplicate(true)
	bad.fleet[1002].load+=1
	expect(not Record.valid(industry,bad),"Reject forged quantity")
	d.restore(data)

func wait_mode(mode:String)->bool:
	for i in 900:
		rail_power(.5)
		if d.fleet[1002].mode==mode:return true
	printerr(d.fleet[1002])
	return false

func bulk()->void:
	yard("cargo_bay")
	var line:Dictionary=d.lines[1001]
	var n=w.net
	n.deposit(5,"ore",147)
	n.deposit(5,"frame",29)
	n.deposit(6,"wire",16)
	expect(Mixed.configure(d,line,5,6,{"ore":77,"frame":13},{"wire":8})=="","Forward and back filters")
	expect(Mixed.configure(d,line,5,6,{"ore":29},{"ore":13})!="","Reject cargo loop")
	expect(wait_mode("out"),"Real departure")
	expect(d.fleet[1002].load==90 and n.machines[5].stock=={"ore":70,"frame":16},"Only the paid quantities leave")
	expect(n.freight_reserved(6)=={"ore":77,"frame":13},"All cargo booked")
	expect(Mixed.configure(d,line,0,0)!="","In-flight load immutable")
	save()
	n.machines[6].powered=false
	expect(wait_mode("away"),"Coast into dock")
	rail_power(10.)
	expect(n.machines[6].stock=={"wire":16} and d.fleet[1002].load==90,"Dark hold refuses transfer")
	save()
	n.machines[6].powered=true
	expect(wait_mode("return"),"Pick up return goods")
	expect(n.machines[6].stock=={"ore":77,"frame":13,"wire":8} and d.fleet[1002].load==8,"Unload both kinds and collect returns")
	save()
	d.lines[1001].enabled=false
	rail_power(210.)
	expect(n.machines[5].stock=={"ore":70,"frame":16,"wire":8},"Return intact")
	expect(d.delivered=={"ore":77,"frame":13,"wire":8} and d.trips==2,"Receipt per leg")
	save()
	d.lines[1001].enabled=true
	expect(wait_mode("out"),"Reopen")
	d.recall(1001)
	rail_power(240.)
	expect(n.machines[5].stock=={"ore":70,"frame":16,"wire":8} and d.trips==2,"Recall is not a second delivery")
	expect(Mixed.configure(d,d.lines[1001],0,0)=="","Release terminals")
	expect(d.retire(1001)=="" and d.can_remove(6)=="","Retire after final unload")
	w.free()

func interrupted()->void:
	yard("cradle")
	var n=w.net
	var v:Dictionary=d.fleet[1002]
	var a:Dictionary=n.machines[5]
	a.clamped=true
	n.machines[6].clamped=true
	Mixed.dock(d,d.lines[1001],v,true,false)
	expect(not a.get("clamped",false),"Reopen the intake after a cancelled lift")
	expect(n.deposit(5,"wire",2)==2 and wait_mode("out"),"Replenish after a cancelled lift")
	d.recall(1001)
	rail_power(240.)
	expect(a.stock=={"wire":2} and a.box_id==5,"Recall restores the original box")
	expect(not n.machines[6].get("clamped",false),"Release the return platform")
	save()
	w.free()

func boxes()->void:
	yard("cradle")
	var n=w.net
	n.deposit(5,"ore",55)
	n.deposit(5,"wire",150)
	n.set_limit(5,"wire",149)
	expect(wait_mode("out"),"Lifting bed")
	expect(n.machines[5].box_id==0 and n.manual_space(5,"ore")==0,"Vacant cradle")
	expect(d.fleet[1002].manifest.box==5,"Serial travels on wagon")
	save()
	var fake:=d.snapshot()
	fake.fleet[1002].manifest.box=6
	expect(not Record.valid(n.snapshot(),fake),"Duplicate container rejected")
	expect(wait_mode("return"),"Swap boxes")
	expect(n.machines[6].box_id==5 and n.machines[6].stock=={"ore":55,"wire":150},"Whole box at destination")
	expect(d.fleet[1002].manifest.box==6 and d.fleet[1002].load==0,"Even an empty box comes back")
	save()
	d.recall(1001)
	rail_power(240.)
	expect(n.machines[5].box_id==6 and n.machines[5].stock.is_empty(),"Return exchange survives recall")
	expect(n.machines[5].limits.wire==149,"Quotas stay on the platform")
	save()
	w.free()

func _run()->void:
	bulk()
	interrupted()
	boxes()
	print("Mixed rail    ",checks," checks    ",faults," failures")
	quit(int(faults>0))
