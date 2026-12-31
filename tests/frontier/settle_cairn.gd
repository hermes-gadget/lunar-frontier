extends "res://tests/frontier/crossing.gd"
## Paid first load, save with a lift in escrow, move through the open
## seal and build the first solar wing from a tether. The larger mock
## supply manifest is deliberately staged for the habitat endurance run.
const Layout:=preload("res://tests/frontier/attachment.gd")
const Plans:=preload("res://scripts/frontier/orbit/plans.gd")
const Trade:=preload("res://scripts/frontier/orbit/trade.gd")
const STILL:=["62-arm","72-rim","79-yard"]
var deck
var s
var full_run:=true

func view_flight(_leg_name:String,_shots:Dictionary)->void:pass

func capture(label:String):
	if not images or label.left(2).to_int()<60:return
	if "--stills" in OS.get_cmdline_user_args() and label not in STILL:return
	await super.capture(label)

func attach_world()->void:
	super.attach_world()
	deck=carrier.room
	s=carrier.station

func _press(op:String)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_R if op=="right" else KEY_Z
	e.pressed=true
	deck.handle(e)

func select_port(id:int,face:int)->bool:
	for step in deck.hand.options.size():
		if deck.hand.mount.parent==id and deck.hand.mount.face==face:return true
		_press("right")
	return verify(false,"Available port %d / %d   "%[id,face]+str(deck.hand.options))

func _aim(k:String,id:int,face:int)->bool:
	if not verify(deck.plan(k)=="","Plan "+k):return false
	return select_port(id,face)

func _focus(mode:String)->void:
	w.book.open("orbit",{"id":uid,"mode":mode})

func _source(row:Array)->void:
	for k in Plans.COST[row[0]]:
		verify(k in w.net.items,"Registered cost   "+k)
		carrier.dry()[k]=carrier.dry().get(k,0)+Plans.COST[row[0]][k]

func first_lifts()->bool:
	if not leg("stand"):return false
	var b=w.book
	var initial:Dictionary=carrier.dry().duplicate()
	for k in Plans.COST.spine:
		if not verify(initial.get(k,0)>=Plans.COST.spine[k],"Passenger delivery includes "+k+" "+str(initial)):return false
	verify(s.quote("wheel",1,0).issue!="","Bearing needs a spine")
	_focus("station")
	if not choose("construction"):return false
	await wait(3)
	await capture("60-plans")
	if not choose("plan/spine"):return false
	await wait(4)
	if not verify(not b.visible and deck.hand.active(),"The project card starts a preview"):return false
	if not select_port(1,0):return false
	await wait(6)
	await capture("61-aim")
	await tap(KEY_E)
	if not verify(not s.project.is_empty() and s.project.piece.parent==1,"Lift receives a physical mount"):return false
	verify(not carrier.dry().has("flight_ribs") and line.inbound().stock==Plans.COST.spine,"Paid escrow reserves refund space")
	if not account("in escrow"):return false
	if not verify(w.cancel_tool() and carrier.dry()==initial and not s.project,"Refund once"):return false
	if not _aim("spine",1,0):return false
	await tap(KEY_E)
	run_clock(.9)
	await wait(3)
	await capture("62-arm")
	if not images and not await reload_crossing("moving crane"):return false
	if not verify(not s.project.is_empty() and deck.hand.lift,"Resume the same moving crane"):return false
	run_clock(2.4)
	await wait(4)
	if not verify(s.serial==3 and s.modules[2].kind=="spine" and not s.project and not deck.hand.active(),"Real module replaces ghost"):return false
	verify(not carrier.dry().has("flight_ribs") and not line.inbound().stock,"No refund on completion")
	verify(not deck.vessel.has_node("Seal0") and not deck.hull.fitted[2].has_node("Seal2"),"Two pressure caps removed")
	if not verify(s.begin("wing",1,1,"crane").contains("Deliver"),"No free construction"):return false
	_source(Layout.layout()[1])
	_focus("station")
	if not choose("airlock"):return false
	await wait(4)
	if not verify(deck.eva and not carrier.evacuate().is_empty(),"Tether outside the pressure envelope"):return false
	verify(s.begin("wing",1,1,"eva").contains("7.5"),"Out of reach")
	var start:float=w.pilot.reserve
	key(KEY_A,true)
	await wait(146)
	key(KEY_A,false)
	await wait(48)
	verify(w.pilot.reserve<start-2.,"EVA consumes real tank oxygen")
	if not verify(deck.at.x< -2.5 and deck.at.y>6.41,"Float west above the hull   "+str(deck.at)):return false
	deck.yaw=1.1
	deck.pitch=-1.14
	await tap(KEY_B)
	if not choose("plan/wing") or not select_port(1,1):return false
	await wait(4)
	await capture("63-tether")
	if not images:
		if not await reload_crossing("outside on tether"):return false
		if not verify(deck.eva and not deck.hand.active(),"Resume EVA without a stale quote"):return false
		if not _aim("wing",1,1):return false
	if not verify(not deck.hand.price.issue,"EVA accepted   "+str(deck.at)+"   "+deck.hand.price.issue):return false
	await tap(KEY_E)
	if not verify(not s.project.is_empty(),"EVA lift starts"):return false
	run_clock(1.5)
	await wait(3)
	await capture("64-install")
	run_clock(1.8)
	await wait(5)
	if not verify(s.builds=={"crane":1,"eva":1},"EVA and crane use the same ledger"):return false
	await tap(KEY_E)
	await wait(59)
	if not verify(not deck.eva and deck.at_gate(),"Reel into a safe cabin"):return false
	if not images:
		if not verify(not deck.airlock(),"Second airlock cycle"):return false
		deck.at=deck.ANCHOR+Vector3.RIGHT*deck.SPOOL
		deck._returning=true
		for i in 12:deck._winch(.016)
		if not account("Winch operation at full extension"):return false
		await wait(486)
		if not verify(not deck.eva and deck.at_gate(),"Winch a full tether"):return false
	carrier.dry().oxygen_pack=1
	if not verify(deck.fill_tank().begins_with("Transferred") and not carrier.dry().has("oxygen_pack"),"Gas delivered to station manifold"):return false
	_focus("station")
	if not choose("surface_watch"):return false
	await wait(3)
	await capture("65-link")
	b=w.book
	b.change_tab(6)
	verify(b.rows.size()>=4,"Four categories of alerts")
	b.close()
	return account("Two construction methods")

func start_station()->bool:
	await cold()
	configure_quality()
	seed(48211)
	if not await fresh(1):return false
	attach_world()
	if not await build_site() or not await deploy_core():return false
	for k:String in Plans.COST.spine:
		var n:int=Plans.COST.spine[k]
		if not verify(w.net.deposit(uid,k,n)==n,"Stage passenger freight   "+k):return false
	order().back.fill=true
	if not await board():return false
	return await first_lifts()

func exercise()->void:
	if await start_station():print("First span is live")
	finish()
