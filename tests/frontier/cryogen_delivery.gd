extends "res://tests/frontier/settler.gd"
## Supply an untouched preflight save with loading in progress, liquid
## waiting at a cold plant and the two tanks holding only their own gas.
func fill()->bool:
	var id:=0
	for site:int in w.port.manifests:
		if w.port.manifests[site].loading:id=site
	if not verify(id!=0 and not w.unlimited,"Paid shipment mid-transfer"):return false
	var m:Dictionary=w.port.manifests[id]
	var inventory:={}
	var weights:={}
	for liquid in w.net.VAPOUR:
		var gas:String=w.net.VAPOUR[liquid]
		var missing:int=w.port.PARTS[liquid]-m.stock.get(liquid,0)
		if not verify(missing>0,"Missing "+liquid):return false
		for pipe in w.net.links.values():
			if pipe.kind!="pipe" or pipe.filter!=liquid:continue
			var tank:Dictionary=w.net.machines[pipe.b]
			if tank.kind!="tank" or tank.stock.get(gas,0)<1:continue
			if not verify(w.net.machines[pipe.a].kind=="cold","Physical supply line"):return false
			inventory[gas]=tank.id
			weights[gas]=tank.stock[gas]
	print("INBOUND ",m.stock,"   vapour ",weights)
	if not verify(inventory.size()==2,"Both phases identified"):return false
	for i in 60:
		if w.port.loaded(id):break
		await wait(30)
	if not verify(w.port.loaded(id) and m.stock==w.port.PARTS and m.stock==m.paid,"All costs paid exactly once"):return false
	print("LOADED ",m.stock,"  hold ",w.port._launch_hold(id))
	for gas in inventory:
		var s:Dictionary=w.net.machines[inventory[gas]].stock
		if not verify(s.get(gas,0)>=weights[gas],"No drain or loss of "+gas):return false
	await tap(KEY_TAB)
	if not await pick("port"):return false
	await capture("01-loaded")
	await close_pages()
	if not await reload():return false
	return verify(w.port.loaded(id) and w.port.manifests[id].paid==w.port.PARTS,"Loaded and paid after restore")

func exercise()->void:
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	await fill()
	finish()
