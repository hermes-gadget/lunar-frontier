extends "res://tests/frontier/research_wing.gd"
## A first optional investigation alongside the Connected Settlements order.
## Work at the original cabin bench and keep a second mast at home.

func investigation()->bool:
	if not verify(w.career.crew==2 and w.career.room_here(w,"lab"),"Start beside the commissioned analysis bench"):return false
	if not await rest("1"):return false
	await tap(KEY_TAB)
	if not await pick("research") or not await pick("tech/geology"):return false
	if not verify(w.book.page=="plan" and not w.book.has_amount(),"One technology, one bill"):return false
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.checklist.get("tech")=="geology" and not w.career.has("geology"),"Track a branch without buying it"):return false
	if not verify(w.works.target_items(w.pilot.checklist)=={"glass":3,"wire":2},"Geology optics bill"):return false
	await capture("171-optics")
	await close_pages()
	var home_pos:Vector3=w.works.sites[home].pos
	if not await walk(home_pos,.42,false):return false
	if not await exit_hearth():return false
	await capture("172-prospect")
	if not await harvest("ore",2) or not await craft("wire",2):return false
	if not await harvest("silica",4) or not await craft("glass",2):return false
	return await install_optics()

func install_optics()->bool:
	if not await walk(surface(w.hab.entry(home)+Vector3(11,0,7)),.8):return false
	if not await enter_home(true):return false
	if not verify(w.career.room_here(w,"workbench"),"Cabin workbench within reach"):return false
	await tap(KEY_TAB)
	if not await pick("research") or not await pick("tech/geology"):return false
	if not verify(w.career.has("geology") and w.pilot.checklist.is_empty(),"Optics installed, list dismissed"):return false
	if not verify(w.pilot.cargo.get("wire")==4 and w.pilot.cargo.get("glass")==1,"Pay for one set of optics"):return false
	await capture("173-optics-fitted")
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.cargo.get("wire")==4 and w.pilot.cargo.get("glass")==1,"Installed optics cannot charge twice"):return false
	await close_pages()
	if not await reload():return false
	return verify(w.career.has("geology") and w.pilot.checklist.is_empty(),"Geology retained")

func exercise():
	if not await join_campaign():finish();return
	rig()
	if "--install" in OS.get_cmdline_user_args():await close_leg(await install_optics())
	else:await close_leg(await investigation())
