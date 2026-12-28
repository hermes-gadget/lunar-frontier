extends "res://tests/frontier/settler.gd"
## The aim prompt at a sample with a pack that has no room for another unit.
## The Mine offer must be replaced by the bound Make room action, and it must
## come back as soon as one unit of room exists.

func exercise():
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	if not await mine("ore",1):return
	if not verify(w._resource.get("item")=="ore","Standing at an iron sample   "+w.prompt):return
	var kg:float=float(w.pilot.items["ore"].kg)
	var capacity:int=int(floor((w.pilot.load_limit-w.pilot.reserved_kg+.0001)/kg))
	w.pilot.cargo={"ore":capacity}
	await wait(8)
	if not verify(w.pilot.room("ore")==0,"Pack holds exactly the limit"):return
	if not verify(w.prompt=="Pack full","A full pack offers no mine   "+w.prompt):return
	if not verify(w.detail==w.controls.hint("inventory")+"   Make room","Offer names the inventory binding   "+w.detail):return
	w.pilot.cargo={"ore":capacity-1}
	await wait(8)
	await wait(8)
	if not verify(w.pilot.room("ore")>=1,"One unit of room freed"):return
	if not verify(w.prompt!="Pack full" and "Mine" in w.prompt,"Mine returns with room   "+w.prompt):return
	if not verify("per unit" in w.detail,"The restored offer states the time per unit   "+w.detail):return
	finish()
