extends RefCounted
## A programme receipt is a view of the completed shipment. The next
## order uses the live manifest, even while the receipt is being read.
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const FLOW:={
	2:["smelter","assembler","Furnace to precision cell","Smelt iron blooms with basalt for steel. Feed steel and dry bearings to a precision cell to make gears."],
	3:["purifier","electrolyser","Water and oxygen","Purify ice, then feed the water to an electrolyser. Leave room for both gases."],
	4:["terminal","lab","Link two settlements","Staff a lab. Supply town by cargo runs or local industry and prove backup power."],
	5:["roadheader","bore","Mine below the surface","Bring a Gallery borer to a deep seam, or bring a core home for local processing."],
	6:["receiver","cold","Prepare flight propellant","Keep 75 kW available on the cryogenic plant’s grid for one continuous minute."],
	7:["assembly_hall","pad","Commission the spaceport","Connect the assembly hall, telemetry and launch apron. Check the tanker and both propellants."],
	8:["shipworks","pad","Assemble Halcyon","Fit five sections at Cairn before sending the first paid tanker."],
	9:["kestrel","terminal","Surface contracts","Keep flying tankers or supply optional contracts from Hearth and the depots."]
}
const INK:=Color("17252a")
const NOTE:=Color("4c6063")
const GREEN:=Color("206453")
const RULE:=Color("c5cec5")

const CARGO:={"frame":"frames","tiles":"tiles","steel":"billets","motor":"motors","gear":"gears",
	"clean_water":"water","oxygen_pack":"O₂ cartridges","controller":"controls","shield":"shields",
	"superalloy":"alloy","bit":"bits","flight_rack":"racks","guidance":"guidance set"}

# Keep all quantities in narrow desk rows. The full part names stay on
# the illustrated shipment and in the detailed parts plan.
# Read only the site and player position. Stock is quoted on review.
static func desk_label(w:Node,q:Dictionary)->String:
	if not q.id:return "Hearth or depot"
	var kind:="Depot" if q.site.kind=="depot" else "Hearth"
	# The default design has a map name even when the player hasn't
	# renamed this Hearth. Preserve the numeric fallback for depots.
	var label:String=w.works.site_name(q.id) if q.site.kind=="hearth" else q.site.get("label","")
	if label.is_empty() or label.length()>22:label="%s %03d"%[kind,q.id]
	var metres:String=Sounding.distance(q.distance)
	# A visor rounding 13.1 m to 13 m can imply the order is already in reach.
	if not q.near and q.distance<13.5:metres="%.1f m"%(maxf(13.1,q.distance))
	return label+" · "+metres

# Handover measures from the centre. Reaching the toe of the ramp can
# leave the desk just out of range, including at a standard-height door.
static func climbing(w:Node,q:Dictionary,feet:Vector3)->bool:
	if not q.id or q.near or q.site.kind!="hearth" or q.id not in w.hab.pieces:return false
	return w.works.walk_pin(w.works.site_pin(q.id),feet).get("hatch",false)

static func shipment_advice(w:Node,q:Dictionary)->String:
	if not q.id:return "Build Hearth or a depot to deliver. Partial deliveries count."
	if q.near:return desk_label(w,q)+". Review goods here. Partial deliveries count."
	if climbing(w,q,w.actor.position):return desk_label(w,q)+". Walk up the ramp. Review within 13 m."
	if q.site.kind=="hearth":return desk_label(w,q)+". Mark the ramp. Walk up to review within 13 m."
	return desk_label(w,q)+". Mark the desk, then review within 13 m. Partial deliveries count."

static func compact_bill(w:Node,bill:Dictionary)->String:
	var words:=PackedStringArray()
	for key in bill:
		var label:String=CARGO.get(key,w.item(key))
		if key=="chassis":label="chassis"
		words.append("%s %d"%[label.capitalize(),bill[key]])
	return " · ".join(words)

static func manifest(w:Node,era:int,compact:=false)->String:
	if not w.career.receipts.is_empty():
		var last:Dictionary=w.career.receipts.back()
		if last.era==era-1 and not last.delivered.is_empty():
			var parts:=PackedStringArray()
			for item in last.delivered:
				parts.append("%d %s"%[last.delivered[item],CARGO.get(item,w.item(item).to_lower())])
			var cargo:=" · ".join(parts)
			return cargo if compact else w.career.ERAS[era-1]+"   /   "+cargo
	return w.career.ERAS[era-1]+" complete"

static func _pair(b,r:Rect2,flow:Array,tint:Color)->void:
	var side:=minf(r.size.y,r.size.x*.41)
	for i in 2:
		var mid:=r.get_center()+Vector2.RIGHT*(i*2-1)*r.size.x*.28
		D.Prints.draw(b,flow[i],Rect2(mid-Vector2.ONE*side*.5,Vector2.ONE*side))
	var mid:=r.get_center()
	var arrow:=minf(r.size.x*.054,24.)
	b.line(mid-Vector2.RIGHT*arrow,mid+Vector2.RIGHT*arrow,tint,3.)
	b.chevron(mid+Vector2.RIGHT*arrow,Vector2.RIGHT,arrow*.50,tint,3.)

static func receipt(v,era:int)->Rect2:
	var w:Node=v.w
	var width:=minf(446.,v.span.x*.335)
	var flow:Array=FLOW[era]
	var x:=38.
	var r:=Rect2(x-12.,24.,width,245.)
	v._plaque(r)
	var usable:=width-30.
	var tick:=Vector2(x,49.)
	v.line(tick,tick+Vector2(6,6),v.ok,3.)
	v.line(tick+Vector2(6,6),tick+Vector2(17,-7),v.ok,3.)
	D.fit(v,tick+Vector2(27,0),manifest(w,era,true),20,usable-27.,v.ok,v.strong)
	D.fit(v,Vector2(x,82.),w.career.ERAS[era],29,usable,v.CERAMIC,v.strong)
	_pair(v,Rect2(x,102.,usable,88.),flow,v.warn)
	D.fit(v,Vector2(x,208.),flow[2],23,usable,v.CERAMIC,v.strong)
	var hint:String=w.controls.hint("log")+"   Orders      "+w.controls.hint("back")+"   Dismiss"
	D.fit(v,Vector2(x,244.),hint,20,usable,v.ok)
	return r

static func _tally(b,r:Rect2,due:Dictionary,stock:Dictionary)->void:
	var pitch:=minf(84.,r.size.y/maxi(1,due.size()))
	var row:=0
	for k in due:
		var y:=r.position.y+pitch*(row+.5)
		var actual:int=stock.get(k,0)
		var side:=minf(64.,pitch-10.)
		Art.specimen(b,k,Vector2(r.position.x+side*.5,y),side)
		D.fit(b,Vector2(r.position.x+side+16.,y),b.w.item(k),25,r.size.x-side-147.,INK,b.strong)
		D.fit(b,Vector2(r.end.x,y),"%d / %d"%[actual,due[k]],25,124.,GREEN if actual>=due[k] else NOTE,b.strong,1.)
		row+=1
		D.rule(b,Vector2(r.position.x,r.position.y+pitch*row),r.size.x,RULE,1.5)

# The visor previews the era. On the desk, show the equipment for the
# obstacle that actually remains. Use the same topic as the selected row.
static func _task(b,topic:String,note:String)->Dictionary:
	var w:Node=b.w
	var kind:=""
	var category:=""
	var advice:=""
	match topic:
		"make/smelter":
			kind="smelter"
			category="REFINING"
			advice="Feed iron breccia into a powered furnace. Clear both iron and aluminium from the output."
		"kestrel":
			kind="kestrel"
			category="ASSEMBLY"
			advice="Open Details to plan the rover parts. Build on clear ground with room to drive away."
		"drive":
			kind="kestrel"
			category="FIELD SURVEY"
			advice="Inspect the parked rover and choose Driver seat. Distance adds up across trips."
		"mine/ice","mine/nickel","mine/zircon":
			var mineral:=topic.get_slice("/",1)
			kind=w.net.extractor_for(mineral)
			category="EXTRACTION"
			if w.net.learned.has("assay_"+mineral):
				var method:Dictionary=w.net.recipes["assay_"+mineral]
				kind=method.maker
				advice="Mine the seam or run %s at home. Leave room for tailings."%method.name
			elif mineral=="ice":
				advice="Use a Surface miner or take a core to a Work bench. Shallow ice feeds the oxygen station."
			else:
				advice="Power a Gallery borer on a %s seam or take a core to an Analysis bench."%w.item(mineral).to_lower()
		"crew":
			kind={3:"crew_wing",4:"lab",5:"clinic"}.get(w.career.era,"hearth")
			category="CREW ARRIVAL"
			advice=note
		"watch":
			kind="hearth"
			category="CREW WATCH"
			advice="Maintain power, air and sealed kits. A break in duty resets the watch." if w.career.staff_ok else note
		"relay":
			kind="mast"
			category="SURVEY NETWORK"
			advice="Power two survey masts at least 120 m apart. They can share a grid."
		"freight":
			kind=b.FreightGoal.report(w).kind
			category="FREIGHT"
			advice="Complete 3 cargo runs or belt 12 units into town. Orders shows the required distances."
		"continuity":
			kind="battery"
			category="TOWN CONTINUITY"
			advice="Review the test in Orders. Keep Hearth powered for 75 s and deliver fresh cargo within 4 min."
		"spaceway/core":
			kind="shipworks"
			category="ORBITAL ASSEMBLY"
			advice="Make Oriole and the Cairn core at the spacecraft hall. Fit Oriole at the pad and launch the core from Shuttle service."
		"spaceway/cargo":
			kind="pad"
			category="SHUTTLE SERVICE"
			advice="Stage cargo in the selected hold. Start regular service and let Oriole deliver the load and return."
		"spaceway/seat":
			kind="pad"
			category="PASSENGER SERVICE"
			advice="Stand 6–38 m from the pad with up to 45 kg. Reserve a seat in Shuttle service and stay close until liftoff."
		"industrial":
			kind="cold"
			category="GRID QUALIFICATION"
			advice="Chill gas and supply the entire grid for 60 s at 75 kW or more. Battery discharge does not count."
		"make/hydrogen_liquid","make/oxygen_liquid":
			kind="cold"
			category="CRYOGENICS"
			advice="Pipe gas into the powered plant. Select the liquid recipe and pipe the product to a cryogenic reservoir."
		_:return {}
	return {"kind":kind,"category":category,"advice":advice}

static func draw(b,pane:Rect2)->void:
	var w:Node=b.w
	var e:Dictionary=b.current()
	var r:=pane.grow(-28.)
	var p:=r.position
	var width:=r.size.x
	var era:int=w.career.era
	var mode:String=e.get("id","")
	var detail:=e.get("note","") as String
	var title:=e.get("name","") as String
	var caption:="FIELD KIT"
	var goods:={}
	var have:={}
	var pair:=[]
	var vessel:=false
	var hero:=""
	if not w.sandbox and era in FLOW:
		var topic:String=e.get("details",{}).get("topic","")
		var paid_watch:bool=mode in ["current","flight_receipt"] and w.port.needs_watch_after_flight()
		pair=FLOW[era]
		caption=w.career.name_for()
		title=pair[2]
		detail=pair[3]
		if mode in ["handover","plan_due"] or (mode=="current" and (era==9 or topic=="shipment")):
			goods=w.career.demand()
			have=w.career.deliveries
			caption="CONTRACT  %03d"%(w.career.contract+1) if era==9 else "SHIPPED   /   REQUIRED"
			title=w.career.SURFACE[w.career.surface_slot].name if era==9 else w.career.name_for()
			if mode=="plan_due":
				detail="Open the parts plan to see the remaining quantities and their production chains."
				if era==3 and w.career.crew==0:
					detail="For Inez’s kit, keep 1 extra sterile water. Plan the kit separately in Programme → Crew."
			else:
				detail=e.details.get("desk_advice","")
				if detail.is_empty():detail=shipment_advice(w,w.career.handover_target(w))
		elif mode=="gateway":
			caption="GATEWAY   /   CAIRN"
			title="Commission the station"
			detail="Supply Cairn by Oriole. Build out the station, support a resident watch and commission the gantry before fitting Halcyon."
			pair=["shipworks","pad"]
		elif mode=="current" and topic.begins_with("cairn/"):
			caption="GATEWAY   /   CAIRN"
			title=e.name
			detail=preload("res://scripts/frontier/orbit/programme.gd").find(topic.get_slice("/",1))[4]
			pair=["shipworks","pad"]
		elif mode=="voyage" or (mode=="current" and topic.begins_with("voyage/")):
			vessel=true
			caption="HALCYON   /   MARS TRANSFER"
			title=e.name
			detail=e.note if mode=="current" else "Fit five sections at Cairn, complete three tanker deliveries and review clearance before dispatch."
		elif paid_watch or (mode=="current" and era==8 and topic=="watch"):
			# Flight 02 can run during the watch. Only departure requires
			# the full five minutes. A paid flight remains delivered.
			caption="FLIGHT 03   /   DELIVERED" if paid_watch else "MARS   /   %d OF 3 CREW"%w.career.crew
			title="Crew watch   ·   %d / 300 s"%clampi(floori(w.career.stable),0,300)
			var issue:String=w.districts.watch_issue()
			if not issue and w.career.crew<3:
				issue=w.districts.invitation(w.career.housing.home).note
			detail=issue+"." if issue else "Maintain air, power and kits at each posting."
			detail+=" No further launch required. A break resets the watch." if paid_watch else " Flight 03 needs 300 continuous seconds."
			pair=["hearth","crew_wing"]
		elif era in [7,8] and mode in ["current","flight"]:
			var flight:Dictionary=w.port.flight_status(e.get("details",{}).get("pad",0))
			caption="PAD %03d   /   FLIGHT %02d"%[flight.pad,flight.number] if flight.pad else "SPACEPORT   /   NO PAD"
			title=flight.title
			detail=flight.hold if not flight.ready else "Cleared for launch. Confirm at the pad."
			goods=flight.required
			have=flight.stock
		elif mode=="current":
			var task:=_task(b,topic,e.note)
			if task:
				hero=task.kind
				caption=task.category
				title=w.works.cards[hero].name
				detail=task.advice
	if mode in b.DESK or mode in ["journal","pinned","instruments"]:
		caption="FIELD KIT    /    "+w.sector()
		title=e.name
		detail=b.DESK[mode][2] if mode in b.DESK else {"journal":"Review received calls and field recordings. Preview the search area before choosing a new map pin.","pinned":"Review this list against local stock. Nothing is withdrawn while planning.","instruments":"Search all available tools, including the shift clock, excavation controls and field manual."}.get(mode,e.note)
		pair={"grid":["solar","battery"],"dispatch":["kestrel","terminal"],"research":["workbench","lab"],"port":["assembly_hall","pad"],"journal":["mast","sign"],"build":["deck","workshop"],"craft":["press","assembler"],"inventory":["depot","kestrel"],"packing":["depot","kestrel"]}.get(mode,[])
	if w.sandbox and pair.is_empty():pair=["deck","workshop"]
	D.fit(b,p+Vector2(0,14),caption,22,width,GREEN,b.strong)
	D.rule(b,p+Vector2(0,45),width,RULE,2.)
	D.fit(b,p+Vector2(0,87),title,34,width,INK,b.strong)
	var diagram:=Rect2(p+Vector2(0,129),Vector2(width,minf(246.,r.size.y*.42)))
	if vessel:
		var v=w.orbit.voyage
		preload("res://scripts/frontier/orbit/voyage_print.gd").draw(b,diagram,v.sections,v.fills(),w.elapsed,not v.departed)
	elif not goods.is_empty():_tally(b,diagram,goods,have)
	elif hero!="":D.Prints.draw(b,hero,diagram)
	elif not pair.is_empty():_pair(b,diagram,pair,GREEN)
	else:D.Marks.draw(b,mode,Rect2(diagram.get_center()-Vector2(53,53),Vector2(106,106)),GREEN)
	var y:=diagram.end.y+28.
	D.note(b,Rect2(p.x,y,width,r.end.y-y),detail,26,NOTE)
