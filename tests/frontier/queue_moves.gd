extends SceneTree
## Queue editing through outages, parcel arrival, cancellation and reload.
const Net:=preload("res://scripts/frontier/industry/network.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func cell():
	var n:=Net.new()
	n.add(1,"solar",Vector3.ZERO,0.)
	n.add(2,"assembler",Vector3.RIGHT*9.,0.)
	check(n.wire(10,"power",1,2)=="","Power the precision cell")
	return n

func ids(m:Dictionary)->Array:
	return m.jobs.map(func(j):return j.id)

func blocked():
	var n=cell()
	n.enqueue_list(2,{"winding":2,"bearing":1,"coil":2},8)
	var m:Dictionary=n.machines[2]
	n.deliver_manual(2,"coil",2)
	n.deliver_manual(2,"seal",2)
	n.deliver_manual(2,"wire",4)
	n.step(16.)
	check(m.progress==0. and m.stock.winding==1 and m.jobs[0].remaining==1 and m.status=="Needs Field coil","Reproduce stalled second winding")
	var saved:Dictionary=n.snapshot()
	check(n.move_order(2,1)!="" and n.move_order(2,55)!="" and n.move_order(2,3,45)!="" and n.move_order(2,3,3)!="","Refuse stale or inconsistent references")
	check(saved==n.snapshot(),"Rejected commands do not mutate the station")
	check(n.move_order(2,3,1)=="" and ids(m)==[1,3,2] and not m.run_next,"Move behind a chosen order")
	check(n.move_order(2,3,2)=="" and ids(m)==[1,2,3],"Move to the end")
	check(n.move_order(2,3)=="" and ids(m)==[3,1,2] and m.recipe=="coil" and m.stock==saved.machines[2].stock,"Promote from a stall without refunding a finished run")
	check(not n.queue_missing(2).has("coil"),"Intermediate products cover the shortage")
	n.step(32.)
	check(m.stock=={"winding":2} and m.completed==2 and ids(m)==[2],"Coils feed the resumed order once")
	check(n.enqueue(2,"coil",1,8)=="" and ids(m)==[2,4],"Append keeps ID sequence")
	var legacy:Dictionary=n.snapshot()
	legacy.machines[2].erase("run_next")
	check(Net.new().restore(legacy),"Load queues from before reordering")

func upcoming():
	var n=cell()
	n.enqueue_list(2,{"winding":3,"coil":4},8)
	n.deliver_manual(2,"coil",2)
	n.deliver_manual(2,"seal",3)
	n.step(3.)
	var m:Dictionary=n.machines[2]
	var batch:Dictionary=m.batch.duplicate()
	var progress:float=m.progress
	check(progress>0. and m.reserved==1 and not batch.is_empty(),"First winding under way")
	n.step(2.,0.)
	check(n.move_order(2,2)=="" and m.run_next==2 and m.progress==progress and m.batch==batch,"A power loss cannot unspend an active run")
	check(n.queue_missing(2)=={"wire":8} and n.available_space(2,"coil")==0,"Cost current run, promoted job, then remaining windings")
	check(n.deliver_manual(2,"wire",99)==8 and n.manual_space(2,"wire")==0,"Load all future work once")
	var saved:Dictionary=bytes_to_var(var_to_bytes(n.snapshot()))
	var fresh:=Net.new()
	check(fresh.restore(saved),"Pending promotion reloads")
	var copy:Dictionary=fresh.machines[2]
	fresh.step(11.)
	check(copy.stock.winding==1 and copy.recipe=="coil" and ids(copy)==[2,1] and copy.jobs[1].remaining==2 and copy.jobs[1].total==3 and copy.run_next==0,"Hand over after a single paid run, resume original ID")
	var resumed:=Net.new()
	check(resumed.restore(fresh.snapshot()),"Non-monotonic order IDs reload")
	resumed.step(62.)
	var finished:Dictionary=resumed.machines[2]
	check(finished.jobs.is_empty() and finished.completed==2 and finished.stock=={"winding":3} and finished.made=={"coil":4,"winding":3},"Conserve all materials across two mid-order saves")
	check(n.cancel_order(2,1)=="" and m.run_next==0 and m.batch==batch,"Cancel a pending promotion without touching the paid run")
	check(n.cancel_order(2,0)=="" and m.stock=={"coil":2,"seal":3,"wire":8},"Return unspent materials once")
	check(n.cancel_order(2,0)!="" and m.stock.coil==2,"Ignore repeated cancellation")
	for key in ["duplicate","wrong","future","zero","recipe","marker","batch","progress"]:
		var bad:=saved.duplicate(true)
		var station:Dictionary=bad.machines[2]
		match key:
			"duplicate":station.jobs[0].id=2
			"wrong":station.run_next=1
			"future":station.jobs[0].id=3
			"zero":station.jobs[0].id=0
			"recipe":station.recipe="coil"
			"marker":station.run_next=true
			"batch":station.batch={}
			"progress":station.progress=0.
		check(not Net.new().restore(bad),"Reject malformed "+key)

func parcels():
	var n=cell()
	n.add(3,"depot",Vector3.RIGHT*25.,0.)
	n.wire(11,"power",1,3)
	n.enqueue_list(2,{"coil":2,"winding":1},8)
	check(n.wire(12,"belt",3,2,"wire",3)=="","Inbound wire conveyor")
	n.deposit(3,"wire",6)
	n.step(2.)
	var packets:Array=n.links[12].packets.duplicate(true)
	check(not packets.is_empty(),"Paid parcels in transit")
	check(n.move_order(2,2)=="" and n.links[12].packets==packets,"Preserve conveyor manifest")
	check(n.queue_missing(2).get("wire",0)==4-packets.size(),"Count in-flight materials once")
	n.step(40.)
	check(n.machines[2].stock.wire==packets.size() and n.machines[3].stock.wire==6-packets.size(),"Late parcels stay at destination")
	n.deliver_manual(2,"seal",1)
	check(n.move_order(2,1)=="","Promote the ingredient process again")
	n.step(64.)
	check(n.machines[2].stock=={"winding":1} and n.machines[3].stock=={"wire":2} and n.links[12].packets.is_empty(),"Exactly four wire consumed with no stranded parcels")

func change_of_plan():
	var n=cell()
	n.enqueue_list(2,{"coil":3,"bearing":1,"winding":1},8)
	n.deliver_manual(2,"wire",6)
	n.step(1.)
	var m:Dictionary=n.machines[2]
	check(n.move_order(2,3)=="" and m.run_next==3 and ids(m)==[1,3,2],"Set the next process")
	check(n.move_order(2,2)=="" and m.run_next==2 and ids(m)==[1,2,3],"Replace a pending promotion")
	check(n.move_order(2,2,1)=="" and m.run_next==0,"Move after all runs instead")
	n.step(7.)
	check(m.jobs[0].remaining==2 and m.recipe=="coil" and not m.progress,"No unexpected interruption")
	n.step(1.)
	check(n.move_order(2,3)=="" and n.cancel_order(2,0)=="" and m.run_next==0,"Cancelling the active run clears its interruption")
	check(ids(m)==[3,2] and m.stock=={"coil":1,"wire":4} and m.batch.is_empty(),"Only return the unfinished run")
	check(n.move_order(2,1)!="" and n.move_order(2,2,1)!="" and ids(m)==[3,2],"A stale menu cannot move the replacement order")
	n.configure(2,"coil")
	n.enqueue_list(2,{"coil":2,"bearing":1},8)
	n.step(1.)
	check(n.move_order(2,5)=="" and m.run_next==5,"New IDs after changing tools")
	check(n.configure(2,"coil")=="" and not m.run_next and m.batch=={"wire":2},"Switching to continuous production keeps the paid batch")
	n.step(15.)
	check(m.made.coil==3 and m.stock=={"coil":3},"No material recovered twice across mode changes")

func _init():
	blocked()
	upcoming()
	parcels()
	change_of_plan()
	print("Queue reorder  ",checks," checks  ",failures," failures")
	quit(int(failures>0))
