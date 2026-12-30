extends SceneTree
## No world or pilot fixtures. Run the actual network, including its
## storage ledger, pipe transit, split, heat and half-second dispatch.
const Network:=preload("res://scripts/frontier/industry/network.gd")
const HOME:=1.076
var checks:=0
var failed:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(why)

func rig(bank:=true)->Network:
	var n:=Network.new()
	check(n.add(1,"oxy_station",Vector3.ZERO,0.,"frost"),"Station on shallow ice")
	n.consumer(2,Vector3.RIGHT*12.,HOME,0,Vector3(8.,4.,12.),{"kind":"hearth"})
	check(n.add(3,"solar",Vector3.BACK*12.,0.),"One array")
	if bank:check(n.add(4,"battery",Vector3(8.,0.,12.),0.),"Connect reserve")
	n.consumer(5,Vector3(-5.,0.,9.),.3,1)
	for id in [1,2,4,5]:
		if n.machines.has(id):check(n.wire(10+id,"power",3,id)=="","Grid connection %d"%id)
	check(n.wire(20,"pipe",1,2,"water")=="","Connect the hose")
	n.life_request(2,true)
	return n

func recipe_and_hand()->void:
	var n:=Network.new()
	check(n.cards.oxy_station.cost=={"frame":1,"filter":2,"oxy_housing":1},"Station bill")
	check(n.recipes.field_oxy_housing.inputs=={"wire":1,"plate":2},"Suit-built housing")
	check(n.recipes.assembler.outputs.has("housing") and not n.recipes.has("field_housing"),"Preserve motor housing as industrial-only")
	check(n.recipes.field_tank_mk2.era==2 and n.recipes.field_tank_mk3.era==4,"Suit equipment eras")
	check(n.extractor_for("frost")=="" and not n.hand_mineable("frost"),"No portable or industrial frost yield")
	check(not n.add(1,"oxy_station",Vector3.ZERO,0.,"ice"),"Reject industrial seam")
	check(n.add(1,"oxy_station",Vector3.ZERO,0.,"frost"),"Station assembled")
	n.life_request(1,true,900.)
	n.step(7.)
	check(not n.life_reading(1).online and n.life_reading(1).docked,"Hand, no grid")
	check(n.life_take(1)==315. and n.life_take(1)==0.,"Credit partial crank once")
	n.life_request(1,true,0.)
	n.step(90.)
	check(not n.life_reading(1).docked and n.life_take(1)==0.,"Disconnect stops the pump")
	n.life_request(1,true,585.)
	n.step(13.)
	check(n.life_take(1)==585. and not n.life_reading(1).docked,"20 s total for starter tank")
	check(n.produced.is_empty() and n.machines[1].stock.is_empty(),"No exported flow or ice from manual work")
	check(n.add(3,"solar",Vector3.BACK*6.,0.) and n.wire(10,"power",1,3)=="","Power the probe")
	n.life_request(1,true,900.)
	n.step(4.5)
	check(n.life_reading(1).online and n.life_take(1)==810. and is_equal_approx(n.machines[1].kw,.85),"Grid compressor is faster and metered")
	n.step(5.)
	check(n.life_take(1)==90. and is_equal_approx(n.machines[1].kw,.35),"Stop powered fill at capacity")

func hold(n:Network,seconds:float)->bool:
	for i in 430:
		if n.life_reading(2).seconds>=seconds:return true
		n.step(.5)
	return false

func prove()->void:
	var n:=rig()
	check(n.has_port(1,"pipe",true) and not n.has_port(1,"pipe",false),"Directional pump")
	check(n.has_port(2,"pipe",false) and not n.has_port(2,"pipe",true),"Water inlet only")
	check(n.can_wire("pipe",1,2,"hydrogen")!="","Incompatible medium")
	check(n.links[20].cost=={"cable":1},"Early hose needs one harness")
	check(n.link_cost("pipe",1,2,1,[Vector3(3.,2.,24.)])=={"cable":2},"Price full route length")
	n.step(20.)
	check(n.life_reading(1).melt=="Melting ice · 10 s" and n.links[20].status=="Melting ice · 10 s","Station and outlet count down the actual melt")
	check(n.life_reading(2).note=="Melting ice · 10 s","Connected home distinguishes automatic melting from starvation")
	n.step(10.)
	check(Network.Life.water_note(n,n.links[20]).begins_with("Water arriving"),"Report the journey on the real hose")
	check(n.links[20].packets.size()==1 and n.life_reading(2).water==0.,"No production before transit")
	check(n.life_reading(2).seconds==0. and is_equal_approx(n.machines[2].kw,HOME),"No hidden electrolyser demand")
	check(hold(n,30.),"Live generator phase starts with real water delivery")
	check(n.life_reading(2).stage==1 and n.life_reading(2).oxygen==900.,"Metered first half")
	check(n.grid.generated_only(2) and is_equal_approx(n.grid.dispatch(2).total,HOME+1.5),"Cabin and stack both paid")
	check(not n.produced.has("ice") and n.produced.get("water",0)>0,"No industrial ice credit")
	n.step(.5,0.)
	check(n.life_reading(2).seconds==0. and n.machines[2].powered,"Bank power cannot pass live proof")
	check(hold(n,60.),"Recover after shade")
	var charge:float=n.machines[4].charge
	n.step(.5)
	check(n.grid.reserve_served.has(1) and n.grid.reserve_served.has(2),"Station and home island together")
	check(n.grid.dispatch(1).kind==1 and n.grid.dispatch(2).kind==1,"Storage pays both terminals")
	check(n.grid.dispatch(5).kind==0 and n.machines[5].powered,"Unrelated consumer stays on its generator")
	n.step(59.)
	check(n.life_reading(2).seconds==119.5 and not n.life_reading(2).proven,"No early respawn")
	n.step(.5)
	check(n.life_reading(2).proven and n.life_reading(2).stage==3,"60 s live then 60 s on battery")
	check(charge-n.machines[4].charge>=(HOME+1.5+.35)*60./3600.-.0000001,"Bank pays full proof with cable losses")
	check(n.life_reading(2).oxygen==3600.,"Saturated tank can still finish qualification")
	n.step(.5)
	check(is_equal_approx(n.machines[2].kw,HOME) and n.grid.generated_only(2),"Stack idles and grid resumes")
	n.life_request(2,true,900.)
	n.step(10.)
	check(n.life_take(2)==900. and n.life_take(2)==0.,"Dock and debit stored oxygen exactly once")
	check(n.life_reading(2).oxygen<3600. and is_equal_approx(n.machines[2].kw,HOME+2.),"Pay for compressor and replenishment")
	var stored:float=n.life_reading(2).oxygen
	check(n.life_take_breath(2,100.)==100. and n.life_reading(2).oxygen==stored-100.,"Link breathing to the same supply")
	var water:float=n.life_reading(2).water
	check(n.life_draw_water(2,.75) and is_equal_approx(n.life_reading(2).water,water-.75),"Crop meter opens parcels as needed")
	check(not n.life_draw_water(2,3.) and is_equal_approx(n.life_reading(2).water,water-.75),"Short crop draw never partly paid")
	n.links[20].enabled=false
	n.step(1.)
	check(n.life_reading(2).proven and not n.life_reading(2).online,"Past qualification survives a cut")

func storage()->void:
	var n:=rig(false)
	n.step(210.)
	check(n.life_reading(2).seconds==60. and n.life_reading(2).note.contains("reserve bank"),"Hold at battery test")
	check(n.add(4,"battery",Vector3(8.,0.,12.),0.) and n.wire(14,"power",3,4)=="","Add bank during hold")
	n.machines[4].charge=.01
	n.step(.5)
	check(n.grid.reserve_served.is_empty() and n.grid.generated_only(1) and n.grid.generated_only(2),"Low charge cannot start a partial test")
	check(n.life_reading(2).note.begins_with("Charge"),"A connected, depleted bank needs energy, not a new bank")
	check(n.machines[4].charge>.01,"Continue charging while waiting")
	check(hold(n,75.),"Begin test automatically after charging")
	var old:=n.snapshot()
	var resumed:=Network.new()
	check(resumed.restore(old),"Resume bank test")
	check(resumed.life_reading(2).seconds==75. and resumed.life_reading(2).water==n.life_reading(2).water,"Partial proof and water preserved")
	resumed.life_request(2,true)
	resumed.step(45.)
	check(resumed.life_reading(2).proven,"Complete previously paid test")
	n.links[14].enabled=false
	n.step(1.)
	check(n.life_reading(2).seconds==60. and n.grid.generated_only(1) and n.grid.generated_only(2),"Retry only the interrupted bank stage")
	n.links[14].enabled=true
	check(hold(n,120.),"Recover with full tank and connected bank")
	old.machines[2].life.seconds=121.
	check(not Network.new().restore(old),"Reject out-of-range proof clock")
	old.machines[2].life.seconds=45.1
	check(not Network.new().restore(old),"Reject non-tick credit")
	old.machines[2].life.seconds=45.
	old.machines[2].life.water=NAN
	check(not Network.new().restore(old),"Reject bad water reading")
	var legacy:=n.snapshot()
	legacy.machines[2].erase("life")
	legacy.machines[2].capacity=0
	check(resumed.restore(legacy) and not resumed.life_reading(2).proven and resumed.machines[2].capacity==26,"Legacy home has new inlet and no fabricated proof")

func marginal_charge()->void:
	var n:=rig(false)
	n.step(210.)
	check(n.life_reading(2).seconds==60.,"Reserve phase")
	check(n.add(4,"battery",Vector3(8.,0.,12.),0.) and n.wire(14,"power",3,4)=="","Bank connected")
	var load_kw:float=n.machines[1].kw+n.machines[2].kw
	var line_kw:=0.
	for id in [1,2]:
		line_kw+=n.machines[id].kw/((1.-n.links[10+id].loss)*(1.-n.links[14].loss))
	var exact_kwh:float=(line_kw+load_kw)/2./60.
	check(line_kw>load_kw and line_kw<6.,"Rated kW covers both routes")
	var limit:float=n.links[14].limit
	for pair in [["marginal",exact_kwh,limit],["constrained",exact_kwh,1.],["charged",.5,limit]]:
		n.links[14].limit=pair[2]
		n.machines[4].charge=pair[1]
		n.step(.5)
		var live:=n.life_reading(2)
		if pair[0]=="marginal":check(live.note.begins_with("Charge reserve banks"),"Account for line losses before recommending more wire")
		if pair[0]=="constrained":check(live.note.begins_with("Check cable limits"),"Charging cannot fix a limited cable")
		if pair[0]!="charged":
			check(n.grid.reserve_served.is_empty() and n.grid.bank_draw(4)==0. and live.seconds==60.,"No charge consumed by failed proof")
		else:check(live.seconds==60.5 and n.grid.bank_draw(4)>0.,"Stored charge starts the proof with the same wire")

func large_home()->void:
	var n:=rig()
	n.consumer(2,Vector3.RIGHT*12.,4.85,0,Vector3(8.,4.,12.),{"kind":"hearth"})
	check(n.add(6,"solar",Vector3(10.,0.,20.),0.) and n.wire(16,"power",3,6)=="","Supply the larger pressure deck")
	n.machines[4].charge=1.4
	n.step(160.)
	var r:=n.life_reading(2)
	var kw:float=n.machines[2].kw+n.machines[1].kw
	check(r.seconds==60. and kw>6. and n.machines[4].charge>=1.399,"The full bank cannot serve this extension")
	check("Add" in r.note and ("%.2f kW"%kw) in r.note and "6.00 kW" in r.note,"Report the measured test load and the bank output limit")
	check(n.grid.reserve_served.is_empty() and n.grid.bank_draw(4)==0.,"Diagnosing the failed request never drains storage")
	check(n.add(7,"battery",Vector3(12.,0.,12.),0.) and n.wire(17,"power",3,7)=="","Add the recommended second bank")
	n.machines[7].charge=1.
	n.machines[7].enabled=false
	n.step(.5)
	check("Enable" in n.life_reading(2).note,"Existing dormant output can resolve the hold")
	n.machines[7].enabled=true
	n.step(62.)
	check(n.life_reading(2).proven and n.life_reading(2).note=="Respawn available","Two enabled banks qualify the same extension")

func split()->void:
	var n:=Network.new()
	check(n.add(1,"oxy_station",Vector3.ZERO,0.,"frost"),"Metered station")
	check(n.add(2,"tank",Vector3.RIGHT*12.,0.) and n.add(3,"tank",Vector3.RIGHT*12.+Vector3.BACK*6.,0.),"Two water tanks")
	check(n.add(4,"solar",Vector3.BACK*12.,0.),"Plant power")
	for id in [1,2,3]:check(n.wire(10+id,"power",4,id)=="","Grid %d"%id)
	for id in [2,3]:check(n.wire(20+id,"pipe",1,id,"water")=="","Water line %d"%id)
	check(not n.water_split(11,10) and not n.water_split(23,101),"Reject wrong control")
	check(n.water_split(22,25) and n.links[23].water_share==75,"Manual valve")
	n.step(130.)
	check(n.links[22].delivered==1 and n.links[23].delivered==3,"1 to 3 with four packets")
	var resumed:=Network.new()
	check(resumed.restore(n.snapshot()) and resumed.links[22].water_share==25,"Persist physical split")
	check(resumed.water_split(22,0),"Shut one branch")
	resumed.step(90.)
	check(resumed.links[22].delivered==1 and resumed.links[23].delivered==6,"No automatic priority override")
	check(resumed.add(6,"tank",Vector3(20.,0.,12.),0.) and resumed.wire(16,"power",4,6)=="","Add a third receiving tank")
	check(resumed.wire(26,"pipe",1,6,"water")=="" and resumed.links[26].water_share>0,"New branch receives a working share")
	check(resumed.links[22].water_share==0 and resumed.links[26].water_share+resumed.links[23].water_share==100,"Keep closed outlet and rebalance active branches")
	resumed.step(150.)
	check(resumed.links[26].delivered>0 and resumed.links[22].delivered==1,"No dry hose or reopened valve after expanding")
	resumed.unwire(23)
	check(resumed.links[26].water_share==100 and resumed.links[22].water_share==0,"Removal reallocates available flow")
	check(resumed.upgrade(26,2)=="" and resumed.links[26].cost.has("cable") and not resumed.links[26].cost.has("tube"),"Hose upgrades retain harness bill")
	var home:=rig()
	check(home.deposit(2,"life_kit",15)==12 and home.deposit(2,"water",3)==2,"Fresh rack and water storage independent")
	check(home.deposit(2,"spent_kit",1)==0,"Spent shells are outbound")
	home.machines[2].stock.spent_kit=12
	check(home.withdraw(2,"life_kit",1)==1 and home.deposit(2,"life_kit",1)==1,"Spent shells never jam fresh rack")
	check(home.add(6,"depot",Vector3.RIGHT*30.,0.) and home.wire(26,"belt",2,6,"spent_kit")=="","Fit spent shell return")
	home.step(30.)
	check(home.machines[6].stock.get("spent_kit",0)>0,"Spent kits travel by belt")


func protection()->void:
	var n:=rig()
	check(hold(n,120.),"Prove source and cabin before outages")
	var fresh:=Network.new()
	check(fresh.restore(bytes_to_var(var_to_bytes(n.snapshot()))) and fresh.life_reading(2).online,"Immediately restore working home without extra grid debit")
	n.links[11].enabled=false
	n.step(.5)
	check(n.life_reading(2).water>0. and not n.life_reading(2).online and n.life_reading(2).proven,"Buffered water cannot hide an unpowered supply")
	check(n.add(6,"oxy_station",Vector3(18.,0.,8.),0.,"frost"),"Independent second tap")
	check(n.wire(16,"power",3,6)=="" and n.wire(26,"pipe",6,2,"water")=="","Redundant feed")
	n.step(1.)
	check(n.life_reading(2).online,"Working secondary branch bypasses dead first branch")
	n.held={6:true}
	n.step(.5)
	check(not n.life_reading(2).online and n.life_reading(2).proven,"Held branch cannot sustain a working home")
	n=rig()
	check(hold(n,12.),"Partial live run")
	n.machines[2].stock.erase("water")
	n.machines[2].life.water=.001
	var qty:float=n.machines[2].life.oxygen
	n.step(.5)
	check(is_equal_approx(n.machines[2].life.oxygen-qty,3.6) and n.life_reading(2).seconds==0.,"A fractional final parcel pays only its remaining oxygen and fails proof")
	check(not n.life_draw_water(2,.1),"No second debit after exhaustion")


func managed_supply()->void:
	var n:=rig()
	n.unwire(20)
	check(n.add(7,"purifier",Vector3(2.,0.,8.),0.) and n.add(8,"tracking",Vector3(20.,0.,18.),0.),"Water plant with second power feed")
	check(n.wire(17,"power",3,7)=="" and n.wire(18,"power",3,8)=="" and n.wire(27,"pipe",7,2,"water")=="","Pay for the whole purifier circuit")
	var m:Dictionary=n.machines[7]
	m.stock.ice=8
	check(n.Rules.set_rule(m,25,false),"Protect a quarter of the bank")
	check(hold(n,60.),"Live supply can satisfy an interruptible drive")
	n.step(.5)
	check(n.grid.reserve_served.is_empty() and n.life_reading(2).seconds==60.,"Do not borrow protected energy for a battery test")
	check(n.life_reading(2).note.contains("normal power") and is_equal_approx(n.grid.dispatch(7).total,m.kw),"Explain and bill the protected drive once")
	check(n.Rules.set_rule(m,0,false) and hold(n,120.),"Releasing the floor allows normal qualification")


func _home(n:Network)->void:
	n.consumer(2,Vector3.RIGHT*12.,1.076,0,Vector3(8.,4.,12.),{"kind":"hearth"})


func shared_purifier(home_first:bool)->void:
	var n:=Network.new()
	if home_first:_home(n)
	check(n.add(7,"purifier",Vector3.ZERO,0.),"Assemble shared purifier supply")
	if not home_first:_home(n)
	check(n.add(3,"tracking",Vector3.BACK*12.,0.),"Assemble shared purifier supply")
	check(n.add(4,"battery",Vector3(8.,0.,12.),0.),"Assemble shared purifier supply")
	check(n.add(5,"depot",Vector3.LEFT*12.,0.),"Assemble shared purifier supply")
	check(n.add(6,"tank",Vector3(10.,0.,-12.),0.),"Assemble shared purifier supply")
	for i in [2,4,5,6,7]:check(n.wire(10+i,"power",3,i)=="","Assemble shared purifier supply")
	check(n.configure(7,"purifier")=="","Assemble shared purifier supply")
	check(n.wire(27,"pipe",7,2,"water")=="","Assemble shared purifier supply")
	check(n.wire(26,"pipe",7,6,"water")=="","Assemble shared purifier supply")
	check(n.add(8,"tank",Vector3(-10.,0.,-12.),0.),"Assemble shared purifier supply")
	check(n.wire(18,"power",3,8)=="","Assemble shared purifier supply")
	check(n.wire(28,"pipe",7,8,"water")=="","Assemble shared purifier supply")
	n.links[27].priority=0
	check(n.wire(25,"belt",5,7,"ice")=="","Assemble shared purifier supply")
	check(n.deposit(5,"ice",90)==90,"Assemble shared purifier supply")
	n.life_request(2,true)
	n.step(210.)
	check(n.links[27].delivered>0 and n.life_reading(2).proven,"Shared purifier survives batch boundaries with Hearth built "+("first" if home_first else "last"))


func dock_priority()->void:
	var n:=rig()
	n.machines[4].charge=1.4
	n.step(240.)
	check(n.life_reading(2).proven,"Prove a base home before extending it")
	n.consumer(2,Vector3.RIGHT*12.,3.71,0,Vector3(8.,4.,12.),{"kind":"hearth"})
	check(n.life_take_breath(2,1000.)==1000.,"Leave space for the electrolyser")
	n.life_request(2,true,900.)
	var old:Dictionary=n.life_reading(2)
	var battery:float=n.machines[4].charge
	n.step(.5,0.)
	var m:Dictionary=n.machines[2]
	var bus:Dictionary=n.grid.networks[m.bus]
	var r:=n.life_reading(2)
	check(r.online and r.docked and r.dock_paused and m.powered and is_equal_approx(m.kw,5.21),"Cabin keeps its full load. Only the suit compressor waits.")
	check(r.oxygen==old.oxygen+15. and n.life_take(2)==0. and r.water<old.water,"Electrolysis still spends water and earns no suit credit")
	check(bus.shortfall.is_empty() and bus.shed.is_empty() and is_equal_approx(bus.request,bus.served) and is_equal_approx(m.kw,m.served_last),"No phantom deficit, current or paid compressor")
	check(is_equal_approx((battery-n.machines[4].charge)*7200.,bus.served+bus.loss),"Successful retry pays line loss only once")
	var copy:=n.snapshot()
	var outlook:Dictionary=preload("res://scripts/frontier/industry/outlook.gd").sample(n,2,func(_p:Vector3,dt:float)->float:return 1. if dt>=16. else 0.,32)
	check(outlook.shortfall<0. and is_equal_approx(outlook.served[0],bus.served) and is_equal_approx(outlook.served[1],bus.served) and is_equal_approx(outlook.served[2],bus.served+.5),"Forecast retries the compressor when sunlight returns")
	check(m.kw==copy.machines[2].kw and n.machines[4].charge==copy.machines[4].charge and n.life_reading(2)==r,"Forecast leaves paid service intact")
	var resumed:=Network.new()
	check(resumed.restore(copy),"Reopen the home during a paused refill")
	resumed.life_request(2,true,900.)
	resumed.step(.5,0.)
	check(resumed.life_reading(2).dock_paused and resumed.life_take(2)==0.,"Cold dispatch rechecks the headroom")
	resumed.step(.5,1.)
	check(resumed.life_reading(2).online and not resumed.life_reading(2).dock_paused and resumed.life_take(2)==45. and is_equal_approx(resumed.machines[2].kw,5.71),"A paid compressor resumes at its usual speed")
	n.life_request(2,true,0.)
	n.step(.5,0.)
	check(not n.life_reading(2).dock_paused and n.grid.dock_kw.is_empty() and n.life_take(2)==0.,"Leaving the cabin cancels the request")
	n.life_request(2,true,900.)
	n.links[12].limit=5.5
	n.step(.5,1.)
	check(n.life_reading(2).dock_paused and n.life_take(2)==0.,"Respect a narrow feeder even with full generation")
	n.links[12].limit=5.
	n.step(.5,1.)
	check(not n.machines[2].powered and not n.life_reading(2).dock_paused and n.life_take(2)==0.,"No free cabin power when the base load cannot fit")
	n.links[12].limit=5.5
	n.machines[2].life.seconds=60.
	n.step(.5,1.)
	check(not n.machines[2].powered and not n.life_reading(2).dock_paused and n.life_reading(2).seconds==60.,"Qualification still requires the whole requested load")

func _init()->void:
	dock_priority()
	shared_purifier(true)
	shared_purifier(false)
	recipe_and_hand()
	prove()
	storage()
	marginal_charge()
	large_home()
	split()
	protection()
	managed_supply()
	print("Hearth service · %d checks, %d failures"%[checks,failed])
	quit(int(failed>0))
