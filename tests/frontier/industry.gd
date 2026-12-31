extends SceneTree
const Network=preload("res://scripts/frontier/industry/network.gd")
const Kits=preload("res://scripts/frontier/sim/mining_kit.gd")
const Haul=preload("res://scripts/frontier/ui/haul.gd")

class Programme extends Node:
	var net:=Network.new()
	var career:=Haul.Career.new()
	var sandbox:=false
	func goods(stock:Dictionary)->String:return str(stock)

var failed:=0
var checks:=0

func check(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(reason)


func remote_kits()->void:
	var gate:={"ore":1,"silica":1,"basalt":1,"ice":3,"ilmenite":4,"sulphur":4,"nickel":5,"zircon":5}
	for key:String in gate:
		var n:=Network.new()
		var down:bool=gate[key]==5
		var unit:Dictionary=n.extraction(key,75 if down else 100)
		var plan:=Kits.lines(n,key,"gallery" if down else "portable")
		check(unit.hand==(key in ["ore","basalt","silica"]),"Hand access for "+key)
		check(unit.machine==("bore" if down else "digger") and unit.era==gate[key] and unit.scan+1==unit.era,"Advance survey for "+key)
		check(n.add(1,unit.machine,Vector3.ZERO,0.,key),"Mount equipment for "+key)
		var m:Dictionary=n.machines[1]
		if down:check(n.set_pace(1,75),"Match the proposed borer setting")
		var banks:int=plan["design/battery"]
		check(banks<=plan["item/wire"] and banks<=plan["item/cell"],"One lead and cell per bank")
		var bill:=0
		for i in banks:
			check(n.add(i+2,"battery",Vector3(8.,0.,8.*i),0.),"Connect remote reserve")
			n.machines[i+2].charge=n.Grid.STORAGE.battery[3]
			check(n.wire(i+10,"power",i+2,1)=="","Energise remote cut")
			bill+=n.links[i+10].cost.wire
		check(bill<=plan["item/wire"],"Enough cable in the kit")
		n.step(unit.seconds-n.TICK,0.)
		check(m.stock.is_empty() and m.powered and is_equal_approx(m.kw,unit.kw),"Power and no early output "+key)
		n.step(n.TICK,0.)
		check(m.stock.get(key,0)==unit.batch,"First batch from the kit in shadow · "+key)
		check(is_equal_approx(n.inspect(1).output[key],unit.rate),"Planned and installed yield "+key)
	var prior:={"item/cell":7,"design/digger":1,"item/cartridge":3}
	var joined:=Kits.merge(prior,Kits.MINE)
	check(joined["item/cell"]==7 and joined["design/digger"]==1 and joined["item/cartridge"]==3,"No loss or duplicate")
	check(prior.size()==3 and Kits.merge(joined,Kits.MINE)==joined,"Side-effect free and idempotent")
	check(not Kits.lines(Network.new(),"zircon","portable") and not Kits.lines(Network.new(),"unknown","mine"),"No incompatible survey loads")

func mine_rates()->void:
	var n:=Network.new()
	for key:String in n.book.RAW:
		for kind in ["digger","bore"]:
			if kind=="digger" and n.extractor_for(key)!="digger":continue
			for boost in 4:
				var id:=n.machines.size()+1
				if not n.add(id,kind,Vector3.RIGHT*10.*id,0.,key):
					check(false,"Missing extraction for "+key)
					continue
				var m:Dictionary=n.machines[id]
				m.boost=boost
				var cycle:float=n.cycle_seconds(m)
				var rate:float=n.inspect(id).output[key]
				for tick in roundi(cycle/n.TICK)-1:n._run(m)
				check(m.stock.is_empty(),"No early "+key)
				n._run(m)
				check(is_equal_approx(rate,m.stock.get(key,0)*60./cycle),"Indicated rate for "+kind+" "+key+" at boost "+str(boost))

func physical_ports()->void:
	var n:=Network.new()
	for i in 4:
		var kind:String=["depot","separator","depot","tracking"][i]
		var p:Vector3=[Vector3.LEFT*10.,Vector3.ZERO,Vector3.RIGHT*10.,Vector3.BACK*10.][i]
		check(n.add(i+1,kind,p,0.),"Place "+kind)
	for id in [1,2,3]:check(n.wire(10+id,"power",4,id)=="","Power "+str(id))
	check(n.configure(2,"argon")=="","Prepare a gas order")
	check(n.has_port(2,"pipe",true) and n.has_port(2,"belt",true),"Fit gas and solid outlets together")
	check(n.wire(20,"belt",1,2,"zircon")=="","Fit solid feed before starting a solid job")
	check(n.wire(21,"belt",2,3,"zirconia")=="","Fit product belt for a future order")
	check(n.can_wire("belt",2,3,"bit")!="","Never advertise a product from an unrelated machine")
	check(n.deposit(1,"zircon",2)==2,"Supply zircon")
	n.step(30.)
	check(n.machines[2].stock.is_empty() and n.machines[1].stock.zircon==2,"A gas order never pulls zircon")
	check(n.configure(2,"zirconia")=="","Change from gas to solids")
	n.step(90.)
	check(n.machines[3].stock.get("zirconia")==6,"Use the preinstalled belts once compatible")
	check(n.configure(2,"argon")=="" and Network.new().restore(n.snapshot()),"Reload the same lines under a different recipe")
	check(n.add(5,"bore",Vector3.LEFT*20.,0.,"zircon"),"Dedicated bore")
	check(n.can_wire("belt",5,1,"nickel")!="","A zircon seam cannot produce nickel")

func extraction_targets()->void:
	var w:=Programme.new()
	var haul:=Haul.new()
	w.career.era=5
	var price:=haul.quote(w,5,6)
	check(price.total.nickel==4 and price.total.zircon==2,"Only price shipment inputs")
	check(price.extraction.nickel.left==8 and price.extraction.zircon.left==6,"Show both programme cuts")
	var n:=w.net
	n.add(1,"bore",Vector3.ZERO,0.,"nickel")
	n.set_pace(1,75)
	for i in [2,3]:
		n.add(i,"battery",Vector3.RIGHT*i*5.,0.)
		n.machines[i].charge=Network.Grid.STORAGE.battery[3]
		n.wire(i+10,"power",i,1)
	n.add(4,"depot",Vector3.BACK*8.,0.)
	var seconds:=n.cycle_seconds(n.machines[1])
	n.step(3.*seconds,0.)
	check(n.withdraw(1,"nickel",3)==3 and n.deposit(4,"nickel",3)==3,"Handle three real parcels")
	var stored:=n.snapshot()
	var partial:=haul.quote(w,5,6)
	check(partial.extraction.nickel.made==3 and partial.extraction.nickel.left==5,"Transfers neither erase nor award extraction")
	check(n.snapshot()==stored and price.total==partial.total and price.mass==partial.mass,"A quote moves nothing and keeps gross costs")
	w.career.deliveries=Haul.Career.SHIPMENTS[5].duplicate()
	var paid:=haul.quote(w,5,5)
	check(paid.total.is_empty() and paid.mass==0. and paid.extraction.nickel.left==5,"Extraction can outlast the order")
	n.step(5.*seconds,0.)
	var complete:=haul.quote(w,5,5)
	check(complete.extraction.nickel.left==0 and w.career.checks(w)[0].done,"Eighth parcel satisfies both displays")
	check(complete.extraction.zircon.left==6 and not w.career.checks(w)[1].done,"Independent zircon progress")
	n.step(seconds,0.)
	n.remove(1)
	var extra:=haul.extraction(w,"nickel")
	check(extra.made==9 and extra.left==0,"Keep earned overproduction after removing the borer")
	w.career.deliveries.clear()
	w.career.era=6
	check(not haul.quote(w,6,6).extraction,"Do not revive retired targets")
	w.career.era=1
	check(haul.quote(w,1,2).extraction.ore.left==1,"Hand samples cannot replace a powered run")
	check(haul.quote(w,3,3).extraction.ice.left==12,"Price a locked era with its machine goal")
	w.sandbox=true
	check(not haul.quote(w,1,6).extraction,"No programme targets in sandbox")
	w.free()

func _init()->void:
	extraction_targets()
	remote_kits()
	mine_rates()
	physical_ports()
	var net=Network.new()
	check(net.add(1,"digger",Vector3.ZERO,0.,"ore"),"digger")
	check(net.add(2,"press",Vector3.RIGHT*8,0.),"press")
	check(net.add(3,"depot",Vector3(16,8,0),0.),"depot")
	check(net.add(4,"solar",Vector3(4,0,10),0.),"solar")
	check(net.add(5,"battery",Vector3(12,0,10),0.),"battery")
	for i in [1,2,3,5]:check(net.wire(10+i,"power",4,i)=="","wire")
	for point in net.links[11].path:check(point.y>3.6,"Walk and drive under power spans")
	check(net.wire(17,"belt",1,2)=="","line")
	check(net.wire(18,"belt",2,3)!="","reject steep route")
	check(net.wire(18,"lift",2,3)=="","lift")
	net.step(120.)
	print(net.produced," ", net.machines[3].stock)
	check(net.produced.get("ore")==30 and net.produced.ore==int(120./net.recipes.ore.seconds),"Ore rate · 15/min")
	check(net.machines[3].stock.get("frame",0)>=12,"Frame arrival")
	var order:Dictionary=net.plan("frame",11,1,{"frame":6,"ore":2})
	check(order.used=={"frame":6,"ore":2} and order.missing=={"ore":8},"Planner explains local deductions")
	var m:Dictionary=net.machines[2]
	var previous:Dictionary=m.stock
	m.stock={"ore":1}
	var active:bool=m.running
	m.running=true
	check(net._idle_status(net.links[18])=="Waiting for next batch","Press inputs do not trigger false delivery faults")
	m.stock={"frame":1}
	check(net._idle_status(net.links[18])=="Queued for pickup","Healthy line has usable stock")
	m.stock=previous
	m.running=active
	var reserve:float=net.machines[5].charge
	check(reserve>0.,"Surplus stored")
	net.step(2.,0.)
	check(net.machines[5].charge<reserve and net.machines[2].powered,"Bank carries press through shade")
	var state:Dictionary=net.snapshot()
	var other:=Network.new()
	check(other.restore(bytes_to_var(var_to_bytes(state))),"Round trip")
	net.step(120.)
	for i in 7200:other.step(1./60.)
	check(net.snapshot()==other.snapshot(),"Clock partition invariance and exact reload")
	check(net.inspect(2).demand.ore>6. and net.inspect(2).delivered.ore>0,"Inspection rates")
	var raw:Dictionary={}
	for id in [2,1,3]:net.merge(raw,net.remove(id))
	check(raw.frame==net.produced.frame and raw.get("ore",0)+2*raw.frame==net.produced.ore,"Dismantle exactly once")
	check(net.remove(2).is_empty(),"No double refund")
	grid_case()
	fluids()
	sort_case()
	process_case()
	recovery()
	print("%s checks, %s failures"%[checks,failed])
	quit(int(failed>0))


func grid_case()->void:
	var n:=Network.new()
	n.add(1,"solar",Vector3.ZERO,0.)
	n.consumer(2,Vector3.RIGHT*9.,3.,1)
	n.consumer(3,Vector3.LEFT*8.,3.,0)
	n.wire(4,"power",1,2)
	n.wire(5,"power",1,3)
	n.step(1.)
	check(n.machines[3].powered and not n.machines[2].powered,"Protect life support")
	check(n.forecast(2).loss>0. and n.forecast(3).shed==[2],"Power losses and shedding")
	n.links[5].enabled=false
	n.step(1.)
	check(n.machines[2].powered and not n.machines[3].powered,"Break and restore")
	n.clock=1859.
	check(n.event_in()==1.,"Early warning")
	n.step(1.)
	check(n.event_in()==0. and not n.machines[2].powered,"Event disruption")
	n.step(90.,func(_p:Vector3)->bool:return true)
	check(n.machines[2].powered,"Automatic recovery")
	n.add(6,"fission",Vector3.BACK*10.,0.)
	n.step(65.)
	check(n.machines[6].tripped,"Thermal overload")
	n.add(7,"radiator",Vector3.BACK*20.,0.)
	n.wire(8,"power",6,7)
	n.step(160.)
	check(not n.machines[6].tripped and n.machines[7].powered,"Automatic cooling")
	var stack:=Network.new()
	stack.add(1,"fuel_cell",Vector3.ZERO,0.)
	stack.consumer(2,Vector3.RIGHT*10.,3.)
	stack.deposit(1,"oxygen",1)
	stack.deposit(1,"hydrogen",1)
	stack.wire(3,"power",1,2)
	stack.step(55.)
	check(stack.machines[2].powered and stack.machines[1].stock=={"water":1},"Finite fuel to useful power")
	stack.step(10.)
	check(not stack.machines[2].powered,"Fuel depleted")


func fluids()->void:
	var n:=Network.new()
	n.add(1,"tank",Vector3.ZERO,0.)
	n.add(2,"pump",Vector3.RIGHT*5,0.)
	n.add(3,"tank",Vector3(14,40,0),0.)
	n.add(4,"solar",Vector3(2,0,12),0.)
	for i in [1,2,3]:n.wire(10+i,"power",4,i)
	check(n.deposit(1,"water",8)==8 and n.deposit(1,"oxygen",1)==0,"Reservoir product separation")
	check(n.wire(5,"belt",1,3)!="","Reject inappropriate belt")
	check(n.wire(5,"pipe",1,3,"water")=="","Accept fluid pipe")
	n.step(20.)
	check(n.machines[1].stock.water==8 and n.links[5].head<0.,"Insufficient head")
	n.unwire(5)
	n.wire(6,"pipe",1,2,"water")
	n.wire(7,"pipe",2,3,"water")
	n.step(56.)
	check(n.machines[3].stock.get("water")==8,"Booster overcomes head")
	n.withdraw(3,"water",8)
	n.deposit(3,"oxygen_liquid",2)
	n.step(90.,0.)
	check(n.machines[3].stock=={"oxygen_liquid":1,"oxygen":1},"Boil-off conserves mass")


func sort_case()->void:
	var n:=Network.new()
	n.add(1,"solar",Vector3.ZERO,0.)
	for i in [2,3,4]:
		n.add(i,"depot",Vector3(i*9,0,10),0.)
		n.wire(10+i,"power",1,i)
	n.wire(5,"belt",2,3,"ore")
	n.wire(6,"belt",2,4,"ore")
	n.deposit(2,"ore",14)
	n.deposit(2,"frame",6)
	n.step(50.)
	check(n.machines[3].stock.ore==7 and n.machines[4].stock.ore==7 and n.machines[2].stock.frame==6,"Fair split and item filter")
	n.withdraw(3,"ore",7)
	n.withdraw(4,"ore",7)
	n.links[6].priority=2
	for i in 5:
		n.deposit(2,"ore",1)
		n.step(8.)
	n.step(10.)
	check(n.machines[3].stock.ore==5 and not n.machines[4].stock.has("ore"),"Priority when sending sparse items")
	n.deposit(2,"ore",1)
	n.step(.5)
	check(n.upgrade(5,3)=="" and n.reverse(5)=="","Upgrade and reverse")
	n.step(20.)
	check(int(n.machines[2].stock.get("ore",0))+int(n.machines[3].stock.get("ore",0))+int(n.machines[4].stock.get("ore",0))+n.links[5].packets.size()+n.links[6].packets.size()==6,"In-flight conservation")
	n.links[5].enabled=false
	n.deposit(4,"ore",240)
	n.deposit(2,"ore",10)
	n.step(20.)
	check(n.machines[2].stock.get("ore",0)>=10,"Full depot blocks upstream")


func process_case()->void:
	var n:=Network.new()
	n.add(1,"press",Vector3.ZERO,0.)
	n.add(2,"solar",Vector3.RIGHT*8.,0.)
	n.wire(3,"power",1,2)
	check(n.deposit(1,"glass",1)==0 and n.deposit(1,"ore",4)==4,"Manual feed")
	n.step(n.recipes.press.seconds*.5)
	check(n.machines[1].batch=={"ore":2} and n.machines[1].progress>0.,"Half-made frame held inside the die")
	check(n.configure(1,"tiles")=="" and n.machines[1].stock.ore==4,"Tool change returns unspent batch")
	check(n.configure(1,"motor")!="","Wrong tool")
	n.step(20.)
	check(n.withdraw(1,"tiles",4)==4 and n.machines[1].stock.ore==2,"Manual collection")
	check("reinforced" not in n.options(1),"Discovery gate")
	n.learned.reinforced=true
	check("reinforced" in n.options(1),"Discovered method")
	var bill:=n.plan("tanker",1)
	check(bill.unavailable.is_empty() and bill.missing.get("ice",0)>0 and bill.missing.get("nickel",0)>0,"Advisory multistage order")
	check(n.produced=={"tiles":4},"Planning never produces cargo")


func recovery()->void:
	var n:=Network.new()
	var press:=Network.new()
	press.add(9,"press",Vector3.ZERO,0.)
	var m:Dictionary=press.machines[9]
	var normal:=press.process_kw(m)
	press.deposit(9,"ore",4)
	var half:=roundi(press.cycle_seconds(m)/press.TICK/2.)
	for k in half:press._run(m)
	m.recovery=2
	check(is_equal_approx(press.process_kw(m),normal*1.30),"Separators draw 15% extra drive power each")
	for k in half:press._run(m)
	check(m.stock.frame==1 and is_equal_approx(m.residue.press,2.),"Retrofitting halfway recovers only its share of waste")
	for k in half:press._run(m)
	check(is_equal_approx(m.recovered_share,.25),"Half cycle with two inclusions")
	var saved:=press.snapshot()
	var resume:=Network.new()
	check(resume.restore(saved),"Restore a part-processed batch")
	m=resume.machines[9]
	m.recovery=0
	for k in half:resume._run(m)
	check(m.stock.frame==2 and is_equal_approx(m.residue.press,4.) and m.recovered_share==0.,"Removing an inclusion keeps only earlier work")
	saved.machines[9].recovered_share=.6
	check(not Network.new().restore(saved),"Invalid waste balance refused")
	var bare:=Network.new()
	bare.add(7,"digger",Vector3.ZERO,0.,"ore")
	var miner:Dictionary=bare.machines[7]
	var raw_kw:=bare.process_kw(miner)
	miner.recovery=3
	check(is_equal_approx(bare.process_kw(miner),raw_kw),"Bypass the recovery stage on an extractor")
	for i in roundi(bare.cycle_seconds(miner)/bare.TICK):bare._run(miner)
	check(miner.stock==bare.recipes.ore.outputs and miner.residue.is_empty(),"Never recover extra raw material from a seam")
	n.add(1,"press",Vector3.ZERO,0.)
	n.add(2,"solar",Vector3.RIGHT*8.,0.)
	n.wire(3,"power",1,2)
	n.machines[1].recovery=3
	n.deposit(1,"ore",6)
	n.step(60.)
	check(n.machines[1].stock.frame==5,"Recover only available discarded mass")
	check(not n.add(4,"digger",Vector3.LEFT*8.,0.,"nickel") and n.add(4,"bore",Vector3.LEFT*8.,0.,"nickel"),"Deep seam equipment")
