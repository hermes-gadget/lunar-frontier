extends "res://tests/frontier/ice_trail.gd"
## A loaded S6 turning across the slope onto a 3.75 m clast previously
## rolled past 100 degrees despite the default terrain assistance.
const ROCK:=Vector2(-65.202835,-236.27626)

func approach()->bool:
	if not await sign_out():return false
	if not await drive_leg([Vector2(148,55),Vector2(134,65),Vector2(117,60),Vector2(101,31)],5.2):return false
	if not await drive_leg([Vector2(42,-77),Vector2(-7,-149),Vector2(-43,-211)],10.):return false
	var r=w.freight.rover
	var peak:=0.
	var impact:=0.
	var near:=INF
	var stop:=0
	var first:=-1.
	var warned:=false
	for i in 480:
		var position:=Vector2(r.position.x,r.position.z)
		var distance:=position.distance_to(ROCK)
		var delta:=Vector2(-137,-309)-position
		var error:=wrapf(atan2(delta.x,-delta.y)+r.rotation.y+r.angular_velocity.y*.31,-PI,PI)
		_press(KEY_A,error< -deg_to_rad(.65))
		_press(KEY_D,error>deg_to_rad(.65))
		var v:float=r.forward_mps
		var demand:=10. if absf(error)<=.5 else 3.3
		_press(KEY_W,v<demand-.1)
		_press(KEY_SPACE,v>demand+.58)
		peak=maxf(peak,absf(rad_to_deg(r.roll_angle())))
		if r.assist_active and first<0.:first=distance
		if distance<=5.:impact=maxf(impact,r.speed_mps)
		near=minf(near,distance)
		if i%12==0:print("SURVEY %.2f m   %.2f m/s   %.2f limit   bank %.2f   roll %.2f   %d hubs   braking %s"%[distance,r.speed_mps,r.terrain_limit_mps,r.terrain_preview.bank_degrees,rad_to_deg(r.roll_angle()),r.grounded_wheels,r.assist_active])
		if not warned and distance<23.:
			warned=true
			verify(w.visor.road_warning.begins_with("Boulder"),"Approach warning at driving speed")
			await capture("01-approach")
		await wait(4)
		stop=stop+1 if r.speed_mps<.2 else 0
		if stop>50 or r.position.z< -262.:break
	await capture("02-stop")
	verify(r.obstacle_stop and r.speed_mps<.2 and w.visor.road_warning=="Boulder stop","Hold at rest with an explanation")
	release()
	print("IMPACT peak bank %.2f°  range %.2f m  speed %.2f m/s   first brake %.2f m  up %.2f"%[peak,near,impact,first,r.basis.y.y])
	verify(near<8.,"The course still reaches the rock")
	verify(first>14.,"Preview far enough to react")
	verify(impact<4.5,"Enter the impact zone at a crawl")
	if not verify(peak<40. and r.basis.y.y>.8,"Keep the loaded rover upright"):return false
	key(KEY_S,true)
	await wait(165)
	key(KEY_S,false)
	await capture("03-back-away")
	return verify(not r.obstacle_stop and r.forward_mps<-.75 and Vector2(r.position.x,r.position.z).distance_to(ROCK)>near+1.5,"Back clear under driver control")

func exercise():
	if not await join_campaign():finish();return
	rig()
	await close_leg(await approach(),false)
