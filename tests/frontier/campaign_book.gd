extends "res://tests/frontier/operations_ui.gd"
## Read a real spaceport order with controller and pointer. Use an isolated
## campaign profile near a worked site. No orders, parts or flights are added.

func _planner()->bool:
	var b=w.book
	await tap(KEY_B)
	await type_query("launch pad")
	if not verify(b.current().get("id")=="pad","Find the launch pad"):return false
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(b.page=="plan" and b.current().id=="bill","Quote the launch pad from the catalogue"):return false
	await _sample("10-bill")
	if b.note_count>1:
		if not await click("note_next"):return false
		if not verify(b.note_index==1,"Page through the material list"):return false
		await _sample("11-second")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==1 and not b.rows.is_empty(),"Read the launcher parts"):return false
	await _sample("12-component")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="sources","Find a stockist or supplier from a component"):return false
	await _sample("13-locations")
	await pad(JOY_BUTTON_B)
	if not verify(b.tab==1 and b.page=="plan","Keep the selected part"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==2 and not b.rows.is_empty(),"Break down the processes"):return false
	await _sample("14-process")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==3 and not b.rows.is_empty(),"Review station capacity"):return false
	await _sample("15-capacity")
	for i in b.rows.size():
		if b.current().id in ["press","cnc","fab","fabricator"]:break
		await pad(JOY_BUTTON_DPAD_DOWN)
	await _sample("16-work")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==4 and not b.rows.is_empty(),"Review local stores"):return false
	for i in b.rows.size():
		if b.current().details.local.buffers.get(b.current().id,0)>0:break
		await pad(JOY_BUTTON_DPAD_DOWN)
	var item:String=b.current().id
	await _sample("17-stock")
	if not await click("apply"):return false
	if not verify(b.page=="sources" and b.context.item==item,"Inspect the item on site"):return false
	await _sample("18-directions")
	if b.current().id=="carried":
		var count:int=w.pilot.cargo[item]
		await pad(JOY_BUTTON_A)
		if not verify(b.page=="inventory" and b.current().id=="stack/"+item,"Find the matching carried stack"):return false
		await _sample("19-carried")
		await pad(JOY_BUTTON_B)
		if not verify(b.page=="sources" and b.current().id=="carried" and w.pilot.cargo[item]==count,"Looking up carried stock never moves it"):return false
	await pad(JOY_BUTTON_B)
	if not verify(b.page=="plan" and b.tab==4 and b.current().id==item,"Preserve selection across finder"):return false
	await close_pages()
	return true

func _programme()->bool:
	var b=w.book
	var initial:int=w.career.era
	var launches:int=w.port.flights
	await tap(KEY_TAB)
	if not await pick("orders"):return verify(false,"Open the programme")
	await _sample("20-progress")
	if initial==9:
		if not verify(w.career.objective(w)=="Free play" and b.current().id=="orbital","Optional activities after Mars"):return false
		await pad(JOY_BUTTON_A)
		if not verify(b.page=="port","Jump to flight operations"):return false
		await pad(JOY_BUTTON_B)
		if not await _focus_row("surface"):return false
		await pad(JOY_BUTTON_A)
	else:await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==1,"Reach the shipment list"):return false
	await _sample("21-shipment")
	if initial==9 and w.career.deliveries.get("steel",0)>0:
		if not verify(b.current().details.quote.due.steel==20-w.career.deliveries.steel,"Correct partial shipment balance"):return false
	if not await click("era/6"):return false
	if not verify(b.tab==2 and b.current().id=="6","Pick the power era on the campaign strip"):return false
	await _sample("22-independence")
	if not await click("era/9"):return false
	if not verify(b.current().id=="9" and b.current().readout==("OPEN" if initial==9 else "LOCKED"),"Only open Free play on departure"):return false
	await _sample("22-postflight")
	if not await click("era/0"):return false
	if not verify(b.current().id=="0","First era on the strip"):return false
	await _sample("23-breath")
	if b.note_count>1:
		if not await click("note_next"):return false
		if not verify(b.note_index==1,"Page the unlocked designs"):return false
		await _sample("24-unlocks")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _focus_row("2"):return false
	await _sample("25-receipt")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _focus_row("quarters"):return false
	await _sample("26-room")
	await close_pages()
	await tap(KEY_TAB)
	if not await pick("port"):return verify(false,"Open the launch manifest")
	await _sample("27-apron")
	if not await _focus_row("launch"):return false
	await _sample("28-cleared")
	if b.current().details.get("held",false):
		if not verify(b.current().verb=="Check hold","Do not advertise a held launch"):return false
		await pad(JOY_BUTTON_A)
		if not verify(b.visible and not w.port.in_flight(),"Readiness check never launches"):return false
		if not verify(b.page=="port" and b.context.get("checklist",false) and b.current().readout=="HOLD","Open the first blocking check"):return false
		await _sample("28-hold")
		if b.current().id=="service/pad0":
			var uid:int=b.subject()
			await pad(JOY_BUTTON_A)
			if not verify(b.page=="station" and b.subject()==uid and b.current().id=="toggle","Inspect the held pad breaker"):return false
			await _sample("28-service")
			await pad(JOY_BUTTON_B)
		if not await click("inspection/stock_oxygen_liquid"):return false
		if not verify(b.current().id=="stock_oxygen_liquid","Select oxygen from the checks strip"):return false
		await _sample("28-oxygen")
		await pad(JOY_BUTTON_A)
		if not verify(b.page=="sources" and b.context.item=="oxygen_liquid","Find the missing fluid"):return false
		await _sample("28-supply")
		if b.current().id=="empty":
			await pad(JOY_BUTTON_A)
			if not verify(b.page=="catalog" and b.context.output=="oxygen_liquid" and b.current().id in w.net.recipes,"Read the liquid oxygen process when the tanks are empty"):return false
			await _sample("28-method")
			await pad(JOY_BUTTON_B)
		await pad(JOY_BUTTON_B)
		if not verify(b.current().id=="stock_oxygen_liquid","Return to the selected item"):return false
		await pad(JOY_BUTTON_B)
		if not verify(b.page=="port" and b.current().id=="launch","Return to the launch control"):return false
	else:
		if not verify(b.current().verb=="Launch","Clear to launch"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _sample("29-log")
	if not verify(b.current().id=="replay_%d"%launches,"Latest Harrier flight first"):return false
	if not verify(initial==w.career.era and launches==w.port.flights,"Read the flight ledger without replay or launch"):return false
	await close_pages()
	return true

func _finder()->bool:
	var b=w.book
	await tap(KEY_TAB)
	if not await pick("locator"):return verify(false,"Open the stock finder")
	if not verify(b.rows.size()>0 and b.current().details.has("nearest"),"Regional loose stock"):return false
	await _sample("30-region")
	var item:String=b.current().id
	var expected:int=b.current().details.nearest
	if not await click("apply"):return false
	if not verify(b.page=="sources" and b.current().details.site==expected,"Nearest first"):return false
	await _sample("31-receiver")
	var held:int=w.pilot.cargo.get(item,0)
	if b.current().verb=="Open cargo":await pad(JOY_BUTTON_X)
	else:await pad(JOY_BUTTON_A)
	if not verify(not b.visible and w.pilot.cargo.get(item,0)==held and w.pilot.pin.get("site",w.pilot.pin.get("id",0))==expected,"A marker does not collect stock"):return false
	await capture("32-pin")
	return true

func exercise():
	if not images or not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		quit(2)
		return
	await cold()
	if not verify(shell.menu.latest!="","Copy an existing chapter"):finish();return
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	await wait(90)
	if not verify(w.era()>=7 and not w.sandbox,"Spaceport campaign"):finish();return
	if not "--planner" in OS.get_cmdline_user_args() and not await _programme():finish();return
	if not "--programme" in OS.get_cmdline_user_args() and await _planner():await _finder()
	finish()
