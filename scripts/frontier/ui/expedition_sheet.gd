extends RefCounted
## A portable field log, never a remote activation channel. All physical
## commands check reach and current equipment at the moment of use.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Parts:=preload("res://scripts/frontier/range/reliefs.gd")
const Cores:=preload("res://scripts/frontier/sim/cores.gd")
const Charts:=preload("res://scripts/frontier/ui/prints.gd")
const NEW:=Color("e1a556")
const LIVE:=Color("96dfcc")
const NOTES:=["Survey","Kit","Wayfarer"]
const LAB:=["Cabin","Outfit","Load","Unload","Lab"]
const FIELDS:=["Archive","Evidence"]
const FOCUS:=["The frozen feed","Clock strip","Scrip","Trip record","Two suits"]

static func _cost(b,cost:Dictionary,where:Vector3)->String:
	var need:Dictionary=b.w.works.bill(where,cost).missing
	var words:String=b.w.goods(cost)
	if need:words+="\nMissing here    "+b.w.goods(need)
	elif b.w.unlimited:words+="\nSandbox stock"
	else:words+="\nAvailable locally"
	return words

static func _km(b,p:Vector3)->String:
	var d:float=b.w.actor.position.distance_to(p)
	return "%.2f km"%(d/1000.) if d>=995. else "%d m"%roundi(d)

static func _tools(b,r)->void:
	b.row("weather","Surface conditions",r.weather.status(r),r.weather.sky(r.w)+"\nRadiation rises in the open. Rock, a refuge or a cabin liner protects you. Extreme surfaces strain your suit. A seismic staff identifies unstable galleries.","Forecast","","LOCAL",LIVE)
	for kind:String in Parts.EQUIPMENT:
		var d:Array=Parts.KIT[kind]
		if d[1]>r.w.era():continue
		b.row("deploy/"+kind,d[0],"Deploy in front of you",d[7]+"\n\n"+_cost(b,{kind:1},r.w.actor.position),"Deploy","Recipe",str(r.w.pilot.cargo.get(kind,0)),NEW,{"part":kind})
	for id:int in r.kit:
		var g:Dictionary=r.kit[id]
		b.row("gear/"+str(id),Parts.KIT[g.kind][0]+"   %02d"%id,"In the field",Parts.KIT[g.kind][7],"Inspect","Mark",_km(b,g.p),LIVE,{"part":g.kind})

static func _gear(b,r,id:int)->void:
	var g:Dictionary=r.kit.get(id,{})
	b.heading(Parts.KIT[g.kind][0] if g else "Packed","Field equipment",[],false)
	if not g:
		b.row("back","In pack","Folded","This equipment is no longer here.","Back")
		return
	var hint:String=Parts.KIT[g.kind][7]
	var cmds:Dictionary={"survey_lamp":["fill","Replace cell"],"field_tent":["enter","Exit refuge" if r.in_tent else "Enter refuge"],"rock_jack":["pin","Mark support"],"strata_probe":["scan","Read staff"],"drop_anchor":["ride","Clip in"]}
	var cmd:Array=cmds[g.kind]
	var status:=_km(b,g.p)
	if g.kind=="drop_anchor":
		hint+="\n\nForward lowers you. Reverse draws power to hoist. Stop on either landing and use the line again to unclip."
		status="%.1f m"%g.p.distance_to(g.end)
	if g.kind in ["survey_lamp","field_tent"]:status="%d:%02d"%[int(g.air)/60,int(g.air)%60]
	if g.kind=="rock_jack":status="%.1f m"%g.height
	b.row("tool/"+cmd[0],cmd[1],Parts.KIT[g.kind][6],hint,cmd[1],"",status,LIVE,{"part":g.kind})
	if g.kind=="field_tent":b.row("tool/fill","Fresh oxygen","Fit 1 oxygen pack","Bring tank pressure back to ten minutes. Remaining gas is vented before changing cylinders.","Fill")
	b.row("tool/pack","Pack equipment","Carry in backpack","Only full lamps and oxygen systems can be packed. Refill here before moving an appliance. A prop cannot be removed during a rescue.","Pack","Mark")
	if g.kind=="strata_probe":b.row("back","Timeline","Continue investigation","Open the matching site in the Survey log to review your findings.","Survey")

static func _station(b,r,i:int)->void:
	var s=r.story
	var q:Dictionary=s.progress[i]
	var underground:bool=b.context.get("below",false)
	var point:Vector3=s.records[i] if underground else s.posts[i]
	var next:Dictionary=s.destination(i)
	var here:bool=r.reach(point,4.8) and not r.inside and not r.driving and not r.in_tent
	b.heading(Parts.TITLES[i],Parts.BADGES[i]+"     /     "+Parts.ROLES[i],FIELDS,false)
	if not s.unlocked(i):
		b.row("back","Carrier locked","No telemetry",_prerequisite(i),"Back")
		return
	if b.tab:
		b.row("track","Survey lead",Parts.TITLES[i],Parts.LEADS[i],"Mark","",_km(b,next.pos),LIVE,{"dossier":i})
		if q.phase:b.row("plate","2038   /   "+FOCUS[i],"Commissioning log",Parts.OLD[i],"Review","",Parts.BADGES[i],NEW,{"dossier":i})
		if q.log:b.row("voice","2071   /   Field recorder","Sable expedition",Parts.NEW[i]+"\n\n“"+Parts.VOICE[i]+"”","Replay","","SABLE",LIVE,{"dossier":i})
		return
	var use_key:="record" if underground else "read"
	if i==4 and s.rescue in ["escort","aboard","window"]:
		if s.rescue=="window" and underground and here:
			b.row("escort","Escort the surveyors","Refuge handoff","Walk back through the cave. Keep the team close. Board both at Wayfarer’s rear hatch before the transfer expires.","Begin escort","","%d s"%ceili(s.left),NEW)
		else:
			b.row("destination",r.next_occupant(),"Extraction","Return to the rear suit lock to receive both surveyors. Unload beside a commissioned clinic at a staffed Hearth.","Mark","",str(ceili(s.left))+" s" if s.left else "SEATED",LIVE)
		if s.rescue!="aboard":b.row("cancel","Return to refuge","Keep both surveyors safe","Stop this attempt and return to self-contained life support. New transfer packs will be needed.","Review")
	elif q.phase==0 or q.phase==1:
		if here and underground==(q.phase==1):
			b.row(use_key,"Read the recorder" if underground else "Inspect "+Parts.ROLES[i],"2071   /   Last watch" if underground else "2038   /   Commissioning",("Deploy a seismic staff from Kit within 42 m. Use the lamp to read the plate. Shore unsafe ground before opening the recorder." if underground else Parts.LEADS[i]),"Read","",Parts.BADGES[i],NEW,{"dossier":i})
		if q.phase==1:b.row("kit","Field equipment","Plant tools from your pack","Scan with a seismic staff and illuminate the recorder. Deploy a roof prop if the instrument detects movement.","Open kit")
	elif q.phase==2 and here and not underground:
		b.row("rebuild",Parts.TASKS[i],"Rebuild the instrument",_cost(b,Parts.REPAIR[i],point),"Install","","REPAIR",NEW)
	elif q.phase==3 and here and not underground:
		for a in 2:
			b.row("axis/%d"%a,s.HEADS[i][a],"Select a setting",s.INSTRUCTIONS[i],"Increase","Decrease",str(q.setting[a])+s.UNITS[i][a],LIVE,{"instrument":i,"axis":a})
		b.row("test","Test both circuits","Uses 1.2% suit charge",s.INSTRUCTIONS[i],"Test","","%d runs"%q.trials,NEW,{"instrument":i})
	elif q.phase==4 and here and not underground:
		for side in Parts.LINK[i].size():
			var accept:bool=b.context.get("commit",-1)==side
			var proof:String=r.story.readiness(r) if i==4 else "Your choice is permanent."
			if i==4 and not proof:proof="Start a seven-minute transfer. The crew are safe until you do."
			b.row("result/"+str(side),Parts.LINK[i][side],"Check transfer" if i==4 else "Permanent installation",Parts.RESULT[i][side]+"\n\n"+_cost(b,Parts.BILLS[i][side],point)+"\n"+proof,"Start rescue" if accept and i==4 else ("Confirm" if accept else "Review"),"Cancel" if accept else "","REVIEW" if accept else "A" if side==0 else "B",NEW)
	elif q.phase==5:
		b.row("track",Parts.LINK[i][q.result],"In service",Parts.RESULT[i][q.result],"Mark","",Parts.BADGES[i],LIVE,{"dossier":i})
		if s.done(2,1) and i==2:
			var stamp:=floori(r.w.elapsed/600.)
			var pair:Array=s.EXCHANGE[stamp%s.EXCHANGE.size()]
			b.row("trade","Yard exchange","One trade per ten-minute shift",_cost(b,pair[0],s.posts[i])+"\nReceive    "+r.w.goods(pair[1]),"Trade" if stamp>s.last_exchange else "Wait","",_km(b,s.posts[i]),NEW)
		if i==2 and not q.result:
			for end in 2:b.row("portal/"+str(end),"West approach" if not end else "East approach","Southern crossing","Mark this portal. Enter on foot or build your own rail through the cut.","Mark")
	if q.phase<5 and not (i==4 and s.rescue):
		b.row("track",s.NEXT[q.phase],next.name,Parts.LEADS[i] if not q.phase else Parts.OLD[i] if q.phase==1 else Parts.NEW[i],"Mark","",_km(b,next.pos),LIVE,{"dossier":i})
	if q.phase>0:b.row("notes","Accounts","Read the evidence",Parts.NEW[i] if q.log else Parts.OLD[i],"Read")

static func _prerequisite(i:int)->String:
	match i:
		1,2:return "Recover the Silver Lung recorder."
		3:return "Compare the Orrery and Relay Eight recordings."
		4:return "Bring the four surface stations back into service."
	return "The intake has stopped transmitting."

static func _survey(b,r)->void:
	for i in 5:
		var q:Dictionary=r.story.progress[i]
		var yes:bool=r.story.unlocked(i)
		var next:Dictionary=r.story.destination(i)
		var stage:String=r.story.NEXT[q.phase] if yes else "No signal"
		if i==4 and r.next_occupant():stage=r.next_occupant()
		var hint:String=_prerequisite(i)
		if yes:
			hint=Parts.LEADS[i] if not q.phase else Parts.OLD[i] if q.phase==1 else Parts.NEW[i]
			if q.phase==5:hint=Parts.RESULT[i][q.result]
		b.row("site/%d"%i,Parts.TITLES[i],stage,hint,"Inspect" if yes else "Requirement","Mark" if yes else "",_km(b,next.pos) if yes else "—",LIVE if yes else D.SILVER,{"dossier":i})
	b.row("kit","Traverse kit","Lamps, ropes and survey gear","The teams were surveying in deep shade. Bring a seismic staff, a light, a roof prop and spare charge.","Open kit")
	b.row("weather",r.weather.sky(r.w),"Surface conditions",r.weather.status(r)+"\nPlan a shielded stop before a solar event.","Forecast")

static func _car(b,r)->void:
	if not r.car:
		b.row("design","Wayfarer W8","Mobile pressure laboratory",Parts.VEHICLE.description,"View design","","ERA 5",NEW,{"wagon":true})
		return
	var v:Dictionary=r.car
	var w=r.w
	var kg:float=w.pilot.mass(v.stock)
	if b.tab==0:
		if r.story.rescue in ["escort","aboard"]:
			b.row("board" if r.story.rescue=="escort" else "land",r.next_occupant(),"Rescue pallet","Bring both to the rear suit lock before the countdown. Park within 48 m of a staffed clinic to transfer them safely.","Board team" if r.story.rescue=="escort" else "Transfer","","2 / 2",NEW)
		if not r.inside:
			b.row("hatch","Rear suit lock","Pressure transfer","Walk to the orange double doors on the back. Board in your suit. The inner seal releases after the air cycle.","Enter","Mark",_km(b,r.mobile.transform*r.mobile.OUT),LIVE,{"wagon":true})
		else:
			b.row("driver","Driver’s station","Forward console","Face the windscreen from the end of the aisle. Drive with the normal vehicle controls. Brake before leaving the seat.","Stand up" if r.driving else "Drive","","W8",NEW,{"wagon":true})
			b.row("hatch","Rear suit lock","Cycle outside","Approach the rear doors. Your suit seals before the lock opens.","Leave cabin")
			b.row("sleep","Recovery bunk","90 s air   /   1 kWh","Recover up to 15 health from one rest cycle.","Rest","","+15",LIVE)
		b.row("refill","Refill suit","Transfer air","Draw from cabin oxygen. Leave a 60-second reserve and spend 0.25 kWh.","Refill","","%d s"%v.air,LIVE)
		b.row("oxygen","Cabin supply","Fit 1 oxygen pack","Each cylinder adds up to ten minutes, to a maximum of 30 minutes.","Replace","","%d s"%v.air,LIVE)
		b.row("battery","Traction battery","Fit 1 cell","Each cell supplies 12 kWh. The roof panel recharges a parked vehicle in direct light.","Replace","","%.1f kWh"%v.energy,NEW)
		b.row("reset","Drive breaker","Heat interlock","Drive heat above 100% isolates traction. Cool below 55% and reset before departing.","Reset" if v.tripped else "Check","","%d%%"%v.heat,NEW)
		b.row("waypoint","Locate Wayfarer","Track the rear hatch","Places a pin at the hatch. You can still scan independently.","Mark","",_km(b,v.p),LIVE)
	elif b.tab==1:
		for key:String in Parts.HARDPOINTS:
			var item:Array=Parts.KIT[key]
			var fitted:bool=r.has_module(key)
			var note:="%d of 2 sockets in use"%v.modules.size()
			b.row("module/"+key,item[0],note,item[7]+"\n\n"+("Removing returns the part to Pack." if fitted else _cost(b,{key:1},v.p)),"Remove" if fitted else "Fit","Recipe","FITTED" if fitted else "",LIVE if fitted else NEW,{"part":key})
	elif b.tab in [2,3]:
		var source:Dictionary=w.pilot.cargo if b.tab==2 else v.stock
		for key:String in source:
			b.row("cargo/"+key,w.item(key),"%d carried"%source[key],"Hold    %.1f / 1,650 kg\nPack    %.1f / %.1f kg\nTransfer up to the mass limit. Parked cargo is available to local construction."%[kg,w.pilot.load_kg(),w.pilot.load_limit],"Load stack" if b.tab==2 else "Take stack","One","×%d"%source[key],LIVE,{"part":key})
		if not source:b.row("waypoint","Empty","%.1f / 1,650 kg"%kg,"Carry solid cargo to the suit lock to transfer it.","Mark")
	else:
		b.row("research","Assay rack","Quarter kWh per analysis","With the field rack fitted, study recovered cores and expedition probes from the parked pressure cabin. Analysis uses the original sample.","Open research","","READY" if r.lab() else "OFFLINE",LIVE)
		for key:String in Cores.Assays.ASSAYS:
			if "core_"+key in w.pilot.cargo:
				b.row("assay/"+key,"Study "+w.item("core_"+key),"Field calibration",Cores.describe(w,key),"Analyse","","1",NEW)
		for id in w.ops.fragments:
			if w.ops.collection.Investigations.item_for(id):
				b.row("probe/"+str(id),w.item(w.ops.fragments[id]),"Recovered probe","The assay consumes the physical instrument and records its method.","Analyse")

static func populate(b)->void:
	var r=b.w.expeditions
	if b.context.has("gear"):_gear(b,r,b.context.gear)
	elif b.context.has("site_index"):_station(b,r,b.context.site_index)
	elif b.context.has("car"):
		b.heading("Wayfarer","W8    /    Mobile laboratory",LAB,false)
		_car(b,r)
	else:
		b.heading("Expeditions",r.weather.sky(r.w),NOTES,false)
		if b.tab==0:_survey(b,r)
		elif b.tab==1:_tools(b,r)
		elif r.car:
			b.row("vehicle","Wayfarer W8","Mobile laboratory",Parts.VEHICLE.description,"Inspect","Mark",_km(b,r.car.p),LIVE,{"wagon":true})
		else:_car(b,r)

static func _pin(b,q:Dictionary)->void:
	b.w.pilot.pin=q.duplicate(true)
	b.close()
	b.w.report("Expedition   /   Marked",q.name)

static func invoke(b,id:String,aux:bool)->void:
	var r=b.w.expeditions
	var s=r.story
	var i:int=b.context.get("site_index",-1)
	var below:bool=b.context.get("below",false)
	var gear:int=b.context.get("gear",0)
	var issue:=""
	var before:int=-1
	if i>=0:before=s.progress[i].phase
	if id.begins_with("site/"):
		i=int(id.get_slice("/",1))
		if not s.unlocked(i):b.tip(_prerequisite(i))
		elif aux:_pin(b,s.destination(i))
		else:b.child("expedition",{"site_index":i,"below":r.reach(s.records[i],4.8)})
		return
	if id.begins_with("deploy/") or id.begins_with("module/"):
		var kind:=id.get_slice("/",1)
		if aux:
			b.child("catalog",{"output":kind})
			return
		if id.begins_with("module/"):issue=r.module(kind)
		else:
			var was:int=r.serial
			issue=r.tools.deploy(kind)
			if was!=r.serial:
				b.finish(issue)
				return
	elif id.begins_with("gear/"):
		gear=int(id.get_slice("/",1))
		if gear not in r.kit:return
		if aux:_pin(b,{"pos":r.kit[gear].p,"name":Parts.KIT[r.kit[gear].kind][0]})
		else:b.child("expedition",{"gear":gear})
		return
	elif id.begins_with("tool/"):
		var cmd:=id.get_slice("/",1)
		if gear not in r.kit:return
		if cmd=="pin" or aux:
			_pin(b,{"pos":r.kit[gear].p,"name":Parts.KIT[r.kit[gear].kind][0]})
			return
		issue=r.tools.use(gear,cmd)
		if cmd=="pack" and gear not in r.kit:
			b.finish(issue)
			return
		if issue=="" and cmd in ["enter","ride"]:
			b.close()
			return
	elif id.begins_with("axis/") and i>=0:
		issue=s.turn(r,i,int(id.get_slice("/",1)),-1 if aux else 1)
	elif id.begins_with("result/") and i>=0:
		var side:=int(id.get_slice("/",1))
		if aux:b.context.erase("commit")
		elif b.context.get("commit",-1)!=side:
			b.context.commit=side
			issue="Check the outcome and parts before confirming"
		else:
			b.context.erase("commit")
			issue=s.decide(r,i,side)
	elif id.begins_with("cargo/"):issue=r.load_item(id.get_slice("/",1),(1 if b.tab==2 else -1)*(1 if aux else 100000))
	elif id.begins_with("assay/"):issue=Cores.teach(b.w,id.get_slice("/",1)) if r.lab() else "Fit and power the assay rack"
	elif id.begins_with("probe/"):issue=b.w.ops.collection.analyse_probe(b.w,id.trim_prefix("probe/")) if r.lab() else "Power the assay rack"
	elif id.begins_with("portal/") and s.done(2,0):
		_pin(b,{"pos":s.Crossing.WEST if id=="portal/0" else s.Crossing.EAST,"name":"South crossing"})
		return
	else:
		match id:
			"read","record":
				if i>=0:issue=s.read(r,i,below)
			"kit":
				b.child("expedition")
				b.change_tab(1)
				return
			"notes":
				b.change_tab(1)
				return
			"plate":
				b.change_tab(-1)
				return
			"back":
				b.back()
				return
			"voice":
				b.close()
				r.reply(i,true)
				return
			"rebuild":issue=s.rebuild(r,i)
			"test":issue=s.test(r,i)
			"trade":issue=s.trade(r)
			"escort":
				issue=s.escort(r)
				if s.rescue=="escort":
					b.finish(issue)
					return
			"board":issue=s.board(r)
			"land":issue=s.land(r)
			"cancel":
				if b.context.get("abort",false):
					s.abort(r)
					b.context.erase("abort")
					issue="Transfer stopped"
				else:
					b.context.abort=true
					issue="Use again to stop this attempt"
			"destination":
				if s.rescue=="aboard":
					var home:int=r.clinic()
					if home:_pin(b,b.w.works.site_pin(home))
					else:b.tip("Staff a clinic")
				elif s.rescue=="escort":_pin(b,{"pos":r.mobile.transform*r.mobile.OUT,"name":"Wayfarer   /   Lock"})
				else:_pin(b,s.destination(4))
				return
			"track":
				if i>=0:_pin(b,s.destination(i))
				return
			"waypoint","vehicle","hatch":
				if not r.car:return
				if aux or id=="waypoint":
					_pin(b,{"pos":r.mobile.transform*r.mobile.OUT,"name":"Wayfarer   /   Lock"})
					return
				if id=="vehicle":
					b.child("expedition",{"car":true})
					return
				issue=r.cycle()
				if not issue:
					b.close()
					return
			"driver":
				issue=r.seat()
				if not issue:
					b.close()
					return
			"battery","oxygen","refill","reset","sleep":issue=r.service(id)
			"research":
				b.child("research")
				return
			"design":
				if r.w.era()>=5:b.child("build",{"design":"wayfarer"})
				else:b.tip("Wayfarer opens in "+b.w.career.ERAS[5])
				return
			"weather":issue=r.weather.sky(r.w)
	if not b.visible:return
	b.rebuild()
	if before>=0 and before!=s.progress[i].phase:b.choose(0)
	if issue:b.tip(issue)

static func _meters(b,r:Rect2,q:Dictionary,i:int)->void:
	var s=b.w.expeditions.story
	var p:=r.position+Vector2(23.,35.)
	var width:=r.size.x-46.
	D.fit(b,p,"TEST    /    "+Parts.BADGES[i],19,width*.42,D.SILVER,b.strong)
	D.fit(b,p+Vector2.RIGHT*width*.4,s.reading(i),21,width*.6,D.MINT,b.strong,1.)
	for j in 2:
		var v:int=q.setting[j]
		var f:=p+Vector2(0.,42.+j*52.)
		D.fit(b,f,s.HEADS[i][j].to_upper(),18,width*.365,D.SILVER,b.strong)
		var step:=width*.61/7.
		for k in 7:
			var pos:=f+Vector2(width*.383+step*k,-19.)
			b.draw_rect(Rect2(pos,Vector2(step-5.,26.)),NEW if k==v else D.STEEL)
			D.fit(b,pos+Vector2.DOWN*20.,str(k),18,step-5.,D.INK if k==v else D.LIGHT,b.strong,.5,16)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var f=b.w.expeditions
	var s=f.story
	var i:int=e.details.get("dossier",-1)
	var head:String=e.note if e.note else b.section
	D.heading(b,r,head,e.name,e.readout,e.tint)
	var body:=r.grow_individual(0.,-134.,0.,0.)
	var h:=minf(192.,body.size.y*.438)
	if h<=122.:
		D.note(b,body,e.description,23,D.INK)
		return
	var screen:=Rect2(body.position,Vector2(body.size.x,h))
	b.draw_rect(screen,D.DARK)
	var inset:=screen.grow(-23.)
	var l:=inset.position
	var width:=inset.size.x
	if e.details.has("instrument"):
		i=e.details.instrument
		_meters(b,screen,s.progress[i],i)
	elif i>=0:
		var q:Dictionary=s.progress[i]
		D.fit(b,l+Vector2.DOWN*19.,"SURVEY   /   "+Parts.BADGES[i],21,width*.52,D.SILVER,b.strong)
		D.fit(b,l+Vector2(width*.49,19.),"MORROW    2038     •     SABLE    2071",18,width*.51,NEW,b.strong,1.,14)
		var pitch:=width/5.
		for k in 5:
			var pos:=l+Vector2(k*pitch,inset.size.y*.57)
			var complete:bool=q.phase>k
			var mark:=D.MINT if complete else (NEW if q.phase==k and s.unlocked(i) else D.STEEL)
			b.draw_rect(Rect2(pos,Vector2(pitch-7.,7.)),mark)
			D.fit(b,pos+Vector2.DOWN*32.,["PLATE","LOG","REPAIR","TEST","LIVE"][k],18,pitch-7.,mark if complete else D.SILVER,b.strong,0.,14)
	elif e.details.has("part"):
		var key:String=e.details.part
		var w=b.w
		D.Parts.draw(b,key,Rect2(l,Vector2.ONE*inset.size.y))
		var start:=l+Vector2(inset.size.y+24.,inset.size.y*.5)
		D.fit(b,start,w.item(key),26,width-inset.size.y-28.,D.LIGHT,b.strong)
		D.fit(b,start+Vector2.DOWN*33.,"%d in pack    /    %.1f kg each"%[w.pilot.cargo.get(key,0),w.pilot.items.get(key,{}).get("kg",0.)],22,width-inset.size.y-28.,D.SILVER)
	elif b.context.has("car") or e.details.has("wagon"):
		Charts.draw(b,"wayfarer",Rect2(l-Vector2(0.,13.),Vector2.ONE*(inset.size.y+26.)))
		var v:Dictionary=f.car
		var x:=inset.size.y+59.
		var pitch:=(width-x)/3.
		var gauges:=[["AIR","%d s"%v.get("air",1800.)],["POWER","%d%%"%(v.get("energy",48.)*100./48.)],["CARGO","%d kg"%f.w.pilot.mass(v.get("stock",{}))]]
		for j in 3:
			var start:=l+Vector2(x+j*pitch,inset.size.y*.47)
			D.fit(b,start,gauges[j][0],18,pitch-4.,D.SILVER,b.strong)
			D.fit(b,start+Vector2.DOWN*35.,gauges[j][1],27,pitch-4.,D.MINT,b.strong)
	else:
		D.fit(b,l+Vector2.DOWN*31.,f.weather.sky(b.w),28,width,NEW,b.strong)
		D.fit(b,l+Vector2.DOWN*69.,f.weather.status(f),22,width,D.LIGHT)
		var phase:=fposmod(b.w.net.clock,2160.)/2160.
		b.draw_rect(Rect2(l+Vector2.DOWN*(inset.size.y-11.),Vector2(width,7.)),D.STEEL)
		b.draw_rect(Rect2(l+Vector2(1860./2160.*width,inset.size.y-11.),Vector2(width*90./2160.,7.)),D.ORANGE)
		b.draw_rect(Rect2(l+Vector2(width*phase,inset.size.y-16.),Vector2(4.,17.)),D.LIGHT)
	D.note(b,body.grow_individual(0.,-h-18.,0.,0.),e.description,24,D.INK)
