extends RefCounted
## One vehicle and one ledger for the whole colony. Cameras consult them,
## but only a build, receipt or explicit dispatch can change a milestone.
const Record:=preload("res://scripts/frontier/orbit/voyage_record.gd")
const Film:=preload("res://scripts/frontier/orbit/ship_camera.gd")
const Sound:=preload("res://scripts/frontier/orbit/transfer_mix.gd")
const M:=Record.M
const S:=Record.S
const YARDS:=Record.YARDS
var o
var sections:=0
var anchor:=0
var installed:=0.
var launch:=0.
var yard:=0
var auto:=false
var job:={}
var tickets:=[]
var departed:=false
var film:Film
var transfer:Sound
var _clock:=0.
var _ticks:=0
var _live:=false
var resume:={}

func snapshot()->Dictionary:
	var saved:={"version":1,"source":"cairn","target":"mars","sections":sections,"anchor":anchor,
		"installed":installed,"launch":launch,"yard":yard,"auto":auto,"job":job.duplicate(),
		"tickets":tickets.duplicate(),"departed":departed}
	if _live and film:
		saved.burn={"view":film.view,"seconds":_clock,"steps":_ticks}
	elif resume:saved.burn=resume.duplicate()
	return saved

func restore(data:Dictionary)->void:
	if not data:return
	sections=data.sections
	anchor=data.anchor
	installed=data.installed
	launch=data.launch
	yard=data.yard
	auto=data.auto
	job=data.job.duplicate()
	tickets=data.tickets.duplicate()
	departed=data.departed
	resume=data.get("burn",{}).duplicate()

func refunds(bulk:=false)->Dictionary:
	if not job:return {}
	return S[sections].bulk.duplicate() if bulk else S[sections].stock.duplicate()

func fills()->int:return tickets.size()

func _busy()->String:
	if film or o.broadcast.film or o.w.port.in_flight():return "Wait for the current flight or recording"
	if o.flying() or o.boarding() or o.waiting() or o.w.fast:return "Finish travel or time advance"
	if o.where=="orbit" and not o.room.safe():return "Return to a pressurised cabin first"
	return ""

func _work(standby:=false)->String:
	var s=o.station
	if not o.online() or not s.count("gantry"):return "Fit an assembly gantry at Cairn"
	if anchor and not s.online(anchor) or not anchor and not s.has_live("gantry"):return "Restore power and cooling at the gantry"
	if s.life.crew<3:return "Call the Garden watch in station utilities"
	if not s.life.stable():return s.life.shortage() if s.life.shortage() else "Restore orbital life support"
	if standby and s.life.supplied<119.999:return "Support the orbital watch for 120 s   ·   %d / 120"%int(s.life.supplied)
	return ""

func _funds(bill:Dictionary)->String:
	for k in bill.stock:
		var n:int=bill.stock[k]-o.dry().get(k,0)
		if n>0:return "Supply %d more %s to Cairn"%[n,o.w.item(k)]
	for k in bill.bulk:
		var n:int=bill.bulk[k]-o.bulk.get(k,0)
		if n>0:return "Deliver %d more %s by tanker cell"%[n,o.w.item(k)]
	return ""

func issue()->String:
	if sections>=S.size():return "Transfer ship complete"
	if job:return "Finish the current section"
	var reason:=_busy()
	if reason:return reason
	if o.station.project:return "Finish the station lift"
	reason=_work(true)
	return reason if reason else _funds(S[sections])

func _use(bill:Dictionary)->bool:
	if not M.take(o.dry(),bill.stock):return false
	if M.take(o.bulk,bill.bulk):return true
	M.add(o.dry(),bill.stock)
	return false

func begin()->String:
	var reason:=issue()
	if reason:return reason
	if not _use(S[sections]):return "Manifest changed"
	if not anchor:
		for id:int in o.station.modules:
			if o.station.modules[id].kind=="gantry" and o.station.online(id):
				anchor=id
				break
	job={"section":sections,"elapsed":0.}
	o.station.signal_event(S[sections].name,"Assembly started at Cairn")
	return ""

func cancel()->String:
	if not job:return "Section already fitted or cancelled"
	M.add(o.dry(),refunds())
	M.add(o.bulk,refunds(true))
	job={}
	if not sections:anchor=0
	o.station.signal_event("Assembly stopped","Parts and fluids restored to Cairn")
	return ""

func delay()->String:
	if not job:return ""
	var s=o.station
	if anchor and not s.online(anchor):
		var fault:String=s.life.fault.get(anchor,"")
		if fault:return "Gantry   /   "+fault
	return _work()

func step(dt:float)->void:
	if not job or _work():return
	job.elapsed+=dt
	if job.elapsed+.000001<S[sections].seconds:return
	installed=o.w.elapsed
	job={}
	sections+=1
	if sections==1:o.w.channel.offer("ellis_yard")
	var note:String="Next   /   "+S[sections].name if sections<S.size() else "Launch the first Harrier from the Moon"
	o.station.signal_event(S[sections-1].name+" fitted",note)

func enlarge()->String:
	if not departed or yard>=YARDS.size():return "No further extension available"
	var why:=_busy()
	if not why:why=_work()
	if not why:why=_funds(YARDS[yard])
	if why:return why
	if not _use(YARDS[yard]):return "Manifest changed"
	yard+=1
	o.w.port.freight.racks=o.station.count("rack")+1
	o.station.signal_event(YARDS[yard-1].name,"Orbital yard expansion   /   %d of %d"%[yard,YARDS.size()])
	return ""

func fuel_hold()->String:
	if departed or fills()>=3:return ""
	if sections<S.size():return "Assemble Halcyon at Cairn   ·   %d / 5 sections"%sections
	var why:=_work()
	if why:return why
	if fills()==2:return _crew()
	return ""

func note_delivery(entry:Dictionary)->void:
	if departed or sections!=S.size() or fills()>=3:return
	if entry.get("spent")!=Record.Trials.PARTS or not entry.get("flight") is int:return
	if not entry.get("elapsed") is float or not is_finite(entry.elapsed) or entry.elapsed<installed:return
	if not entry.get("auto") is bool or entry.flight<=0 or (tickets and entry.flight<=tickets.back()):return
	if fills()==1 and not entry.get("auto",false):return
	if fills() and entry.get("auto",false):auto=true
	tickets.append(entry.flight)

func _crew()->String:
	var g=o.station.life
	if g.crew<3 or not g.stable() or g.supplied<299.999:
		return "Cairn watch   ·   %d / 300 s continuous"%mini(300,int(g.supplied))
	var w=o.w
	if not w.sandbox and (w.career.crew<3 or not w.career.staff_ok or w.career.stable<299.999):
		return "Support three lunar specialists   ·   %d / 300 s"%mini(300,int(w.career.stable))
	return ""

func checks()->Array:
	var crew:="" if departed else _crew()
	var assembly:="Assemble the next section in Shipyard"
	if job:
		var halt:=delay()
		assembly=halt if halt else "%s   ·   %d s left"%[S[sections].name,ceili(S[sections].seconds-job.elapsed)]
	if sections==S.size():assembly="All sections fitted"
	var list:=[
		{"title":"Assemble Halcyon   ·   %d / 5"%sections,"note":assembly,"done":sections==S.size()},
		{"title":"Deliver propellant   ·   %d / 3"%fills(),"note":"Fly Harrier from a lunar pad with a paid tanker and both propellants.","done":fills()==3},
		{"title":"Demonstrate automatic turnaround","note":"Use automatic loading on the second delivery.","done":auto},
		{"title":"Sustain both watches for 300 s","note":crew if crew else "Five minutes of continuous service","done":not crew},
		{"title":"Depart for Mars","note":"Choose a viewpoint and confirm departure in the shipyard.","done":departed}]
	for i in list.size():list[i].topic="voyage/"+str(i)
	return list

func hold()->String:
	if departed:return "Halcyon is on its way to Mars"
	var why:=_busy()
	if why:return why
	if sections!=S.size():
		var status:=delay()
		return status if status else "Fit all five sections before departure"
	if fills()<3:return "Deliver propellant   ·   %d / 3 paid flights"%fills()
	if not auto:return "Demonstrate automatic turnaround"
	if o.station.project or o.routes.aloft():return "Clear the approach and finish station work"
	why=_work()
	if not why:why=_crew()
	return why

func _start(scene:String,view:String,live:bool)->String:
	var why:=_busy()
	if why:return why
	var w=o.w
	film=Film.new()
	o.add_child(film)
	if not film.begin(o,scene,view,not live):
		film.finish()
		film.queue_free()
		film=null
		return "Camera unavailable. The ship is secure."
	w.book.close()
	w.controls.clear()
	w._held=""
	w.mining_t=0.
	w.audio.mute_field()
	_clock=0.
	_ticks=0
	_live=live
	film.sample(0.)
	if transfer:transfer.start(film)
	if not live:w.channel.tick(0.,false)
	w.visor.queue_redraw()
	return ""

func watch(scene:String)->String:
	if scene=="departure" and not departed:return "Depart for Mars to unlock this recording"
	if scene=="dock" and not fills():return "Make a paid delivery first"
	if not sections and not job:return "Start with the load-bearing keel"
	return _start(scene,"station",false)

func dispatch(view:String)->String:
	var why:=hold()
	if why:return why
	why=_start("departure",view,true)
	if why:return why
	departed=true
	launch=o.w.elapsed
	o.w.channel.transmission("tess_go")
	return ""

func _run_to(time:float)->void:
	if not _live:return
	while _ticks<floori(time*10.+.000001):
		_ticks+=1
		o.w._simulate(.1,false)

func restore_view()->void:
	if not resume:return
	# Wait for the first live frame. The exterior, cabin and their cameras
	# are constructed after the flight ledger is read.
	var saved:=resume
	resume={}
	var why:=_start("departure",saved.view,true)
	_clock=saved.seconds
	_ticks=saved.steps
	if why:
		# The departure was authorised before the save. A missing lens
		# can only skip presentation, never refund or re-run the burn.
		_live=true
		_run_to(Film.LENGTH.departure)
		_conclude()
		return
	film.sample(_clock)
	if transfer:transfer.sample(_clock)

func play(dt:float)->void:
	if not film:return
	_clock=minf(_clock+dt,film.duration())
	_run_to(_clock)
	if _live and o.w.channel.current=="tess_go":o.w.channel.tick(dt,true)
	film.sample(_clock)
	if transfer:transfer.sample(_clock)
	if _clock>=film.duration():finish()
	else:o.w.visor.queue_redraw()

func finish()->void:
	if not film:return
	if transfer:transfer.stop()
	_run_to(film.duration())
	film.finish()
	film.queue_free()
	film=null
	var w=o.w
	w.set_pointer(false)
	w.visor.queue_redraw()
	_conclude()

func _conclude()->void:
	var w=o.w
	if _live:
		_live=false
		w.channel.finish_transmission("tess_go")
		if not w.sandbox:w.career.review(w)
		o.station.signal_event("Halcyon is bound for Mars","Continue building on the Moon and at Cairn. Open Continuing works in Orders.")
		w.milestone.emit("departure")
