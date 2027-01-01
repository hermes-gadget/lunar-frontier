extends "res://tests/frontier/town_supply.gd"
## Controlled campus, two resident leads, clear daylight and three stored
## water units. Field visits move the fixture straight to real cave seams.
## No remote production, credited extraction, learned methods or free orders.
const CoreKit:=preload("res://scripts/frontier/sim/cores.gd")
const Assay:=CoreKit.Assays

class Campus extends Trial:
	signal milestone(key:String)
	var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new()
	var geo:=preload("res://scripts/frontier/geo/region.gd").new()
	var actor:={"position":Vector3.ZERO}
	var camera:={"position":Vector3.ZERO}
	var work:={"mast":0}
	var ops:={"history":[],"collection":preload("res://scripts/frontier/sim/specimens.gd").new()}
	var sites:={10:{"id":10,"kind":"hearth","pos":Vector3.ZERO}}
	var source_names:={1:"Field pack"}
	var visor:={"order":""}
	var sandbox:=false
	var unlimited:=false
	var hab=self
	var works=self
	var audio=self
	var channel=self
	var elapsed:float:
		get:return net.clock
	func era()->int:return career.era
	func goods(stock:Dictionary)->String:return str(stock)
	func offer(_id:String)->void:pass
	func one(_id:String)->void:pass
	func sources(_at:Vector3)->Array:return [{"id":1,"stock":pilot.cargo}]
	func available(_at:Vector3)->Dictionary:return pilot.cargo.duplicate()
	func stations_at(at:Vector3,kind:String)->Array:
		return [10] if kind=="lab" and at.length()<2. and net.machines[10].powered else []

func _site(w:Campus,id:int,kind:String,x:int,z:int,mineral:="")->bool:
	var n:=w.net
	if not verify(n.cards[kind].era<=w.era() and n.add(id,kind,Vector3(x,0,z),0.,mineral),"Available plant "+kind):return false
	if id==1:return true
	var reason:=n.wire(100+id,"power",1,id)
	return verify(reason=="","Feed %d  "%id+kind+"   "+reason)

func _qualify(w:Campus)->bool:
	var n:=w.net
	var c:=w.career
	c.era=4
	c.crew=2
	c.staff_ok=true
	c.housing.home=10
	w.freight.riding=false
	w.pilot.items=n.items
	n.consumer(10,Vector3.ZERO,2.8)
	# Fission opens in the following era. Three tracking arrays leave two
	# real sources available when the current primary is taken offline.
	for row in [[1,"tracking",0,-16],[2,"tracking",18,-16],[6,"tracking",-18,-16],
			[4,"press",-60,0],[5,"store",-12,0],[7,"mast",-70,-20],[8,"mast",70,-20]]:
		if not _site(w,row[0],row[1],row[2],row[3]):return false
	if not _site(w,3,"digger",-101,0,"ore"):return false
	if not verify(n.wire(110,"power",1,10)=="" and n.wire(199,"power",6,10)=="","Dual feed at Hearth"):return false
	if not verify(n.configure(4,"press")=="" and n.wire(201,"belt",3,4,"ore",2)=="" and n.wire(202,"belt",4,5,"frame",2)=="","Frame line"):return false
	n.step(195.)
	c.measure_sites(n)
	var q:=Proof.report(w)
	if not verify(c.powered_sites==2 and q.trips==0 and q.ready and q.parcels>=12 and q.source>0,"Local deliveries and two working relays "+str(q)):return false
	# Pay the prior stage's actual handover from controlled starting stock.
	var bill:Dictionary=c.demand().duplicate()
	for key:String in bill:
		if not verify(w.pilot.retain(key,bill[key])==bill[key],"Pack "+key):return false
	c.deliver(w,10)
	if not verify(c.outstanding().is_empty() and c.era==4 and c.current_topic=="continuity","Shipment alone cannot qualify the campus"):return false
	var before:int=n.machines[5].stock.frame
	var count:int=n.produced.frame
	Proof.toggle(w,10,q.source)
	if not verify(c.service.get("status")=="active","Start real disruption"):return false
	pulse(w,40)
	var actual:=n.grid.dispatch(10)
	if not verify(n.grid.withheld==q.source and n.machines[q.source].generation==0. and actual.get("source",0)>0 and actual.source!=q.source and actual.total>=2.79,"Backup carries the occupied home"):return false
	verify(c.era==4 and not c.refresh(w),"Forty seconds cannot complete the watch")
	pulse(w,36)
	if not verify(c.service.status=="passed" and c.service.received and not n.grid.withheld and n.machines[5].stock.frame>before and n.produced.frame>count,"Keep pressing and delivering under isolation"):return false
	c.review(w)
	if not verify(c.era==5 and c.receipts.back().delivered==bill,"Automatic unlock from paid handover and continuity"):return false
	print("Campus   ",before," → ",n.machines[5].stock.frame," frames   ",q.source," → ",actual.source,"   ",c.service.elapsed," s")
	return true

func _learn(w:Campus,key:String,id:int)->bool:
	var n:=w.net
	var code:="assay_"+key
	if not verify(code not in n.options(id,w.era()) and n.enqueue(id,code,1,w.era())!="","No recipe before field work "+key):return false
	var marks:=w.geo.nearest(key,w.geo.spawn,3,"seam")
	for d:Dictionary in marks:
		w.actor.position=d.pos+Vector3.UP*.1
		w.camera.position=d.pos+Vector3.UP*1.6
		if CoreKit.site(w,key).get("id")!=d.id:continue
		var charge:float=w.pilot.charge
		var note:=CoreKit.take(w,key,d.id)
		if not verify(w.pilot.cargo.get("core_"+key)==1 and is_equal_approx(charge-w.pilot.charge,CoreKit.ENERGY),"Acquire "+key+"   "+note):return false
		verify(CoreKit.teach(w,key).contains("Return") and not n.learned.has(code),"Cannot calibrate in the cave")
		w.actor.position=Vector3.ZERO
		var status:=CoreKit.teach(w,key)
		return verify(code in n.options(id,w.era()) and not w.pilot.cargo.has("core_"+key),"Spend core at local lab   "+status)
	return verify(false,"No reachable deep seam for "+key)

func _mill(w:Campus)->bool:
	var n:=w.net
	for row in [[11,"tracking",30,-16],[12,"tracking",42,-16],[13,"tracking",54,-16],
			[14,"radiator",16,30],[15,"radiator",30,30],[16,"tank",-34,56],
			[17,"foundry",-8,26],[18,"reclaimer",-8,48],[19,"warehouse",36,48]]:
		if not _site(w,row[0],row[1],row[2],row[3]):return false
	if not _site(w,20,"digger",-64,32,"basalt") or not _site(w,21,"digger",-62,50,"silica"):return false
	w.geo.configure(87436,0)
	if not _learn(w,"nickel",17) or not _learn(w,"zircon",18):return false
	if not verify(n.deposit(16,"water",3)==3,"Finite process water"):return false
	var orders:={17:["assay_nickel",4],18:["assay_zircon",3],20:["basalt",21],21:["silica",21]}
	for id:int in orders:
		if not verify(n.enqueue(id,orders[id][0],orders[id][1],w.era())=="","Queue "+str(orders[id])):return false
	# The original mine still supplies the press while a second belt
	# branches off to the foundry. Both plants draw from the basalt head.
	var feeds:=[[3,17,"ore",28],[20,17,"basalt",12],[20,18,"basalt",9],
		[21,18,"silica",21],[16,18,"water",3],[17,19,"",16],[18,19,"",12]]
	for i in feeds.size():
		var edge:Array=feeds[i]
		var result:=n.wire(301+i,"pipe" if i==4 else "belt",edge[0],edge[1],edge[2],2)
		if not verify(not result,"Campus line "+str(edge)+" "+result):return false
	var frames:int=n.produced.frame
	# The ore branch and both consumers of basalt share their miners.
	# Save on a real work tick rather than assuming a fixed feed delay.
	for _tick in 480:
		n.step(.5)
		if n.machines[17].batch:break
	if not verify(n.machines[17].batch==n.recipes.assay_nickel.inputs and not n.produced.has("nickel"),"First charge physically committed before credit"):return false
	verify(w.career.checks(w).all(func(row):return not row.done if row.topic.begins_with("mine/") else true),"Calibration alone earns no extraction")
	var restored:=Net.new()
	if not verify(restored.restore(n.snapshot()),"Restore belts, production and charged batch"):return false
	w.net=restored
	n=restored
	if not verify(Assay.valid({"industry":n.snapshot(),"career":w.career.snapshot(),"geography":w.geo.snapshot()}),"Both calibrated methods survive reload"):return false
	n.step(720.)
	for i in feeds.size():
		var lane:Dictionary=n.links[301+i]
		verify(lane.delivered==feeds[i][3] and lane.packets.is_empty(),"Exact transfers "+str(feeds[i])+" got "+str(lane.delivered))
	for id in [16,17,18,20,21]:
		var m:Dictionary=n.machines[id]
		verify(not m.batch and not m.stock and not m.jobs,"No stranded inputs or outputs "+str(id)+" "+m.status)
	var cargo:Dictionary=n.machines[19].stock
	verify(cargo=={"nickel":8,"zircon":6,"tailing":14},"Stored products and all residue "+str(cargo))
	verify(n.machines[17].made=={"nickel":8,"tailing":8} and n.machines[18].made=={"zircon":6,"tailing":6},"Four foundry and three recovery batches")
	verify(n.produced.frame>frames and not n.machines.values().any(func(m):return m.kind=="bore"),"Local frame production continues without remote boring")
	var credited:=[]
	for row:Dictionary in w.career.checks(w):
		if row.done and row.topic in ["mine/nickel","mine/zircon"]:credited.append(row.topic)
	print("Campus   ",cargo,"   ",credited)
	return verify(credited.size()==2 and w.career.era==5 and not w.career.refresh(w),"Actual extraction objectives met, remaining crew and shipment still due")

func _initialize()->void:
	var w:=Campus.new()
	w.add_child(w.geo)
	if _qualify(w):_mill(w)
	w.free()
	print("Local campus   ",checks," checks   ",failed," failures")
	quit(int(failed>0))
