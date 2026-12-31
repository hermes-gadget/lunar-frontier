extends SceneTree
## Work from the underlying components, rather than granting the five
## finished hull items. One unmodified line must fabricate, convey and
## stack both launch articles on the real pad in normal progression.
const Network=preload("res://scripts/frontier/industry/network.gd")
const M=preload("res://scripts/frontier/orbit/manifest.gd")
var n:=Network.new()
var checks:=0
var failed:=0
var intermediate:={}
var seconds:=0.

func check(ok:bool,msg:String)->bool:
	checks+=1
	if not ok:
		print("FAIL ",msg)
		failed+=1
	return ok

func run_batch(key:String,ship:bool)->bool:
	var hall:Dictionary=n.machines[1]
	var recipe:Dictionary=n.recipes[key]
	if not check(n.enqueue(1,key,1,6)=="","Standard era-six job "+key):return false
	var seen:=n.produced.get(key,0) as int
	for part in recipe.inputs:
		var count:int=recipe.inputs[part]
		if part in [M.CORE,M.SHIP,"flight_ribs","wing_fold","lock_capsule"]:
			if not check(M.take(intermediate,{part:count}),"Previously manufactured "+part):return false
		if not check(n.deposit(1,part,count)==count,"Hopper fits "+part):return false
	for i in 720:
		n.step(.5,1.)
		seconds+=.5
		if int(n.produced.get(key,0))==seen+1:break
	if not check(hall.jobs.is_empty() and int(n.produced.get(key,0))==seen+1,"Complete "+key+"   "+hall.status):return false
	if ship:
		for i in ceili((n.links[14].transit*3.+5.)*2.):
			n.step(.5,1.)
			seconds+=.5
			if n.machines[4].stock.get(key)==1:break
		var ok:bool=n.machines[4].stock.get(key)==1 and not hall.stock.has(key)
		if not ok:print("Output ",hall.stock," tray ",hall.dispatch," to ",n.machines[4].stock," by ",n.links[14].status," powered ",hall.powered," / ",n.machines[4].powered,"   ",n.links[14].packets)
		return check(ok,"Whole hull on the pad by belt   "+key)
	if not check(n.withdraw(1,key,1)==1,"Stage a subassembly "+key):return false
	M.add(intermediate,{key:1})
	return true

func assemble()->void:
	if not check(n.add(1,"shipworks",Vector3.ZERO,0.),"Hall"):return
	if not check(n.add(2,"fission",Vector3(18.,0.,0.),0.),"Core"):return
	if not check(n.add(3,"radiator",Vector3(18.,0.,14.),0.),"Reject heat"):return
	n.consumer(4,Vector3(0,0,29),0.,0,Vector3(16,7,16),{"kind":"pad","yaw":0,"id":4})
	check(n.wire(11,"power",2,1)=="" and n.wire(12,"power",2,3)=="","Independent fabrication bus")
	check(n.wire(13,"power",2,4)=="","Connect the pad")
	for key in [M.CORE,M.SHIP]:
		check(not key in n.options(1,5) and key in n.options(1,6),"Unlocked for First Orbit")
	for i in 14:
		if not run_batch("flight_ribs",false):return
	for key in ["wing_fold","lock_capsule"]:
		if not run_batch(key,false):return
	var link:=n.wire(14,"belt",1,4)
	if not check(link=="","Direct shipworks belt   "+link):return
	for key in [M.SHIP,M.CORE]:
		if not run_batch(key,true):return
	var site:Dictionary=n.machines[4].stock
	check(site=={M.CORE:1,M.SHIP:1} and not intermediate,"Exact pad balance")
	check(M.Holds.used(n.items,site)==2 and is_equal_approx(M.Holds.mass(n.items,site),2315.),"Two nested hulls at 2,315 kg")
	check(n.deposit(4,"flight_ribs",1)==0,"Respect mass before slot count")
	check(n.deposit(4,"frame",11)==10,"Just 85 kg of room")
	check(not n.machines[2].tripped,"Stable process cooling")

func _init()->void:
	assemble()
	print("Shipworks   %d checks   %d failures   %.1f s from kit"%[checks,failed,seconds])
	quit(int(failed>0))
