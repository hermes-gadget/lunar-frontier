extends RefCounted
## The same desk opens from Operations and the programme. Re-enter the
## selected pad explicitly, including when it is not the nearest pad.
const Clock:=preload("res://scripts/frontier/ui/shift_clock.gd")
const Watch:=preload("res://scripts/frontier/port/service_watch.gd")

static func clearance(port,id:int)->String:
	var warning:String=port.kit_warning()
	if warning!="":return "Launch from pad %03d. "%id+warning
	return "%s from pad %03d. Choose Launch in Operations. Only a new delivery counts. Replays spend no cargo."%[port._title(port.flights+1),id]

static func crew_advice(port)->String:
	var fault:String=port._crew_hold()
	if not fault:
		if port.needs_watch_after_flight():
			var remaining:=maxi(0,ceili(300.-port.w.career.stable))
			return "Flight 03 delivered. Keep all three supplied for %d more %s to enter free play. No further launch needed."%[remaining,"second" if remaining==1 else "seconds"]
		var warning:String=port.kit_warning()
		return warning if warning!="" else "All three specialists are supplied."
	var crew=port.w.career
	if crew.era<8:return fault
	var local:String=port.crew_issue()
	if local!="":return local
	if crew.staff_ok and crew.crew>=3:
		var left:=ceili(300.-crew.stable)
		return "Keep all three supplied for %d more %s without a break."%[left,"second" if left==1 else "seconds"]
	# Before all three postings exist, point to the next admission need.
	if crew.get("rooms")==null:return fault
	if not crew.safe_home:return "Restore air and power at Hearth and check commissioning."
	var fixtures:={"bunk":"Berth","mess":"Galley table","greenhouse":"Cultivation rack"}
	if crew.crew<3:fixtures.merge({"lab":"Analysis bench","clinic":"Recovery cot"})
	for key:String in fixtures:
		if key not in crew.rooms:return "Check the %s. Provide air, power and a clear path from Hearth."%fixtures[key]
	if crew.crew<3 and crew.powered_sites<2:return "Power two survey masts at least 120 m apart for Noor."
	return "Keep quarters supplied while the next specialist arrives."

static func store_fault(w,site:int)->String:
	var m:Dictionary=w.net.machines[site]
	if w.works.timers.has(site):return "Commissioning %d s"%ceili(w.works.timers[site])
	if not m.enabled:return "Breaker open"
	if m.tripped:return "Trip %d °C  /  reset <45 °C"%ceili(m.heat)
	var bus:Dictionary=w.net.grid.networks.get(m.bus,{})
	var gap:float=bus.get("shortfall",{}).get(site,0.)
	return "%.1f kW short"%gap if gap>0. else "Supply %.1f kW"%m.demand

static func _review(port,id:int,next:String,board:Dictionary)->String:
	match next:
		"ground":return port._launch_hold(id)
		"unpaid":return "Remove free supplies, then load from local stores. Paid stock stays on this pad."
		"controls":return "Enable automatic turnaround for the second delivery." if port._second() else "Load once or enable automatic turnaround in Operations."
		"support":return crew_advice(port)
		"crew":return "%d / 300 s. "%int(port.w.career.stable)+crew_advice(port)
		"verify":return "Confirm the loaded set under automatic turnaround."
		"ready":return clearance(port,id)
		"tanker":return board.tanker.advice
		"fuel":
			for key:String in ["oxygen_liquid","hydrogen_liquid"]:
				if board[key].missing:return Watch.LABEL[key]+"   /   "+board[key].advice
			return "Each line loads one unit per second while powered. Launch still needs your command."
	return ""

static func populate(port,b,id:int)->void:
	b.heading("Service watch","Pad %03d"%id,[],false)
	if id not in port.manifests:
		b.row("back","Pad removed","Return to Operations","Choose another launch pad.","Back")
		return
	var next:=Watch.stage(port,id)
	var board:=Watch.manifest(port,id)
	for item:Dictionary in board.values():
		if not item.focus or not item.offline or port.w.works.power(item.focus):continue
		var source:Dictionary=port.w.net.machines[item.focus]
		if source.kind in ["depot","tank"] and source.stock.get(item.key,0)>0:
			item.advice="%03d   /   %s. Restore power for %d here."%[item.focus,store_fault(port.w,item.focus),source.stock[item.key]]
	var watch:=Watch.watchable(next)
	var action:="Start watch" if watch else "Check hold" if next in ["ground","support"] else "Operations"
	var advice:=_review(port,id,next,board)
	b.row("watch",Watch.stage_label(next),"Grid watch   ·   up to 30 min" if watch else "Flight %02d"%(port.flights+1),
		advice,action,"Flight checks" if action!="Check hold" else "Operations","",b.TEXT,{"goal":next,"board":board,"pad":id,"number":port.flights+1,"automatic":port.manifests[id].automatic})
	for key:String in board:
		var item:Dictionary=board[key]
		var hint:="Loaded" if item.installed==item.required else "In stores" if not item.missing else "Need %d"%item.missing
		if key!="tanker" and item.installed<item.required:
			hint="%d to fill"%[item.required-item.installed]
			if item.missing:hint+="   ·   %d short"%item.missing
		var main:="Inspect %03d"%item.focus if item.focus else "Plan parts" if item.missing else "Find stock"
		var extra:="Find stock" if main!="Find stock" else ""
		b.row("stock_"+key,Watch.LABEL[key],hint,item.advice,main,extra,"",b.TEXT,item)
	if port.flights>=1 and not port.w.sandbox:
		var issue:String=port._crew_hold()
		var crew=port.w.career
		var hint:="%d / 3   ·   "%crew.crew+("Hold" if issue else "Cleared")
		if port._deliveries()==2 or port.needs_watch_after_flight():
			hint="%d / 3   ·   %d / 300 s"%[crew.crew,mini(300,int(crew.stable))]
		b.row("crew","Crew service",hint,crew_advice(port),"Crew quarters")

static func _operations(b,id:int,focus:String)->void:
	var parent:Array=b.history.back() if b.history else []
	if parent and parent[0]=="port" and parent[1].get("id")==id and not parent[1].get("turnaround",false) and not parent[1].get("checklist",false):
		b.back()
	else:b.child("port",{"id":id})
	for i in b.rows.size():
		if b.rows[i].id==focus:
			b.choose(i)
			b._reveal()
			break

static func invoke(port,b,command:String,aux:bool)->void:
	var id:int=b.subject()
	if command=="back":b.back();return
	if id not in port.manifests:
		b.rebuild()
		return
	if command=="watch":
		var next:=Watch.stage(port,id)
		var quote:Dictionary=b.current().details
		if next!=quote.goal or id!=quote.pad or quote.number!=port.flights+1:
			b.tip("Pad status changed. Review the new reading.")
			b.rebuild()
			return
		if not aux and Watch.watchable(next):
			if not Clock.air_ready(b):return
			b.close()
			port.w.advance(Watch.INTERVAL,false,true,id,next)
		elif (next in ["ground","support"])!=aux:
			port.open_checklist(b,id)
		else:
			var focus:="clear_free" if next=="unpaid" else "auto" if port._second() else "load"
			_operations(b,id,"launch" if next=="ready" else focus)
	elif command=="crew":
		b.child("orders")
		b.change_tab(4)
	elif command.begins_with("stock_"):
		var item:Dictionary=b.current().details
		var key:String=command.trim_prefix("stock_")
		if aux or (not item.focus and not item.missing):
			b.child("sources",{"item":key,"exclude":0})
		elif item.focus in port.w.works.sites:
			b.child("station",{"id":item.focus})
			if not port.w.works.power(item.focus):b.change_tab(-1)
		elif not item.focus:b.child("plan",{"item":key,"n":item.missing})
		else:b.rebuild()
