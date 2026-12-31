extends "res://tests/frontier/shop_floor.gd"
const Career:=preload("res://scripts/frontier/sim/career.gd")
const Proof:=Career.Proof
class Trial extends Node:
	var net:=Net.new()
	var career:=Career.new()
	var freight:={"transit":{"lines":{},"trips":0}}
	var messages:=[]
	func report(head,text):messages.append(head+" / "+text)

func install(w,spare:=true)->void:
	var n=w.net
	w.career.era=4
	w.career.staff_ok=true
	w.career.housing.home=10
	n.consumer(10,Vector3.ZERO,2.8)
	for u in [[1,"fission",Vector3(0,0,-14)],[2,"radiator",Vector3(-14,0,-14)],[3,"digger",Vector3(101,0,0)],[4,"press",Vector3(60,0,0)],[5,"store",Vector3(12,0,0)]]:
		verify(n.add(u[0],u[1],u[2],0.,"ore" if u[0]==3 else ""),"Install "+u[1])
		if u[0]!=1:verify(n.wire(100+u[0],"power",1,u[0])=="","Connect "+u[1])
	verify(n.wire(110,"power",1,10)=="","Protect home")
	if spare:
		n.add(6,"fission",Vector3(-22,0,0),0.)
		n.add(7,"radiator",Vector3(-22,0,-9),0.)
		verify(n.wire(106,"power",6,10)=="","Backup feed at home")
		verify(n.wire(107,"power",6,7)=="","Separate radiator")
	verify(n.wire(201,"belt",3,4,"ore",2)=="","Mine to press")
	verify(n.wire(202,"belt",4,5,"frame",2)=="","Press to stores")
	verify(n.configure(4,"press")=="","Factory die")
	n.step(195.)
	var reading:=Proof.report(w)
	print("Town   ",reading,"    ",n.machines[4].status)
	verify(reading.parcels>=12 and reading.ready and reading.trips==0,"Only real belt deliveries to the town")
	verify(Proof.toggle(w,10,999)!="" and not n.grid.withheld,"Reject out-of-date primary")
	Proof.toggle(w,reading.home,reading.source)
	verify(n.grid.withheld==1 and w.career.service.get("status")=="active","Open the primary source only")

func pulse(w,seconds:int)->void:
	for i in seconds*2:
		w.net.step(.5)
		Proof.step(w)
		if w.career.service.status!="active":break

func central()->void:
	var w:=Trial.new()
	install(w)
	if not w.career.service:
		w.free()
		return
	var initial:int=w.net.machines[5].stock.frame
	pulse(w,27)
	verify(w.net.grid.withheld==1 and w.net.machines[1].enabled and w.net.machines[1].generation==0.,"Leave the physical breaker alone")
	verify(w.net.grid.dispatch(10).get("source")==6 and w.net.machines[10].powered,"Actual backup dispatch")
	var snapshot:Dictionary={"career":w.career.snapshot()}
	verify(Proof.valid(snapshot),"Save in blackout")
	snapshot.industry=w.net.snapshot()
	verify(Proof.valid(snapshot),"Meter agrees with industry clock")
	snapshot.industry.clock=0.
	verify(not Proof.valid(snapshot),"Reject future outage")
	snapshot.erase("industry")
	var restored:=Trial.new()
	restored.career.restore(snapshot.career)
	restored.career.housing.home=10
	restored.career.staff_ok=true
	verify(restored.net.restore(w.net.snapshot()),"Cold power and cargo restore")
	Proof.apply(restored)
	verify(restored.net.grid.withheld==1,"Isolate before first post-load step")
	pulse(restored,53)
	verify(restored.career.service.status=="passed" and restored.career.service.received,"Town fed through the outage    "+str(restored.career.service))
	verify(restored.net.machines[5].stock.frame>initial and not restored.net.grid.withheld,"Actual replenishment and automatic restoration")
	verify(Proof.valid({"career":restored.career.snapshot()}),"Validate completion")
	Proof.toggle(w,10,1)
	verify(w.career.service.status=="aborted" and not w.net.grid.withheld,"Cancel restores source")
	restored.free()
	w.free()

func cuts()->void:
	var w:=Trial.new()
	install(w,false)
	if w.career.service:
		pulse(w,1)
		verify(w.career.service.status=="outage" and not w.net.grid.withheld,"No backup, no credit")
		w.net.step(.5)
		verify(w.net.machines[10].powered,"Reclose after failure")
	w.free()
	w=Trial.new()
	install(w)
	if w.career.service:
		w.net.links[202].enabled=false
		pulse(w,250)
		verify(w.career.service.status=="late" and not w.net.grid.withheld,"Power alone is insufficient")
	w.free()

func _initialize()->void:
	central()
	cuts()
	print("Continuity   ",checks," checks   ",failed," failures")
	quit(int(failed>0))
