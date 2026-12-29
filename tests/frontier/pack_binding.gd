extends "res://tests/frontier/field_run.gd"
## Rebind the pack using only the gamepad and exercise both field contexts.
## The saved physical map has one entry per button, including shared ones.

func exercise():
	await cold()
	var settings=shell.settings
	var ctl=shell.controls
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(settings.visible,"Settings from fresh title"):
		finish()
		return
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	verify(settings.section==5 and settings.bind_pad,"Controller bindings")
	for i in settings.rows.find("inventory"):await pad(JOY_BUTTON_DPAD_DOWN)
	verify(settings.rows[settings.selected]=="inventory" and ctl.pad_name("inventory")=="D-Right","Default shared control")
	await capture("01-field-button")
	await pad(JOY_BUTTON_A)
	verify(settings.modal=="bind" and settings.bound_to=="right","Remap through the inventory row")
	await capture("02-shared")
	await pad(JOY_BUTTON_RIGHT_STICK)
	verify(ctl.buttons.light==JOY_BUTTON_DPAD_RIGHT and ctl.buttons.right==JOY_BUTTON_RIGHT_STICK,"Lamp swaps with shared button")
	verify(ctl.pad_name("inventory")=="RS click" and ctl.pad_name("right")==ctl.pad_name("inventory"),"Both labels agree")
	verify(ctl.keys.inventory==KEY_I and ctl.keys.right==KEY_R,"Keep separate keyboard bindings")
	var saved:Dictionary=shell.options._read_bindings(shell.options.pad,true)
	verify(saved.right==JOY_BUTTON_RIGHT_STICK and saved.inventory<0 and saved.light==JOY_BUTTON_DPAD_RIGHT,"One owner in the saved map")
	await capture("03-swapped")
	await pad(JOY_BUTTON_X)
	if not verify(shell.menu.visible and not settings.visible,"Apply returns to home"):
		finish()
		return
	await pad(JOY_BUTTON_DPAD_UP)
	if not await fresh():
		finish()
		return
	w=shell.world
	var old:bool=w.pilot.lamp
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(w.pilot.lamp!=old and not w.book.visible,"Former pack button runs the lamp alone")
	await pad(JOY_BUTTON_RIGHT_STICK)
	verify(w.book.visible and w.book.page=="inventory","New pack button works while walking")
	await capture("04-pack")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_Y)
	verify(w.book.current().get("id")=="oxy_station","Build opens at the suggested project")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	verify(w.work.kind=="hearth","Project a home")
	var turn:int=w.work.yaw
	await pad(JOY_BUTTON_RIGHT_STICK)
	verify(w.work.yaw==posmod(turn+1,4) and not w.book.visible,"Turn once without opening inventory")
	await capture("05-rotation")
	await tap(KEY_ESCAPE)
	await tap(KEY_I)
	verify(w.book.visible and w.book.page=="inventory","Keyboard remains independent")
	finish()
