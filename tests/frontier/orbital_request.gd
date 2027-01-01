extends SceneTree
## The book and station are small test doubles. Manifest planning, arrival
## reservations, the exchange, the filter menu and the catalogue are real.
const Supply:=preload("res://scripts/frontier/orbit/resupply.gd")
const Services:=preload("res://scripts/frontier/orbit/services.gd")
const Rules:=preload("res://scripts/frontier/orbit/itinerary.gd")
const Desk:=preload("res://scripts/frontier/orbit/station_desk.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Record:=preload("res://scripts/frontier/orbit/voyage_record.gd")
const M:=Services.M
const YARDS:=Record.YARDS

class Cabin extends RefCounted:
	var o
	var life:=Desk.Life.new()
	var powered:=true
	func has_live(kind:String)->bool:return powered and kind=="habitat"
	func refunds()->Dictionary:return {}

var w
var orbit
var station
var voyage
var port
var life
var crew:=0
var net:=Network.new()
var routes:=Services.new()
var trade:=Supply.Trade.new()
var manifests:={7:{}}
var modules:={2:{"kind":"lab"},3:{"kind":"workshop"}}
var context:={}
var tab:=0
var selected:=0
var rows:=[]
var unlimited:=false
var sandbox:=false
var rack:={}
var bulk:={}
var reserve:={}
var wet:={}
var room:=384
var mass:=7200.
var offer:={}
var prior:={}
var changes:=0
var checks:=0
var failures:=0

func item(key:String)->String:return net.items[key].name
func goods(bag:Dictionary)->String:return str(bag)
func cells()->int:return 96
func limit()->float:return mass
func bulk_capacity()->int:return room
func online(_id:=0)->bool:return true
func dry()->Dictionary:return rack
func refunds(fluid:=false)->Dictionary:return wet.duplicate() if fluid else reserve.duplicate()
func _sources(_id:int)->Array:return [{"kind":"tank","stock":{"water":30,"air":42}}]
func live_voyage()->bool:return false
func era()->int:return 8
func booked(_r:Dictionary)->int:return 0
func subject()->int:return context.id
func heading(_title:String,_note:String,_tabs:Array,_search:bool)->void:pass
func back()->void:pass
func tip(_s:String)->void:pass
func _reveal()->void:pass
func choose(i:int)->void:selected=i
func current()->Dictionary:return rows[selected] if selected<rows.size() else {}

func row(id:String,_label:String,_note:String,_body:String,verb:String,aux:="",_count:="",_ink:=Color.WHITE,details:Dictionary={})->void:
	rows.append({"id":id,"verb":verb,"aux":aux,"details":details})

func child(_page:String,args:Dictionary)->void:
	context=args
	tab=0
	selected=0
	rows.clear()
	match args.mode:
		"up":Rules.filter_menu(self,offer,true)
		"exchange":Desk.populate(self)

func rebuild()->void:
	rows.clear()
	selected=0
	Supply.populate(self)

func open_bill(index:int)->void:
	context={"mode":"resupply","id":7,"section":index}
	rebuild()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL   ",label)

func press(id:String,aux:=false)->void:
	var i:=rows.find_custom(func(e):return e.id==id)
	check(i>=0,"row "+id)
	if i<0:return
	choose(i)
	Supply.invoke(self,id,aux)
	if offer.back!=prior:changes+=1
	check(offer.mode=="off" and offer.phase=="stand","no dispatch from "+id)

func _liquid()->void:
	bulk={"water":5}
	wet={"water":3}
	var incoming:=routes.order(8)
	incoming.phase="climb"
	incoming.load.bulk={"water":7}
	var recall:=routes.order(9)
	recall.phase="approach"
	recall.load.bulk={"water":4}
	recall.recall=true
	room=27
	open_bill(4)
	var q:=Supply._quote(self,"water")
	check(q.missing.water==12 and q.arriving.water==7,"refunds and recalls are not stock")
	check(q.space==8 and q.rule.amount==8 and q.slots==M.CELL_SLOTS,"capacity includes every reservation")
	check(q.missing.air==40 and q.rule.fluid=="water","one fluid per ascent")
	var old:Dictionary=offer.up.duplicate(true)
	press("tank/water",true)
	check(context.mode=="up" and current().id=="fluid" and offer.up==old,"secondary opens tank cell without editing")
	open_bill(4)
	press("tank/water")
	check(offer.up==old and context.has("review"),"first click reviews")
	press("tank/water",true)
	check(offer.up==old and not context.has("review"),"cancel review")
	press("tank/water")
	room=24
	press("tank/water")
	check(not context.has("review") and offer.up==old,"reject stale room quote")
	room=19
	check(not Supply._offer(Supply._quote(self,"water"),"tank/water"),"full tanks reject")
	room=384
	offer.up.minimum=13
	check(not Supply._offer(Supply._quote(self,"water"),"tank/water"),"minimum survives planning")
	offer.up.minimum=2
	open_bill(4)
	press("tank/water")
	press("tank/water")
	check(offer.up.fluid=="water" and offer.up.amount==12 and not offer.up.filter and not offer.up.fill,"confirmed missing water only")
	check(offer.up.minimum==2 and offer.up.wait==90 and M.rule_ok(net.items,offer.up),"preserve timings")
	open_bill(4)
	press("tank/air")
	press("tank/air")
	check(offer.up.fluid=="air" and offer.up.amount==40,"second independent cell")
	check(bulk=={"water":5} and incoming.load.bulk=={"water":7} and wet=={"water":3},"no fluid moved")
	offer.mode="once"
	check(not Supply._offer(Supply._quote(self,"water"),"tank/water"),"active ship locked")
	offer.mode="off"
	offer.up=M.rules(true)
	routes.fleet.erase(8)
	routes.fleet.erase(9)
	wet.clear()

func _crew_reserve()->void:
	var saved:=bulk.duplicate()
	var cabin:=Cabin.new()
	cabin.o=self
	station=cabin
	var g:=cabin.life
	g.owner=self
	g.air_cap=7200.
	g.water=3600.
	bulk={"air":1,"oxygen":1,"water":5}
	open_bill(4)
	check(not Supply._quote(self,"water").reserve,"No active crew watch")
	g.crew=6
	var before:=Supply._quote(self,"water")
	var gas:=Supply._quote(self,"air")
	check(before.reserve.contains("30.0 min") and before.reserve.contains("2 refill units"),"One shared reserve for two watches")
	check(gas.reserve==before.reserve and gas.rule.amount==39 and before.rule.amount==19,"No automatic buffer in either order")
	var request:=Supply._offer(before,"tank/water")
	g.water=3600.5
	var later:=Supply._quote(self,"water")
	check(later.reserve.contains("1 refill unit") and request and Supply._offer(later,"tank/water")==request,"Reserve reading alone cannot change review")
	g.water=3600.
	g.refill()
	check(bulk=={"oxygen":1,"water":5} and Supply._quote(self,"air").missing.air==40,"Air is drawn first")
	g.refill()
	check(bulk=={"water":5} and not Supply._quote(self,"water").reserve.contains("due now"),"Oxygen protects project water")
	open_bill(2)
	press("tank/water")
	var old:Dictionary=offer.up.duplicate(true)
	g.water=5400.
	cabin.powered=false
	g.refill()
	check(bulk.water==5,"Water recovery requires powered quarters")
	cabin.powered=true
	g.refill()
	press("tank/water")
	check(bulk.water==4 and offer.up==old and not context.has("review"),"Real water use invalidates a stale tank order")
	check(Supply._quote(self,"water").rule.amount==60,"Replan only the remaining storm shelter water")
	open_bill(1)
	check(not Supply._quote(self,"helium").reserve,"No crew warning on inert gas")
	station=self
	bulk=saved

func _industry()->void:
	for target in [[0,"drift_meter","2/drift"],[1,"vacuum_spindle","3/spindle"],
			[1,"hollow_fibre","2/draw"],[1,"apex_glass","2/float"]]:
		open_bill(target[0])
		press("make/"+target[1])
		check(context.mode=="exchange" and current().get("id")=="trade/order/"+target[2],"real exchange order "+target[1])
	check(not trade.jobs,"viewing an order spends nothing")
	open_bill(1)
	var q:=Supply._quote(self)
	check(q.due.vacuum_spindle==2 and not q.rule.filter.has("vacuum_spindle"),"local work excluded from lunar filter")
	net.machines[7].stock={"vacuum_spindle":1}
	q=Supply._quote(self)
	check(q.rule.filter.get("vacuum_spindle")==1,"shared pad and hold counted once")
	net.machines[10]={"stock":{"vacuum_spindle":1}}
	offer.stand=10
	open_bill(1)
	press("supply")
	press("supply")
	check(offer.up.filter.get("vacuum_spindle")==2 and not offer.up.fill,"explicitly return both available parts")
	check(net.machines[10].stock.vacuum_spindle==1 and net.machines[7].stock.vacuum_spindle==1,"no remote loading")
	context={"mode":"resupply","id":7,"yard":1}
	rebuild()
	check(Supply._quote(self,"helium").rule.amount==4,"yard extension tank")

func _design()->void:
	sandbox=true
	unlimited=true
	context={"mode":"resupply","id":7,"design":"spine"}
	var incoming:=routes.order(8)
	incoming.phase="approach"
	incoming.load.loose={"flight_ribs":1}
	reserve={"flight_ribs":1}
	mass=300.
	rebuild()
	var q:=Supply._quote(self)
	check(q.due.flight_ribs==1 and not Supply._offer(q,"grant"),"reserved dry mass blocks grant")
	mass=7200.
	rebuild()
	press("grant")
	check(not rack,"grant review only")
	press("grant")
	var expected:Dictionary=Supply.P.COST.spine.duplicate()
	expected.flight_ribs-=1
	check(rack==expected and bulk=={"water":5},"grant missing solids only")
	check(reserve=={"flight_ribs":1} and incoming.load.loose=={"flight_ribs":1},"reserved stock untouched")

func _init()->void:
	w=self
	orbit=self
	station=self
	port=self
	voyage=self
	life=self
	routes.o=self
	trade.o=self
	net.machines[7]={"stock":{}}
	offer=routes.order(7)
	offer.installed=true
	offer.up.filter={"wire":1}
	offer.up.wait=90
	offer.back.filter={"servo":3}
	offer.back.fluid="argon"
	offer.back.wait=120
	offer.back.minimum=2
	prior=offer.back.duplicate(true)
	_liquid()
	_crew_reserve()
	_industry()
	_design()
	check(changes==0 and offer.back==prior,"zero changes to return rules")
	print("Orbital supply   /   %d checks, %d failed, %d return policy changes"%[checks,failures,changes])
	quit(int(failures>0))
