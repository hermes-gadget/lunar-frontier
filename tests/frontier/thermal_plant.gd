extends SceneTree
## Meter heat through a real loop. Keep power and water accounting separate.
const Net:=preload("res://scripts/frontier/industry/network.gd")
var checks:=0
var failures:=0

func check(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)

func powered(n:Net,id:int,kind:String,pos:Vector3)->void:
	check(n.add(id,kind,pos,0.),"Install "+kind)
	check(n.wire(100+id,"power",1,id)=="","Wire "+kind)

func rig()->Net:
	var n:=Net.new()
	check(n.add(1,"fission",Vector3.FORWARD*14.,0.),"Power source")
	powered(n,9,"radiator",Vector3(-10.,0.,-14.))
	powered(n,2,"smelter",Vector3.ZERO)
	check(n.configure(2,"nickel_bar")=="","Select nickel")
	check(not n.set_jacket(2,true,2) and n.set_jacket(2,true,3),"Water technology prerequisite")
	check(not n.set_sieve(2,true,2) and n.set_sieve(2,true,3),"Fines collection prerequisite")
	return n

func budget(n:Net)->float:
	var energy:=0.
	for m:Dictionary in n.machines.values():
		energy+=m.get("water_kj",0.)+m.get("batch_kj",0.)+m.get("used_kj",0.)+m.get("rejected_kj",0.)
		energy+=m.get("jacket",{}).get("heat",0.)
	for line:Dictionary in n.links.values():
		for packet:Dictionary in line.packets:energy+=packet.get("heat_kj",0.)
	return energy

func reclaim()->void:
	var n:=rig()
	var m:Dictionary=n.machines[2]
	check(n.deposit(2,"water",1)==1,"One water parcel")
	n.step(60.)
	check(m.jacket.total==0. and m.stock=={"water":1},"No useful heat at idle")
	check(n.deposit(2,"nickel",1)==1,"Feed nickel")
	n.step(19.5)
	check(m.stock.water==1 and not m.stock.has("warm_water"),"Water remains local before discharge")
	check(is_equal_approx(m.kw,6.15) and is_equal_approx(m.jacket.total,35.1),"Pay for pump and collection")
	n.step(.5)
	check(m.stock=={"warm_water":1} and is_equal_approx(m.water_kj,36.),"One real hot return with 36 kJ")
	n.step(5.)
	check(m.stock.nickel_bar==2 and m.stock.mineral_fines==1,"Use actual residue once")
	check(m.water_kj<36. and m.water_kj>35.,"Hot outlet loses heat over time")
	check(not n.produced.has("water") and m.jacket.returned==1,"No synthetic freshwater")
	var stored:float=m.water_kj
	n.step(100.)
	check(is_equal_approx(m.jacket.total,36.) and budget(n)<stored,"Stopped plant never adds energy")
	var snapshot:=n.snapshot()
	snapshot.machines[2].water_kj=600.
	check(not Net.new().restore(snapshot),"Reject fabricated heat balance")

func circulation()->void:
	var n:=rig()
	powered(n,3,"radiator",Vector3.RIGHT*12.)
	check(n.configure(3,"water_rejection")=="","Set radiator to water return")
	check(n.wire(20,"pipe",2,3,"warm_water")=="","Hot side")
	check(n.wire(21,"pipe",3,2,"water")=="","Cold side")
	check(n.deposit(2,"nickel",3)==3 and n.deposit(2,"water",1)==1,"Prime with one parcel")
	n.step(105.)
	var m:Dictionary=n.machines[2]
	check(m.jacket.returned>=2 and n.links[21].delivered>=2,"Recirculate the same water")
	var parcels:int=n.links[20].packets.size()+n.links[21].packets.size()
	for station:Dictionary in [m,n.machines[3]]:
		for key in ["warm_water","water"]:
			parcels+=int(station.stock.get(key,0))+int(station.batch.get(key,0))
	check(parcels==1 and not n.produced.has("ice"),"Mass conserved across both pipes and cycles")
	check(n.machines[3].rejected_kj>0. and budget(n)<=m.jacket.total+.000001,"Radiator rejects only delivered heat")
	check(n.machines[3].stock.get("spent_coolant",0)==0,"Water does not create chemical return")

func scheduled_radiator()->void:
	var n:=rig()
	var m:Dictionary=n.machines[9]
	var coolant:={"recipe":"method_coolant_regeneration","sensor":9,"low":0,"high":2}
	var water:={"recipe":"water_rejection","sensor":9,"low":0,"high":2}
	check(n.set_program(9,[coolant,water],3)=="","Request both return circuits")
	n.step(.5)
	check(m.recipe==coolant.recipe and n.available_space(9,"warm_water")==1,"Prefetch one parcel for the second rule")
	check(n.available_space(9,"coolant")==0,"Do not import finished coolant")
	check(n.enqueue(9,coolant.recipe,1,3)=="" and n.available_space(9,"warm_water")==0,"Finite job owns intake")
	check(n.cancel_order(9,0)=="","Release the finite job")
	n.step(.5)
	n.refuge_recipes={9:coolant.recipe}
	check(n.available_space(9,"warm_water")==0,"Relief permit selects one return fluid")
	n.refuge_recipes={}
	check(n.wire(20,"pipe",2,9,"warm_water")=="" and n.wire(21,"pipe",9,2,"water")=="","Close the furnace loop")
	check(n.deposit(2,"nickel",3)==3 and n.deposit(2,"water",1)==1,"Prime the jacket")
	n.step(105.)
	check(n.links[21].delivered>=2 and m.get("rejected_kj",0.)>0.,"Missing spent coolant leaves water circulation available")
	check(n.set_program(9,[water,coolant],3)=="","Reverse rule priority")
	n.step(.5)
	check(m.recipe==water.recipe and n.deposit(9,"spent_coolant",2)==1,"Prefetch a single spent coolant with water first")
	n.step(8.)
	check(m.made.get("coolant",0)==1,"Recover coolant when the water circuit is dry")

func store(tier:int)->Net:
	var n:=rig()
	powered(n,3,"tank",Vector3.RIGHT*70.)
	check(n.wire(20,"pipe",2,3,"warm_water",tier)=="","Insulated return tier "+str(tier))
	check(n.deposit(2,"nickel",1)==1 and n.deposit(2,"water",1)==1,"Prime exchanger feeder")
	n.step(21.)
	check(n.links[20].packets.size()==1 and n.links[20].packets[0].heat_kj>0.,"A packet carries measured energy")
	var saved:=n.snapshot()
	var copy:=Net.new()
	check(copy.restore(saved),"Resume in-flight heat")
	saved.links[20].packets[0].heat_kj=INF
	check(not Net.new().restore(saved),"Reject infinite packet energy")
	copy.step(35.)
	check(copy.machines[3].stock.get("warm_water")==1 and copy.machines[3].water_kj<36.,"Tank holds returned water with losses")
	return copy

func distillation()->void:
	var plain:=store(1)
	var n:=store(4)
	check(plain.machines[3].water_kj<n.machines[3].water_kj,"Insulated line retains more energy")
	powered(n,4,"heat_exchanger",Vector3.RIGHT*82.)
	check(n.wire(21,"pipe",3,4,"warm_water")=="","Discharge tank through plate stack")
	var m:Dictionary=n.machines[4]
	for tick in 20:
		n.step(.5)
		if m.progress>0.:break
	check(m.progress>0. and m.kw<1. and m.batch_kj>0.,"Actual heat reduces grid load")
	var before:=budget(n)
	var restore:=Net.new()
	check(restore.restore(n.snapshot()),"Preserve a partially used hot batch")
	restore.step(15.)
	m=restore.machines[4]
	check(m.stock.get("distillate",0)==3 and m.used_kj>20.,"One distillation run uses actual kJ")
	check(budget(restore)<=before+.000001 and budget(restore)<=restore.machines[2].jacket.total,"Loss, use and rejection bounded by capture")
	check(restore.deposit(4,"warm_water",1)==1,"Deliver cooled parcel")
	var used:float=m.used_kj
	restore.step(.5)
	check(is_equal_approx(m.kw,2.15) and m.used_kj==used,"An item label never supplies free heat")
	restore.step(15.)
	check(m.stock.distillate==6 and m.used_kj==used,"Zero-energy input still costs full power")
	check(restore.deposit(4,"spent_coolant",1)==0,"Reject fabricated hot return")

func custody()->void:
	var n:=rig()
	powered(n,3,"heat_exchanger",Vector3.RIGHT*10.)
	check(n.wire(20,"pipe",2,3,"warm_water")=="","Connect exchanger")
	check(n.enqueue(3,"counterflow",1,3)=="" and n.deposit(2,"nickel",1)==1 and n.deposit(2,"water",1)==1,"Queue heated order")
	n.step(26.)
	var m:Dictionary=n.machines[3]
	var original:=budget(n)
	check(m.progress>0. and m.used_kj>0.,"Part of heat already spent")
	check(n.cancel_order(3,0)=="" and m.stock.warm_water==1 and not m.has("batch_kj"),"Return only unpaid heat")
	check(is_equal_approx(original,budget(n)),"Cancellation conserves heat")
	check(n.withdraw(3,"warm_water",1)==1 and m.water_kj==0.,"Draining removes delivered heat")

func study()->void:
	var n:=rig()
	powered(n,3,"purifier",Vector3.RIGHT*10.)
	check("fluxed_nickel" not in n.options(2,5) and "recovered_silica" not in n.options(3,3),"Recovered processes start locked")
	n.learned["fluxed_nickel"]=true
	n.learned["recovered_silica"]=true
	check("fluxed_nickel" in n.options(2,5) and "recovered_silica" in n.options(3,3),"Field evidence enables both tools")
	check(n.configure(2,"fluxed_nickel")=="" and n.deposit(2,"nickel",4)==4 and n.deposit(2,"silica",2)==2,"Nickel tradeoff")
	n.step(90.)
	check(n.machines[2].stock=={"nickel_bar":10,"mineral_fines":2},"Ten ingots and two sieved parcels from 60 kg")
	check(n.configure(3,"recovered_silica")=="" and n.deposit(3,"mineral_fines",6)==6 and n.deposit(3,"water",1)==1,"Fines washing")
	n.step(30.)
	check(n.machines[3].stock=={"silica":1},"Reclaim one silica")

func intake_protection()->void:
	for enabled:bool in [true,false]:
		var n:=rig()
		powered(n,3,"purifier",Vector3.RIGHT*12.)
		powered(n,4,"depot",Vector3(18.,0.,-12.))
		check(n.set_sieve(3,true,3) and n.set_sieve(3,enabled,3),"Configure purifier tray")
		check(n.enqueue(3,"fines_filter",1,3)=="","Order a filter")
		check(n.wire(20,"belt",4,3,"mineral_fines")=="" and n.wire(21,"belt",3,4)=="","Two-way storage with an unfiltered outlet")
		check(n.deposit(4,"mineral_fines",2)==2,"Supply exactly two fines")
		n.step(180.)
		check(n.links[20].delivered==2 and n.machines[4].stock.get("filter",0)==1,"A tray never exports an ingredient before the purifier can use it")
	var n:=rig()
	powered(n,3,"electrolyser",Vector3.RIGHT*12.)
	check(n.set_jacket(3,true,3) and n.enqueue(3,"electrolyser",2,3)=="","Enable a jacket for two electrolysis batches")
	check(n.deposit(3,"water",2)==2,"Exactly two water parcels")
	n.step(96.)
	check(n.machines[3].made.get("oxygen",0)==2 and n.machines[3].jacket.returned==0,"The jacket leaves the second batch its process water")

func served_heat()->void:
	var n:=Net.new()
	check(n.add(1,"tracking",Vector3.FORWARD*8.,0.),"Main array")
	powered(n,2,"tracking",Vector3(-12.,0.,-8.))
	powered(n,3,"radiator",Vector3(12.,0.,-8.))
	for i in 7:
		powered(n,4+i,"cold",Vector3(12*i,0.,8.))
		check(n.configure(4+i,"oxygen_liquid")=="","Start a cryogenic process")
		n.machines[4+i].priority=3 if i else 2
		n.deposit(4+i,"oxygen",3)
	var active:Dictionary=n.machines[4]
	for tick in 540:
		n.deposit(4,"oxygen",1)
		n.step(.5)
		if active.tripped:break
	var bus:Dictionary=n.grid.networks[active.bus]
	check(not active.tripped and bus.shed.size()==6,"An active cryogenic drive keeps the full radiator when its peers have no power")
	check(is_equal_approx(bus.dissipation,maxf(0.,active.served_last-4.)) and bus.request>bus.served,"Shed drives count toward electrical demand but contribute no heat")

func _init()->void:
	intake_protection()
	served_heat()
	reclaim()
	circulation()
	scheduled_radiator()
	distillation()
	custody()
	study()
	print("Water cooling and recovery · %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
