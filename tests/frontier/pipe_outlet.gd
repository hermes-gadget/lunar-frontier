extends "res://tests/frontier/underpass.gd"
## Restore the Frost Basin pilot's 3,015 s save on a slope at the outlet.
## In that spot the pipe touches the top edge of the helmet with the
## engineer still planted on the slope. Jolt sees ceiling and ground.
func crossing()->bool:
	var a=w.actor
	await wait(30)
	if not verify(w.world_seed==798855 and a.position.distance_to(Vector3(3916.82,-94.98,-3149.27))<.35,"Frost Basin outlet"):return false
	var start:Vector3=a.position
	await motion(JOY_AXIS_LEFT_Y,-1.)
	await wait(48)
	verify(a.is_on_floor() and a.is_on_ceiling() and not a.is_on_wall(),"Stand in contact with ground and overhead pipe")
	verify(start.distance_to(a.position)<.3 and a.pipe_contact>0.,"Explain the overhead obstruction in the direction of travel")
	await capture("01-headroom")
	await pad(JOY_BUTTON_A)
	await wait(42)
	verify(start.distance_to(a.position)<.4 and a.pipe_contact>0.,"Jump does not bypass the pipe or lose the hint")
	await motion(JOY_AXIS_TRIGGER_LEFT,1.)
	await wait(33)
	verify(a.crouched and a.pipe_contact<=0.,"Lower the helmet without a stale reminder")
	await capture("02-under")
	await wait(88)
	await motion(JOY_AXIS_LEFT_Y,0.)
	await motion(JOY_AXIS_TRIGGER_LEFT,0.)
	await wait(31)
	print("OUTLET  ",start," to ",a.position,"   ",start.distance_to(a.position)," m")
	await capture("03-beyond")
	return verify(not a.crouched and a.pipe_contact<=0. and start.distance_to(a.position)>2.1,"Stand beyond the outlet")
