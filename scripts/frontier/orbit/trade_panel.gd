extends RefCounted
## Station orders can be managed remotely. Installing returned parts
## requires the pilot and the goods to be beside a lunar machine.
const Trade := preload("res://scripts/frontier/orbit/trade.gd")
const Service := preload("res://scripts/frontier/orbit/trade_service.gd")
const BENCH := {"lab":"Laboratory","workshop":"Workshop","farm":"Farm","dock":"Dock"}
const SKY := Color("91dbe7")
const BRASS := Color("ffd083")


static func rows(b) -> void:
	var o = b.w.orbit
	var t: Trade = o.trade
	if not o.online() or b.w.era() < 6:
		b.row("trade/locked","Orbital industry","Deploy Cairn first",
			"Build a laboratory for optics or a workshop for machining.","")
		return
	var ids: Array = o.station.modules.keys()
	ids.sort()
	var idle := {}
	for id: int in ids:
		var kind: String = o.station.modules[id].kind
		if not BENCH.has(kind):continue
		if t.jobs.has(id):
			_running(b,t,id)
		elif not idle.has(kind) or not o.station.online(idle[kind]):
			idle[kind] = id
	for key: String in Trade.LINES:
		var kind: String = Trade.LINES[key].kind
		_offer(b,t,key,idle.get(kind,-1))
	for key: String in Trade.PRODUCTS:
		var benefit: Dictionary = Service.BENEFITS[key]
		var count: int = o.dry().get(key,0)
		var note: String = "Return by Oriole   /   " + benefit.machines
		var body: String = benefit.note + "\n\nReturn one part as freight or luggage. "
		body += "Carry it to the machine on the Moon. Open Service and select Fit part. "
		body += "You can recover it into your pack before moving it to another machine."
		b.row("trade/return/"+key,b.w.item(key),note,body,"","","%d"%count,SKY)


static func _bill(w, r: Dictionary) -> String:
	var cost: Dictionary = r.stock.duplicate()
	var gain: Dictionary = r.goods.duplicate()
	Trade.M.add(cost,r.bulk)
	Trade.M.add(gain,r.fluid)
	var send := "Hand over" if r.kind == "dock" else "Inputs"
	var get_back := "Receive" if r.kind == "dock" else "Output"
	var lines: String = "%s   %s\n%s   %s"%[send,w.goods(cost),get_back,w.goods(gain)]
	return lines + "\n\n" + r.note


static func _offer(b, t: Trade, key: String, id: int) -> void:
	var r: Dictionary = Trade.LINES[key]
	var short := t.shortage(key)
	var offline: bool = id >= 0 and not t.o.station.online(id)
	var ready := id >= 0 and not offline and short.is_empty()
	var note: String = BENCH[r.kind]
	var reason := ""
	if id < 0:reason = "No free " + note.to_lower() + ". Build one or finish a current job."
	else:note += " %02d"%id
	if offline:reason = "Check station services before starting this order."
	if short:reason += ("\n" if reason else "") + "Deliver   " + b.w.goods(short)
	var body := _bill(b.w,r)
	body += "\n\n" + (reason if reason else "Ingredients are taken from delivered cargo.")
	if t.completed.has(key):body += "\nBatches collected   %d"%t.completed[key]
	note += "   /   %.0f s"%r.seconds
	if not ready:note += "   /   " + ("Short" if short else "Offline" if offline else "Busy")
	var start := "Trade" if r.kind == "dock" else "Start"
	var action := "trade/order/%d/%s"%[id,key]
	b.row(action,r.title,note,body,start if ready else "","Repeat" if ready else "",
		"READY" if ready else "",SKY if ready else BRASS)


static func _running(b, t: Trade, id: int) -> void:
	var j: Dictionary = t.jobs[id]
	var r: Dictionary = Trade.LINES[j.key]
	var label := "%s %02d    /    %s"%[BENCH[r.kind],id,r.title]
	var body := _bill(b.w,r) + "\n\n"
	var primary := "Finish once" if j.repeat else "Repeat"
	var aux := ""
	match j.stage:
		"working":
			body += "Cancel to return the paid inputs and lose elapsed time. "
			body += "Turning repeat off lets this batch finish."
			aux = "Cancel"
		"waiting":
			body += "No cargo has been taken for the next batch. Stop to free this module."
			primary = "Stop"
		"ready":
			body += "Finished goods are held here until the entire batch fits, "
			body += "including space promised to inbound flights."
	b.row("trade/live/%d/%s"%[id,j.key],label,t.status(id),body,primary,aux,
		"REPEAT" if j.repeat else "ONCE",BRASS if j.stage == "ready" else SKY)


static func act(b, key: String, alt: bool) -> String:
	var parts := key.split("/")
	if parts.size() != 4 or parts[0] != "trade" or not parts[2].is_valid_int():return ""
	var t: Trade = b.w.orbit.trade
	var id := int(parts[2])
	if parts[1] == "order":return t.start(id,parts[3],alt)
	if parts[1] != "live":return ""
	if not t.jobs.has(id) or t.jobs[id].key != parts[3]:return "That order has finished."
	if alt:return t.cancel(id)
	return t.set_repeat(id,not t.jobs[id].repeat)


static func fitting(b, m: Dictionary) -> void:
	if b.w.era() < 6 or not Service.SOCKET.has(m.kind):return
	var key: String = Service.SOCKET[m.kind]
	var fit := m.has("orbit_fit")
	var trial := m.duplicate()
	trial.orbit_fit = key
	var label: String = b.w.item(key)
	var note := "Orbital service   /   %d in pack"%b.w.pilot.cargo.get(key,0)
	var text: String = Service.BENEFITS[key].note
	if m.recipe:
		var cycle: float = b.w.net.cycle_seconds(trial)
		var draw: float = b.w.net.process_kw(trial)
		text += "\n\nWith part   %.2f s per cycle   /   %.2f kW"%[cycle,draw]
	text += "\n\nBring one part back from Cairn. Stand beside the machine to change it. "
	text += "Recover it into your pack before dismantling."
	b.row("orbit_fit",label,note,text,"Recover" if fit else "Fit part","",
		"FITTED" if fit else "",SKY)


static func fit(b, id: int) -> void:
	var remove: bool = b.w.net.machines.get(id,{}).has("orbit_fit")
	var message := Service.recover(b.w,id) if remove else Service.install(b.w,id)
	if not message:
		b.power.invalidate()
		b.rebuild()
		message = "Service part recovered" if remove else "Service part fitted"
	b.tip(message)
