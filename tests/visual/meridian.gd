extends "res://tests/visual/roadboard.gd"
## The cold trap and landing bench compete for a single transmitter.
## Use the live console and controller to call up a pass, change shares,
## break the circuit, then acquire again and inspect the stored energy.
const Receiver:=preload("res://scripts/structures/receiver.gd")
const Meridian:=preload("res://scripts/sim/meridian.gd")
var sink:=0
var remote:=0
var twin:=0


func observe() -> void:
	var y=game.yard
	var u:Dictionary=y.units[remote]
	var collector:Receiver=game.camp.rigs[remote]
	await eye(0.,-5.23,Vector3(0.,1.45,0.))
	await tick(448)
	frame(remote,Vector3(-8.5,3.,-10.),Vector3(0,3.36,0),"waiting")
	check(game.target==remote,"Target the rotating station from its console")
	tap(KEY_E)
	await tick(6)
	check(game.panel==game.terminal,"Open receiver")
	if failed:return
	capture("rise")
	if not await select_row("pass"):return
	check(game.shift.until_pass==remote,"Advance until acquisition")
	var start:float=y.time
	while game.shift.remaining>0. and y.time-start<780.:await tick(3)
	print("Power at ",y.time," ",u.flow," in shadow  ",game.shift.reason)
	await tick(9)
	capture("lock")
	check(y.time<120. and u.flow>0.,"Wait interrupted on acquisition")
	if failed:return
	for _i in 275:
		if y.time>=119.:break
		await tick(12)
	check(y.units[sink].energy>.02 and u.channels==2,"A real charge in shadow")
	check(collector._state==Receiver.ACTIVE,"Mechanical lock")
	var actual:=collector.socket("Sightline")-collector.socket("HeadCentre")
	var aim:=Meridian.from_head(u.position,y.time)
	check(actual.normalized().dot(aim.normalized())>.998,"Aim on spacecraft")
	capture("relay")
	if not await select_row("beam"):return
	check(u.priority_beam and u.flow>=15.99 and y.units[twin].flow<10.,"Relay share")
	capture("priority")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(6)
	capture("reserve")
	check(not game.terminal._scope.visible_link,"Telescope sleeps in other panels")
	if not await select_row("switch"):return
	check(u.flow==0. and y.units[twin].flow==16.,"Other outpost takes the link")
	if not await select_row("switch"):return
	check(u.flow==0. and u.acquire>0.,"Retarget after isolation")
	pad(JOY_BUTTON_B)
	await tick(505)
	check(u.flow>=15.99,"Resume at assigned priority")
	frame(remote,Vector3(9.2,7.6,9.),Vector3(0,3.68,0),"tracking")
	frame(remote,Vector3(3.7,2.,-6.4),Vector3(.05,1.68,0),"receiver_panel",41.)
	await tick(3000)
	check(u.flow==0. and y.units[sink].energy>.041,"End of pass leaves usable reserve")
	frame(remote,Vector3(-8.5,3.,-10.),Vector3(0,3.36,0),"set")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	base=game.field.ground(Vector2(-578.,-702.))
	remote=place("receiver",0.,0.)
	sink=place("battery",-7.,0.)
	twin=game.yard.construct("receiver",Vector3(29.,0.,-14.),0.)
	check(twin>0,"Second optical head")
	check(game.yard.wire(remote,sink)>0,"Bank connected")
	if not failed:await observe()
	print("Meridian through the guide camera. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
