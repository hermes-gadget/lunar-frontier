extends "res://tests/frontier/settler.gd"
## Replay with the independent pilot's original Water and Air handover as
## quick.lfc in a disposable LF_PROFILE. No edits to line, cargo or clock.

func obstructions(line:Dictionary)->Array:
	var hit:=[]
	for m in w.net.machines.values():
		var bounds:AABB=w.works.box(w.works.sites[m.id]).grow(-.03 if m.id in [line.a,line.b] else .22)
		for j in range(1,line.path.size()):
			if bounds.intersects_segment(line.path[j-1],line.path[j])!=null:
				hit.append(m.id)
				break
	return hit

func repair()->bool:
	if not verify(w.net.links.has(42),"Water and Air handover save"):return false
	var yaw:float=w.actor.yaw
	var pitch:float=w.actor.pitch
	var line:Dictionary=w.net.links[42]
	var before:int=w.works.available(w.actor.position).get("tube",0)
	var quote:Dictionary=w.works.route_quote(42)
	if not verify(quote.error=="","Quote bypass · "+quote.error):return false
	print("BYPASS ",line.length," → ",quote.line.length," · ",quote.line.path," debit ",quote.ticket.paid)
	if not verify(obstructions(line)==[14,26],"Original pipe cuts through the depot and battery"):return false
	await capture("01-obstructed")
	if not await inspect_station(37):return false
	await tap(KEY_E)
	if not verify(await pick("line/42") and await pick("reroute"),"Review oxygen pipe route"):return false
	if not verify(obstructions(line)==[14,26],"No debit or movement on review"):return false
	await capture("02-proposal")
	await tap(KEY_ENTER)
	if not verify(obstructions(line).is_empty(),"Entire pipe clears plant"):return false
	if not verify(line.path==quote.line.path and line.length>22.16,"The bill matches the longer route"):return false
	if not verify(w.works.bills[42]==line.cost and w.works.available(w.actor.position).get("tube",0)==before-quote.ticket.paid.get("tube",0),"Net stock used for retrofit"):return false
	await close_pages()
	await look(yaw,pitch)
	await wait(16)
	await capture("03-clear")
	if not await reload():return false
	if not verify(line.path==w.net.links[42].path and not w.works.route_quote(42).changed,"Bypass stable after reload"):return false
	await capture("04-restored")
	return true

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	verify(await repair(),"Refit a working plant through station controls")
	finish()
