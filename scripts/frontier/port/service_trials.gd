extends RefCounted
## Optional records after flight three. Each interval starts and ends on a
## confirmed delivery. Replays have no receipt, so they cannot earn anything.
const PARTS:={"tanker":1,"oxygen_liquid":24,"hydrogen_liquid":24}
const JOBS:=[
	{"name":"Quick turn","print":"Daybreak","limit":7200,"count":1,"label":"One delivery in 2 h",
	"task":"Deliver the next full tanker within two hours. Stage the cryogens and set the pad to load automatically."},
	{"name":"Two towers","print":"Second light","limit":1800,"count":1,"label":"Change pads in 30 min",
	"task":"Use a different pad for the next delivery within 30 minutes. You can prepare both loads in advance."},
	{"name":"Triple watch","print":"Formation","limit":14400,"count":3,"label":"Three deliveries in 4 h",
	"task":"Deliver three more tankers within four hours. Use any mix of pads. Every delivery can start a new watch."}
]

static func stamp(seconds:float)->String:
	# Round a measured time up. A missed target must never read as a tie.
	var whole:=maxi(0,ceili(seconds))
	return "%02d:%02d:%02d"%[floori(whole/3600.),floori(whole/60.)%60,whole%60]

static func _paid(entry:Dictionary)->bool:
	return entry.spent==PARTS

static func valid_log(data:Dictionary,seconds:float)->bool:
	# Mixed payments are valid when a sandbox switches modes during a
	# load. Retired pads need not exist any more. Their receipt IDs do.
	if data.is_empty():return true
	if not data.get("history") is Array or not data.get("flights") is int:return false
	if data.flights!=data.history.size():return false
	var previous:=0.
	for i in data.history.size():
		var e=data.history[i]
		if not e is Dictionary or not e.get("flight") is int or e.flight!=i+1:return false
		if not e.get("pad") is int or e.pad<=0 or not e.get("spent") is Dictionary:return false
		if not e.get("elapsed") is float or not is_finite(e.elapsed) or e.elapsed<previous or e.elapsed>seconds:return false
		previous=e.elapsed
		for item in e.spent:
			if item not in PARTS or not e.spent[item] is int or e.spent[item]<0 or e.spent[item]>PARTS[item]:return false
	return true

static func record(history:Array,index:int,now:float)->Dictionary:
	var job:Dictionary=JOBS[index]
	var count:int=job.count
	var best:={}
	var run:=0
	# The Mars transfer is the earliest possible starting receipt. An
	# unlimited-materials flight breaks the sequence, including its anchor.
	for i in range(2,history.size()):
		var end:Dictionary=history[i]
		if not _paid(end) or end.flight!=i+1:
			run=0
			continue
		if run and end.elapsed<history[i-1].elapsed:run=0
		run+=1
		if run<=count:continue
		var start:Dictionary=history[i-count]
		if index==1 and start.pad==end.pad:continue
		# Repeated tenths of a second can otherwise miss an exact boundary.
		var seconds:=snappedf(end.elapsed-start.elapsed,.001)
		if best.is_empty() or seconds<best.time:
			best={"start":start.flight,"finish":end.flight,"time":seconds}
	# Find the oldest viable start for the next window. This rolls over
	# even when a longer attempt missed the cut by a single second.
	var active:={}
	for offset in range(mini(count,run),0,-1):
		var anchor:Dictionary=history[history.size()-offset]
		var left:float=job.limit-snappedf(now-anchor.elapsed,.001)
		if left>=0. and left<=job.limit:
			active={"flight":anchor.flight,"pad":anchor.pad,"done":offset-1,"left":floori(left)}
			break
	return {"trial":index,"best":best,"active":active,
		"earned":not best.is_empty() and best.time<=job.limit}

static func earned(history:Array)->Array:
	var result:=[]
	if history.size()>3:
		for i in JOBS.size():
			if record(history,i,0.).earned:result.append(i)
	return result

static func populate(port,panel)->void:
	for i in JOBS.size():
		var job:Dictionary=JOBS[i]
		var data:=record(port.history,i,port.w.elapsed)
		var mark:String="Earned" if data.earned else "%d / 3"%data.active.done if i==2 and data.active else ""
		var action:="Best flight" if data.best else "Operations"
		panel.row("service_trial/"+str(i),job.name,job.label,job.task,action,"",mark,panel.OKAY if data.earned else panel.TEXT,data)

static func visit(panel)->void:
	var best:Dictionary=panel.current().details.best
	panel.change_tab((1 if best else 0)-panel.tab)
	if best:
		for i in panel.rows.size():
			if panel.rows[i].id=="replay_%d"%best.finish:
				panel.choose(i)
				panel._reveal()
				break
