extends SceneTree
## Real bills, shuttle manifests, life checks, assembly and departure.
## Replace only the scene, rendering, service arrivals and utility inputs.
const Record:=preload("res://scripts/frontier/orbit/voyage_record.gd")
const Payload:=preload("res://scripts/frontier/port/payload.gd")
const M:=Record.M
const H:=M.Holds
const T:=Record.Trials
const S:=Record.S
const Y:=Record.YARDS

class Ship extends "res://scripts/frontier/orbit/voyage.gd":
	var lens:=true
	var shots:=[]
	func _start(scene:String,view:String,live:bool)->String:
		if not lens:return "Camera unavailable"
		shots.append([scene,view,live])
		return ""

class Channel:
	var offers:=[]
	func offer(key:String)->void:offers.append(key)
	func transmission(key:String)->void:offers.append(key)

class Pad:
	var active:=false
	var history:=[]
	var freight:=Payload.new()
	func in_flight()->bool:return active

class World:
	var elapsed:=15.
	var fast:=0
	var sandbox:=false
	var net:=preload("res://scripts/frontier/industry/catalog.gd").new()
	var career:={"crew":3,"staff_ok":true,"stable":300.}
	var channel:=Channel.new()
	var port:=Pad.new()
	func item(key:String)->String:return net.items[key].name

class Station:
	var modules:={1:{"kind":"core"},12:{"kind":"gantry"}}
	var project:={}
	var life:=preload("res://scripts/frontier/orbit/housekeeping.gd").new()
	var powered:=true
	func count(kind:String)->int:return int(kind=="gantry" and modules.has(12))
	func online(id:int)->bool:return powered and modules.has(id)
	func has_live(kind:String)->bool:return kind in ["wheel","habitat"] or count(kind)>0 and powered
	func signal_event(_heading:String,_body:String)->void:pass

class Routes:
	var moving:=false
	func aloft()->bool:return moving

class Cabin:
	var eva:=false
	func safe()->bool:return not eva

class Cairn:
	var w:=World.new()
	var where:="orbit"
	var station:=Station.new()
	var room:=Cabin.new()
	var routes:=Routes.new()
	var broadcast:={"film":null}
	var store:={}
	var bulk:={}
	func dry()->Dictionary:return store
	func boarding()->bool:return false
	func flying()->bool:return false
	func waiting()->bool:return false
	func online()->bool:return true

var o:=Cairn.new()
var ship:=Ship.new()
var checks:=0
var failures:=0

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL   ",label)
	return ok

func _initialize()->void:
	ship.o=o
	var life=o.station.life
	life.owner=o
	life.crew=3
	life.speed=life.Spin.rpm_to_rad(life.RPM)
	life.food=1800.
	life.water=3600.
	life.supplied=120.
	check(Record.valid({}) and Record.valid({"orbit":{"voyage":{}}}),"Legacy colony")
	_reload()
	_reject("anchor",12)
	_reject("installed",1.)
	_reject("job",[])
	_reject("sections",6)
	_reject("source","moon")
	_reject("target","earth")
	_reject("version",2)
	_receipt(false,true)
	check(not ship.fills() and ship.fuel_hold()!="","No propellant credit before assembly")
	check(ship.watch("departure")!="" and not ship.shots,"No premature replay")
	if _catalogue() and _assembly():
		_deliveries()
		if _depart():
			_extensions()
	life.owner=null
	print("Voyage integrity   ",checks," checks   ",failures," failures")
	quit(int(failures>0))

func _state()->Dictionary:
	return {"seconds":o.w.elapsed,
		"orbit":{"voyage":ship.snapshot(),"bulk":o.bulk.duplicate(),
			"station":{"modules":o.station.modules.duplicate(true),"project":o.station.project.duplicate(true)}},
		"port":{"orbital_store":o.store.duplicate(),"history":o.w.port.history.duplicate(true),
			"flights":o.w.port.history.size()}}

func _reload()->void:
	var state:=_state()
	check(T.valid_log(state.port,state.seconds),"Real flight log accepts all receipts")
	check(Record.valid(state),"Archive at stage "+str(ship.sections))
	var saved:Dictionary=bytes_to_var(var_to_bytes(state.orbit.voyage))
	ship=Ship.new()
	ship.o=o
	ship.restore(saved)
	saved.tickets.append(-1)
	saved.job.clear()
	check(ship.snapshot()==state.orbit.voyage,"Detached resume at stage "+str(ship.sections))

func _reject(key:String,value:Variant)->void:
	var state:=_state()
	state.orbit.voyage[key]=value
	check(not Record.valid(state),"Reject invalid "+key+" "+str(value))

func _catalogue()->bool:
	var items:Dictionary=o.w.net.items
	for bill:Dictionary in S+Y:
		if not check(H.fits(items,bill.stock,Payload.CELLS,Payload.LIMIT),bill.code+" fits base racks"):return false
		for key:String in bill.bulk:
			if not check(key in M.PERMITTED and items.has(key) and items[key].fluid,key+" supported by tankers"):return false
		for key:String in bill.stock:
			var local:bool=o.w.net.recipes.values().any(func(r):return r.era<=8 and key in r.outputs)
			var orbital:bool=preload("res://scripts/frontier/orbit/trade.gd").PRODUCTS.has(key)
			if not check(local or orbital,"Before departure, can manufacture "+key):return false
	return true

# Stage a bill in bounded loads. Split fluid kinds across distinct cells.
func _supply(bill:Dictionary)->bool:
	var source:Dictionary=bill.stock.duplicate()
	var liquid:Dictionary=bill.bulk.duplicate()
	var items:Dictionary=o.w.net.items
	for _i in 16:
		var rule:=M.rules(true)
		if liquid:rule.fluid=liquid.keys()[0]
		var load:=M.plan(items,rule,source,liquid,M.fresh(),o.store,
			Payload.CELLS,Payload.LIMIT,384-M.sum(o.bulk))
		if not check(M.load_ok(items,load) and M.count(load)>0,bill.code+" valid part load"):return false
		if not check(M.take(source,load.loose) and M.take(liquid,load.bulk),"Conserved shuttle manifest"):return false
		M.add(o.store,load.loose)
		M.add(o.bulk,load.bulk)
		if not source and not liquid:break
	return check(o.store==bill.stock and o.bulk==bill.bulk,bill.code+" complete receipt")

func _step(seconds:float)->void:
	o.w.elapsed+=seconds
	ship.step(seconds)

func _in_progress(i:int)->void:
	var life=o.station.life
	_step(12.5)
	var before:=ship.snapshot()
	o.station.powered=false
	_step(600.)
	o.station.powered=true
	check(ship.snapshot()==before,"Power failure pauses the gantry")
	life.crew=0
	_step(400.)
	life.crew=3
	life.water=0.
	_step(600.)
	life.water=1800.
	check(ship.snapshot()==before,"Shelter and absent watch preserve partial work")
	_reload()
	_reject("job",{"section":i+1,"elapsed":0.})
	for t in [-1.,NAN,INF,S[i].seconds]:
		_reject("job",{"section":i,"elapsed":t})
	_reject("tickets",[1])
	var bad:=_state()
	bad.orbit.station.project={"piece":{}}
	check(not Record.valid(bad),"No concurrent station lift")
	bad=_state()
	bad.orbit.station.modules[12].kind="dock"
	check(not Record.valid(bad),"A dock cannot anchor a hull")

func _refund(i:int)->void:
	var bill:Dictionary=S[i]
	var items:Dictionary=o.w.net.items
	for bulk:bool in [false,true]:
		var value:Dictionary=bill.bulk if bulk else bill.stock
		check(ship.refunds(bulk)==value and Record.refund(ship.snapshot(),bulk)==value,"Identical live and archive refunds")
		ship.refunds(bulk).clear()
		check(ship.refunds(bulk)==value,"Refund quotes detached")
	var held:=ship.refunds()
	o.store["meal"]=(Payload.CELLS-H.used(items,held))*H.MAX_STACK
	o.bulk["nitrogen"]=384-M.sum(ship.refunds(true))
	M.add(held,o.store)
	var rule:=M.rules(true)
	rule.fluid="oxygen"
	var load:=M.plan(items,rule,{"meal":1},{"oxygen":1},M.fresh(),held,
		Payload.CELLS,Payload.LIMIT,384-M.sum(o.bulk)-M.sum(ship.refunds(true)))
	check(not M.count(load),"No lift into cells held for cancellation")
	check(ship.cancel()=="" and ship.cancel()!="","Return each section once")
	check(ship.anchor==(12 if i else 0),"Only fitted sections retain gantry")
	check(H.fits(items,o.store,96,7200.) and M.sum(o.bulk)==384,"Exact-capacity refund   %d cells   %.1f kg   %d fluid   %s"%[H.used(items,o.store),H.mass(items,o.store),M.sum(o.bulk),str(o.store)])
	o.store.erase("meal")
	o.bulk.erase("nitrogen")
	check(o.store==bill.stock and o.bulk==bill.bulk,"Paid amounts returned without loss")
	_reload()

func _assembly()->bool:
	for i in S.size():
		var bill:Dictionary=S[i]
		if not _supply(bill):return false
		if bill.bulk:
			var fluid:String=bill.bulk.keys()[0]
			o.bulk[fluid]-=1
			check(ship.begin()!="" and o.store==bill.stock,"Missing fluid leaves dry goods")
			o.bulk[fluid]+=1
		o.room.eva=true
		check(ship.begin()!="","No EVA order")
		o.room.eva=false
		o.station.project={"piece":{}}
		check(ship.begin()!="","Crane occupied")
		o.station.project={}
		o.station.life.supplied=119.
		check(ship.begin()!="","Cold watch")
		o.station.life.supplied=120.
		if not check(ship.begin()=="" and ship.anchor==12,bill.code+" starts"):return false
		check(not o.store and not o.bulk and ship.begin()!="","Exact debit once")
		_in_progress(i)
		_refund(i)
		if not check(ship.begin()=="","Restart after refund"):return false
		_step(bill.seconds-.01)
		check(ship.sections==i and not ship.job.is_empty(),"Fit requires full watch")
		_step(500.)
		check(ship.sections==i+1 and not ship.job and ship.cancel()!="","One completed section per bill")
		_reload()
	check(ship.enlarge()!="" and ship.begin()!="","No premature yard and no sixth section")
	return ship.sections==5

func _receipt(automatic:bool,paid:bool)->Dictionary:
	_step(90.)
	var history:Array=o.w.port.history
	var entry:={"flight":history.size()+1,"auto":automatic,"elapsed":o.w.elapsed,
		"pad":3,"spent":T.PARTS.duplicate()}
	if not paid:entry.spent.oxygen_liquid-=1
	history.append(entry)
	ship.note_delivery(entry)
	return entry

func _deliveries()->void:
	ship.note_delivery(o.w.port.history.front())
	check(not ship.fills(),"Old shipment cannot become fuel after assembly")
	_receipt(false,false)
	var first:=_receipt(false,true)
	ship.note_delivery(first)
	_receipt(false,true)
	check(ship.tickets==[3] and not ship.auto,"Only unique full receipts and automatic second load")
	_receipt(true,true)
	check(ship.tickets==[3,5] and ship.auto,"Automatic second admitted")
	_reload()
	o.station.life.supplied=299.
	check(ship.fuel_hold()!="","Continuous orbital duty")
	o.station.life.supplied=300.
	o.w.career.staff_ok=false
	check(ship.fuel_hold()!="","Lunar refuge")
	o.w.career.staff_ok=true
	check(ship.fuel_hold()=="","Ready for third tanker")
	_receipt(true,true)
	_receipt(true,true)
	check(ship.tickets==[3,5,6],"Only three propellant credits")
	_reload()
	_reject("auto",false)
	for tickets in [[3,3,6],[3,6,5],[1,5,6],[2,5,6],[3,4,6],[3,5,99],[3,5,6,7]]:
		_reject("tickets",tickets)
	for pair in [["auto",false],["auto",1],["elapsed",NAN],["elapsed",0.],["spent",{}]]:
		var bad:=_state()
		bad.port.history[4][pair[0]]=pair[1]
		check(not Record.valid(bad),"Corrupt second tanker "+str(pair))
	_reject("yard",1)
	_reject("launch",o.w.elapsed)
	_reject("installed",INF)

func _depart()->bool:
	o.routes.moving=true
	check(ship.dispatch("mission")!="","Clear approaching shuttle")
	o.routes.moving=false
	o.w.career.stable=295.
	check(ship.dispatch("mission")!="","Continuous lunar duty")
	o.w.career.stable=300.
	o.station.powered=false
	check(ship.dispatch("mission")!="","No launch during brownout")
	o.station.powered=true
	ship.lens=false
	check(ship.dispatch("mission")!="" and not ship.departed,"Camera failure leaves ship intact")
	ship.lens=true
	if not check(ship.dispatch("surface")=="" and ship.launch==o.w.elapsed,"Release at exact time"):return false
	check(ship.dispatch("surface")!="" and ship.shots.size()==1,"No second departure")
	check(o.w.channel.offers==["ellis_yard","tess_go"],"One milestone per event")
	var saved:=ship.snapshot()
	check(ship.watch("departure")=="" and ship.snapshot()==saved,"Recording does not change ship")
	_reject("launch",o.w.port.history[5].elapsed-1.)
	_reject("launch",o.w.elapsed+1.)
	_reject("tickets",[3,5])
	_reload()
	return true

func _extensions()->void:
	for i in Y.size():
		var bill:Dictionary=Y[i]
		if not _supply(bill):return
		check(not bill.get("note","").is_empty(),"Expansion instructions")
		o.station.powered=false
		check(ship.enlarge()!="" and o.store==bill.stock and o.bulk==bill.bulk,"No spend while offline")
		o.station.powered=true
		var key:String=bill.stock.keys()[0]
		o.store[key]-=1
		check(ship.enlarge()!="" and ship.yard==i,"Short of material")
		o.store[key]+=1
		check(ship.enlarge()=="" and ship.yard==i+1 and not o.store and not o.bulk,"Expansion paid")
		check(o.w.port.freight.racks==1,"One additional rack across both expansions")
		_reload()
	check(ship.enlarge()!="" and ship.checks().all(func(q):return q.done),"Finished and capped")
	_reject("yard",Y.size()+1)
