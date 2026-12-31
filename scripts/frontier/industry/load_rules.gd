extends RefCounted
## An operator may make process loads interruptible. Life support, cooling,
## generation, alarms and transport always use the ordinary priority lanes.
const APPLIES:=["digger","bore","press","smelter","purifier","electrolyser","assembler",
	"cold","separator","chemical","roadheader",
	"mill","foundry","machine_shop","reclaimer","pressure_shop","autoclave","cleanroom","coachworks","shipworks"]
const LEVELS:=[0,25,50,75,100]
const WARM:=75.
const COOL:=55.
const MARGIN:=5
const REASONS:=["","heat","supply","reserve","surplus"]

static func valid(m:Dictionary)->bool:
	if not m.has("power_floor") and not m.has("heat_watch") and not m.has("hold_reason"):return true
	if m.get("kind","") not in APPLIES or not m.has_all(["power_floor","heat_watch","hold_reason"]):return false
	var floor:Variant=m.get("power_floor",0)
	var guard:Variant=m.get("heat_watch",false)
	var hold:Variant=m.get("hold_reason","")
	if not floor is int or floor not in LEVELS or not guard is bool:return false
	if floor==0 and not guard:return false
	if not hold is String or hold not in REASONS:return false
	if hold=="heat":return guard
	if hold=="surplus":return floor==100
	if hold=="reserve":return floor>0 and floor<100
	return hold.is_empty() or floor>0

static func set_rule(m:Dictionary,minimum:int,thermal:bool)->bool:
	if m.kind not in APPLIES or minimum not in LEVELS:return false
	if minimum==0 and not thermal:
		m.erase("power_floor")
		m.erase("heat_watch")
		m.erase("hold_reason")
		return true
	# Adjusting one controller must not reset the other one's restart
	# threshold. Neither setting can free a reserved batch.
	var hold:String=m.get("hold_reason","")
	var same:bool=minimum>0 and minimum==m.get("power_floor",0)
	if hold=="heat":same=thermal
	m.hold_reason=hold if same else ""
	m.power_floor=minimum
	m.heat_watch=thermal
	return true

static func cooling(m:Dictionary)->bool:
	return m.heat_watch and (m.heat>=WARM or (m.hold_reason=="heat" and m.heat>COOL))

static func name_for(minimum:int)->String:
	if minimum==0:return "Normal supply"
	if minimum==100:return "Surplus only"
	return "Keep %d%%"%minimum

static func status(m:Dictionary)->String:
	match m.get("hold_reason",""):
		"heat":return "Cooling • restart at %d °C"%int(COOL)
		"supply":return "Waiting for priority loads"
		"reserve":return "Protecting %d%% reserve"%m.power_floor
		"surplus":return "Waiting for surplus power"
	return ""
