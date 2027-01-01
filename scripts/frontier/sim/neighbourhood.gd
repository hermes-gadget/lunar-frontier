extends RefCounted
## A resident is attached to one pressure network. Supplies, room capacity
## and work are charged locally even when the engineer is off planet.
const Aisles:=preload("res://scripts/frontier/crew/aisles.gd")
const GROUP:=3
const MAX_TEAMS:=11
const MAX_DISTRICT:=12
const ARRIVAL:=36.
const INSTALL:=90.
# Name, era, specialist, station, members, project, paid material, benefit.
const TEAMS:=[
	["Air services",3,0,"bench",["Asha","Mika","Lev"],"Standby compressor",{"recirc":1,"motor":2},"Refill suits faster while the cabin has power."],
	["Clinical watch",3,0,"clinic",["Yuna","Rafi","Pia"],"Treatment bay",{"ward":1,"medical":2},"Recover at a clinic without drawing another medical pack."],
	["Crop science",3,1,"greenhouse",["Ivo","Nika","Nell"],"Tray lighting",{"glass":4,"cable":4,"pump":1},"Shorten cultivation in connected growing racks."],
	["Rail maintenance",4,0,"bench",["Eli","June","Aron"],"Powered turnout shop",{"bogie":1,"harness":2},"Reduce dwell time for local trains."],
	["Materials lab",4,1,"lab",["Ana","Kofi","Mei"],"Assay hood",{"filter_bank":1,"spectrometer":1},"Research at this lab using equipment in any connected working room."],
	["Ridge dispatch",4,1,"control",["Elin","Rae","Jiro"],"Supply desk",{"link_chip":2,"harness":2},"Enable automatic restart from shelter when kits arrive."],
	["Reliability",4,0,"bench",["Wren","Arlo","Tariq"],"Thermal inspection",{"drive_table":1,"heat_sink":2},"Service radiators to increase local heat rejection."],
	["Survey office",5,1,"lab",["Harper","Jean","Davi"],"Sample exchange",{"spectrometer":2,"cylinder":1},"Chart deposits at this lab and prepare cores for home refining."],
	["Rescue company",5,0,"clinic",["Nili","Sabir","Mara"],"Recovery gantry",{"winch":1,"ward":1},"Raise the health reserve after a field rescue."],
	["Flight systems",6,2,"control",["Yuki","Omar","Liv"],"Turnaround rig",{"saddle":1,"link_chip":2},"Run automatic loading twice as fast with the same fuel supply."],
	["Docking watch",6,2,"lab",["Tao","Luca","Jay"],"Pressure laboratory",{"docking_port":1,"vessel":2},"Support orbital construction and docking checks."]
]
const FUNCTIONS:={"bench":"work bench","clinic":"recovery cot","lab":"laboratory","greenhouse":"growing rack","control":"control room"}
const ROLE:={"workbench":"bench","clinic":"clinic","lab":"lab","greenhouse":"greenhouse","control":"control"}
var groups:={}
var shifts:={}
var manual:={}
var _lanes:=Aisles.new()
var _revision:=-1
var _measured:={}
var _hab
var _elapsed:=0.
var _owner:WeakRef
var _district:
	get:return _owner.get_ref()
var _refresh:=0.
var _live:={}
var _updates:=true
var _sites_version:=-1
var _posted:={}

func bind(d)->void:
	_owner=weakref(d)
	groups={}
	shifts={}
	manual={}
	_hab=null
	_revision=-1
	_measured.clear()
	_live.clear()
	_elapsed=0.
	_updates=true
	_sites_version=-1
	_posted={}

func snapshot()->Dictionary:
	return {"fraction":_elapsed,"groups":groups.duplicate(true),"shifts":shifts.duplicate(true),"override":manual.duplicate()}

func restore(d,state:Dictionary)->void:
	bind(d)
	_elapsed=state.get("fraction",0.)
	groups=state.get("groups",{}).duplicate(true)
	shifts=state.get("shifts",{}).duplicate(true)
	manual=state.get("override",{}).duplicate()

static func valid(data:Dictionary,state:Dictionary)->bool:
	if data.is_empty():return true
	if not data.get("groups") is Dictionary or data.groups.size()>MAX_TEAMS:return false
	if not data.get("shifts") is Dictionary or not data.get("override") is Dictionary:return false
	if not data.get("fraction",0.) is float or not is_finite(data.get("fraction",0.)) or data.get("fraction",0.)<0. or data.get("fraction",0.)>=.5:return false
	var addresses:Dictionary=state.districts.homes
	var counts:={}
	for home in state.districts.roster.values():counts[home]=counts.get(home,0)+1
	var stations:={}
	for leg in state.districts.transit.values():counts[leg.to]=counts.get(leg.to,0)+1
	for i in data.groups:
		var g=data.groups[i]
		if not i is int or i<0 or i>=TEAMS.size() or not g is Dictionary:return false
		if not g.get("home") is int or not addresses.has(g.home):return false
		if not g.get("work") is int or g.work<=0:return false
		var key:String=str(g.work)+"/"+TEAMS[i][3]
		if stations.has(key):return false
		stations[key]=true
		counts[g.home]=counts.get(g.home,0)+GROUP
		if counts[g.home]>MAX_DISTRICT:return false
		if not g.get("paid") is bool or not g.get("ready") is bool:return false
		for field in ["arrival","seconds","clock","pause"]:
			if not g.get(field) is float or not is_finite(g[field]) or g[field]<0.:return false
		if not g.get("helped",false) is bool or g.get("helped",false) and not g.paid:return false
		if g.seconds>INSTALL or g.arrival>ARRIVAL:return false
		if not g.paid and g.seconds>0. or g.ready!=(g.seconds>=INSTALL):return false
		if g.arrival>0. and (g.paid or g.clock>0.):return false
	for address in data.override:
		if address not in addresses or data.override[address]!=true:return false
	if data.shifts.size()>MAX_TEAMS*GROUP:return false
	for who in data.shifts:
		if not who is int or who<3 or who>=36 or floori((who-3)/3.) not in data.groups:return false
		var p=data.shifts[who]
		if not p is Dictionary or not p.get("room") is int or not p.get("pos") is Vector3 or not p.pos.is_finite():return false
		if not p.get("yaw") is float or not is_finite(p.yaw):return false
	return true

func people(home:int,active:=true)->Array:
	var ids:=[]
	for i in groups:
		var g:Dictionary=groups[i]
		if g.home!=home or (active and g.arrival>0.):continue
		for slot in GROUP:ids.append(3+GROUP*i+slot)
	return ids

func promised(home:int)->int:
	return people(home,false).size()-people(home,true).size()

func total()->int:
	var n:=0
	for g in groups.values():
		if g.arrival<=0.:n+=GROUP
	return n

func floorplan(id:int)->Dictionary:
	var w=_district.w
	if _hab!=w.hab:
		_hab=w.hab
		_lanes.setup(_hab)
		_revision=-1
	if _revision!=_hab.revision:
		_revision=_hab.revision
		_measured.clear()
	if id in _measured:return _measured[id]
	var map:={"beds":0,"seats":0,"sites":{},"rooms":{},"blocked":{}}
	_measured[id]=map
	if not _hab.working(id):return map
	var graph:=_lanes.connected(id,_hab.pieces[id].pos)
	map.blocked=_lanes.obstruction(graph)
	for room in graph:
		if not _hab.working(room):continue
		var piece:Dictionary=_hab.pieces[room]
		# Never count the same sleeping space for two connected homes.
		if room!=id and _hab._source(room)!=id:continue
		map.rooms[room]=true
		match piece.kind:
			"crew_wing":
				map.beds+=3
				map.seats+=4
			"workshop":
				for kind in ["lab","greenhouse","bench"]:map.sites.get_or_add(kind,[]).append(room)
			"control":map.sites.get_or_add("control",[]).append(room)
		for item in _hab.fixtures.get(room,[]):
			var kind:String=_hab.pieces[item].kind
			if kind not in ROLE and kind not in ["bunk","mess"]:continue
			if not _lanes.reachable(graph,room,item):continue
			if kind=="bunk":map.beds+=1
			elif kind=="mess":map.seats+=4
			else:map.sites.get_or_add(ROLE[kind],[]).append(item)
	return map

func count(id:int)->int:
	var n:=0
	for target in _district.roster.values():
		if target==id:n+=1
	for leg in _district.transit.values():
		if leg.to==id:n+=1
	return n+people(id,false).size()

func vacant(i:int,id:int)->int:
	var station:String=TEAMS[i][3]
	for item in floorplan(id).sites.get(station,[]):
		var free:=true
		for j in groups:
			if j!=i and groups[j].work==item and TEAMS[j][3]==station:free=false
		if free:return item
	return 0

func conditions(i:int,home:int)->String:
	var w=_district.w
	if i<0 or i>=TEAMS.size() or not _district.hearth(home):return "Choose a Hearth"
	var team:Array=TEAMS[i]
	var booked:bool=groups.has(i)
	if booked and groups[i].home!=home:return "Based at "+_district.name(groups[i].home)
	if w.career.staffing_era(w.era())<team[1]:return "Available at "+w.career.ERAS[team[1]]
	if not w.sandbox and team[2]>=w.crew.staff.size():return "Invite "+w.crew.NAMES[team[2]]+" first"
	if not w.hab.working(home):return "Restore air and power"
	if not w.unlimited and not w.survival.usable(home):return "Prove the water feed and oxygen supply"
	if _district.paused(home):return "District in shelter"
	var due:=count(home)+(0 if booked else GROUP)
	if due>MAX_DISTRICT:return "12 places per Hearth   ·   choose another home"
	var map:=floorplan(home)
	if map.blocked and (map.beds<due or map.seats<due or not vacant(i,home)):
		return "Clear "+w.works.site_name(map.blocked.fixture)+" at hatch %03d"%map.blocked.room
	if map.beds<due:return "Add %d berth%s"%[due-map.beds,"" if due-map.beds==1 else "s"]
	if map.seats<due:return "Add a galley table"
	if booked:
		if groups[i].work not in map.sites.get(team[3],[]):return "Restore the "+FUNCTIONS[team[3]]
	elif not vacant(i,home):return "Connect a free "+FUNCTIONS[team[3]]
	if not booked and not w.unlimited:
		var supply:int=_district.sealed(home)-_district.outstanding(home)
		if supply<GROUP:return "Deliver %d sealed kits"%(GROUP-supply)
	return ""

func invite(i:int,home:int)->String:
	if i in groups:return "Already on the roster"
	if not _district.console(home):return "Confirm in this Hearth"
	_measured.erase(home)
	var issue:=conditions(i,home)
	if issue:return issue
	_district._entry(home)
	groups[i]={"home":home,"work":vacant(i,home),"arrival":ARRIVAL,"clock":0.,"paid":false,"seconds":0.,"ready":false,"pause":0.}
	return "Three seats booked   ·   transfer in 36 s"

func order(i:int)->Dictionary:
	var w=_district.w
	if i not in groups:return {}
	var group:Dictionary=groups[i]
	if group.paid or group.arrival>0.:return {}
	return w.works.bill(w.hab.pieces[group.home].pos,TEAMS[i][6])

func install(i:int,shown:Dictionary)->String:
	if i not in groups or groups[i].paid or groups[i].arrival>0.:return "No work outstanding"
	var g:Dictionary=groups[i]
	if not _district.console(g.home):return "Return to the local Hearth"
	_measured.erase(g.home)
	var issue:=conditions(i,g.home)
	if issue:return issue
	var cost:=order(i)
	if shown!=cost or cost.is_empty():return "Stock changed   ·   review the bill"
	if cost.missing:return "Missing   ·   "+_district.w.goods(cost.missing)
	var w=_district.w
	if not w.works.spend(w.hab.pieces[g.home].pos,TEAMS[i][6]):return "Stock changed   ·   review the bill"
	g.paid=true
	return "Workshop supplied   ·   90 s of staffed work"

func release(i:int)->String:
	if not groups.has(i):return "No booking"
	var g:Dictionary=groups[i]
	if not _district.console(g.home):return "Return to this home"
	if _district.paused(g.home) and g.arrival<=0.:return "Restart the watch before transferring residents"
	if g.paid and not g.ready:return "Let the team finish the open job"
	for id in GROUP:shifts.erase(3+GROUP*i+id)
	_live.erase(i)
	_updates=true
	if i==5:manual.erase(g.home)
	groups.erase(i)
	_services()
	return "Seats released" if g.arrival>0. else "Team transferred off the watch"

func at_research_desk(kind:String)->bool:
	if not enabled(4):return false
	var w=_district.w
	var home:int=_live[4]
	var desk:int=groups[4].work
	if desk not in w.hab.stations_at(w.actor.position,"lab"):return false
	for room in floorplan(home).rooms:
		if kind in w.hab.room_functions(room):return true
	return false

func enabled(i:int,home:=0)->bool:
	return i in _live and (not home or _live[i]==home)

func restart(home:int)->void:
	var d=_district
	if not d.refuge(home) or home in manual:return
	if 5 not in groups or groups[5].home!=home or not groups[5].ready:return
	if not d.w.hab.working(home) or not d.w.survival.usable(home):return
	var n:int=d.members(home).size()
	if n>0 and d.sealed(home)>=n:
		var issue:String=d.resume_supplied(home,n)
		if not d.refuge(home):d.w.report(d.name(home),issue)

func _services()->void:
	var w=_district.w
	if w.get("net")==null or w.get("hab")==null:return
	if not _updates and _sites_version==w.works.revision and _posted==_live:return
	_updates=false
	_sites_version=w.works.revision
	_posted=_live.duplicate()
	w.net.compressors.clear()
	w.net.serviced_radiators.clear()
	w.hab.galley.greenhouse_teams.clear()
	if 0 in _live:w.net.compressors[_live[0]]=true
	if 2 in _live:w.hab.galley.greenhouse_teams[_live[2]]=true
	if 6 in _live:
		for m in w.net.machines.values():
			if m.kind=="radiator" and _district.owner(m.id)==_live[6]:
				w.net.serviced_radiators[m.id]=true

func step(dt:float)->void:
	if not groups:
		if _updates and _district and _district.w.get("works")!=null:_services()
		if _measured:
			_refresh-=dt
			if _refresh<=0.:
				_measured.clear()
				_refresh=3.
		return
	_elapsed+=dt
	if _elapsed<.5:return
	var t:=_elapsed
	_elapsed=0.
	_refresh-=t
	if _refresh<=0.:
		_measured.clear()
		_refresh=3.
	var w=_district.w
	_live.clear()
	for i in groups:
		var g:Dictionary=groups[i]
		restart(g.home)
		var problem:=conditions(i,g.home)
		if problem:
			if problem.begins_with("Restore the ") and vacant(i,g.home):
				g.work=vacant(i,g.home)
			g.pause+=t
			continue
		var work:=t
		if g.arrival>0.:
			if not w.unlimited and _district.sealed(g.home)<_district.outstanding(g.home):continue
			work=maxf(0.,work-g.arrival)
			g.arrival=maxf(0.,g.arrival-t)
			if g.arrival>0.:continue
			w.report(TEAMS[i][0]+" on station",", ".join(TEAMS[i][4]))
			if i==0:w.channel.conversation(["asha_enter","lev_locker","asha_latch"])
		g.clock+=work
		if i==0 and g.clock>=240. and g.clock-work<240.:
			w.channel.conversation(["asha_light","lev_thread"])
		if g.ready:_live[i]=g.home
		elif g.paid:
			g.seconds=minf(INSTALL,g.seconds+work)
			if g.seconds>=INSTALL:
				g.ready=true
				_live[i]=g.home
				w.report(TEAMS[i][5]+" ready",TEAMS[i][7])
				if i==0:w.channel.conversation(["asha_flow","lev_gloves"])
	_services()
