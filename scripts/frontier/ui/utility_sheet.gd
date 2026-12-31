extends RefCounted
## Mounted switchgear. Readings remain visible from the clipboard, but
## touching the isolator and selecting a beam both need a site visit.
const Plant:=preload("res://scripts/frontier/industry/utilities.gd")

static func show(b,m:Dictionary)->void:
	if m.kind not in Plant.KINDS:return
	var w=b.w
	var how:String=w.net.cards[m.kind].description
	var read:=Plant.status(m)
	if m.kind=="substation":
		how+="\n\nA limit applies to each cable separately. Opening this breaker separates all its feeders. A second path remains live if it has its own source."
	elif m.kind=="beam_dish":
		how+="\n\nLocal loads and reserve charging come first. %.2f kWh sent   ·   %.2f kWh lost."%[m.get("sent_kj",0.)/3600.,m.get("network_loss_kj",0.)/3600.]
	elif m.kind=="district_heat":
		how+="\n\n%.0f kJ delivered to rooms. %.0f kJ lost in storage, distribution and the return cooler. "%[m.get("heating_kj",0.),m.get("heat_leak_kj",0.)+m.get("rejected_kj",0.)]
		how+="  Supply %03d"%m.heated if m.get("heated",0) else "Connect a warm-water pipe and a home on this circuit."
	elif m.kind=="rectenna":
		how+="\n\n%.1f kJ received   /   %.1f kJ dispatched. The local buffer holds %.0f kJ."%[m.get("received_kj",0.),m.get("supplied_kj",0.),Plant.BUFFER]
		for dish in w.net.grid.utility.beams:
			if dish.get("target",0)==m.id:how+="\nDish %03d    %.2f kW incident"%[dish.id,dish.get("out_kw",0.)-dish.get("loss_kw",0.)]
	if m.kind in ["substation","beam_dish"]:
		b.row("utility/limit","Feeder limit" if m.kind=="substation" else "Transmission limit",read,how,"Raise limit","Lower limit","%d kW"%Plant.rate(m),b.TEXT)
	elif m.kind=="district_heat" or m.kind in Plant.FIELD:
		b.row("utility/grid","Heat distribution" if m.kind=="district_heat" else "Field assignment",read,how,"Inspect power")
	if m.kind!="beam_dish":return
	var dst:Array=[]
	for unit:Dictionary in w.net.machines.values():
		if unit.kind=="rectenna":dst.append(unit)
	dst.sort_custom(func(a,c):return m.pos.distance_squared_to(a.pos)<m.pos.distance_squared_to(c.pos))
	for unit in dst:
		var active:bool=m.get("target",0)==unit.id
		var length:float=Plant.aim(m).distance_to(Plant.aim(unit))
		var eta:=Plant.efficiency(length)
		var issue:=Plant.link_issue(w.net,m,unit)
		var text:="%.0f m    /    %.0f%% recovery"%[length,100.*eta]
		var label:="Receiver %03d"%unit.id
		var detail:="Feed up to %.1f kW into grid %03d. Distance and conversion cost %.1f kW at full output. Both ends must be on separate circuits."%[eta*Plant.rate(m),unit.bus,(1.-eta)*Plant.rate(m)]
		if issue:detail=issue+"\n\n"+detail
		b.row("utility/"+str(unit.id),label,issue if issue else text,detail,"Disconnect" if active else "Aim here" if not issue else "Locate","Locate" if active or not issue else "","LINKED" if active else "",b.WARN if issue else b.OKAY if active else b.TEXT)
	if not dst:b.row("utility/plan","No receiver","Build on the other grid","Connect a rectenna to the remote circuit. Come back to choose it here.","Plan rectenna")

static func activate(b,id:int,k:String,aux:bool)->void:
	var w=b.w
	var m:Dictionary=w.net.machines.get(id,{})
	if m.get("kind") not in Plant.KINDS:return
	var cmd:=k.get_slice("/",1)
	if cmd=="grid":
		preload("res://scripts/frontier/ui/load_control.gd").forecast(b,id)
		return
	if cmd=="plan":
		b.child("plan",{"design":"rectenna"})
		return
	if cmd.is_valid_int():
		var dest:Dictionary=w.net.machines.get(int(cmd),{})
		if aux or (m.get("target",0)!=int(cmd) and Plant.link_issue(w.net,m,dest)!=""):
			if dest:
				b.close()
				w.pilot.pin={"name":w.works.site_name(dest.id),"site":dest.id,"pos":dest.pos}
			return
	if not w.ops.within_reach(id):
		b.tip("Move within reach of the switchgear")
		return
	if cmd=="limit":
		var levels:Array=Plant.DISH_LIMITS if m.kind=="beam_dish" else (Plant.ARMOUR if w.net.reinforced else Plant.LIMITS)
		var idx:=clampi(levels.find(Plant.rate(m))+(-1 if aux else 1),0,levels.size()-1)
		if Plant.set_limit(w.net,id,levels[idx]):b.tip("Feeder limit    %d kW"%Plant.rate(m))
	elif cmd.is_valid_int():
		var target:=0 if m.get("target",0)==int(cmd) else int(cmd)
		var why:=Plant.pair(w.net,id,target)
		b.tip(why if why else "Target locked" if target else "Dish parked")
