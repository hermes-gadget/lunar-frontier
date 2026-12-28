extends RefCounted
## The same desk opens from Operations and the programme. Re-enter the
## selected pad explicitly, including when it is not the nearest pad.
const Watch:=preload("res://scripts/frontier/port/service_watch.gd")

static func _review(port,id:int,next:String,board:Dictionary)->String:
	match next:
		"ground":return port._launch_hold(id)
		"controls":return "Enable automatic turnaround for the second flight." if port.flights==1 else "Load once or enable automatic turnaround in Operations."
		"support":return port._crew_hold()
		"crew":return "Crew supplied for %d of 300 seconds. Keep all three specialists on station."%int(port.w.career.stable)
		"verify":return "Confirm the loaded set under automatic turnaround."
		"ready":return "All checks passed. Launch from Operations when ready."
		"tanker":return board.tanker.advice
		"fuel":
			for key:String in ["oxygen_liquid","hydrogen_liquid"]:
				if board[key].missing:return Watch.LABEL[key]+"   /   "+board[key].advice
			return "Both reservoirs can supply the pad. Loading up to one unit per second from each."
	return ""

static func populate(port,b,id:int)->void:
	b.heading("Service watch","Pad %03d"%id,[],false)
	if id not in port.manifests:
		b.row("back","Pad removed","Return to Operations","Choose another launch pad.","Back")
		return
	var next:=Watch.stage(port,id)
	var board:=Watch.manifest(port,id)
	var watch:=Watch.watchable(next)
	var action:="Start watch" if watch else "Check hold" if next in ["ground","support"] else "Operations"
	var advice:=_review(port,id,next,board)
	b.row("watch",Watch.stage_label(next),"Grid watch   ·   up to 30 min" if watch else "Flight %02d"%(port.flights+1),
		advice,action,"Flight checks" if action!="Check hold" else "Operations","",b.TEXT,{"goal":next,"board":board,"pad":id,"number":port.flights+1})
	for key:String in board:
		var item:Dictionary=board[key]
		var hint:="Loaded" if item.installed==item.required else "In stores" if not item.missing else "Need %d"%item.missing
		var main:="Inspect %03d"%item.focus if item.focus else "Plan parts" if item.missing else "Find stock"
		var extra:="Find stock" if main!="Find stock" else ""
		b.row("stock_"+key,Watch.LABEL[key],hint,item.advice,main,extra,"",b.TEXT,item)
	if port.flights>=1 and not port.w.sandbox:
		var issue:String=port._crew_hold()
		b.row("crew","Crew service","Cleared" if not issue else "Hold",issue if issue else "All three specialists are supplied.","Crew quarters")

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
			b.close()
			port.w.advance(Watch.INTERVAL,false,true,id,next)
		elif (next in ["ground","support"])!=aux:
			port.open_checklist(b,id)
		else:
			var focus:="auto" if port.flights==1 else "load"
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
