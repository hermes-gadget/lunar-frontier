extends RefCounted
## A colleague in the same room gets the use prompt only on a direct look.
## The second action keeps reaching equipment behind them. A booking alone
## cannot commission a service, and talking never consumes the stock.
const T:=preload("res://scripts/frontier/sim/neighbourhood.gd")
const LEADS:=[
	["Systems","I tie a yellow thread on the last bolt I checked. The air finds the one you skip. Walk the seals with me sometime."],
	["Cultivation","I trade the first leaves for a little more light over these trays. Keep the water circulating and there’ll be enough to share."],
	["Flight","The first thing I ask when a ship comes back is how much it brought home. Don’t send an empty hold down if you need parts here."]]
const NOTES:=[
	["Hear that second click? That’s the check valve seating. Hold the line steady while I lock it down.","I used to time a refill in cups of tea. Since we added that second stage I barely get the bag wet.","I keep a dry pair of gloves in the return locker. One fleck of grit in a coupling can ruin a whole shift."],
	["The recovery cot wants a little space at the head. I need to get both hands around a helmet ring.","If your ears are still ringing after the hatch opens, come straight over to the cot.","Keep the emergency rations in your pack. We can treat you here for the walk back out."],
	["I mark the first water line with a pencil. In this light you can’t see the level through the glass.","When I was small I grew peas in an egg cup. These roots would climb right out of one.","Extra light buys us time. It won’t save a drop of water. Check the tank before planting."],
	["There’s a bright edge on a wheel when it starts riding a turnout badly. You can see it before you can hear it.","The time between closing the cargo latches and pulling away is ours. Let’s give the driver some of it back.","My first job was clearing ice from crossings. Here it’s dust, and it sticks to both sides of a rag."],
	["I filed the lens stop by hand. A hair either way and a bead of glass looks like a crater.","Bring a sample to the bench here. I can get readings from the rest of the lab over the local line.","The scratches on this slide were there when I unpacked it. It’s still the clearest one we have."],
	["I wired the restart switch to count the kits first. Nobody has to leave shelter on half a promise.","A reserve only counts if the last person on shift can get to it. Keep that aisle open.","I leave the last tally on the board until the whole relief shipment is inside."],
	["A pale patch on a warm fin is where I start. Pass me the thermal strap and we’ll check the joint.","Dust works into a hinge even with a cover. I want the radiator to unfold on its first try.","I can point out every panel I’ve worked on from here. Look for the fresh copper catches."],
	["Bring the core back with the depth mark intact. The change across that line tells us what we can sort locally.","Each sample case gets two labels. There’s one inside in case the ride scours the other one off.","It’s slow separating traces at home. A good seam and a train will beat us every time."],
	["The trick to getting a stretcher through a hatch is to send the short end first. You’d be surprised.","We rehearse the way back with the lights out. I count the door catches as I pass them.","There’s a heated blanket in the cradle and a whole bottle on the rack. Bring them through the lock when you can."],
	["Two hands on the transfer joint. I’ll read the pressure while you check the locking dogs.","It’s the minutes between loads that eat a launch window. Stage what you want to fly before the call.","I always count the hold twice. A spare seat and a spare tonne are two different things."],
	["I’m tracing every latch back to its indicator. There’s no point in a green light if it’s on the wrong door.","I keep a little model of the docking ring here. Turn it upside down and do the checks again.","Once we’re hard docked I wait for both gauges to settle. Hearing the pumps stop is my favourite part."]]

static func person(w,id:int)->Dictionary:
	if id<0:return {}
	if id<3:
		if id>=w.crew.staff.size() or w.districts.away(id):return {}
		return w.crew.staff[id]
	return w.crew.residents.people.get(id,{})

static func person_name(w,id:int)->String:
	return w.crew.NAMES[id] if id<3 else T.TEAMS[(id-3)/3][4][id%3]

static func home_of(w,id:int)->int:
	return w.districts.roster.get(id,0) if id<3 else person(w,id).get("home",0)

static func near(w,id:int)->bool:
	var p:=person(w,id)
	if not p or p.get("seat",0.)>.2 and p.post.get("rest",false):return false
	return w.actor.comfortable and p.room==w.hab.zone_at(w.actor.position) and w.crew._point(p).distance_to(w.actor.position)<3.6

static func aim(w,end:Vector3)->int:
	if not w.actor.comfortable:return -1
	var start:Vector3=w.camera.position
	var best:=minf(3.4,start.distance_to(end)+.05)
	var chosen:=-1
	var eyes:Vector3=-w.camera.global_basis.z
	var ids:Array=w.crew.residents.agents.keys()
	ids.append_array(range(w.crew.models.size()))
	for id in ids:
		var rig=w.crew.models[id] if id<3 else w.crew.residents.agents[id].rig
		if not rig.visible or not home_of(w,id) or not near(w,id):continue
		var p:=person(w,id)
		var foot:Vector3=w.crew._point(p)
		var delta:Vector3=foot-start
		var t:=eyes.dot(delta+Vector3.UP*(1.36-.42*p.get("seat",0.)))
		if t<.22 or t>best:continue
		var offset:=eyes*t-delta
		if offset.y<.87-.38*p.get("seat",0.) or offset.y>1.91-.38*p.get("seat",0.):continue
		if Vector2(offset.x,offset.z).length()>.275:continue
		chosen=id
		best=t
	return chosen

static func enter(w,id:int)->void:
	var home:=home_of(w,id)
	if not home or not near(w,id):return
	w.book.open("district",{"id":home,"speaker":id})
	w.book.change_tab(3)
	w.book.choose(0)

static func row(b,home:int)->void:
	var id:int=b.context.get("speaker",-1)
	var w=b.w
	if id<0 or home_of(w,id)!=home:return
	var team:=-1 if id<3 else floori((id-3)/3.)
	var d=w.districts
	var group:Dictionary=d.town.groups.get(team,{})
	var role:String=LEADS[id][0] if id<3 else T.TEAMS[team][0]
	var note:String=LEADS[id][1] if id<3 else NOTES[team][id%3]
	var verb:="View rack" if id<3 else "Find post"
	if d.paused(home):
		note="We’ve taken shelter. Check the air and count a full kit for everyone on this watch before you restart."
		verb="View rack"
	elif group.get("paid",false) and not group.ready and not group.get("helped",false):
		if near(w,id) and d.town.conditions(team,home)=="":
			note+="   Help me finish the checks and we’ll save up to thirty seconds."
			verb="Work together"
		else:note+="   Come back to the room to help with the checks."
	elif id>=3 and not group.get("paid",false):
		note+="   We’re waiting on "+w.goods(T.TEAMS[team][6])+". Supply the project at Hearth."
	b.row("team/talk",person_name(w,id),role,"“"+note+"”",verb,"","",b.TEXT,{"team":team,"speaker":id})

static func assist(w,home:int,id:int)->String:
	if id<3 or home_of(w,id)!=home or not near(w,id):return "Return to your colleague"
	var town=w.districts.town
	var team:=floori((id-3)/3.)
	var group:Dictionary=town.groups.get(team,{})
	if not group.get("paid",false) or group.ready or group.get("helped",false):return "Check the project"
	var issue:String=town.conditions(team,home)
	if issue:return issue
	group.helped=true
	# Finish on the service tick so all commissioning events fire once.
	group.seconds=minf(T.INSTALL-.001,group.seconds+30.)
	w.hands.event("grab")
	w.audio.one("latch")
	return "Checked together with "+person_name(w,id)
