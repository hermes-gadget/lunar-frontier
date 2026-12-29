extends "res://tests/frontier/first_light.gd"
## Transaction binding for the field fabricator (plan §4 T1/T2, §5 code entry
## points). A drawn "Current batch" control must never become a paid run when
## the batch completes between the draw and the activation.
var w:Node

func stop()->void:
	finish()

func exercise():
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	w.survival.select_project("hearth")
	await wait(20)
	w.pilot.cargo.ore=7
	await tap(KEY_C)
	await wait(8)
	var b=w.book
	if not verify(b.visible and b.page=="craft","Opened the fabricator"):
		finish();return
	if not verify(b.current().id=="field_frame","Structural frame is the first basic recipe"):
		finish();return
	if not verify(b.current().verb=="Fabricate","Idle row offers Fabricate"):
		finish();return
	# Seven iron against the four-frame Hearth job quotes three runs, not one.
	if not verify(b.quantity()==3,"Useful quantity defaults to three runs"):
		finish();return
	b.adjust(-2)
	if not verify(b.quantity()==1,"A deliberate step down selects one run"):
		finish();return
	await wait(4)
	await tap(KEY_ENTER)
	await wait(6)
	if not verify(w.ops.forge.get("key","")=="field_frame" and w.ops.forge.get("total",0)==1,"Enter started one run at the drawn quote"):
		finish();return
	if not verify(w.pilot.cargo.ore==5,"Two iron paid once"):
		finish();return
	await wait(46)
	if not verify(b.current().verb=="Current batch","Running row reads Current batch"):
		finish();return
	if not verify(b.current().note.begins_with("In production"),"Paid row reports production, not a shortage"):
		finish();return
	var drawn:Array=b.rows.duplicate(true)
	# Let the batch complete while the player still holds the drawn frame.
	await wait(600)
	if not verify(w.ops.forge.is_empty() and w.pilot.cargo.get("frame",0)==1,"Batch completed once"):
		finish();return
	b.rows=drawn
	b.selected=0
	if not verify(b.current().id=="field_frame" and b.current().verb=="Current batch","Stale frame still reads as the batch view"):
		finish();return
	b.accept("")
	await wait(4)
	if not verify(w.ops.forge.is_empty() and w.pilot.cargo.ore==5 and w.pilot.cargo.get("frame",0)==1,"Old View batch buys nothing"):
		finish();return
	# A double-click carry-through lands on the same drawn control.
	b.rows=drawn
	b.selected=0
	b._double_click=true
	b.accept("row/field_frame")
	b._double_click=false
	await wait(4)
	if not verify(w.ops.forge.is_empty() and w.pilot.cargo.ore==5,"Double-click spillover buys nothing"):
		finish();return
	# A fresh, deliberate activation on the rebuilt quote does pay once.
	b.rebuild(false)
	for i in b.rows.size():
		if b.rows[i].id=="field_frame":
			b.choose(i)
			break
	if not verify(b.current().verb=="Fabricate","Rebuilt row offers Fabricate again"):
		finish();return
	# The rebuilt quote re-quotes the useful quantity for the remaining need.
	if not verify(b.quantity()==2,"Re-selected quote offers the two affordable runs"):
		finish();return
	while b.quantity()>1:b.adjust(-1)
	b.accept("")
	await wait(6)
	if not verify(w.ops.forge.get("key","")=="field_frame" and w.ops.forge.get("total",0)==1,"Fresh activation buys exactly one run"):
		finish();return
	if not verify(w.pilot.cargo.ore==3,"Fresh run paid two iron"):
		finish();return
	# Switching tabs while busy still reaches the Current batch view.
	b.change_tab(2)
	await wait(4)
	if not verify(b.tab==2,"Emergency tab"):
		finish();return
	b.accept("")
	await wait(6)
	if not verify(b.tab==3 and b.current().id=="batch","Busy activation from another tab opens the batch, never pays"):
		finish();return
	if not verify(w.pilot.cargo.ore==3 and w.ops.forge.get("total",0)==1,"No second purchase from another tab"):
		finish();return
	# Confirm on the batch view returns to the recipes; it never cancels.
	if not verify(b.current().verb=="Return to recipes","Batch offers Return to recipes by default"):
		finish();return
	b.accept("")
	await wait(6)
	if not verify(b.tab==0 and not w.ops.forge.is_empty() and w.ops.forge.get("total",0)==1,"Confirm on Batch returns without cancelling"):
		finish();return
	b.change_tab(3)
	await wait(4)
	if not verify(b.tab==3,"Back on the batch tab"):
		finish();return
	b.accept("aux")
	await wait(6)
	if not verify(w.ops.forge.is_empty() and w.pilot.cargo.get("frame",0)==1,"Cancelled only by the deliberate action"):
		finish();return
	# A finished batch leaves a receipt: Confirm reviews it and never spends.
	b.change_tab(-b.tab)
	w.pilot.cargo.ore=6
	b.rebuild(false)
	w.ops.craft("field_frame",3)
	w.ops.step(1000.)
	b.rebuild(false)
	if not verify(w.ops.receipt.get("key","")=="field_frame" and w.pilot.cargo.get("frame",0)==4,"Receipt parked after three frames"):
		finish();return
	var ore_before:int=w.pilot.cargo.get("ore",0)
	b.accept("")
	await wait(8)
	if not verify(w.ops.receipt.is_empty() and w.pilot.cargo.get("ore",0)==ore_before and w.pilot.cargo.get("frame",0)==4,"Confirm on a receipt reviews without spending"):
		finish();return
	if not verify(b.page=="craft","Four frames alone cannot place Hearth"):finish();return
	# Last missing pair of seals completes the whole bill.
	w.pilot.cargo=w.works.cards.hearth.cost.duplicate()
	w.pilot.cargo.seal=2
	w.pilot.cargo.basalt=1
	w.pilot.cargo.silica=1
	w.ops.craft("field_seal",1)
	w.ops.step(1000.)
	b.rebuild(false)
	b.accept("")
	await wait(8)
	if not verify(b.page=="build","Complete Hearth returns to Build"):
		finish();return
	# A shortage row binds Confirm to its drawn Scan action, never to a purchase.
	w.pilot.cargo={"frame":4}
	b.open("craft",{})
	await wait(6)
	if not verify(b.current().id=="field_plate" and b.current().details.get("short",false),"Shortage row is marked short"):
		finish();return
	var ore_before_scan:int=w.pilot.cargo.get("ore",0)
	b.accept("")
	await wait(6)
	if not verify(w.pilot.preferred=="ore" and not b.visible and w.ops.forge.is_empty() and w.pilot.cargo.get("ore",0)==ore_before_scan,"Confirm on a shortage scans, never buys"):
		finish();return
	# Batch tab: the receipt is a real row, persists, and Confirm reaches its destination.
	w.pilot.cargo={"ore":6}
	b.open("craft",{})
	await wait(4)
	w.ops.craft("field_frame",2)
	w.ops.step(1000.)
	b.change_tab(3)
	b.rebuild(false)
	if not verify(b.tab==3 and b.current().id=="receipt" and b.current().verb=="Return to recipes","Batch tab keeps the finished receipt as a row"):
		finish();return
	var ore_b:int=w.pilot.cargo.get("ore",0)
	b.accept("")
	await wait(8)
	if not verify(w.ops.receipt.is_empty() and b.page=="craft" and b.tab==0 and w.pilot.cargo.get("ore",0)==ore_b and w.ops.forge.is_empty(),"Confirm on the batch receipt returns to recipes without spending"):
		finish();return
	finish()
