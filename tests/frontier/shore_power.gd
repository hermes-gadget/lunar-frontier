extends SceneTree
## Energy and priority tests for local backup and vehicle charging.
const GridNet=preload("res://scripts/frontier/industry/network.gd")
const Habitat=preload("res://scripts/frontier/hab/habitat.gd")
var checks:=0
var failures:=0

func check(value:bool,what:String)->void:
	checks+=1
	if not value:
		failures+=1
		push_error(what)

func near(a:float,b:float,msg:String)->void:
	check(absf(a-b)<.000001,msg+"   received %.8f, expected %.8f"%[a,b])

func _init():
	var net:=GridNet.new()
	var g=net.grid
	check(net.add(1,"battery",Vector3.ZERO,0.),"Battery")
	net.consumer(2,Vector3.RIGHT*8.,4.1)
	check(net.wire(10,"power",1,2)=="","Connect terminal")
	var m:Dictionary=net.machines[1]
	m.charge=.94
	g.dock(1,2.,false)
	net.step(.5)
	near(g.shore_kwh,0.,"Surplus-only protects reserve")
	near(m.charge,.94-4.1/(1.-net.links[10].loss)*.5/3600.,"Pay wire loss")
	var charge:float=m.charge
	g.dock(1,2.,true)
	net.step(2.)
	check(net.machines[2].powered,"Firm loads first")
	near((charge-m.charge)*3600./2.,6.,"Maximum bank discharge includes vehicle")
	var expected:float=6.-4.1/(1.-net.links[10].loss)
	near(g.shore_kwh,expected*.94*2./3600.,"Remaining output pays charge inefficiency")
	var f:=net.forecast(1)
	near(f.charge,m.charge,"Gauge accounts for shore load")
	near(f.accessory,expected,"Output bus shows vehicle")
	net.consumer(2,Vector3.RIGHT*8.,6.1)
	g.dock(1,.2,false)
	net.step(.5)
	f=net.forecast(1)
	check(f.shed==[2] and f.charge>.9 and f.outage_in==0.,"Demand exceeds bank despite retained energy")
	near(f.discharge,6.,"Report actual 6 kW output limit")
	m.enabled=false
	g.dock(1,.2,true)
	net.step(.5)
	near(g.shore_kw,0.,"No charging from isolated bank")
	near(net.forecast(1).discharge,0.,"Isolated bank cannot support loads")
	m.enabled=true
	net.consumer(2,Vector3.RIGHT*8.,0.)
	g.dock(1,.00017,true)
	charge=m.charge
	net.step(1.)
	near(g.shore_kwh,.00017,"Stop at full, even across substeps")
	near(charge-m.charge,.00017/.94,"Final top-up billed once")
	net.step(.1)
	near(g.shore_kwh,0.,"Subtick cannot bill again")
	var hab:=Habitat.new()
	hab.place({"kind":"hearth","pos":hab.snap("hearth",Vector3.ZERO),"id":2})
	hab.tick(9.)
	var before:float=hab.state[2].charge
	check(before<hab.CHARGE_MAX,"Cabin used backup")
	var request:float=hab.demand()[2]
	net.consumer(2,Vector3.RIGHT*8.,request)
	g.dock(0,0.,false)
	g.backup_need=hab.backup_requests()
	net.step(1.,0.)
	hab.tick(1.,{2:net.machines[2].powered})
	hab.store_surplus(g.backup_kj)
	near(hab.state[2].charge,before,"No creation of energy on external power")
	check(net.add(3,"solar",Vector3.BACK*10.,0.),"Array")
	check(net.wire(11,"power",1,3)=="","Wire array")
	m.charge=1.4
	g.dock(1,1.,false)
	g.backup_need=hab.backup_requests()
	net.step(1.)
	hab.store_surplus(g.backup_kj)
	near(hab.state[2].charge,before+.35,"Solar restores cabin reserve at rated throughput")
	near(m.charge,1.4,"Committed backup stays full")
	f=net.forecast(1)
	check(g.shore_kwh>0.,"Remaining sunlight goes to vehicle")
	near(f.generation,f.request+f.loss+f.accessory,"Complete energy ledger")
	near(f.accessory,.35/.94+g.shore_kwh*3600./.94,"Each charger paid once")
	print("Shore dispatch  %d checks  %d failures"%[checks,failures])
	quit(int(failures>0))
