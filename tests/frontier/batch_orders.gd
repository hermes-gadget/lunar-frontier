extends SceneTree
const Network:=preload("res://scripts/frontier/industry/network.gd")
var checks:=0
var failures:=0

func check(value:bool,title:String)->void:
	checks+=1
	if value:return
	failures+=1
	push_error(title)

func factory()->RefCounted:
	var n:=Network.new()
	n.add(1,"depot",Vector3.ZERO,0.)
	n.add(2,"smelter",Vector3(12.,0.,0.),0.)
	n.add(3,"depot",Vector3(26.,0.,0.),0.)
	n.add(4,"solar",Vector3(15.,0.,15.),0.)
	n.add(5,"solar",Vector3(0.,0.,15.),0.)
	for i in [1,2,3,5]:
		check(n.wire(i+10,"power",4,i)=="","Connect plant")
	check(n.wire(19,"belt",1,2,"",3)=="","Inlet")
	check(n.wire(20,"belt",2,3,"",1)=="","Outlet")
	return n

func _init():
	var n:=factory()
	check(n.enqueue(2,"motor",1,2)!="","Reject incompatible process")
	check(n.enqueue(2,"iron",-1,2)!="","Reject negative order")
	check(n.enqueue(2,"iron",3,1)!="","Reject unavailable process")
	check(n.enqueue(2,"iron",3,2)=="","Three runs")
	check(n.enqueue(2,"alloy",4,2)=="","Then four alloy")
	check(n.enqueue(2,"fibre",1,2)=="","Finish on a different raw material")
	check(n.deposit(1,"ore",24)==24 and n.deposit(1,"basalt",4)==4,"Supply raw stock")
	n.step(21.)
	var m:Dictionary=n.machines[2]
	check(m.made.get("iron",0)==1 and m.progress>0.,"Second cycle in progress")
	var hold:Dictionary=n.snapshot()
	var b:=Network.new()
	check(b.restore(bytes_to_var(var_to_bytes(hold))),"Load active finite production")
	var progress:float=m.progress
	n.step(20.,0.)
	b.step(20.,0.)
	check(not m.powered and m.progress==progress,"Preserve work across shadow")
	n.step(200.)
	for i in 12000:b.step(1./60.)
	check(n.snapshot()==b.snapshot(),"Batch save and clock partition invariant")
	check(m.completed==3 and m.jobs.is_empty() and m.status=="Order complete","Stop after final ordered cycle")
	check(n.machines[1].stock=={"ore":17,"basalt":3},"Reserve in-flight material exactly · "+str(n.machines[1].stock))
	check(n.machines[3].stock=={"iron":3,"alloy":4,"fibre":8},"All three outputs arrive · "+str(n.machines[3].stock))
	check(n.links[19].packets.is_empty() and m.stock.is_empty(),"No stale input trapped by tool change")
	n.step(60.)
	check(n.produced=={"iron":3,"alloy":4,"fibre":8},"Idle job never repeats")
	check(n.configure(2,"iron")=="" and not m.limited,"Return to repeat mode")
	n.step(10.)
	check(m.progress>0.,"Continuous process starts")
	check(n.enqueue(2,"alloy",1,2)=="" and m.jobs.size()==2,"Finish work already under way")
	n.step(11.)
	check(m.recipe=="alloy" and m.jobs.size()==1,"Switch tools between cycles")
	var before:int=m.stock.get("ore",0)+m.batch.get("ore",0)
	check(n.cancel_order(2,0)=="" and m.stock.get("ore",0)==before,"Cancellation refunds ingredients once")
	check(n.cancel_order(2,0)!="","Reject stale cancel")
	partial_orders()
	estimates()
	rover_plant()
	rover_plant({"plate":2,"wire":2})
	late_parcels()
	print("Finite workshop orders  %d checks  %d failures"%[checks,failures])
	quit(int(failures>0))

func partial_orders()->void:
	var n:=factory()
	n.enqueue(2,"iron",4,2)
	n.enqueue(2,"steel",2,2)
	n.enqueue(2,"alloy",5,2)
	n.cancel_order(2,2)
	n.links[20].enabled=false
	n.deposit(1,"ore",10)
	n.deposit(1,"basalt",4)
	n.step(125.)
	check(n.machines[2].stock=={"steel":4},"Retain and reuse local intermediates")
	n.links[20].enabled=true
	n.step(25.)
	check(n.machines[3].stock=={"steel":4},"Drain completed work")
	check(n.machines[1].stock=={"ore":6,"basalt":2},"No excess after removing a pending order")

func estimates()->void:
	var n:=Network.new()
	var stock:={"motor":2,"steel":1,"ore":6}
	var plan:=n.plan_bundle({"chassis":1,"motor":2,"traction":1},2,stock)
	check(stock=={"motor":2,"steel":1,"ore":6},"Estimate does not mutate real stock")
	check(not plan.runs.has("motor") and plan.used==stock,"Local products and materials credited once")
	var alt:=n.plan_bundle({"plate":4,"wire":3,"seal":2},2,{}, {},false,true)
	check(alt.runs=={"field_plate":2,"field_wire":1,"field_seal":1},"Portable substitutions")
	check(alt.missing=={"ore":3,"silica":1,"basalt":1},"Substitutions adjust the shopping list")

func rover_plant(on_hand:Dictionary={})->void:
	# Dedicated routes in both directions. Each station chooses its own
	# finite orders. The depot is the shared pool of raw and finished stock.
	var n:=Network.new()
	var plan:=n.plan_bundle({"chassis":1,"motor":2,"traction":1},2,on_hand)
	n.add(1,"depot",Vector3.ZERO,0.)
	var stations:={"smelter":2,"press":3,"assembler":4}
	for kind in stations:
		var uid:int=stations[kind]
		n.add(uid,kind,Vector3(15.,0.,(uid-3)*13.),0.)
		check(n.wire(uid+10,"belt",1,uid)=="","Supply "+kind)
		check(n.wire(uid+20,"belt",uid,1)=="","Receive from "+kind)
		check(n.wire(uid+30,"power",1,uid)=="","Power "+kind)
	for uid in range(5,9):
		n.add(uid,"solar",Vector3(-15.,0.,(uid-6)*13.),0.)
		check(n.wire(uid+30,"power",1,uid)=="","Solar bus")
	for k in plan.runs:
		var maker:String=n.recipes[k].maker
		check(n.enqueue(stations[maker],k,plan.runs[k],2)=="","Order "+k)
	for k in plan.missing:check(n.deposit(1,k,plan.missing[k])==plan.missing[k],"Use quoted "+k)
	for k in on_hand:check(n.deposit(1,k,on_hand[k])==on_hand[k],"Use existing "+k)
	n.step(165.)
	var copy:=Network.new()
	check(copy.restore(bytes_to_var(var_to_bytes(n.snapshot()))),"Restore running three-machine plant")
	n.step(1700.)
	for i in 340:copy.step(5.)
	check(n.snapshot()==copy.snapshot(),"Restored plant delivers identical results")
	var stock:Dictionary=n.machines[1].stock
	for k in ["chassis","motor","traction"]:
		check(stock.get(k,0)==(2 if k=="motor" else 1),"Depot receives "+k+"  "+str(stock))
	for uid in stations.values():
		var m:Dictionary=n.machines[uid]
		check(m.jobs.is_empty() and m.stock.is_empty(),"No unfinished orders at "+m.kind+" · "+m.status+" · "+m.recipe+" "+str(m.stock))
	for line in n.links.values():check(line.packets.is_empty(),"All packets delivered")

func late_parcels()->void:
	var n:=factory()
	var m:Dictionary=n.machines[2]
	var original:Dictionary=m.duplicate(true)
	check(n.enqueue_list(2,{"iron":1,"motor":1},2)!="" and m==original,"An incompatible last step leaves the whole list unchanged")
	n.enqueue(2,"iron",2,2)
	n.enqueue(2,"fibre",1,2)
	n.deposit(1,"ore",2)
	n.deposit(1,"basalt",1)
	n.step(2.)
	var paid:int=n.links[19].packets.size()
	check(paid>0,"Parcel left the stockroom")
	check(n.cancel_order(2,0)=="" and n.deposit(2,"ore",1)==0,"No new deliveries for the cancelled order")
	n.step(80.)
	check(m.jobs.is_empty() and n.machines[3].stock.get("fibre",0)==8,"The late parcel did not block the next order")
	check(n.withdraw(2,"ore",9)==paid and n.machines[1].stock.get("ore",0)==2-paid,"Recover paid stock once without manufacturing surplus")
