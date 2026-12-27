extends "res://tests/frontier/recovery_room.gd"
## Review a gallery expedition in the new clinic. Preparation is through
## the field desk and leaves both stock and the colony's machines alone.
const GALLERY:={"truss":1,"motor":1,"controller":1,"plate":4,"wire":8,"silica":2,"cell":3,"cartridge":2}

func highlight(key:String)->bool:
	if not w.book.visible:return false
	for i in w.book.rows.size():
		if w.book.current().id==key:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Select "+key+" on "+w.book.page)

func survey_kit()->bool:
	var before:Dictionary=w.pilot.cargo.duplicate()
	if "--large" in OS.get_cmdline_user_args():w.book.interface_scale=1.25
	await tap(KEY_TAB)
	if not await pick("packing"):return false
	if not verify(w.book.current().id=="empty","No list at the start"):return false
	await pad(JOY_BUTTON_X)
	for key in ["walk","mine","tern","rail"]:
		if not await highlight("example/"+key):return false
		await capture("00-"+key)
		if not verify(not w.book.note_count and w.pilot.cargo==before and w.pilot.packing.is_empty(),"Read "+key+" before adding the kit"):return false
	if not await highlight("example/gallery"):return false
	await capture("01-example")
	if not verify(not w.book.note_count and w.book.current().details.after==45.,"See the new pack weight before accepting"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.book.tab==0 and w.book.current().id=="price","Review the example"):return false
	await capture("02-review")
	if not await highlight("item/cell"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.packing["item/cell"]==5,"Add two cells using quantity"):return false
	await pad(JOY_BUTTON_X)
	if not verify(w.pilot.packing["item/cell"]==3,"Remove two cells without dropping cargo"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.book.quantity()==1 and w.book.tab==1,"Reset amount for a different building"):return false
	await capture("03-buildings")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await capture("04-supplies")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await highlight("example/gallery"):return false
	await capture("04-listed")
	if not verify(w.book.current().verb=="Open list" and w.book.current().details.after==45.,"A full kit does not double its cost"):return false
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="plan" and not w.book.has_amount(),"Detailed plan without a multiplier"):return false
	if not verify(w.works.target_items(w.book.context)==GALLERY and w.pilot.mass(GALLERY)==45.,"Two banks, a borer, spares and breathing gas"):return false
	await capture("05-bill")
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.checklist.get("packing",false) and w.pilot.checklist.get("portable",false),"Pin with field fabrication"):return false
	await close_pages()
	await wait(36)
	await capture("06-tracked")
	if not verify(w.pilot.cargo==before,"No supplies granted or withdrawn"):return false
	if not await reload():return false
	if not verify(w.works.target_items(w.pilot.checklist)==GALLERY,"List and pin restored together"):return false
	await tap(KEY_TAB)
	if not await pick("pinned"):return false
	if not verify(w.book.context.get("portable",false),"Keep fabrication preference"):return false
	await close_pages()
	return true

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await survey_kit())
