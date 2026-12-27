extends "res://tests/frontier/field_drawings.gd"
## Optional replay of the independent pilot's Frost Basin Manual 06
## (1,110 s). Use a disposable copy as quick.lfc. No stock grants.
const LINE:=25
const END:=22

func select_cost()->bool:
	if not await target(END):return false
	await pad(JOY_BUTTON_X)
	if not verify(w.book.visible and w.book.subject()==END,"Inspect the precision cell"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _row("line/"+str(LINE)):return false
	await pad(JOY_BUTTON_A)
	if not await _row("upgrade"):return false
	return verify(w.book.current().verb=="Review tiers" and w.book.current().details.offer.cost=={"wire":1},"Upgrade discloses incremental wire")

func compare()->bool:
	if not await select_cost():return false
	var b=w.book
	var ledger:Dictionary=w.works.bills[LINE].duplicate()
	await _sheet("10-cost")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="capacity" and b.current().verb=="Plan parts","Short wire leads to the bill"):return false
	await _sheet("11-missing")
	if not await click("aux"):return false
	if not verify(b.page=="sources" and b.context.item=="wire" and b.rows.size()>=2,"Find stored wire without spending"):return false
	await capture("11-stores")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(b.current().verb=="See unlock","Locked tier shows its unlock"):return false
	await _sheet("12-locked")
	for i in 2:await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(b.current().details.offer.cost.size()==4,"Full-price list to tier five"):return false
	await _sheet("12-max")
	for i in 2:await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="orders" and b.tab==2 and b.current().id=="4","Show Connected Settlements in the programme"):return false
	await capture("13-research")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="plan" and b.current().details.goals=={"wire":1} and not b.has_amount(),"A single tier in the parts planner"):return false
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await capture("14-tracked")
	if not verify(w.net.links[LINE].tier==1 and w.works.bills[LINE]==ledger and not w.pilot.cargo.has("wire"),"Review and track without spending"):return false
	await close_pages()
	if not await reload():return false
	return verify(w.pilot.checklist.get("link_tier")==LINE and w.works.target_items(w.pilot.checklist)=={"wire":1},"Keep the purchase plan over a reload")

func purchase()->bool:
	if not await inspect_station(END) or not await pick("cargo") or not await pick("stack/wire"):return false
	if not verify(w.pilot.cargo.get("wire",0)==1,"Collect one real wire from the machine"):return false
	await close_pages()
	if not await select_cost():return false
	await pad(JOY_BUTTON_A)
	if not verify(w.book.current().verb=="Fit for 1 part","Explicitly priced approval"):return false
	await _sheet("15-available")
	if not await click("apply"):return false
	if not verify(w.book.page=="line" and w.net.links[LINE].tier==2 and w.net.links[LINE].limit==30,"Fit only the reviewed tier"):return false
	verify(w.pilot.checklist=={} and w.works.bills[LINE].wire==1 and not w.pilot.cargo.has("wire"),"Charge once and clear tracked upgrade")
	await capture("16-result")
	await close_pages()
	if not await reload():return false
	return verify(w.net.links[LINE].tier==2 and w.works.bills[LINE].wire==1 and w.pilot.checklist.is_empty(),"Paid belt persists across another reload")

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	if not verify(w.world_seed==798855 and w.career.era==2 and LINE in w.net.links,"Pre-upgrade Frost Basin"):finish();return
	w.book.interface_scale=1.25 if OS.get_cmdline_user_args().has("--large") else 1.1
	await wait(60)
	if not await compare() or not await purchase():
		print("COST  ",w.book.page,"  ",w.book.tab,"  ",w.book.current().get("id"),"  ",w.pilot.cargo)
		await capture("failure")
		verify(false,"Complete shortage and purchase")
	finish()
