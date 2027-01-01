extends RefCounted
## A district has one physical address, its Hearth. Homes keep their own
## opened kit, personnel and relief circuit across reloads and changes of shift.
const Town:=preload("res://scripts/frontier/sim/neighbourhood.gd")
var town:=Town.new()
const KIT:=1800.
const RACK:=12
const NEEDS:=[["bunk","mess"],["bunk","mess","greenhouse","lab"],["bunk","mess","clinic"]]
const PASSIVE:=["consumer","oxy_station","solar","battery","thermal","fuel_cell","fission","radiator","mast","pylon","roadheader"]
const DISPATCH:=["terminal","station","hopper","pad","assembly_hall","telemetry"]
var w:Node
var homes:={}
var assignments:={}
var roster:={}
var transit:={}
var _last_network:=-1
var _last_build:=-1
var _last_hold:={}
var _review:=0.
var _emergency:={}
var _addresses:={}
var _boundaries:={}
var _boundary_revision:=-1
# A local shutdown owns its existing sites until it is actually cleared.
# A newly placed or moved Hearth cannot silently take over those shifts.
var _suspended_sites:={}

func setup(owner:Node)->void:
	w=owner
	town.bind(self)

static func valid(state:Dictionary)->bool:
	if not state.has("districts"):return true
	var d=state.districts
	if not d is Dictionary or not state.get("crew") is Array:return false
	if not state.get("industry") is Dictionary or not state.industry.get("machines") is Dictionary:return false
	if not state.get("construction") is Dictionary or not state.construction.get("sites") is Dictionary:return false
	var sites:Dictionary=state.construction.sites
	for key in ["homes","assignments","roster","transit"]:
		if not d.get(key) is Dictionary:return false
	for id in d.homes:
		if not id is int or not sites.get(id) is Dictionary or sites[id].get("kind")!="hearth":return false
		var h=d.homes[id]
		if not h is Dictionary or not h.get("refuge") is bool:return false
		if not h.get("credit") is float or not is_finite(h.credit) or h.credit<0. or h.credit>(Town.MAX_DISTRICT if d.has("town") else 3)*KIT:return false
		if h.refuge and h.credit>0.:return false
		if not h.get("air_stop",false) is bool:return false
		if not h.get("alarm") is int or h.alarm not in [0,1,2,3]:return false
		if not h.get("chain") is int or (h.chain and (not h.refuge or not sites.get(h.chain) is Dictionary or sites[h.chain].get("kind")!="assembler")):return false
		if not h.get("discarded",0) is int or h.get("discarded",0)<0:return false
		var machine=state.industry.machines.get(id,{})
		if not machine is Dictionary or not machine.get("stock") is Dictionary:return false
		var count=machine.stock.get("life_kit",0)
		if not count is int or count<0 or count+ceili(h.credit/KIT)>RACK:return false
		var spent=machine.stock.get("spent_kit",0)
		if not spent is int or spent<0 or spent>RACK:return false
	var suspended=d.get("suspended",{})
	if not suspended is Dictionary:return false
	for site in suspended:
		var home=suspended[site]
		if not site is int or not sites.get(site) is Dictionary or sites[site].get("kind")=="hearth":return false
		if not home is int or home not in d.homes or d.assignments.get(site,home)!=home:return false
		if not (d.homes[home].refuge or d.homes[home].get("air_stop",false)):return false
	for id in d.assignments:
		if not id is int or not sites.get(id) is Dictionary or sites[id].get("kind")=="hearth" or not d.assignments[id] is int or d.assignments[id] not in d.homes:return false
	for i in d.roster:
		if not i is int or i<0 or i>=mini(3,state.crew.size()) or not d.roster[i] is int or d.roster[i] not in d.homes:return false
	for i in d.transit:
		var leg=d.transit[i]
		if not i is int or i not in d.roster or not leg is Dictionary or not leg.get("to") is int or leg.get("to") not in d.homes or leg.to==d.roster[i]:return false
		if not leg.get("left") is float or not is_finite(leg.left) or leg.left<0. or leg.left>6000.:return false
		if not leg.get("departed") is bool:return false
	return d.get("town",{}) is Dictionary and Town.valid(d.get("town",{}),state)

func snapshot()->Dictionary:
	return {"town":town.snapshot(),"homes":homes.duplicate(true),"suspended":_suspended_sites.duplicate(),"assignments":assignments.duplicate(),"roster":roster.duplicate(),"transit":transit.duplicate(true)}

func restore(state:Dictionary,mount_crew:=false)->void:
	var d:Dictionary=state.get("districts",{})
	homes=d.get("homes",{}).duplicate(true)
	assignments=d.get("assignments",{}).duplicate()
	_suspended_sites=d.get("suspended",{}).duplicate()
	roster=d.get("roster",{}).duplicate()
	transit=d.get("transit",{}).duplicate(true)
	town.restore(self,d.get("town",{}))
	_last_network=-1
	_last_build=-1
	_boundary_revision=-1
	_last_hold.clear()
	_emergency.clear()
	_review=0.
	# A fresh scene needs travel orders before its first crew poses and
	# headcount. Mounting also repairs missing rooms before legacy postings.
	if mount_crew:w.crew.restore(state.crew)
	# A 2.1 save may start with residents already at work in another room.
	for i:int in w.crew.staff.size():
		if roster.has(i):continue
		var room:int=w.crew.staff[i].room
		var id:int=w.hab._source(room)
		if not hearth(id):id=w.works.nearest("hearth",w.crew.staff[i].pos)
		if hearth(id):admit(i,id)
	for id in homes:_sync(id)
	refresh()

func hearth(id:int)->bool:
	return w.hab.pieces.get(id,{}).get("kind")=="hearth" and id in w.net.machines

func _entry(id:int)->Dictionary:
	if not hearth(id):return {}
	if id not in homes:homes[id]={"credit":0.,"refuge":false,"alarm":0,"chain":0,"discarded":0}
	return homes[id]

func _sync(id:int)->void:
	if hearth(id):w.net.machines[id].opened_kits=ceili(homes[id].credit/KIT)

func outstanding(id:int)->int:
	var count:=0
	for i in transit:
		if transit[i].to==id:count+=1
	return count+town.promised(id)

func can_remove(id:int)->String:
	if roster.values().has(id) or outstanding(id)>0 or not town.people(id).is_empty():return "Transfer the residents to another home first"
	if homes.get(id,{}).get("credit",0.)>0. and not w.unlimited:return "Close the opened kit at the district console first"
	return ""

func forget(id:int)->void:
	town.manual.erase(id)
	homes.erase(id)
	assignments.erase(id)
	_suspended_sites.erase(id)
	for site in _suspended_sites.keys():
		if _suspended_sites[site]==id:_suspended_sites.erase(site)
	for site in assignments.keys():
		if assignments[site]==id:assignments.erase(site)
	for h in homes.values():
		if h.chain==id:h.chain=0
	_last_network=-1

func members(id:int)->Array:
	var slots:=[]
	for i in roster:
		if roster[i]==id and not away(i):slots.append(i)
	if town.groups:slots.append_array(town.people(id))
	return slots

func away(i:int)->bool:
	return transit.get(i,{}).get("departed",false)

func admit(i:int,id:int)->void:
	if not hearth(id):return
	_entry(id)
	roster[i]=id
	_last_network=-1

func name(id:int)->String:
	if not id or not hearth(id):return "No home"
	var label:String=w.works.site_name(id)
	if label.is_empty():return "Hearth %03d"%id
	# A map label is sufficient for one home. Distinguish only duplicate
	# names, including two unnamed H01s, without stamping the saved sign.
	# Include the unstaffed Hearths that have no district entry yet.
	for other in w.hab.pieces:
		if other!=id and hearth(other) and w.works.site_name(other)==label:
			return "%s · %03d"%[label,id]
	return label

func refuge(id:int)->bool:
	return homes.get(id,{}).get("refuge",false) and not w.unlimited

func air_stop(id:int)->bool:
	return homes.get(id,{}).get("air_stop",false) and not w.unlimited

func paused(id:int)->bool:
	return refuge(id) or air_stop(id)

func console(id:int)->bool:
	return hearth(id) and not w.freight.riding and not w.work.mast and w.hab.zone_at(w.actor.position)==id and w.hab.can_stow(w.actor.position)

func sealed(id:int)->int:
	return w.net.machines.get(id,{}).get("stock",{}).get("life_kit",0)

func duration(id:int)->float:
	var count:=members(id).size()
	if not count:return 0.
	if w.unlimited:return INF
	return (sealed(id)*KIT+homes.get(id,{}).get("credit",0.))/count

func migration_cover(id:int)->bool:
	return not w.unlimited and w.survival.grace>0. and not w.survival.proven(id)

# The first successful test ends protection at *every* home. An unopened
# kit or credit on the current one is enough to prevent immediate refuge.
func migration_rack()->int:
	if w.survival.grace<=0. or w.survival.protected_home or w.unlimited:return 0
	for id:int in homes:
		if hearth(id) and not members(id).is_empty() and duration(id)<=0.:return id
	return 0

func note(id:int)->String:
	if not hearth(id):return "Build Hearth"
	var n:=members(id).size()
	if not n:return "No residents"
	if w.unlimited:return "Continuous supply"
	if migration_cover(id):return w.survival.status_hint()+"   ·   %d sealed"%sealed(id)
	if refuge(id):return "Refuge · restart with %d sealed kit%s"%[n,"" if n==1 else "s"]
	if air_stop(id):return "Oxygen empty · restore air supply"
	var t:=ceili(duration(id))
	return "%d:%02d:%02d left   ·   %d sealed"%[t/3600,(t/60)%60,t%60,sealed(id)]

# Keep the destination beside the reason so Orders and the local console
# both lead back to the correct Hearth, even when there are several homes.
func _home_issue(slot:int,id:int)->Dictionary:
	if not hearth(id):return {"note":"Commission Hearth"}
	if slot not in roster or roster[slot]!=id:
		if town.count(id)>=Town.MAX_DISTRICT:return {"note":"Twelve places filled at "+name(id)}
	if not w.hab.working(id):return {"note":"Restore cabin air and power at "+name(id),"route":"life"}
	var services:Dictionary=w.career.housing.by_home.get(id,{})
	for key in NEEDS[clampi(slot,0,2)]:
		if services.has(key):continue
		if key in ["bunk","mess"]:return {"note":w.career.housing.quarters_hint(id,key,name(id))}
		return {"note":"Connect "+w.works.cards[key].name+" to "+name(id)}
	if w.unlimited:return {}
	if refuge(id):return {"note":"Restart the watch at "+name(id),"route":"restart"}
	if air_stop(id):return {"note":"Restore the oxygen feed at "+name(id),"route":"life"}
	if not w.survival.proven(id):return {"note":"Prove life support at "+name(id),"route":"life"}
	if not w.survival.usable(id):return {"note":"Restore water and power at "+name(id),"route":"life"}
	return {}

func requirements(slot:int,id:int,joining:=true)->String:
	var issue:=_home_issue(slot,id)
	if issue:return issue.note
	if joining:
		var due:=arrival_kits(id)
		if due>0:return _kit_order(id,due)
	return ""

func _kit_order(id:int,due:int)->String:
	return ("Deliver a sealed kit" if due==1 else "Deliver %d sealed kits"%due)+" to "+name(id)

func arrival_kits(id:int)->int:
	# Opened kits cover the present watch. A new posting needs an intact
	# kit in addition to any promised to shuttles already on their way.
	return 0 if w.unlimited else maxi(0,1+outstanding(id)-sealed(id))

func invitation(preferred:int,local_only:=false)->Dictionary:
	var slot:int=w.career.crew
	if slot>=NEEDS.size():return {}
	var q:={"slot":slot,"home":preferred,"kits":0,"note":""}
	if w.career.staffing_era(w.era())<slot+3:
		q.note="Opens in "+w.career.ERAS[slot+3]
		return q
	if slot:
		var fault:=watch_fault()
		if fault:
			q.note=fault.note
			if fault.has("home"):
				q.home=fault.home
				if not local_only or preferred==q.home:
					var issue:=_home_issue(fault.slot,q.home)
					if issue.has("route"):q.route=issue.route
			return q
	if slot==2 and w.career.powered_sites<2:
		q.note="Power two survey masts 120 m apart"
		return q
	var id:=preferred
	if not local_only:
		var ready:=arrival(slot,preferred)
		if ready:id=ready
		elif requirements(slot,id,false)!="":
			# The best-furnished room need not have the right equipment
			# for this specialist. Prefer a site missing only supplies.
			for candidate:int in w.career.housing.by_home:
				if requirements(slot,candidate,false)=="":
					id=candidate
					break
	q.home=id
	var problem:=_home_issue(slot,id)
	if problem:
		q.merge(problem,true)
		return q
	q.kits=arrival_kits(id)
	q.note=_kit_order(id,q.kits) if q.kits else "Ready at "+name(id)
	return q

func arrival(slot:int,preferred:int)->int:
	if requirements(slot,preferred)=="":return preferred
	for id in w.career.housing.by_home:
		if preferred!=id and requirements(slot,id)=="":return id
	return 0

func posting_issue(slot:int)->String:
	if slot in transit:return "Wait for the crew shuttle to arrive"
	if slot not in roster:return "Check specialist postings at Hearth"
	var id:int=roster[slot]
	var reason:=requirements(slot,id,false)
	if reason!="":return reason
	if not w.unlimited and duration(id)<=0.:return "Deliver life-support kits to "+name(id)
	return ""

func watch_fault()->Dictionary:
	if not transit.is_empty():return {"note":"Wait for the crew shuttle to arrive"}
	if roster.size()!=w.career.crew:return {"note":"Check specialist postings at Hearth"}
	for i in roster:
		var reason:=posting_issue(i)
		if reason!="":return {"note":reason,"home":roster[i],"slot":i}
	return {}

func watch_issue()->String:
	return watch_fault().get("note","")

func watch_ready()->bool:
	return watch_issue()==""

func move_person(i:int,to:int)->String:
	if i not in roster or i in transit:return "Check the current roster"
	var origin:int=roster[i]
	if to==origin:return "Already assigned here"
	if not console(to):return "Visit the destination Hearth to accept this posting"
	if paused(origin):return "Restore supplies at "+name(origin)+" before transferring crew"
	var hold:=requirements(i,to)
	if hold!="":return hold
	# A dispatched specialist clears the pressure deck before the shuttle
	# starts travelling. No crew benefit applies while between homes.
	# A new destination can have no equipment postings. Register its
	# supply ledger before the travel order itself becomes saveable.
	_entry(to)
	var distance:float=w.hab.pieces[origin].pos.distance_to(w.hab.pieces[to].pos)
	transit[i]={"to":to,"left":ceilf(30.+distance/12.),"departed":false}
	w.career.stable=0.
	return "Shuttle requested   ·   "+name(to)

func report_to(i:int)->int:
	if i not in roster:return 0
	var id:int=roster[i]
	return id if paused(id) or transit.has(i) else 0

func passage(i:int,dt:float)->bool:
	if not transit.has(i):return false
	var leg:Dictionary=transit[i]
	var p:Dictionary=w.crew.staff[i]
	if not leg.departed:
		if paused(roster[i]) or p.room!=roster[i] or not p.route.is_empty() or p.seat>.01:return false
		if not w.hab.working(roster[i]):return false
		leg.departed=true
		w.crew._cancel(p)
		w.report(w.crew.NAMES[i]+" in transit",name(leg.to))
	leg.left=maxf(0.,leg.left-dt)
	if leg.left>0. or not w.hab.working(leg.to):return true
	admit(i,leg.to)
	p.room=leg.to
	p.dest=leg.to
	p.pos=w.crew._foyer(leg.to,i)
	p.timer=1.5
	p.onboard=true
	w.crew.models[i].reset_physics_interpolation()
	w.report(w.crew.NAMES[i]+" arrived",name(leg.to))
	transit.erase(i)
	# This step paid for travel. Do not replay it as a second work shift.
	return true

func owner(site:int)->int:
	if site in assignments:return assignments[site]
	if site in _suspended_sites and paused(_suspended_sites[site]):return _suspended_sites[site]
	if hearth(site):return site
	if not site in w.works.sites:return 0
	# Distance is stable until a build, move or dismantle. Cache the
	# short list of Hearth addresses once instead of visiting every
	# site for each idle machine during a watch outage.
	if _boundary_revision!=w.works.revision:
		_boundaries.clear()
		_addresses.clear()
		for p:Dictionary in w.works.sites.values():
			if p.kind=="hearth":_addresses[p.id]=p.pos
		_boundary_revision=w.works.revision
	if not _boundaries.has(site):
		var at:Vector3=w.works.sites[site].pos
		var nearest:=0
		var limit:=INF
		for id in _addresses:
			var distance:=at.distance_squared_to(_addresses[id])
			if distance>=limit:continue
			limit=distance
			nearest=id
		_boundaries[site]=nearest
	return _boundaries[site]

func can_assign(id:int)->bool:
	var kind:String=w.works.sites.get(id,{}).get("kind","")
	if kind in DISPATCH:return true
	return id in w.net.machines and kind not in PASSIVE and not kind in w.net.THROUGH and w.net.machines[id].recipe!=""

func assign(site:int,id:int)->String:
	if not can_assign(site):return "Select a production or freight site"
	if id and not hearth(id):return "Select an installed Hearth"
	var origin:=owner(site)
	if paused(origin):return "Restart this district before changing its boundary"
	if not (console(origin) or w.ops.within_reach(site)):return "Visit the site or its current Hearth"
	if id:
		_entry(id)
		assignments[site]=id
	else:assignments.erase(site)
	_last_network=-1
	refresh()
	return w.works.site_name(site)+"   ·   "+name(owner(site))

func hold(site:int)->String:
	if _last_hold.is_empty():return ""
	var id:=owner(site)
	if air_stop(id) and not refuge(id):return "Oxygen empty at "+name(id)+"   ·   Restore water and power"
	if not refuge(id):return ""
	return "Refuge at "+name(id)+"   ·   Restart the watch"

func research_hold()->String:
	if _last_hold.is_empty():return ""
	var room:int=w.hab.zone_at(w.actor.position)
	if not room:return ""
	# A pressure circuit can span several independent districts. Its
	# first air source is not necessarily the operator of this bench.
	return hold(room if room>0 else w.hab._source(room))

func _spent(id:int,count:int)->void:
	var stock:Dictionary=w.net.machines[id].stock
	var free:=maxi(0,RACK-int(stock.get("spent_kit",0)))
	var n:=mini(free,count)
	if n:stock.spent_kit=int(stock.get("spent_kit",0))+n
	homes[id].discarded+=count-n

func _alarm(id:int,level:int)->void:
	var h:Dictionary=homes[id]
	if h.alarm==level:return
	var rising:bool=level>h.alarm
	h.alarm=level
	if not rising:return
	var reason:="Shelter in place" if level==3 else "10 minutes of kits left" if level==2 else "30 minutes of kits left"
	w._halt(reason)
	w.report(name(id)+"   ·   "+reason,"Restart inside Hearth" if level==3 else watch_instruction(id,level==1))

func _consume(id:int,dt:float)->void:
	var people:=members(id).size()
	if not people or w.unlimited:return
	var h:Dictionary=homes[id]
	if h.refuge:return
	var bill:=dt*people
	# The oxygen tank and sealed kits are separate physical inventories.
	# The reserve supports safe shelter while the watch is paused.
	var supplied:float=w.net.life_take_breath(id,bill)
	if migration_cover(id):return
	# A temporary air outage suspends the watch but does not destroy a
	# partly used kit. Restart automatically once the reserve recovers.
	if supplied+.000001<bill and not air_stop(id):
		h.air_stop=true
		w.career.stable=0.
		w.career.staff_ok=false
		w._halt("District oxygen empty")
		w.report(name(id)+"   ·   Watch paused","Restore water and power to restart oxygen production")
	elif air_stop(id) and w.net.machines[id].life.oxygen>=people*10.:
		h.air_stop=false
		w.report(name(id)+"   ·   Oxygen restored","Watch resumed")
		if town.groups.get(0,{}).get("home")==id and town.groups[0].arrival<=0.:w.channel.conversation(["asha_recover","lev_watch"])
	while bill>.000001:
		if h.credit<=0.:
			if w.net.withdraw(id,"life_kit",1)!=1:break
			h.credit=KIT
		var active:=ceili(h.credit/KIT)
		var spent:=minf(bill,h.credit)
		h.credit=maxf(0.,h.credit-spent)
		bill-=spent
		if h.credit<.000001:h.credit=0.
		var finished:=active-ceili(h.credit/KIT)
		if finished:_spent(id,finished)
	_sync(id)
	var remaining:=duration(id)
	if remaining<=0.:
		h.refuge=true
		h.air_stop=false
		h.chain=0
		w.career.stable=0.
		w.career.staff_ok=false
		_alarm(id,3)
	else:_alarm(id,2 if remaining<=600. else 1 if remaining<=1800. else 0)

func close_kit(id:int)->String:
	if not console(id):return "Return to the home console"
	if not members(id).is_empty() or outstanding(id):return "Transfer residents first"
	var h:=_entry(id)
	if h.credit<=0.:return "No opened kits"
	_spent(id,ceili(h.credit/KIT))
	h.credit=0.
	_sync(id)
	return "Opened kits sent to recovery"

# The shelter can supervise an already supplied cell while its operator
# waits for daylight. A quote contains counters only. It reserves no cargo.
func kit_watch(id:int)->Dictionary:
	if not refuge(id) or not console(id) or not w.actor.comfortable:return {}
	var site:int=homes[id].chain
	if not site or site in w.net.held or owner(site)!=id:return {}
	var m:Dictionary=w.net.machines.get(site,{})
	if m.get("recipe","")!="life_kit" or not m.enabled or not m.commissioned or m.tripped:return {}
	if m.limited and m.jobs.is_empty():return {}
	var crew:=members(id)
	var stored:=sealed(id)
	var tray:int=m.stock.get("life_kit",0)
	if stored+tray+w.pilot.cargo.get("life_kit",0)+w.net.incoming(id).get("life_kit",0)>=crew.size():return {}
	if m.batch.is_empty():
		if m.status=="Output blocked":return {}
		var incoming:Dictionary=w.net.incoming(site)
		var inputs:Dictionary=w.net.recipes.life_kit.inputs
		for key in inputs:
			if m.stock.get(key,0)+incoming.get(key,0)<inputs[key]:return {}
	return {"home":id,"site":site,"made":m.made.get("life_kit",0),"stored":stored,"tray":tray,"crew":crew}

func kit_stop(quote:Dictionary)->String:
	var id:int=quote.home
	var site:int=quote.site
	if not console(id) or not refuge(id) or homes[id].chain!=site or members(id)!=quote.crew:
		return "Shelter changed   ·   Check District service"
	if sealed(id)>quote.stored:return "Delivered"
	var m:Dictionary=w.net.machines.get(site,{})
	if m.get("made",{}).get("life_kit",0)>quote.made:return "Made"
	if kit_watch(id)!=quote:return "Supply changed   ·   Check cell %03d"%site
	return ""

# Quote where physical kits are. Only sealed stock can fund a restart.
# Pack and incoming quantities are counted once before quoting a pickup.
func kit_balance(id:int)->Dictionary:
	var crew:=members(id).size()
	var rack:=sealed(id)
	var gap:=maxi(0,crew-rack)
	var carried:int=w.pilot.cargo.get("life_kit",0)
	var inbound:int=w.net.incoming(id).get("life_kit",0)
	var site:int=homes.get(id,{}).get("chain",0)
	var m:Dictionary=w.net.machines.get(site,{})
	if not site or m.get("recipe","")!="life_kit" or owner(site)!=id:site=0
	var tray:int=m.stock.get("life_kit",0) if site else 0
	var take:=mini(tray,maxi(0,gap-carried-inbound))
	return {"site":site,"ready":tray,"inbound":inbound,"carried":carried,
		"rack":rack,"crew":crew,"gap":gap,"take":take,"stow":mini(carried,maxi(0,gap-inbound))}

func kit_instruction(stock:Dictionary)->String:
	if stock.stow:
		return "Transfer %d kit%s at Hearth"%[stock.stow,"" if stock.stow==1 else "s"]
	if stock.take:
		return "Collect %d kit%s at Cell %03d"%[stock.take,"" if stock.take==1 else "s",stock.site]
	if stock.inbound and stock.gap:
		return "%d kit%s en route to Hearth"%[stock.inbound,"" if stock.inbound==1 else "s"]
	return ""

func watch_instruction(id:int,early:bool)->String:
	var stock:=kit_balance(id)
	var next:=kit_instruction(stock)
	if next!="":return next
	if not stock.gap:return "Crew supplied"
	var parts:="%d kit%s"%[stock.gap,"" if stock.gap==1 else "s"]
	if early:return "Next watch   ·   Plan "+parts
	return "Deliver "+parts+" to Hearth"

func restart_shortage(id:int)->String:
	var missing:=maxi(0,members(id).size()-sealed(id))
	if missing:return "Bring %d more kit%s to restart"%[missing,"" if missing==1 else "s"]
	var working:bool=w.hab.working(id)
	if not working or not w.survival.usable(id):
		if working and w.net.life_reading(id).online:return "Prove life support before restart"
		return "Restore air, power and water to restart"
	return ""

func restart(id:int,quote:int)->String:
	if not console(id):return "Return to the home console"
	return resume_supplied(id,quote)

func resume_supplied(id:int,quote:int)->String:
	if not refuge(id):return "No restart required"
	var count:=members(id).size()
	if count!=quote or count<=0:return "Roster changed   ·   Review the restart"
	var reason:=restart_shortage(id)
	if reason!="":return reason
	w.net.withdraw(id,"life_kit",count)
	var h:=_entry(id)
	h.credit=count*KIT
	_sync(id)
	h.refuge=false
	h.chain=0
	h.alarm=1
	refresh()
	w.career.staff_ok=watch_ready()
	return "Watch restored   ·   30 minutes supplied"

func relief(id:int,site:int)->String:
	if not console(id):return "Return to the home console"
	if not refuge(id):return "Emergency circuit available in refuge"
	if site and (owner(site)!=id or w.net.machines.get(site,{}).get("recipe","")!="life_kit"):
		return "Select a local assembler set to life-support kits"
	homes[id].chain=site
	_last_network=-1
	refresh()
	return "Emergency circuit enabled" if site else "Emergency circuit isolated"

func _upstream(start:int,only:String,keep:Dictionary,unload_only:=false)->void:
	# Trace only the active recipe inputs through compatible material routes.
	# Sharing a power pole or sending an unrelated product to a mixed depot
	# never grants another production line an emergency permit.
	var stack:=[[start,only]]
	var visited:={}
	while not stack.is_empty():
		var pair:Array=stack.pop_back()
		var id:int=pair[0]
		var item:String=pair[1]
		var tag:=str(id)+"/"+item
		if visited.has(tag):continue
		visited[tag]=true
		for line:Dictionary in w.net._receivers.get(id,[]):
			if not line.enabled or line.kind=="power" or line.filter not in ["",item]:continue
			if w.net.items[item].fluid!=(line.kind=="pipe"):continue
			if line.kind=="pipe" and (line.head<0. or line.get("water_share",100)<=0 or line.medium not in ["",item]):continue
			# Preserve compatible deliveries through relays, including the
			# final batch already on its belt when the tool changes.
			if not w.net.relief_routes.has(line.id):w.net.relief_routes[line.id]={}
			w.net.relief_routes[line.id][item]=true
			var src:Dictionary=w.net.machines[line.a]
			if src.kind in w.net.THROUGH:
				stack.append([src.id,item])
				continue
			if unload_only:continue
			var rule:Dictionary=w.net.recipes.get(src.recipe,{})
			if not rule.get("outputs",{}).has(item):
				# A single purifier can melt ice, then bottle the same water.
				# Authorize only this immediate two-job sequence. At each
				# change of tool the network stops until we review it again.
				if item!="clean_water" or src.recipe!="purifier" or not src.limited:continue
				if src.jobs.size()<2 or src.jobs[0].recipe!="purifier" or src.jobs[1].recipe!="clean_water":continue
			keep[src.id]=true
			for key in rule.inputs:stack.append([src.id,key])

func refresh()->void:
	var locked:={}
	if not w.unlimited:
		for id in homes:
			if paused(id):locked[id]=homes[id].chain
	if locked==_last_hold and _last_network==w.net.revision and _last_build==w.works.revision and (_review>0. or locked.is_empty()):return
	_last_hold=locked
	_last_network=w.net.revision
	_last_build=w.works.revision
	_review=1.
	var freeze:={}
	var allowed:={}
	w.net.relief_routes.clear()
	_emergency.clear()
	for site in _suspended_sites.keys():
		if _suspended_sites[site] not in locked or not w.works.sites.has(site):_suspended_sites.erase(site)
	if not locked.is_empty():
		for site in w.works.sites:
			if site in assignments or site in _suspended_sites or not can_assign(site):continue
			var district:=owner(site)
			if district in locked:_suspended_sites[site]=district
		var keep:={}
		for m in w.net.machines.values():
			if m.get("site_kind")=="hearth":
				_upstream(m.id,"water",keep)
				if locked.has(m.id):_upstream(m.id,"life_kit",keep,true)
			elif m.kind=="fuel_cell":
				for key in ["hydrogen","oxygen"]:_upstream(m.id,key,keep)
		for id in locked:
			var site:int=locked[id]
			if not site:continue
			if owner(site)!=id or w.net.machines.get(site,{}).get("recipe","")!="life_kit":
				homes[id].chain=0
				continue
			_emergency[site]=true
			for key in w.net.recipes.life_kit.inputs:_upstream(site,key,_emergency)
		for site in w.net.machines:
			if not can_assign(site) or w.net.machines[site].kind=="consumer" or owner(site) not in locked:continue
			if keep.has(site) or _emergency.has(site):
				allowed[site]=w.net.machines[site].recipe
			else:freeze[site]=true
	w.net.refuge_recipes=allowed
	w.net.held=freeze

func step(dt:float)->void:
	_review-=dt
	town.step(dt)
	for id in homes.keys():
		if not hearth(id):forget(id)
		else:_consume(id,dt)
	refresh()
