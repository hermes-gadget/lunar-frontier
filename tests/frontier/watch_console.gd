extends "res://tests/frontier/field_drawings.gd"
## Operator controls from transfer_order. The save pins the third tanker
## and starts the player outside near the active benches.

func controls()->bool:
	var b=w.book
	await tap(KEY_TAB)
	if not await pick("shift") or not await _row("ready"):return false
	await _sheet("01-order")
	if not verify(b.current().aux=="Grid watch","Guarded order available"):return false
	if not await click("aux"):return false
	if not verify(not b.visible and w.fast and w._tracked_shift and w.daylight.supervision.enabled,"Mouse starts monitored order"):return false
	await tap(KEY_E)
	if not verify(not w.fast,"Stop with Interact"):return false
	await tap(KEY_TAB)
	if not await pick("shift") or not await _row("30"):return false
	await _sheet("02-clock")
	if not await _row("60"):return false
	await _sheet("03-orbit")
	await tap(KEY_X)
	if not verify(w.fast and not w._tracked_shift and w.daylight.supervision.enabled,"Keyboard starts supervised interval"):return false
	await pad(JOY_BUTTON_X)
	return verify(not w.fast and not b.visible,"Stop on controller without opening another menu")

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	w.book.interface_scale=1.25 if "--large" in OS.get_cmdline_user_args() else 1.
	await wait(15)
	if not await controls() and not failures:verify(false,"Reach clock and use controls")
	finish()
