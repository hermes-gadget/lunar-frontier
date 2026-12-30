extends SceneTree
## No scene, player, saves or UI. Real network, forecasts and route budgeting.
const Forecast:=preload("res://scripts/frontier/industry/parts_forecast.gd")
const Net:=preload("res://scripts/frontier/industry/network.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

class Yard extends Node:
	var net:=Net.new()
	var works=self
	var actor:={"position":Vector3.ZERO}
	var ops:={"forge":{}}
	var sandbox:=false
	var caches:={}
	var timers:={}
	func era()->int:return 9
	func power(id:int)->bool:return net.machines[id].powered and not timers.has(id)
	func available(pos:Vector3)->Dictionary:
		var out:={}
		for m:Dictionary in net.machines.values():
			if m.kind=="depot" and m.pos.distance_to(pos)<=Supply.RADIUS:Supply.add(out,m.stock)
		return out

const Staging:=preload("res://scripts/frontier/industry/parts_staging.gd")
var checks:=0
var failures:=0
var w:=Yard.new()

func verify(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func tool(id:int,kind:String,x:float)->Dictionary:
	verify(w.net.add(id,kind,Vector3(x,0,0),0.),"Fixture "+kind)
	var m:Dictionary=w.net.machines[id]
	m.powered=true
	m.limited=true
	return m

func review(local:Dictionary,plan:Dictionary)->Dictionary:
	var state:=[local,plan,w.net.machines,w.net.links,w.net.held,w.timers,w.ops]
	var before:=var_to_bytes(state)
	var report:Dictionary=Staging.estimate(w,local,plan)
	verify(report==Staging.estimate(w,local,plan) and before==var_to_bytes(state),"Stable estimate with no inventory, queue or snapshot changes")
	var used:={}
	for row:Dictionary in report.rows:
		Supply.add(used,row.inputs)
	verify(used==report.used and not Supply.shortfall(used,local.free),"Only physical, unallocated stock")
	return report

func proposal(runs:Dictionary)->Dictionary:
	return review(Forecast.count(w,w.actor.position),{"runs":runs,"tree":{}})

func bundles(d:Dictionary)->void:
	d.stock={"alloy":1}
	var local:=Forecast.count(w,w.actor.position)
	var pin:={"preferred":{"wire":"wire","coil":"coil"}}
	var plan:=Forecast.plan(w,local,pin,{"coil":1})
	var q:=review(local,plan)
	verify(q.planned==2 and q.staged==1 and q.used=={"alloy":1},"Never spend a promised wire from the new press batch")
	d.stock={"wire":2}
	local=Forecast.count(w,w.actor.position)
	plan=Forecast.plan(w,local,pin,{"wire":1,"coil":1})
	q=review(local,plan)
	verify(plan.tree.wire.used==1 and not q.used,"One finished wire is protected even when a coil also needs it")
	d.stock={"wire":4}
	q=proposal({"mesh":1,"coil":2,"rope":1})
	verify(q.staged==2 and q.used=={"wire":4} and q.rows[0].site==3,"One press and one cell share four physical wire")
	var b:Dictionary=q.rows[1]
	verify(b.site==4 and b.runs==1 and b.shared and b.reason=="stock" and b.item=="wire" and b.missing==2,"One more coil needs two wire after the press")
	verify(q.rows[2].reason=="slot" and not q.rows[2].runs,"A single press slot is exclusive")
	q=proposal({"coil":2,"mesh":1})
	verify(q.rows[0].runs==2 and q.rows[1].shared and not q.rows[1].runs,"Plan order gives a deterministic tie break")
	d.stock={}
	w.ops.forge={"key":"field_wire","remaining":1}
	q=proposal({"coil":1})
	verify(q.staged==0 and q.rows[0].reason=="stock" and not q.rows[0].shared,"Suit work in progress is excluded")
	w.ops.forge={}

func limits(d:Dictionary,p:Dictionary)->void:
	d.stock={"alloy":2}
	p.stock={"alloy":1}
	p.capacity=8
	var a:Dictionary=proposal({"wire":3}).rows[0]
	verify(a.site==3 and a.runs==2 and a.reason=="capacity" and a.transfer=={"alloy":1},"Count growth from one to four and the alloy already at the press")
	w.net.freight_claims=func():return {3:{"ore":1}}
	a=proposal({"wire":3}).rows[0]
	verify(a.runs==1 and not a.transfer,"Freight owns space and never pays the next batch")
	w.net.freight_claims=Callable()
	p.stock={}
	p.capacity=48
	w.timers[3]=2.
	verify(proposal({"wire":1}).rows[0].reason=="held","Commissioning timer")
	w.timers.clear()
	w.net.held[3]=true
	verify(proposal({"wire":1}).rows[0].reason=="held","District hold")
	w.net.held.clear()
	for key in ["powered","enabled","commissioned","tripped","running"]:
		p[key]=not p[key]
		verify(not proposal({"wire":1}).staged,"Exclude "+key)
		p[key]=not p[key]
	p.progress=.5
	verify(proposal({"wire":1}).rows[0].reason=="busy","Unfinished cycle")
	p.progress=0.
	p.program=[]
	verify(proposal({"wire":1}).rows[0].reason=="busy","Preserve automatic programmes")
	p.erase("program")
	var alt:=tool(7,"press",18.)
	alt.stock={"alloy":1}
	a=proposal({"wire":1}).rows[0]
	verify(a.site==7 and not a.transfer,"Prefer fewer mandatory transfers")
	alt.stock={}
	verify(proposal({"wire":1}).rows[0].site==3,"Equal fits use the lower site ID")
	alt.pos=Vector3(23,0,0)
	p.pos=Vector3(-23,0,0)
	var far:Dictionary=proposal({"wire":1}).rows[0]
	verify(far.reason=="no_maker" and far.site==0 and not far.runs and not far.transfer,"No remote machine slot beyond the 22 m workshop")
	verify(far.nearest=={"id":3,"metres":23.},"Equidistant distant shops choose the lower ID for directions only")
	alt.pos=Vector3(22.1,0,0)
	var step:Dictionary=proposal({"wire":1}).rows[0]
	verify(step.nearest.id==7 and is_equal_approx(step.nearest.metres,22.1),"Use exact position before rounding the distance for display")
	alt.pos=Vector3(22,0,0)
	var boundary:Dictionary=proposal({"wire":1}).rows[0]
	verify(boundary.site==7 and not boundary.has("nearest"),"The 22 m boundary still belongs to the workshop")
	alt.pos=Vector3(23,0,0)
	var pits:=[{"kind":"digger","ore":"ice","pos":Vector3.FORWARD*25.,"id":121},{"kind":"digger","ore":"ore","pos":Vector3.FORWARD*31.,"id":122}]
	verify(Staging._nearest(Vector3.ZERO,pits,{"outputs":{"ore":1}})=={"id":122,"metres":31.},"Pass an incompatible mine when looking up a remote extractor")
	verify(Staging._nearest(Vector3.ZERO,pits,{"outputs":{"basalt":1}}).is_empty(),"Never point to an unsuitable seam")
	p.pos=Vector3(-12,0,0)
	var other:Dictionary=proposal({"field_wire":1,"titanium":1,"fast_ceramic":1})
	verify(other.rows[0].reason=="field" and other.rows[1].reason=="pipe" and other.rows[1].item=="hydrogen" and other.rows[2].reason=="locked","Separate suit, fluid and locked methods")

func reservations(d:Dictionary,c:Dictionary)->void:
	d.stock={"wire":3}
	verify(w.net.wire(8,"belt",2,4)=="","Live feeder from depot to cell")
	var belt:Dictionary=w.net.links[8]
	belt.packets=[{"item":"wire","sent":w.net.clock,"duration":belt.transit}]
	c.capacity=2
	verify(proposal({"coil":1}).rows[0].reason=="capacity","In-flight wire occupies a slot")
	d.stock={"wire":1}
	c.capacity=80
	var local:=Forecast.count(w,w.actor.position)
	verify(local.arriving=={"wire":1} and not proposal({"coil":1}).staged,"In-flight wire cannot fund a run")
	belt.packets=[]
	d.stock={"wire":3}
	verify(w.net.enqueue(4,"coil",1,9)=="","One genuine open order")
	local=Forecast.count(w,w.actor.position)
	var q:=review(local,{"runs":{"mesh":1,"coil":1},"tree":{}})
	verify(local.committed=={"wire":2} and local.free=={"wire":1},"Order budget already protects two routed wire")
	verify(not q.staged and q.rows[0].missing==1 and q.rows[1].reason=="busy","Neither the committed input nor occupied cell is available")
	d.stock.wire=4
	verify(proposal({"mesh":1}).staged==1,"Do not reserve the existing job twice")

func _initialize()->void:
	var d:=tool(2,"depot",0.)
	var p:=tool(3,"press",-12.)
	var c:=tool(4,"assembler",12.)
	bundles(d)
	limits(d,p)
	reservations(d,c)
	w.free()
	print("Parts staging   ",checks," checks   ",failures," failures")
	quit(1 if failures else 0)
