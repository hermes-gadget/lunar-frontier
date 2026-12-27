extends "res://tests/frontier/interface.gd"
## Use an isolated save from an expedition with two or more distinct miners.
## Search by machine, then by the desired downstream material.

func locate()->bool:
	await tap(KEY_TAB)
	if not await pick("sites"):return false
	await type_query("miner")
	var names:={}
	var last:=0
	for row in w.book.rows:
		var id:=int(row.id)
		if id not in w.net.machines or w.net.machines[id].kind!="digger":continue
		var machine:Dictionary=w.net.machines[id]
		var name:String=w.item(machine.ore)
		if not verify(row.note.contains(name) and row.description.contains("%.1f s"%w.net.cycle_seconds(machine)),"Material and cadence for "+name):return false
		names[name]=id
		last=id
	if not verify(names.size()>=2,"Distinct miners in service"):return false
	await capture("mineral-list")
	await tap(KEY_ESCAPE)
	var mineral:String=w.item(w.net.machines[last].ore)
	await type_query(mineral.split(" ")[0].to_lower())
	for i in w.book.rows.size():
		if w.book.current().id==str(last):break
		await tap(KEY_DOWN)
	if not verify(w.book.current().id==str(last),"Search can locate the miner by material"):return false
	await capture("mineral-detail")
	await pad(JOY_BUTTON_A)
	var label:String=w.works.sites[last].get("label",mineral)
	return verify(w.pilot.pin.get("site")==last and w.pilot.pin.name.contains(label),"Pin retains mineral or custom site name")

func exercise()->void:
	await cold()
	await tap(KEY_ENTER)
	if await settle():
		w=shell.world
		verify(await locate(),"Miner list and navigation")
	finish()
