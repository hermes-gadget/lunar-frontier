extends RefCounted
## Every physical find has one owner. Installed samples live with the
## machine, stored ones with an actual bench, and carried ones in the pack.
## Analysis consumes a scientific instrument and retains its serial number.
const Survey=preload("res://scripts/frontier/geo/survey.gd")
const Catalog=preload("res://scripts/frontier/industry/catalog.gd")
const Network=preload("res://scripts/frontier/industry/network.gd")
const Investigations:=preload("res://scripts/frontier/sim/investigations.gd")
const CATEGORIES=Survey.FIELD
static var _methods:={}
# Fragments of the pre-landing survey, indexed by log serial. Earlier
# editions repeated the first ten. Keep their signal types in each set
# since a saved lead can already be pinned or recovered.
const LEGACY_COUNT:=10
const NOTE_TITLE:="%02d    %s"
const RECORDS:=[
	["A second reflection","crystal","We kept chasing two echoes from the same patch of ground. Turning off the repeater made no difference. Bring a clean sample bag."],
	["Last light","instrument","The shadow beat us back to the rover. The tripod is still out there with three nights of data in its recorder."],
	["The dark grains","inclusion","Most of the sample melted in the furnace. A dark grain survived six passes. There is more of it along the traverse."],
	["Tripod number two","instrument","I left the spare sensor on its legs. If the dust has covered its panel, the orange case should still be visible."],
	["Quiet channel","crystal","Listen on the sampler lead. That steady tone is coming from the rock under the housing. We marked the strongest reading."],
	["Cold crucible","inclusion","After cooldown I found the same bright specks in the slag. Set the separator a little slower on the next run."],
	["End of the reel","instrument","We ran out of tether here. The next instrument on the line still has its own recorder. Collect the whole unit."],
	["Crystal face","crystal","The cutter shook hard as we crossed the vein. The fracture surface catches the low Sun at a very narrow angle."],
	["Third tray","inclusion","Tray three came back heavier. I checked the balance twice. Something in the fines is holding metal that we usually lose."],
	["A way home","instrument","The bearing runs past an old survey post. I marked our last working receiver before we started the return walk."],

	# 11–20
	["Concert pitch","crystal","Mara brought a tuning fork in her sock. She put it on the pickup and the tall crystal answered a shade flat."],
	["The lens cap","instrument","First picture of the Moon. Lovely close-up of a lens cap. Dom is walking back to the camera."],
	["Shop sample","inclusion","Bev used to run the night furnace at Hull. She took one look at the black flecks and asked for our waste bin."],
	["Family portrait","instrument","Kit asked for a picture of all three of us. We stood in front of the survey camera till our knees hurt."],
	["The missing corner","crystal","I can fit the chip in my glove back onto the crystal. The two pieces give the same note on the probe."],
	["Half a button","inclusion","A little button of metal rolled out of the cold slag. Bev cut it in two and gave me the half with the dark core."],
	["Trouble with sums","instrument","The counter trips every time I walk past the lens. Please subtract seven. Eight."],
	["A stiff wrist","crystal","Felt a buzz through the handle and blamed my wrist bearing. I swapped hands. Still there, right on the crystal."],
	["Borrowed sieve","inclusion","Galley wants its tea strainer back. Still picking black grains out of the mesh. Write off one strainer."],
	["The good eye","instrument","Dom's reading glasses are in the lid of the optical unit. He signed the wrong box on my time sheet."],

	# 21–30
	["Bad tooth","crystal","I booked a dental check. Mara put a pickup on the crystal and found the exact pitch I'd been feeling in my jaw."],
	["Room for boots","instrument","'Get that camera out of my footwell.' Dom took me at my word. It's still taking pictures out there."],
	["Glove print","inclusion","A perfect thumbprint in the ash tray. Every ridge lined with little grains that refused to melt."],
	["Dear Kit","instrument","See that white blur on every sixth frame? Your dad is trying to brush the dust off the camera with his elbow."],
	["Tracing paper","crystal","Three pickups on the same crystal. Hold the plots up to the light and all three peaks line up."],
	["Night rates","inclusion","Bev says where she worked they paid by the recovered kilo. She's been weighing the black chips on her meal break."],
	["Lost hour","instrument","Watch stopped. Set it by the survey clock. Blame the instrument if I miss supper."],
	["Small hours","crystal","Kept hearing a high E in my bunk. I'd left the contact mic on that crystal patched into the cabin speaker."],
	["The apprentice","inclusion","Bev let me pour today. I tipped too far. The last little lump of slag left a black seed in the mould."],
	["Sunday call","instrument","One frame a minute for 24 hours. Play the camera file at 24 frames a second. I promised Kit a day in a minute."],

	# 31–40
	["First snow","crystal","The frost on our cold box glittered. One patch kept glittering once it warmed up. Crystal dust on the gasket."],
	["A little to port","instrument","Left the imager tilted on purpose. Line that diagonal scratch up with the horizon to match the old frames."],
	["Black pepper","inclusion","Dom, I labelled the jar lids as well. Please stop calling the refractory grains 'pepper' on open comms."],
	["Filed under feet","instrument","We pointed the optics down to measure wheel slip. I now know the tread of Mara's left boot by heart."],
	["The split","crystal","That broad crystal is two slivers pressed together. A single tap on the base gives two clean peaks on the trace."],
	["Furnace lining","inclusion","We broke up a worn liner to see what kept it whole. The dark inclusions stand proud where the rest has worn away."],
	["Orange peel","instrument","Kit asked what the Moon smells like. I opened the camera case in the cabin. Orange peel. Thanks, Dom."],
	["Duet","crystal","Mara held her fork against the pickup. I ran the probe along the crystal until I could play the other part."],
	["On the cuff","inclusion","A bead of waste lodged in my cuff. It split open in the lock and there was a bright ring round a black centre."],
	["Mileage","instrument","A wheel spun in the dust. The odometer insists we went twice as far as the camera shows."],

	# 41–50
	["Ten seconds","crystal","That's how long the crystal kept the needle moving after I cut the drive."],
	["Reverse gear","instrument","Camera bracket went on upside down. Dom turned the monitor over, backed out on the first try and handed it back."],
	["Rainy day fund","inclusion","All month Bev's been saving the hard grains from the slag. Just tipped a whole mint tin of them onto my bench."],
	["Another passenger","instrument","Something kept tripping the motion sensor. We played it back. The loose end of my tether waving at us."],
	["Splint","crystal","Probe handle split. A spoon and two clips held it together long enough to trace the resonant patch."],
	["Brown line","inclusion","Don't skim the brown band off the melt too soon. Cut through it cold and you can see where the dense grains settle."],
	["Thumbs up","instrument","Mara lost her radio. She knew which camera we were watching and gave us a thumb as big as the screen."],
	["Bone conduction","crystal","Glove on the probe, knuckles against my helmet. I could feel the crystal humming through the shell."],
	["Foundry trick","inclusion","Bev tipped the tray very slowly. The light flakes moved first. The heavy black stuff made a neat little crescent."],
	["A promise","instrument","If the radios go out again we meet at the survey unit. All three of us signed the inside of its lid."],

	# 51–60
	["Understudy","crystal","The mill motor kept hunting. Mara fitted a sliver of crystal as a timing reference. Smooth as butter now."],
	["Open wide","instrument","The camera caught Dom yawning behind his visor. We've used that frame to prove the focus is finally right."],
	["Second helping","inclusion","Same tailings as yesterday. With a hard grain in the recovery socket we got another spoonful of metal out."],
	["Cheap seats","instrument","Watched the eclipse on the tiny monitor in the lock. Bless whoever aimed that survey camera."],
	["Hot motor","crystal","Mara got the press running faster with the crystal in place. I got a very warm seat on the other side of the wall."],
	["Bench space","inclusion","The furnace and Bev's recovery rig shared a radiator right up to the third test with those grains. Red lamp again."],
	["Spare birthday","instrument","Dom isn't sure which date counts up here. We recorded a birthday wave for Kit on the camera two days running."],
	["Piano wire","crystal","Mara used to tune school pianos. She can tell a loose probe lead from a cracked crystal with her eyes shut."],
	["Small change","inclusion","Broke the seal on the mint tin. Bev's grains got us enough metal out of the scrap to turn a new shaft collar."],
	["Homework","instrument","Kit's class wants to know how tall the camera is. I've sent them the sun angle and a picture of its shadow."],

	# 61–70
	["The slow blink","crystal","Point the strobe at the cut face. At just the right frequency a bright line hangs still across the crystal."],
	["One eye shut","instrument","Dom, try the right lens this time. The left one is looking through my thumbprint."],
	["Rent","inclusion","Bev claims the corner of my tray where the hard grains collect. In return I get first pick of the metal she saves."],
	["Rover school","instrument","The survey camera recorded Mara's first attempt at reversing a trailer. She's asked for the only copy."],
	["Stowaway","crystal","We spent an hour tracking a signal that moved with us. A chip from that crystal had wedged itself under a runner."],
	["The house key","inclusion","The black grain scratched my key clean through the brass plating. First time I've used the key since we left Earth."],
	["Proof of delivery","instrument","Trailer dead between the marks. Survey camera facing the other way. You'll have to take Dom's word for it."],
	["Backbeat","crystal","Tapped out Kit's clap game on the probe. The crystal held the last beat so long I came in early on the next round."],
	["Parcel for Hull","inclusion","Bev wants a piece of the inclusion sent to her old shift. Her exact words were 'See if they can melt that.'"],
	["The short lead","instrument","Two perfectly good sensors and one short cable. We've left the second unit taking its readings on local storage."],

	# 71–80
	["Leave a gap","crystal","Crystal tuned, press at full speed. We spent the next hour shifting crates away from the radiator. Give it room."],
	["The fourth chair","instrument","Kit drew our galley from a camera still and put a fourth chair in. Says somebody will come to relieve us one day."],
	["Witness sample","inclusion","I polished half the dark grain flat and left the other half rough. Bev wants the new people to see both sides."],
	["A line of dots","instrument","Those dots stayed on the same patch of rock when I rolled the camera. Scratch one theory about bad pixels."],
	["School hall","crystal","Mara's mum asked how long a crystal holds a note. Longer than the school piano, even with the pedal down."],
	["Still sharp","inclusion","The same inclusion has survived every furnace run. The recovery jig is on its third set of jaws."],
	["Eight seconds","instrument","Lovely shot of Mara and Bev. That's my elbow. I had eight seconds to get round from behind the survey camera."],
	["Hand luggage","crystal","Six samples fit the return box. We voted to leave this crystal in place for whoever puts a mill here."],
	["Light packing","inclusion","Took the dead weight out of the sample box. Bev put the inclusions straight back in and took out my spare boots."],
	["Place setting","instrument","Last frame on the survey camera. Mara, Bev and me at the galley table. Kit asked us to save you a seat."]
]

var drawers:={}
var studies:={}
var credits:={}
var surveys:={}
var notes:={}
var echoes:={}
var evidence:={}
var receiver:=Investigations.new()

func _records()->Dictionary:
	return {"drawers":drawers,"studies":studies,"credits":credits,"surveys":surveys,"notes":notes,
		"echoes":echoes,"evidence":evidence}

func snapshot()->Dictionary:
	var data:=_records()
	receiver.save(data)
	return data

func restore(data:Dictionary)->void:
	receiver=Investigations.new()
	receiver.restore(data)
	for key in _records():set(key,data.get(key,{}))
	echoes=echoes.duplicate()
	evidence=evidence.duplicate()
	# Update only a verbatim repeat. Preserve the surveyed site even when
	# the player has since collected its sample, or excavated the area.
	notes=notes.duplicate(true)
	for serial:String in notes:
		var number:=int(serial.get_slice("_",1))
		if number<LEGACY_COUNT or number>=RECORDS.size():continue
		var old:Array=RECORDS[number%LEGACY_COUNT]
		var entry:Dictionary=notes[serial]
		if entry.title==NOTE_TITLE%[number+1,old[0]] and entry.text==old[2]:
			entry.title=NOTE_TITLE%[number+1,RECORDS[number][0]]
			entry.text=RECORDS[number][2]

func benches(w:Node)->Array:
	var ids:Array=w.hab.stations_at(w.actor.position,"lab")
	ids.sort_custom(func(a,b):
		return w.actor.position.distance_squared_to(w.hab.pieces[a].pos)<w.actor.position.distance_squared_to(w.hab.pieces[b].pos))
	return ids

static func research_hold(w:Node)->String:
	return w.districts.research_hold() if w.get("districts") else ""

func analyse_probe(w:Node,serial:String)->String:
	return Investigations.analyse(w,self,serial)

func store(w:Node,serial:String)->String:
	var local:=benches(w)
	if local.is_empty():return "Enter a powered, breathable lab"
	var item:String=w.ops.fragments.get(serial,"")
	if item=="" or w.pilot.take(item,1)!=1:return "Find no longer in pack"
	w.ops.fragments.erase(serial)
	var id:int=local.front()
	var slot:Dictionary=drawers.get_or_add(id,{})
	slot[serial]=item
	return "Stored at bench %03d   ·   "%id+w.item(item)

func withdraw(w:Node,id:int,serial:String)->String:
	if id not in benches(w):return "Visit the room with bench %03d"%id
	var item:String=drawers.get(id,{}).get(serial,"")
	if item=="":return "Find no longer in storage"
	if w.pilot.retain(item,1)!=1:return "Make room in your pack"
	w.ops.fragments[serial]=item
	_remove(id,serial)
	return "Collected "+w.item(item)

func _remove(id:int,serial:String)->void:
	drawers[id].erase(serial)
	if drawers[id].is_empty():drawers.erase(id)

func locate_instrument(w:Node)->Dictionary:
	var local:=benches(w)
	if local.is_empty():return {}
	var serial:Variant=w.ops.fragments.find_key("instrument")
	if serial!=null:return {"id":0,"serial":serial}
	for id in local:
		serial=drawers.get(id,{}).find_key("instrument")
		if serial!=null:return {"id":id,"serial":serial}
	return {}

func _consume(w:Node,source:Dictionary)->bool:
	if source.is_empty():return false
	if source.id:
		_remove(source.id,source.serial)
	else:
		if w.pilot.take("instrument",1)!=1:return false
		w.ops.fragments.erase(source.serial)
	return true

func study(w:Node,key:String)->String:
	if key not in w.net.recipes or not w.net.recipes[key].alternate:return "Select an alternate method"
	if w.net.recipes[key].get("expedition",false):return "Analyse the expedition probe in Finds"
	if w.net.learned.has(key):return "Method already known"
	var hold:=research_hold(w)
	if hold:return hold
	if benches(w).is_empty():return "Requires an analysis bench in this room"
	var source:=locate_instrument(w)
	if not _consume(w,source):return "Bring a scientific instrument to this lab"
	studies[source.serial]=key
	w.net.learned[key]=true
	w.ops.history.append("Research · "+w.net.recipes[key].name)
	return "Learned "+w.net.recipes[key].name

func credit_limit(w:Node)->int:
	# Do not let a repeat study consume the last instrument needed to
	# complete the full methods catalogue.
	var count:=0
	for recipe in w.net.recipes.values():
		if recipe.alternate and not recipe.get("expedition",false):count+=1
	return CATEGORIES.instrument-count

func confirm_study(w:Node,key:String)->String:
	if not w.net.learned.has(key) or not w.net.recipes.get(key,{}).get("alternate",false):return "Analyse this method first"
	if w.net.recipes[key].get("expedition",false):return "Expedition probes cannot be studied twice"
	var hold:=research_hold(w)
	if hold:return hold
	if credits.size()>=credit_limit(w):return "Reserve remaining instruments for new methods"
	var source:=locate_instrument(w)
	if not _consume(w,source):return "Bring a scientific instrument to this lab"
	credits[source.serial]=key
	return "One survey credit   ·   Redeem at a Survey terminal"

func remaining()->int:return credits.size()-surveys.size()

func _lead(w:Node,anchor:Vector3,item:String)->String:
	var claimed:={}
	for entry in notes.values():claimed[entry.target]=true
	var signals:Array=w.geo.nearest(item,anchor,1,"rare",claimed)
	if signals.is_empty():signals=w.geo.nearest(item,anchor,1,"rare")
	if not signals.is_empty():return signals.front().id
	# With the entire category collected, show the closest matching site
	# as recovered. A field record is never its own scientific find.
	var closest:=""
	var best:=INF
	for site:Dictionary in w.geo.deposits:
		if site.kind!="rare" or site.item!=item:continue
		var distance:=anchor.distance_squared_to(site.pos)
		if distance<best:
			best=distance
			closest=site.id
	return closest

func transcribe(w:Node,serial:String)->String:
	if w.ops.fragments.get(serial)!="log":return "Field record unavailable"
	var found:Dictionary=w.geo.survey.catalog.get(serial,{})
	if found.is_empty():return "Record has no survey reference"
	var number:=int(serial.get_slice("_",1))
	var record:Array=RECORDS[number]
	var target:=_lead(w,found.anchor,record[1])
	if target=="":return "Record has no survey reference"
	if w.pilot.take("log",1)!=1:return "Bring the record with you"
	w.ops.fragments.erase(serial)
	notes[serial]={"target":target,"title":NOTE_TITLE%[number+1,record[0]],"text":record[2]}
	return "Filed in Records   ·   "+str(record[0])

func chart(w:Node,item:String)->String:
	if not w.career.room_here(w,"observatory"):return "Visit a powered Survey terminal"
	if remaining()<=0:return "Confirm a known method at the lab first"
	if item not in CATEGORIES:return "Choose a survey target"
	var detected:Array=w.geo.nearest(item,w.actor.position,1,"rare",w.pilot.visited)
	if detected.is_empty():return "No uncharted signal of this type"
	var d:Dictionary=detected.front()
	surveys[d.id]=true
	w.pilot.visited[d.id]=true
	w.pilot.pin=d.duplicate()
	return ""

static func _register(taken:Dictionary,seen:Dictionary,serial:Variant,item:Variant)->bool:
	if not serial is String or not item is String:return false
	if item in Investigations.SITES:
		if serial!=Investigations.SITES[item].id:return false
	else:
		if item not in CATEGORIES:return false
		var number:=int(serial.get_slice("_",1))
		if number<0 or number>=CATEGORIES[item] or serial!="%s_%03d"%[item,number]:return false
	if seen.has(serial) or not is_same(taken.get(serial),1):return false
	seen[serial]=true
	return true

static func valid(state:Dictionary)->bool:
	if not state.get("ops",{}) is Dictionary:return false
	var ops:Dictionary=state.get("ops",{})
	if not state.get("freight",{}) is Dictionary or Investigations.untracked(state.get("freight",{}).get("cargo",{})):return false
	var orbital:Variant=state.get("orbit",{})
	if not orbital is Dictionary or not orbital.get("specimens",{}) is Dictionary or not orbital.get("locker",{}) is Dictionary:return false
	var finds:=CATEGORIES.keys()+Investigations.SITES.keys()
	if not ops.has("collection"):
		if orbital.get("specimens",{}):return false
		for key in finds:
			if orbital.get("locker",{}).has(key):return false
		return Investigations.legacy(state)
	if not ops.collection is Dictionary or not ops.get("fragments") is Dictionary or not ops.get("part_ids") is Dictionary:return false
	var data:Dictionary=ops.collection
	for key in ["drawers","studies","credits","surveys","notes"]:
		if not data.get(key) is Dictionary:return false
	for name in ["geography","construction","industry","pilot"]:
		if not state.get(name) is Dictionary:return false
	if not state.pilot.get("cargo") is Dictionary:return false
	if not state.geography.get("taken") is Dictionary or not state.construction.get("sites") is Dictionary:return false
	if not state.industry.get("machines") is Dictionary or not state.industry.get("learned") is Dictionary:return false
	if _methods.is_empty():
		for recipe in Catalog.new().recipes.values():
			if recipe.alternate and not recipe.get("expedition",false):_methods[recipe.id]=true
	if data.credits.size()>CATEGORIES.instrument-_methods.size():return false
	var seen:={}
	var counts:={}
	var taken:Dictionary=state.geography.taken
	for serial in ops.fragments:
		var item:Variant=ops.fragments[serial]
		if not _register(taken,seen,serial,item):return false
		counts[item]=counts.get(item,0)+1
	for key in finds:
		if counts.get(key,0)!=state.pilot.cargo.get(key,0):return false
	counts.clear()
	for serial in orbital.get("specimens",{}):
		var item:Variant=orbital.specimens[serial]
		if not _register(taken,seen,serial,item):return false
		counts[item]=counts.get(item,0)+1
	for key in finds:
		if counts.get(key,0)!=orbital.get("locker",{}).get(key,0):return false
	for cache in state.get("caches",{}).values():
		if not cache is Dictionary or not cache.get("specimens",{}) is Dictionary:return false
		if not cache.get("stock",{}) is Dictionary:return false
		var grouped:={}
		for serial in cache.get("specimens",{}):
			var item=cache.specimens[serial]
			if not cache.get("rescue",false) or not _register(taken,seen,serial,item):return false
			grouped[item]=grouped.get(item,0)+1
		for key in finds:
			if grouped.get(key,0)!=cache.get("stock",{}).get(key,0):return false
	for id in data.drawers:
		if not id is int or not state.construction.sites.get(id) is Dictionary:return false
		if state.construction.sites.get(id,{}).get("kind") not in ["lab","workshop"]:return false
		if not data.drawers[id] is Dictionary or data.drawers[id].is_empty():return false
		for serial in data.drawers[id]:
			if not _register(taken,seen,serial,data.drawers[id][serial]):return false
	for id in ops.part_ids:
		if not id is int or not ops.part_ids[id] is Dictionary:return false
		if not state.industry.machines.get(id,{}) is Dictionary:return false
		for name in ops.part_ids[id]:
			if name not in ["crystal","inclusion"]:return false
		for key in ["crystal","inclusion"]:
			var ids:Variant=ops.part_ids[id].get(key,[])
			if not ids is Array or ids.size()>3:return false
			var m:Dictionary=state.industry.machines.get(id,{})
			if not is_same(ids.size(),m.get("boost" if key=="crystal" else "recovery",0)):return false
			for serial in ids:
				if not _register(taken,seen,serial,key):return false
	for id in state.industry.machines:
		if not state.industry.machines[id] is Dictionary:return false
		var m:Dictionary=state.industry.machines[id]
		if Investigations.untracked(m.get("stock",{})) or Investigations.untracked(m.get("batch",{})):return false
		if not Network.valid_recovery(m):return false
		if (m.get("boost",0) or m.get("recovery",0)) and not ops.part_ids.has(id):return false
	var studied:={}
	for results in [data.studies,data.credits]:
		for serial in results:
			var method:Variant=results[serial]
			if not method is String or method not in _methods or not is_same(state.industry.learned.get(method),true):return false
			if not _register(taken,seen,serial,"instrument"):return false
			if is_same(results,data.studies):
				if studied.has(method):return false
				studied[method]=true
	for serial in data.notes:
		if not _register(taken,seen,serial,"log"):return false
		var record:Variant=data.notes[serial]
		if not record is Dictionary or not record.get("title") is String or not record.get("text") is String:return false
		if not _signal_id(record.get("target")):return false
	for serial in data.surveys:
		if not _signal_id(serial) or not is_same(data.surveys[serial],true):return false
	# Older saves only kept the names of learned methods. They may
	# account for one spent instrument each, never a second copy.
	var legacy:=0
	for id in taken:
		if not id is String:return false
		if id.get_slice("_",0) not in CATEGORIES or id in seen:continue
		if not _signal_id(id) or not id.begins_with("instrument_") or not is_same(taken[id],1):return false
		legacy+=1
	if not Investigations.valid(data,taken,seen,state.industry.learned):return false
	if legacy+studied.size()>state.industry.learned.size()-data.get("evidence",{}).size():return false
	return data.surveys.size()<=data.credits.size()

static func _signal_id(serial:Variant)->bool:
	if not serial is String:return false
	var item:String=serial.get_slice("_",0)
	if item not in CATEGORIES:return false
	var number:=int(serial.get_slice("_",1))
	return number>=0 and number<CATEGORIES[item] and serial=="%s_%03d"%[item,number]
