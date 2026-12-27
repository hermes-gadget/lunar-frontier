extends "res://tests/frontier/underpass.gd"
## Frost Basin, 5,730 s, facing the depot with a live inventory.
func _select_stack(item:String)->bool:
	var b=w.book
	for i in b.rows.size():
		if b.current().id=="stack/"+item:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Select "+item)

func less()->bool:
	var b=w.book
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(b.quantity()==99999,"Choose All"):return false
	await motion(JOY_AXIS_TRIGGER_LEFT,1.)
	await wait(3)
	await motion(JOY_AXIS_TRIGGER_LEFT,0.)
	await wait(2)
	print("AMOUNT ",b.quantity(),"    ",b.current().id,"   ",b.current().verb)
	return true

func crossing()->bool:
	await wait(18)
	var b=w.book
	b.interface_scale=1.1
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	print("DEPOT   ",b.page,"   ",b.subject(),"   ",b.current().get("id",""))
	if not verify(b.visible and b.page=="transfer" and b.tab==0,"Reach Take"):return false
	var dest:int=b.subject()
	var held:Dictionary=w.ops.stock(dest)
	if not await _select_stack("basalt"):return false
	var n:int=held.basalt
	var pack:int=w.pilot.cargo.basalt
	if not verify(n>2,"Stacked basalt"):return false
	if not await less():return false
	await capture("01-take")
	if not verify(b.quantity()==n-1,"One less than the selected stack of %d"%n):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.page=="transfer" and b.tab==1,"Store side"):return false
	if not await _select_stack("plate"):return false
	if b.quantity()==99999:await pad(JOY_BUTTON_RIGHT_STICK)
	var carried:int=w.pilot.cargo.plate
	var stored:int=held.get("plate",0)
	if not await less():return false
	await capture("02-store")
	if not verify(b.quantity()==carried-1,"One plate kept"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.cargo.get("plate")==1 and w.ops.stock(dest).get("plate")==stored+carried-1,"Confirm leaves one in the pack"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await _select_stack("plate"):return false
	if b.quantity()==99999:await pad(JOY_BUTTON_RIGHT_STICK)
	if not await less():return false
	var available:int=w.ops.stock(dest).plate
	if not verify(b.quantity()==available-1,"Current depot count after the move"):return false
	await pad(JOY_BUTTON_A)
	await capture("03-left")
	if not verify(w.ops.stock(dest).get("plate")==1 and w.pilot.cargo.get("plate")==available,"Confirm leaves one in depot"):return false
	if not verify(w.pilot.cargo.basalt==pack and held.basalt==n,"Unconfirmed stack untouched"):return false
	await close_pages()
	return await reload()
