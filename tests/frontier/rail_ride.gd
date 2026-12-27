extends "res://tests/frontier/settler.gd"
## A fixed sandbox yard built via the normal placement and power APIs.
## Commission, board, save and dismount using only ordinary inputs. Run
## again with --resume on the same disposable profile for a cold restart.
var departure:=0
var arrival:=0
var via:=[]

func at(x:float,z:float)->Vector3:
	return w.geo.ground(Vector2(x,z))

func site(kind:String,p:Vector3)->int:
	var piece:Dictionary=w.works.snap(kind,p,0,true,0)
	var error:String=w.works.place([piece])
	if not verify(error=="","Place "+kind+" · "+error):return 0
	return w.works.sites.keys().back()

func connect_feed(a:int,b:int)->bool:
	var reason:String=w.works.connect_line({"kind":"power","a":a,"b":b,"filter":"","tier":1,"via":[]})
	return verify(reason=="","Feed station · "+reason)

func powered(p:Vector3)->int:
	var station:=site("station",p)
	var plant:=site("fission",at(p.x+16,p.z))
	var heat:=site("radiator",at(p.x+16,p.z+12))
	if not (station and plant and heat and connect_feed(plant,heat) and connect_feed(plant,station)):return 0
	return station

func _start()->bool:
	var p:=at(14,-16)
	var q:=at(-348.3466,-1368.296)
	departure=powered(p)
	arrival=powered(q)
	if not departure or not arrival:return false
	for f in [.22,.5,.77]:
		var point:=p.lerp(q,f)
		via.append(site("signal",at(point.x,point.z)))
	if failures:return false
	await tap(KEY_TAB)
	if not await pick("shift") or not await pick("1"):return false
	await wait(92)
	if not verify(w.works.power(departure) and w.works.power(arrival),"Both stations live"):return false
	if not await walk(p+Vector3(-5.3,0,.85),.35,false):return false
	if not await inspect_station(departure):return false
	if not await pick("new") or not await pick("goods/"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	for post in via:
		if not await pick("via/%d"%post):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("target/%d"%arrival):return false
	print("REVIEW ",w.book.current().description)
	await capture("03-quote")
	if not await pick("confirm"):return false
	var d=w.freight.transit
	if not verify(d.lines.size()==1 and d.fleet.size()==1,"Commission from Dispatch"):return false
	var car:Dictionary=d.fleet.values().front()
	var line:Dictionary=d.lines[car.line]
	print("ROUTE ",line.length," m  ",line.via,"   ",w.book.current().verb)
	if not verify(w.book.current().verb=="Board" and line.via==via,"Board at the origin"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="interval","Select timetable"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(d.motor.rating(d.stops[departure])==6.,"Set platform feed on controller"):return false
	await capture("04-schedule")
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await capture("05-seat")
	await pad(JOY_BUTTON_A)
	if not verify(w.freight.train==car.id,"Board with A"):return false
	for i in 5000:
		await wait()
		if car.s>640.:break
		if i==800:await capture("06-ascent")
	if not verify(car.mode=="out" and car.s>640. and w.freight.instruments().speed>1.,"Moving mid-journey"):return false
	await tap(KEY_E)
	if not verify(w.freight.train==car.id,"Interlocked dismount"):return false
	await capture("07-ride")
	await tap(KEY_F5)
	await wait(10)
	var checkpoint:Dictionary=shell.archive.read("quick")
	if not verify(checkpoint.get("state",{}).get("freight",{}).get("train")==car.id,"Save seated trip"):return false
	print("COLD CHECKPOINT ",car.id,"  ",car.s," m    ",car.speed," m/s    ",car.grid_kj," kJ")
	return true

func _finish_ride()->bool:
	var d=w.freight.transit
	if not verify(w.freight.train in d.fleet,"Restore passenger and train"):return false
	var car:Dictionary=d.fleet[w.freight.train]
	var line:Dictionary=d.lines[car.line]
	if not verify(car.mode=="out" and car.s>630. and car.s<750. and car.speed>1.,"Resume in motion"):return false
	var start:Vector3=w.actor.position
	var paid:float=car.grid_kj
	var jump:=0.
	var old:=start
	for i in 7000:
		await wait()
		jump=maxf(jump,old.distance_to(w.actor.position))
		old=w.actor.position
		if i==60:await capture("08-reloaded")
		if i==1200:await capture("09-approach")
		if car.mode=="away":break
	await wait(380)
	print("ARRIVED ",car.s," m   ",car.grid_kj," kJ   max step ",jump,"   ",car.status,"  ",w.actor.position)
	if not verify(car.mode=="away" and car.alight and w.freight.train==car.id,"Train waits until dismount"):return false
	if not verify(jump<1. and car.grid_kj>paid and start.distance_to(w.actor.position)>650.,"Paid movement without camera jumps"):return false
	var anchor:Vector2=w.geo._surface._anchor
	if not verify(anchor.distance_to(Vector2(old.x,old.z))<10.,"Collision stream follows the seat"):return false
	await capture("10-stop")
	var turn:=InputEventMouseMotion.new()
	turn.relative=Vector2(2.42,0.)/w.controls.mouse_gain
	turn.screen_relative=turn.relative
	event(turn)
	await wait(6)
	await capture("10-seats")
	await tap(KEY_E)
	await wait(55)
	if not verify(not w.freight.riding and w.actor.is_on_floor() and w.actor.position.distance_to(d.stops[line.b].pos)<6.,"Dismount onto destination platform"):return false
	if not await walk(d.stops[line.b].pos+Vector3(-7.,0,-6.),.8,false):return false
	await face(d.stops[line.b].pos+Vector3.UP*1.9)
	await capture("11-platform")
	return true

func exercise():
	await cold()
	var resume:bool="--resume" in OS.get_cmdline_user_args()
	if resume:
		if not verify(shell.menu.latest!="","Reuse the first run's profile with --resume"):finish();return
		await tap(KEY_ENTER)
		if not await settle():finish();return
	else:
		seed(48211)
		if not await fresh(2):finish();return
	w=shell.world
	starting_time=w.elapsed
	print("SANDBOX ",w.actor.position," seed ",w.world_seed," quality ",w.quality)
	var ok:bool=await _finish_ride() if resume else await _start()
	await close_leg(ok,false)
