extends SceneTree
## Real queue allocation and physical stacks, without a running world.
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
const Budget:=preload("res://scripts/frontier/industry/order_budget.gd")
const Stores:=preload("res://scripts/frontier/ui/stores.gd")

class Region:
	var deposit:=Vector3.RIGHT*5070.
	func nearest(_key,_pos,_n,_kind,_occupied)->Array:
		return [{"pos":deposit}]

class Yard extends Node:
	var net:=preload("res://scripts/frontier/industry/network.gd").new()
	var ops:=preload("res://scripts/frontier/sim/field_ops.gd").new()
	var works:={"sites":{}}
	var actor:={"position":Vector3.ZERO}
	var freight:={"vehicle":0}
	var hab:={"drawers":{"holds":{}}}
	var caches:={}
	var sandbox:=false
	var geo:=Region.new()
	func era()->int:return 1
	func site(id:int,kind:String,x:float,ore:="")->bool:
		var pos:=Vector3.RIGHT*x
		works.sites[id]={"kind":kind,"pos":pos}
		return net.add(id,kind,pos,0.,ore)

var checks:=0
var failures:=0

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)
	return ok

func _initialize()->void:
	var w:=Yard.new()
	w.ops.w=w
	_outside(w)
	_split(w)
	_holds(w)
	w.free()
	print("Stock availability   ",checks," checks   ",failures," failures")
	quit(1 if failures else 0)

func _outside(w:Yard)->void:
	var box:={"id":61,"pos":Vector3.RIGHT*18.,"stock":{"ore":2},"rescue":true}
	w.caches[61]=box
	var original:=box.duplicate(true)
	var supply:=Locator.inventory(w,{"ore":3},"plan")
	var offers:=Locator.offers(w,supply)
	if not check("ore" in offers,"At 18 m the pack is a new source for the bill"):return
	check(offers.ore.id==61 and offers.ore.available==2 and offers.ore.distance==18.,"Exact partial stack and range")
	check(Locator.where(w,offers.ore).contains("Lost pack 061"),"Match the atlas number and cargo name")
	check(not w.ops.within_reach(61) and box==original,"A recommendation cannot withdraw remote cargo")
	box.pos=Vector3.RIGHT*8.9
	check(not Locator.offers(w,Locator.inventory(w,{"ore":1},"plan")),"The local plan already credits this case")
	check(Locator.inventory(w,{"ore":1},"craft").ore.free==2,"The portable fabricator still needs a physical transfer")
	box.pos=Vector3.RIGHT*9.
	check(Locator.inventory(w,{"ore":1},"plan").ore.free==2,"Exactly nine metres is outside pickup range")
	box.pos=Vector3.RIGHT*850.
	check(Locator.offers(w,Locator.inventory(w,{"ore":1},"plan")).has("ore"),"Prefer a closer store to a 5.07 km deposit")
	w.geo.deposit=Vector3.RIGHT*17.
	check(not Locator.offers(w,Locator.inventory(w,{"ore":1},"plan")),"A distant store does not override a local survey")
	check(Locator.can_scan(w,"ore") and not Locator.can_scan(w,"zircon"),"Do not bypass geological unlocks")
	w.caches.clear()

func _split(w:Yard)->void:
	var n=w.net
	# Shared feed serves both buyers. The second feed can reach only 004.
	for id:int in [2,3,4,5]:
		check(w.site(id,"depot" if id<4 else "assembler",(id-2)*10.),"Place site %d"%id)
	for pair in [[2,4],[2,5],[3,4]]:
		check(n.wire(10+n.links.size(),"belt",pair[0],pair[1],"wire")=="","Wire feed")
	for id:int in [4,5]:
		check(n.enqueue(id,"coil",1,8,true)=="" and n.deposit(id,"wire",1)==1,"One wire outstanding per job")
	n.deposit(2,"wire",1)
	n.deposit(3,"wire",2)
	n.machines[3].enabled=false
	var before:Dictionary=n.snapshot().duplicate(true)
	var near:={2:true,3:true,4:true}
	var wanted:={"wire":1}
	var claims:=Budget.source_claims(n,wanted,near)
	check(claims=={"wire":{2:1,3:1}},"Reassign the shared feed to the isolated buyer before quoting a surplus")
	var quote:=Locator.inventory(w,wanted,"craft")
	check(quote.wire.qty==5 and quote.wire.free==1,"Two local inputs and two routed claims counted once")
	var first:Dictionary=quote.wire.sources[0]
	check(first.id==3 and first.available==1 and first.held==1 and first.offline,"Free stock first even in a powered-down hold")
	check(Stores._claimed(w,{"lines":[{"id":2,"parts":wanted}]},quote),"No bulk withdrawal of the only shared unit")
	check(not Stores._claimed(w,{"lines":[{"id":3,"parts":wanted}]},quote),"Permit the dedicated surplus")
	check(Stores._claimed(w,{"lines":[{"id":3,"parts":{"wire":2}}]},quote),"A partial reserve protects the whole bulk action")
	check(Locator.inventory(w,wanted,"queue",4).wire.free==2,"The destination may draw its own share, never the other buyer’s")
	check(n.snapshot()==before,"Looking at a route leaves every job and stack untouched")
	n.links[11].enabled=false
	check(Locator.inventory(w,wanted,"craft").wire.free==2,"A closed outlet releases only its own claim")
	n.links[10].packets.append({"item":"wire"})
	check(Locator.inventory(w,wanted,"craft").wire.free==3,"Incoming wire covers the bill without appearing as stored cargo")
	n.links[10].packets.clear()
	n.links[11].enabled=true
	n.machines[2].stock.clear()
	n.machines[3].pos=Vector3.RIGHT*28.
	w.works.sites[3].pos=n.machines[3].pos
	n.freight_claims=func():return {3:{"wire":1}}
	check(not Budget.source_claims(n,wanted,{2:true}),"A funded arrival outside the yard does not consume its real stack twice")
	n.freight_claims=Callable()
	check(Budget.source_claims(n,wanted,{2:true})=={"wire":{3:1}},"Unaided remote depot still holds its routed share")

func _holds(w:Yard)->void:
	var n=w.net
	check(w.site(6,"field_crate",4.),"Hand-loaded crate")
	n.machines[6].stock={"plate":2}
	check(Locator.inventory(w,{"plate":1},"plan").plate.free==0,"A quoted crate is never a second source for missing plates")
	check(Locator.inventory(w,{"plate":1},"build").plate.free==2,"The actual build still needs the crate moved")
	check(w.site(7,"cargo_bay",3.),"Payload bay")
	n.machines[7].stock={"plate":5}
	n.machines[7].lashed=true
	var stacks:Dictionary=Locator.inventory(w,{"plate":1},"craft").plate
	check(stacks.free==2 and stacks.qty==7 and stacks.sources[0].id==6,"Secured cargo cannot outrank usable stock")
	n.machines[7].lashed=false
	check(Locator.inventory(w,{"plate":1},"craft").plate.free==7,"Recheck the physical bay after release")
	check(w.site(8,"digger",22.,"ore"),"Idle miner at the exact local boundary")
	n.machines[8].stock={"ore":4}
	check(not Locator.inventory(w,{"ore":1},"plan").ore.free,"Already counted at exactly 22 m")
	var output:Dictionary=Locator.inventory(w,{"ore":1},"craft").ore
	check(output.free==4 and output.sources[0].offline,"Power loss does not destroy finished parcels")
	n.consumer(9,Vector3.BACK*3.,2.,0,Vector3.ONE,{"kind":"hearth"})
	w.works.sites[9]={"kind":"hearth","pos":Vector3.BACK*3.}
	n.machines[9].stock={"life_kit":2,"spent_kit":1}
	var kits:=Locator.inventory(w,{"life_kit":1,"spent_kit":1},"pack")
	check(kits.life_kit.free==0 and kits.spent_kit.free==1,"Keep sealed life support in service and offer only returns")
