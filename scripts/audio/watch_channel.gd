extends AudioStreamPlayer
## Short exchanges on the engineering channel. Field panels also receive
## signals while open, but the reply waits until it can be seen and heard.
const LINES:={
	"ellis_core":"I've got both panels out. Cairn's holding pressure. We can send someone up.",
	"tess_first":"Welcome aboard. Try letting go of the rail for a second.",
	"tess_load":"Got your shipment. There's still moon dust in the hinges.",
	"tess_cargo":"Your box is back on the pad, exactly where you left it.",
	"tess_wheel":"Don't look down the spoke yet. Feel your boots getting heavier? That's your floor.",
	"tess_watch":"Twelve bunks, twelve names on the board. Can we get a bigger kettle?",
	"ellis_yard":"You should see the size of that shadow. That's just the keel.",
	"tess_go":"One last look at her from here. Take care of each other out there.",
	"kite_return":"The return is frozen solid. Both gauges show the same pressure, down to the last digit.",
	"kite_clock":"Check the clock against Earthrise. Someone moved the emergency call by eleven minutes.",
	"kite_signal":"We can hear you through the pipe. Both of us. Tell us when the crawler is ready.",
	"kite_step":"Arun, take my hand here. Mind the last step.",
	"kite_quiet":"Listen to that. I'd forgotten how quiet a room could be.",
	"arun_ticket":"Four walked out. The other two left as cargo. Look at the scale ticket.",
	"arun_lever":"Wren pulled the lever herself. She saved everyone on the lower shift.",
	"arun_ready":"Two green lights. We're both in. You can seal the cabin.",
	"arun_duty":"Leave the dressings by the door. I'll get the clinic open before the next shift comes in.",
	"asha_enter":"Air services. All three of us are inside. Lev, give that locker a shove.",
	"asha_latch":"Good. I was about to strip the latch.",
	"asha_flow":"Second compressor's online. How's that sound your end?",
	"asha_recover":"I'm getting flow again. Give it a second.",
	"asha_light":"See that thread in the light? It's turning towards the vent.",
	"lev_locker":"It's shut. That's my stomach.",
	"lev_gloves":"Much better. I can fill a suit in the time it takes me to find my gloves.",
	"lev_watch":"Steady here. I'll take first watch.",
	"lev_thread":"That's how we used to check the fans on the boat.",
	"survey_hearth":"Hearth, this is Survey. Your first factory order's on the console. You can open Orders out in the field, too.",
	"survey_industry":"That's the last frame accounted for. You've got clearance for heavy industry.",
	"survey_water":"We can see your tracks from up here. Time to go looking for ice.",
	"survey_settle":"We've cleared the next crew for descent.",
	"survey_gallery":"We've got both stations loud and clear. Take a look at the cave survey.",
	"survey_alloy":"That alloy passed inspection. We can start on flight hardware.",
	"survey_port":"The manifests check out. Let's get that spaceport built.",
	"inez_snipe":"That's a Snipe. We learned to land on those. Check the recorder.",
	"inez_return":"The kettle just clicked off. I keep listening for that engine.",
	"sam_samples":"The seal's intact. There's still a sample in there.",
	"sam_crew":"Three places at the table. Now I have to find another mug.",
	"sam_spare":"I've got spare oxygen here. Leave the plant on the priority circuit.",
	"sam_tea":"Come in, Inez. I saved you a seat by the window.",
	"inez_ramp":"Hearth, this is Inez. I'm on the ramp.",
	"inez_aboard":"Hearth, this is Inez.",
	"inez_seals":"Oh, that's a good seal. Nice work.",
	"inez_shadow":"Check the reserve. We're about to lose the Sun.",
	"inez_dispatch":"There goes our first driverless truck. I just waved at it.",
	"inez_screen":"Hear that rattle? Reverse the cutter before the screen packs solid.",
	"inez_voltage":"The furnace lost power. Can you take something off that circuit?",
	"inez_trunk":"We're getting power from the other side of the ridge. Nice work.",
	"sam_frost":"The intake's icing up. Give it a purge while the line is quiet.",
	"inez_parts":"Sam, are those roots coming out of my parts tray?",
	"inez_keep":"Keep the tray.",
	"sam_nursery":"Found a spot for the nursery. Right by the air return.",
	"sam_basil":"Basil. On the manifest, it's a carbon scrubber.",
	"sam_pump":"Keep the pump running. You can shut off the grow lights.",
	"sam_fresh":"Welcome to the Moon.",
	"sam_water":"This water was ice an hour ago.",
	"sam_burn":"Would you look at that.",
	"noor_welcome":"Hearth, this is Noor. Who left fresh basil on my bunk?",
	"noor_window":"We're in the launch window. You have the controls.",
	"noor_start":"Guide arms clear. Three. Two. One. Ignition.",
	"noor_dock":"Capture confirmed. Both propellant lines are green.",
	"noor_farewell":"Safe travels. See you on Mars."
}
const TITLES:={"ellis":"Ellis    /    Range","tess":"Tess    /    Cairn","kite":"Kite Sable    /    Survey","arun":"Arun Morrow    /    Survey","asha":"Asha    /    Air services","lev":"Lev    /    Air services","survey":"Survey    /    Orbital desk","inez":"Inez    /    Systems","sam":"Sam    /    Biosystems","noor":"Noor    /    Flight"}
const ARGUMENT:=["inez_parts","sam_basil","inez_keep"]
const ARRIVAL:=["noor_welcome","sam_fresh"]
const FLIGHT:=["noor_start","noor_dock","noor_farewell","sam_burn"]
const DIRECTORY:="res://assets/audio/radio/"
signal started(id:String)
var current:=""
var played:={}
var pending:Array[String]=[]
var ago:=0.
var silence:=0.
var _next_forecast:=-1.
var _reconnect:=false
var _held:=false


func _ready() -> void:
	name="WatchChannel"
	bus=&"Radio"


func offer(id:String) -> bool:
	if not LINES.has(id) or played.has(id) or current==id or pending.has(id):return false
	pending.append(id)
	return true


func replay(id:String) -> void:
	# Play a recovered tape after the current speaker. Preserve unanswered calls.
	if not LINES.has(id) or current==id:return
	played.erase(id)
	pending.erase(id)
	pending.push_front(id)
	silence=0.


func conversation(lines:Array) -> void:
	for id:String in lines:offer(id)


func _start(id:String,offset:=0.) -> void:
	stream=load(DIRECTORY+id+".ogg")
	ago=offset
	current=id
	silence=0.
	_held=false
	stream_paused=false
	play(offset)
	started.emit(id)


# A selected feed can interrupt ordinary conversation without deleting
# unanswered calls. An interrupted speaker starts their short line again.
func transmission(id:String) -> void:
	if not LINES.has(id) or current==id:return
	pending.erase(id)
	played.erase(id)
	if current!="" and not played.has(current) and not pending.has(current):
		pending.push_front(current)
	_reconnect=false
	_start(id)

func finish_transmission(id:String) -> void:
	pending.erase(id)
	if current!=id:return
	played[id]=true
	stop()
	current=""
	ago=0.
	silence=.64
	_reconnect=false
	_held=false

func priority(id:String) -> void:
	# Flight calls must coincide with the visible manoeuvre. Drop any
	# old operational messages before igniting the launch engine.
	if not LINES.has(id):return
	clear_channel()
	_start(id)


func clear_channel() -> void:
	stop()
	pending.clear()
	_reconnect=false
	_held=false
	current=""
	silence=0.
	ago=0.


func title() -> String:
	if current=="":return ""
	return TITLES[current.get_slice("_",0)]


func tick(dt:float,available:bool) -> void:
	if not available:
		if current!="" and not _held:
			_held=true
			stream_paused=true
		return
	if _reconnect:
		_reconnect=false
		_start(current,ago)
	if _held:
		_held=false
		stream_paused=false
	if current=="":
		silence=maxf(0.,silence-dt)
		if silence<=0. and not pending.is_empty():_start(pending.pop_front())
		return
	ago+=dt
	if ago<maxf(1.38,stream.get_length()):return
	played[current]=true
	silence=.14 if current in ["inez_parts","sam_basil","noor_welcome"] else .64
	stop()
	current=""


func _arrivals(game:Node) -> void:
	var watch=game.crew
	if not watch.quarters or watch.team.is_empty():return
	var engineer=watch.team[0]
	if engineer.entering:
		if engineer.activity in ["At the ramp","Climbing aboard"]:offer("inez_ramp")
		if engineer.activity=="Stepping through the inner hatch":offer("inez_seals")
	if watch.team.size()<2:return
	var botanist=watch.team[1]
	if botanist.actor.visible:
		if botanist.activity in ["Unpacking","Checking in"]:offer("sam_nursery")
		if not botanist.entering and not played.has("inez_parts") and botanist.activity=="Sampling the nursery":
			conversation(ARGUMENT)
	if watch.team.size()<3:return
	var pilot=watch.team[2]
	if pilot.actor.visible and pilot.activity in ["Unpacking","Checking in"]:conversation(ARRIVAL)
	if not pilot.entering and played.has("sam_fresh") and botanist.actor.visible and not game.orders.postflight:
		offer("sam_crew")


func monitor(game:Node) -> void:
	if not game.crew.quarters:return
	_arrivals(game)
	if game.orders.signed() and not played.has("noor_window") and game.orders.qualified():offer("noor_window")
	var yard=game.yard
	if yard.time<_next_forecast or game.crew.team.is_empty():return
	_next_forecast=yard.time+8.
	var hub:int=game.crew.team[0].hub
	if not hub or not game.network.contact(hub,game.actor.position):return
	var bus_status:Dictionary=yard.grid.bus_for(hub)
	if bus_status.is_empty():return
	if not game.crew.team[0].entering and game.orders.backup>0. and bus_status.trunk>=1000. and bus_status.firm>.04:
		offer("inez_trunk")
	if game.crew.team.size()>=2 and not game.crew.team[1].entering and bus_status.absent>.01 and game.provisions.stock.oxygen>=3:
		offer("sam_spare")
	if game.orders.postflight and played.has("noor_farewell"):conversation(["inez_return","sam_tea"])
	if not played.has("inez_shadow") and not game.crew.team[0].entering and bus_status.arrays.size()>0:
		var outlook:Array=yard.grid.forecast(bus_status,yard.time,4,30.)
		if outlook[0].sun>1. and outlook[-1].sun<.32 and outlook[-1].power<outlook[-1].demand:
			offer("inez_shadow")


func snapshot() -> Dictionary:
	return {"played":played.keys(),"pending":pending.duplicate(),"current":current,
		"seconds":ago,"pause":silence}


static func valid(record:Variant) -> bool:
	if not record is Dictionary:return false
	var distinct:={}
	for field:String in ["played","pending"]:
		if not record.get(field) is Array or record[field].size()>LINES.size():return false
		for id in record[field]:
			if not id is String or not LINES.has(id) or distinct.has(id):return false
			distinct[id]=true
	if not record.get("current") is String:return false
	if record.current!="" and not LINES.has(record.current):return false
	for k:String in ["seconds","pause"]:
		if not record.get(k) is float or not is_finite(record[k]) or record[k]<0. or record[k]>9.:return false
	return true


func restore(record:Dictionary) -> void:
	clear_channel()
	played.clear()
	if not valid(record):return
	for id:String in record.played:played[id]=true
	pending.assign(record.pending)
	silence=record.pause
	if record.current!="":
		current=record.current
		ago=record.seconds
		_reconnect=true
