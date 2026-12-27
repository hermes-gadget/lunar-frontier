extends "res://tests/frontier/settler.gd"
## Opening changes of heading from the pilot's third manual save.
## Keep the wheel inputs the same so a change to the brake can be measured.
const PULL_OUT:=[
	"SHIFT +S +A #383 -S -A +W #159 +D #302 -D #326",
	"-W +S #181 -S +W #133 +A #45 -A #1431",
	"-W SHIFT +S #295 -S +W #159 +D #53 -D #328 SHIFT #1070",
	"SHIFT #364 +A #65 -A #584",
	"+A #30 -A SHIFT #1371",
	"+A #39 -A #1660",
	"SHIFT #282 SHIFT #1458",
	"SHIFT #143 +D #109 -D #413 SHIFT #1371",
	"+D #67 -D #1378",
	"SHIFT #282 SHIFT #1265"]
var stop_count:=0
var stopped:=false
var worst:=0.

func play(line:String):
	var r=w.freight.rover
	for token in line.split(" "):
		if token.begins_with("#"):
			for frame in int(token.substr(1)):
				await physics_frame
				worst=maxf(worst,absf(rad_to_deg(r.roll_angle())))
				if r.obstacle_stop and not stopped:
					var heading:Vector3=-r.global_basis.z.slide(Vector3.UP).normalized()
					var contact:Vector3=w.geo.driving_hazard(r.position,heading,r.speed_mps,0.)
					print("HOLD ",r.position.snapped(Vector3.ONE*.1)," ",contact," speed %.2f   roll %.1f"%[r.speed_mps,rad_to_deg(r.roll_angle())])
					stop_count+=1
				stopped=r.obstacle_stop
		elif token=="SHIFT":await tap(KEY_SHIFT)
		else:key(OS.find_keycode_from_string(token.substr(1)),token.begins_with("+"))
	await wait(2)
	print("TRACK ",r.position.snapped(Vector3.ONE*.1),"  low ",r.low_range,"  %.2f m/s   peak %.1f°"%[r.speed_mps,worst])

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	var r=w.freight.rover
	print("EVA ",w.actor.position," rover ",r.position," yaw ",r.rotation_degrees.y)
	await wait(18)
	await tap(KEY_E)
	await tap(KEY_ENTER)
	await wait(49)
	if not verify(w.freight.driving,"Board from the gate"):finish();return
	var start:Vector3=r.position
	await capture("00-depart")
	for i in PULL_OUT.size():
		await play(PULL_OUT[i])
		if r.obstacle_stop or i==PULL_OUT.size()-1:await capture("stop-%02d"%i)
	key(KEY_W,false)
	verify(worst<40.,"Keep rollover margin through the bank")
	verify(stop_count<=3 and r.position.distance_to(start)>700.,"Crawl past low shoulders without constant holds")
	print("DRIVE   ",stop_count," stops   ",worst,"°   ",r.position.distance_to(start)," m")
	finish()
