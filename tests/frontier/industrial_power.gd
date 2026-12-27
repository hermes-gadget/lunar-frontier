extends SceneTree
## Campaign qualification is measured on the plant, once per real grid tick.
const Net:=preload("res://scripts/frontier/industry/network.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func yard()->Net:
	var n:=Net.new()
	for i in 5:
		var k:String=["cold","fission","fission","radiator","radiator"][i]
		check(n.add(i+1,k,[Vector3.ZERO,Vector3.LEFT*14,Vector3.RIGHT*14,Vector3.BACK*14,Vector3.FORWARD*14][i],0.),"Place "+k)
		if i:check(n.wire(10+i,"power",1,i+1)=="","Connect "+k)
	check(n.configure(1,"oxygen_liquid")=="","Run oxygen liquefaction")
	return n

func qualify()->void:
	var n:=yard()
	var c:=Career.new()
	var plant:Dictionary=n.machines[1]
	n.step(65.)
	c.measure_sites(n)
	check(c.industrial.reason=="Start a batch" and not c.milestones.has("heavy_grid"),"A powered empty plant does not start the test")
	check(n.deposit(1,"oxygen",3)==3,"Supply oxygen")
	n.links[12].enabled=false
	n.step(24.)
	c.measure_sites(n)
	check(is_equal_approx(c.industrial.kw,40.) and c.industrial.seconds==0.,"A disconnected core cannot contribute")
	check(plant.running and plant.powered and n.machines[3].generation==40.,"The other grid was generating")
	n.links[12].enabled=true
	n.step(30.)
	c.measure_sites(n)
	check(c.industrial.seconds==30. and c.industrial.kw==80.,"One healthy grid, half qualified")
	var frozen:=n.snapshot()
	var resumed:=Net.new()
	check(resumed.restore(frozen),"Resume the same half-minute")
	resumed.step(29.5)
	c.measure_sites(resumed)
	check(c.industrial.seconds==59.5 and not c.milestones.has("heavy_grid"),"No early award during fast-forward")
	resumed.step(.5)
	c.measure_sites(resumed)
	check(c.milestones.get("heavy_grid",false),"One minute confirmed")
	check(resumed.produced.get("oxygen_liquid",0)==3,"Three real batches were chilled")
	var saved:=c.snapshot()
	c=Career.new()
	c.restore(saved)
	c.measure_sites(Net.new())
	check(c.milestones.get("heavy_grid",false),"Keep an earned qualification through dismantling and restore")
	var prior:=Career.new()
	prior.restore({"era":6,"best_kw":111.})
	check(not prior.milestones.has("heavy_grid"),"An old settlement peak does not qualify a plant")
	for invalid in [-.5,60.5,.66,NAN,INF,2,false]:
		var broken:=frozen.duplicate(true)
		broken.machines[1].firm_seconds=invalid
		check(not Net.new().restore(broken),"Reject malformed test duration")

func interrupt()->void:
	var n:=yard()
	var plant:Dictionary=n.machines[1]
	n.deposit(1,"oxygen",3)
	n.step(25.)
	n.consumer(6,Vector3(17,0,13),79.,3)
	check(n.wire(15,"power",3,6)=="","Wire an overload")
	n.step(.5)
	var reading:=n.cold_reading(plant)
	check(plant.powered and reading.seconds==0. and reading.reason=="Loads shed","A lower-priority load dropped for half a second")
	n.machines[6].enabled=false
	n.step(20.)
	check(plant.firm_seconds==20.,"Recover on normal operation")
	n.links[12].enabled=false
	n.step(.5)
	check(plant.firm_seconds==0.,"A single deficient sample breaks the window")
	n.links[12].enabled=true
	n.step(15.)
	check(plant.firm_seconds==15.,"A fresh interval starts")
	plant.enabled=false
	n.step(.5)
	check(plant.firm_seconds==0.,"Cannot isolate the cryoplant to qualify")

func relays()->void:
	var n:=Net.new()
	var c:=Career.new()
	for i in 3:
		check(n.add(i+1,"mast",[Vector3.ZERO,Vector3(60,0,0),Vector3(-60,0,0)][i],0.),"Place field relay")
		n.machines[i+1].powered=true
		c.measure_sites(n)
		check(c.powered_sites==(2 if i==2 else 1),"Any pair must span at least 120 metres")
	n.machines[2].powered=false
	c.measure_sites(n)
	check(c.powered_sites==1,"Recount on loss of power")
	n.machines[3].pos=Vector3(0,140,0)
	c.measure_sites(n)
	check(c.powered_sites==1,"A tall tower is still the same location")

func temporary_shade()->void:
	var n:=yard()
	var plant:Dictionary=n.machines[1]
	n.links[12].enabled=false
	for i in 4:
		var p:=Vector3((i%2*2-1)*9.,0.,(int(i/2)*2-1)*9.)
		check(n.add(6+i,"tracking",p,0.),"Install tracker")
		check(n.wire(16+i,"power",2,6+i)=="","Couple tracker")
	n.step(.5,0.)
	var reading:=n.cold_reading(plant)
	check(reading.kw==40. and reading.reason=="Ridge shadow","A shaded 35.2 kW field can recover the missing 35 kW")
	n.machines[6].enabled=false
	n.step(.5,0.)
	check(n.cold_reading(plant).reason=="Add at least 8.6 kW","Exclude isolated or disabled generators from the estimate")
	n.machines[6].enabled=true
	n.clock=n.grid.EVENT_AT
	n.step(.5,1.)
	check(n.cold_reading(plant).reason=="Solar event","Panel derating has an end time")
	n.clock=0.
	n.step(.5,1.)
	check(n.cold_reading(plant).reason=="Start a batch","Full output still requires a real batch")
	check(n.add(10,"receiver",Vector3(18,0,14),0.),"Place receiver")
	check(n.wire(20,"power",2,10)=="","Connect receiver")
	n.clock=200.
	n.machines[6].enabled=false
	n.step(.5,0.)
	check(n.cold_reading(plant).reason=="Wait for relay pass","Sufficient cyclical generation")

func _init()->void:
	qualify()
	interrupt()
	relays()
	temporary_shade()
	print("Industrial qualification    %d checks   %d failures"%[checks,failures])
	quit(int(failures>0))
