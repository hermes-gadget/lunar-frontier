extends "res://tests/frontier/settler.gd"
const Design=preload("res://scripts/frontier/sim/design.gd")
## One ordinary Skipjack contract after setup. Stage sites and stock through
## public sandbox APIs, then inspect and launch from the actual field desk.
var tanks:=[]
var depots:=[]

func site(kind:String,x:float,z:float)->int:
	var p:Vector3=w.geo.ground(Vector2(x,z))
	var result:String=w.works.place([w.works.snap(kind,p,0,true,0)])
	if not verify(result=="","Place "+kind+" · "+result):return 0
	return w.works.sites.keys().back()

func _pad(x:float,z:float,origin:bool)->int:
	var id:=site("hopper",x,z)
	var plant:=site("fission",x+16.,z)
	var heat:=site("radiator",x+16.,z+12.)
	var depot:=site("depot",x+9.,z+8.)
	depots.append(depot)
	var points:=[heat,depot,id]
	if origin:
		tanks=[site("tank",x+10.,z-8.),site("tank",x+16.,z-8.)]
		points.append_array(tanks)
	if failures:return 0
	for uid in points:
		var reason:String=w.works.connect_line({"kind":"power","a":plant,"b":uid,"filter":"","tier":1,"via":[]})
		if not verify(reason=="","Wire workshop · "+reason):return 0
	return id

func _launch()->bool:
	var a:=_pad(14.,-16.,true)
	var b:=_pad(-248.,-16.,false)
	if not a or not b:return false
	var p:Vector3=w.works.sites[a].pos
	await tap(KEY_TAB)
	if not await pick("shift") or not await pick("1"):return false
	await wait(90)
	if not verify(w.works.power(a) and w.works.power(b),"Both landing pads live"):return false
	for material in [[depots[0],"frame",8],[tanks[0],"hydrogen_liquid",3],[tanks[1],"oxygen_liquid",3]]:
		if not verify(w.net.deposit(material[0],material[1],material[2])==material[2],"Supply "+material[1]):return false
	if not await walk(p+Vector3(-4.8,0.,2.6),.42,false):return false
	if not await inspect_station(a):return false
	if not await pick("new") or not await pick("goods/frame") or not await pick("target/%d"%b):return false
	print("REVIEW ",w.book.current().description)
	await capture("01-dispatch")
	if not verify(w.book.current().id=="confirm","Flight reviewed"):return false
	await pad(JOY_BUTTON_A)
	var d=w.freight.transit
	if not verify(d.lines.size()==1,"Commission via gamepad"):return false
	var car:Dictionary=d.fleet.values()[0]
	var line:Dictionary=d.lines[car.line]
	var crossing:=PackedVector3Array([p+Vector3(0.,10.,-25.),p+Vector3(0.,10.,25.)])
	var diagonal:=PackedVector3Array([p+Vector3(-6.,10.,-20.),p+Vector3(24.,10.,2.)])
	var canopy:Dictionary=w.works.snap("depot",p+Vector3.UP*11.,0,true,0)
	var overhead:={"mode":"tunnel","pos":p+Vector3.UP*8.,"size":Vector3(6,4,8),"yaw":0.}
	if not verify(Design.clearance(w,crossing)=="","Corridor is open before takeoff"):return false
	if not verify(w.ops.mole.guard(overhead,0)=="","Mole sweep clear before launch"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	for i in 2:await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="launch_feed","Select launch feed"):return false
	await pad(JOY_BUTTON_X)
	if not verify(d.stops[a].feed_kw==2.4,"Set peak power from the schedule"):return false
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await capture("02-manifest")
	await close_pages()
	if not await walk(p+Vector3(-6.,0.,9.),.58,false):return false
	await face(p+Vector3.UP*1.25)
	await wait(3)
	await capture("03-pad")
	var ascent:=false
	var coast:=false
	var landing:=false
	var paid:=0.
	for frame in 5800:
		await wait()
		if car.mode=="out" and not ascent and car.phase*line.duration>1.34:
			ascent=true
			paid=car.grid_kj
			await face(d.pose(car.id).origin+Vector3.UP*1.3)
			await capture("04-ascent")
		if car.mode=="out" and not coast and car.phase>.29:
			coast=true
			await face(d.pose(car.id).origin+Vector3.UP*1.6)
			await capture("05-coast")
			var flight_id:int=car.id
			var was:float=car.phase
			if not await reload():return false
			d=w.freight.transit
			car=d.fleet[flight_id]
			line=d.lines[car.line]
			if not verify(car.mode=="out" and car.phase>=was and car.phase<was+.2 and d.air.pads=={a:flight_id,b:flight_id} and car.grid_kj==paid,"Resume the same paid flight holding both pads"):return false
			if not verify(w.works.check(canopy).contains("Skipjack"),"Protect the vertical approach from new buildings"):return false
			if not verify(w.ops.mole.guard(overhead,0).contains("Skipjack"),"Stop powered cutting in the descent corridor after reload"):return false
			if not verify(Design.clearance(w,crossing,[],"power").contains("Skipjack"),"Deny a wire crossing the approach after reload"):return false
			if not verify(Design.clearance(w,diagonal)=="","Allow a safe diagonal even when its overall bounds cross the approach"):return false
			# Large supported fill reaches the vertical approach above
			# the pad without touching the installed pad itself.
			var fill:={"mode":"fill","pos":p+Vector3(-14.5,12.5,0.),"size":Vector3.ONE*26.}
			var rev:int=w.geo.revision
			var quote:Dictionary=w.ops.terrain(fill,false)
			if not verify(not quote.ok and quote.reason.contains("Skipjack"),"Deny terrain in landing path · "+quote.reason):return false
			var refused:Dictionary=w.ops.terrain(fill,true)
			if not verify(not refused.ok and refused.reason==quote.reason and w.geo.revision==rev,"Commit checks same flight and leaves ground untouched"):return false
			fill.pos=w.works.sites[b].pos+Vector3(-14.5,12.5,-14.5)
			var safe:Dictionary=w.ops.terrain(fill,false)
			if not verify(safe.ok,"Allow the rounded edge beside the approach · "+safe.reason):return false
		if car.mode=="return" and not landing and (1.-car.phase)*line.duration<1.58:
			landing=true
			await face(d.pose(car.id).origin+Vector3.UP*.6)
			await capture("06-braking")
		if landing and car.mode=="home":break
	if not verify(ascent and coast and landing and car.mode=="home" and d.air.pads.is_empty(),"Unassisted powered flight and return"):return false
	if not verify(Design.clearance(w,crossing)=="" and not w.works.check(canopy).contains("Skipjack"),"Lift flight restrictions on touchdown"):return false
	if not verify(w.ops.mole.guard(overhead,0)=="","Release the Mole guard after touchdown"):return false
	if not verify(w.net.machines[depots[1]].stock.get("frame")==8 and d.delivered.get("frame")==8,"Arrive with original loaded count"):return false
	if not verify(car.grid_kj==paid and car.paid_pairs>0 and car.reserve==0,"No second charge"):return false
	await face(p+Vector3.UP*1.5)
	await wait(16)
	await capture("07-recovered")
	print("RETURNED   ",line.ballistic.span," m   ",line.duration," s each way   ",paid," kJ    pairs ",car.paid_pairs,"   delivered ",d.delivered)
	return true

func exercise():
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	starting_time=w.elapsed
	print("SKIPJACK LOW   seed ",w.world_seed," quality ",w.quality)
	var ok:=await _launch()
	await close_leg(ok,false)
