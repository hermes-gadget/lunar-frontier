extends "res://scripts/frontier/ui/headset.gd"
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const CaseList:=preload("res://scripts/frontier/ui/readouts.gd")
const FieldJob:=preload("res://scripts/frontier/sim/field_job.gd")
## All numbers here are sampled from the live pilot and settlement.
const SiteReadout:=preload("res://scripts/frontier/ui/site_readout.gd")
const RailBoard:=preload("res://scripts/frontier/ui/rail_board.gd")
const Scope:=preload("res://scripts/frontier/ui/relay_scope.gd")
var scope:=Scope.new()
var exposure:=preload("res://scripts/frontier/ui/exposure_strip.gd").new()
const MissionPlate:=preload("res://scripts/frontier/ui/mission_plate.gd")
var order:=""
var receipt_left:=0.

func _ready()->void:
	super()
	# Ordinary pages run on the field clock. Keep the safety strip on the
	# same pausable layer, above their paper, without adding an input surface.
	z_index=1

func on_milestone(id:String)->void:
	if not id.begins_with("era_") or w.sandbox:return
	receipt_left=14. if w.career.era in MissionPlate.FLOW else 0.

func showing_receipt()->bool:
	return receipt_left>0. and guidance!=0 and not minimal and w.live and not w.port.in_flight() and not w.book.visible and not w.map.visible and not w.wheel.visible and not w.freight.riding and not w.work.mast and w.work.tool=="" and not w.fast

func dismiss_receipt()->bool:
	if not showing_receipt():return false
	receipt_left=0.
	return true

var headline:=""
var sub:=""
var duration:=0.
var _scan_notice:=false
var _scan_had_focus:=false
const RADIO_READ_TIME:=5.
var caption:=""
var radio_t:=0.
var _archive_label:=""
var _archive_detail:=""
var _archive_time:=0.
var _archive_flight:=false
var guidance:=1
var subtitles:=true
var caption_scale:=1.
var flashes:=true
var minimal:=false
var _az:=0.
var _used_markers:Array[Rect2]=[]
var _windows:Array[Rect2]=[]
var _bubble_top:=0.
var _dock:=0.
var _cap_h:=0.
var _text_lines:={}
var _list_refresh:=0.
var _cargo_refresh:=0.
var _cargo_labels:=[]
var _case_count:=-1
var _case_pin:Variant
var _shown:=[]
var _tracked:={}
var _goals:={}
var _available:={}
var road_warning:=""
var road_offset:=0.
var _lane:Dictionary={}
var _road_advice:=""
var _road_hold:=0.

var _notice_queue:=[]
const URGENT:=["Cannot place","Cannot move","Too low","Blocked","Low return margin","Shift interrupted","Solar event approaching"]

func _urgent(label:String)->bool:
	return label in URGENT or label.begins_with("EVA reserve")

func notify(label:String,detail:String,hold:=4.,scan:=false)->void:
	if not scan and exposure.owns(label):return
	# A routine notice never replaces a warning; it waits its turn.
	if duration>0. and _urgent(headline) and not _urgent(label):
		if scan:_notice_queue=_notice_queue.filter(func(next):return not next[3])
		if _notice_queue.size()<3:_notice_queue.append([label,detail,hold,scan,w.readings if scan else null])
		return
	headline=label
	sub=detail
	duration=hold
	_scan_notice=scan
	_scan_had_focus=scan and not w.focus.is_empty()

# A second shift can finish before the first warning has faded. Keep
# other notices, especially live suit and solar warnings, in their turn.
func begin_shift()->void:
	if headline in ["Shift ended","Shift interrupted"]:
		headline=""
		sub=""
		duration=0.
	_notice_queue=_notice_queue.filter(func(next):return next[0] not in ["Shift ended","Shift interrupted"])

func read_survey()->void:
	# The atlas has just shown these returns. Never revive its shortcut
	# on close, or dismiss an unrelated warning that replaced the scan.
	if _scan_notice:duration=0.
	_notice_queue=_notice_queue.filter(func(next):return not next[3])

func radio(text:String,seconds:=RADIO_READ_TIME)->void:
	caption=text
	radio_t=seconds

func archive_note(label:String,detail:String,seconds:float)->void:
	_archive_label=label
	_archive_detail=detail
	_archive_time=seconds
	_archive_flight=w.port.in_flight()
	_refresh_archive()

func _refresh_archive()->void:
	queue_redraw()
	if w.book.visible and w.book.page=="handover":w.book.queue_redraw()

# The shipment desk has room in its header. Preserve the full field
# overlay for longer errors, flight, and every page without this slot.
func shipment_notice()->Dictionary:
	if _archive_time<=0. or _archive_flight or w.port.in_flight():return {}
	if not w.book.visible or w.book.page!="handover":return {}
	if _archive_label not in ["Colony saved","Load quick save?"]:return {}
	return {"title":_archive_label,"detail":_archive_detail,"confirm":_archive_label=="Load quick save?"}

func cancel_load_warning()->void:
	if _archive_label=="Load quick save?":
		_archive_time=0.
		_refresh_archive()

func _process(dt:float)->void:
	exposure.tick(dt)
	if _archive_time>0.:
		if _archive_flight!=w.port.in_flight():_archive_time=0.
		else:_archive_time=maxf(0.,_archive_time-dt)
		if _archive_time==0.:_refresh_archive()
	if receipt_left>0. and showing_receipt():receipt_left=maxf(0.,receipt_left-dt)
	# Tool readouts retain the immediate verdict. Show any separate notice
	# after the radio finishes rather than counting down an invisible label.
	if not (w and radio_t>0. and subtitles and w.work.tool!="" and not _urgent(headline)):
		duration=maxf(0.,duration-dt)
	# Field dialogue pauses behind the book or map and can reconnect
	# halfway through a line. Keep its caption on the same clock.
	if w and w.channel.current!="" and w.channel.stream and not w.port.in_flight():
		var full:=maxf(RADIO_READ_TIME,w.channel.stream.get_length())
		radio_t=maxf(0.,full-w.channel.ago)
	else:radio_t=maxf(0.,radio_t-dt)
	while duration<=0. and not _notice_queue.is_empty():
		var next:Array=_notice_queue.pop_front()
		if next[3] and (not is_same(next[4],w.readings) or (w.pulse<=0. and w.focus.is_empty())):continue
		notify(next[0],next[1],next[2],next[3])
	if w and w.live and w.freight.driving:
		_monitor_road(dt)
	else:
		road_warning=""
		road_offset=0.
		_lane={}
		_road_hold=0.
	_list_refresh-=dt
	_cargo_refresh-=dt
	if w and w.live and not w.pilot.checklist.is_empty():
		if _list_refresh<=0. or _tracked!=w.pilot.checklist:
			_tracked=w.pilot.checklist.duplicate()
			_goals=w.works.target_items(_tracked)
			_available=w.works.available(w.actor.position)
			_shown=_goals.keys()
			if _shown.size()>7:
				# Keep shortages visible without covering the tool controls.
				var ready:=_shown.filter(func(key):return _available.get(key,0)>=_goals[key])
				_shown=_shown.filter(func(key):return _available.get(key,0)<_goals[key])
				_shown.append_array(ready)
				_shown.resize(6)
			_list_refresh=.5
	queue_redraw()

func _monitor_road(dt:float)->void:
	var car=w.freight.rover
	var preview=car.terrain_preview
	var lean:=absf(rad_to_deg(car.roll_angle()))
	var label:=""
	var advice:=""
	_lane=preview.contact
	road_offset=0.
	if car.high_centered and car.keel_on_rock:
		_lane={}
		label="Keel on rock"
		if not car.jacked:advice=w.controls.hint("use")+"  Exit · deploy jacks"
		elif car.jack_stroke<car.JACK_LIFT:advice="Lifting chassis"
		else:advice="Exit · use jack port"
	elif w.freight.stall_direction:
		_lane={}
		var tilt:=rad_to_deg(acos(clampf(car.basis.y.y,-1.,1.)))
		label="%d° tilt · %d/6 tyres"%[roundi(tilt),car.grounded_wheels]
		var reverse:bool=w.freight.stall_direction>0
		# Sticks steer. Only triggers and the rebindable movement keys drive.
		var binding:="south" if reverse else "north"
		if w.controls.pad:binding="slow" if reverse else "action"
		var key:String=w.controls.hint(binding)
		advice=key+("  Reverse straight" if reverse else "  Pull forward")
		if measure(advice,18)>216.:advice=key+("  Reverse" if reverse else "  Forward")
	elif car.jacked:
		_lane={}
		label="Raised suspension"
		advice="Crawl straight clear"
	elif car.obstacle_stop:
		label="Boulder stop"
		advice="Reverse to turn"
	elif car.blocked_by_rock!=0.:
		if is_instance_valid(car.blocking_clast) and _lane.get("id")!=car.blocking_clast.get_meta(&"clast"):
			_lane={}
		label="Boulder ahead" if car.blocked_by_rock>0. else "Boulder behind"
		advice="Back clear or cut" if car.blocked_by_rock>0. else "Pull forward or cut"
	elif lean>=13.:
		label="Lean  %d°"%roundi(lean)
		advice="Slow and level out"
	elif preview.obstacle_distance>=0.:
		var backing:bool=car.forward_mps<-.1 if _lane.is_empty() else _lane.heading.dot(car.global_basis.z)>0.
		var where:="Rock behind" if backing else "Boulder"
		var distance:float=_lane.get("nose",preview.obstacle_distance)
		label="%s   %d m"%[where,ceili(distance)]
		if distance<.4 and car.speed_mps<.35:
			advice="Pull forward or cut" if backing else "Back clear or cut"
	elif car.bank_warning():
		label="Bank %d°   %d m"%[roundi(preview.bank_degrees),ceili(preview.bank_distance)]
	elif preview.lip_distance>=0.:
		label="Sharp crest   %d m"%ceili(preview.lip_distance)
	elif car.assist_active:
		label="Rough ground"
	if not _lane.is_empty():
		# Project port/starboard into the driver's frame even while backing.
		road_offset=_lane.shift*signf(_lane.port.dot(car.global_basis.x))
	if label=="":
		_road_hold-=dt
		if _road_hold<=0. or (car.forward_mps<-.1 and road_warning=="Boulder stop"):road_warning=""
		return
	if advice=="":
		if not car.assist_enabled:advice="Manual braking"
		elif car.assist_active:advice="Braking   %d km/h"%roundi(car.terrain_limit_mps*3.6)
		elif not _lane.is_empty() and _lane.nose<4.:advice="Reverse to turn"
		else:advice="Check your line"
	road_warning=label
	_road_advice=advice
	_road_hold=0. if w.freight.stall_direction else .55


func _clearance(at:Vector2)->void:
	# A compact overhead view remains readable when the tyre, nose or
	# cargo deck hides the contact from the driver's chosen camera.
	var axle:Vector3=w.freight.rover.global_basis.x
	var orientation:=signf(_lane.port.dot(axle))
	var extent:Vector2=_lane.span*orientation
	var left:=clampf(minf(extent.x,extent.y)*9.,-30.,30.)
	var right:=clampf(maxf(extent.x,extent.y)*9.,-30.,30.)
	var hub:=at+Vector2(43,37)
	draw_rect(Rect2(at,Vector2(307,70)),Color("07121aef"))
	draw_rect(Rect2(at,Vector2(4,70)),ok if road_offset!=0. else warn)
	draw_rect(Rect2(hub+Vector2(-29,-26),Vector2(58,52)),INK)
	for signum in [-1.,1.]:
		var x:float=signum*14.
		line(hub+Vector2(x,-24.),hub+Vector2(x,22.),Color(SUB,.6),2.)
		for y in [0.,10.,20.]:
			line(hub+Vector2(x,y-3),hub+Vector2(x,y+3),PAPER,5.)
	line(hub+Vector2(-10.,-3.),hub+Vector2(10.,-3.),SUB,2.)
	var rect:=Rect2(hub+Vector2(left,-24),Vector2(maxf(4.,right-left),13))
	draw_rect(rect,warn)
	draw_rect(rect,INK,false,1.7)
	var lane:="Check both sides"
	var warning:="No clear shoulder"
	if _lane.turn_only:
		lane="Ease the turn"
		warning="Rock inside arc"
	elif road_offset!=0.:
		lane="Pass left" if road_offset<0. else "Pass right"
		warning="%.1f m to clear"%absf(road_offset)
		chevron(at+Vector2(269,36),Vector2.RIGHT*signf(road_offset),13.,ok,4.)
	copy(at+Vector2(83,25),lane,22,ok if road_offset!=0. else warn,strong)
	copy(at+Vector2(83,50),warning,18,TEXT)


func _boulder_marker()->void:
	if _lane.is_empty():return
	var camera:Camera3D=w._optics.presentation_camera(w.camera)
	var p:Vector3=_lane.point
	if camera.is_position_behind(p):return
	var clip:=Rect2(64.,185.,span.x-128.,span.y-424.)
	var pt:=camera.unproject_position(p)/units
	if not clip.has_point(pt):return
	if duration>0. and absf(pt.x-center.x)<span.x*.5-450. and pt.y<330.:return
	if pt.x<362. and pt.y>span.y-386.:return
	# The amber reticle is pinned to the measured hull, including when
	# occluded by the cab. The paired chevrons indicate lateral clearance.
	var r:=clampf(25.-camera.position.distance_to(p)*.42,12.,22.)
	for i in 4:
		var a:=Vector2.RIGHT.rotated(i*PI*.5)
		var b:=a.rotated(PI*.5)
		var corner:=pt+(a+b)*r
		for v:Vector2 in [a,b]:
			line(corner,corner-v*r*.66,INK,6.5)
			line(corner,corner-v*r*.66,warn,3.5)
	draw_circle(pt,5.,INK)
	draw_circle(pt,3.,warn)
	if road_offset==0.:return
	var gap:Vector3=_lane.gap+Vector3.UP*.14
	if camera.is_position_behind(gap):return
	var target:=camera.unproject_position(gap)/units
	if not clip.has_point(target) or target.distance_to(pt)<r+34.:return
	if target.x<362. and target.y>span.y-386.:return
	var move:=pt.direction_to(target)
	for slide in [0.,14.]:
		var ink:Vector2=target-move*slide
		chevron(ink,move,12.,INK,7.)
		chevron(ink,move,12.,ok,4.)


func _axles(hub:Vector2)->void:
	# From above, nose up. A roll pointer alone looks level on a steep
	# climb. Filled tyres touch the ground, hollow ones hang free.
	line(hub-Vector2(0,13),hub+Vector2(0,18),SUB,2.)
	chevron(hub-Vector2(0,20),Vector2.UP,7.,PAPER,2.5)
	for axle in 3:
		var mid:=hub+Vector2.DOWN*(axle*18.-16.)
		line(mid-Vector2(12,0),mid+Vector2(12,0),SUB,2.)
		for side in 2:
			var on:bool=w.freight.rover.wheel_grounded[axle*2+side]
			var tyre:=Rect2(mid+Vector2(34.*side-22.,-6.),Vector2(10,12))
			if on:draw_rect(tyre,ok)
			else:draw_rect(tyre,warn,false,2.)


func _inclinometer(at:Vector2)->void:
	if road_warning=="":return
	if not _lane.is_empty():_clearance(at-Vector2(0.,72.))
	draw_rect(Rect2(at,Vector2(307,71)),Color("07121aef"))
	draw_rect(Rect2(at,Vector2(4,71)),warn)
	var hub:=at+Vector2(43,36)
	if w.freight.stall_direction:_axles(hub)
	else:_roll(hub)
	clipped(at+Vector2(83,29),road_warning,22,216,warn,strong)
	clipped(at+Vector2(83,54),_road_advice,18,216,TEXT)


func _roll(hub:Vector2)->void:
	var arm:=Vector2.RIGHT.rotated(w.freight.rover.roll_angle())*21.
	draw_arc(hub,25.,PI,TAU,24,Color(SUB,.9),1.6,true)
	for side in [-1.,1.]:
		draw_line(hub+Vector2(22*side,0),hub+Vector2(30*side,0),TEXT,2.,true)
		draw_circle(hub+arm*side,3.4,warn)
	draw_line(hub-arm,hub+arm,warn,3.,true)
	draw_circle(hub,4.,PAPER)

func _parts_list()->void:
	if w.pilot.checklist.is_empty() or w.freight.riding or w.work.tool!="":return
	if _goals.is_empty() or _tracked!=w.pilot.checklist:return
	var extra:=_goals.size()-_shown.size()
	var panel:=Rect2(35,163,365,56+44*_shown.size()+(31 if extra else 0))
	_windows.append(panel)
	_plaque(panel,GLASS,10.)
	var p:=panel.position+Vector2(13,25)
	_mark("pinned",p+Vector2(16,0),25.,warn)
	clipped(p+Vector2(40,0),w.works.target_name(_tracked),21,292,CERAMIC,strong)
	line(p+Vector2(4,20),p+Vector2(335,20),EDGE,1.)
	for k in _shown:
		p.y+=44
		var need:int=_goals[k]
		var have:int=mini(need,_available.get(k,0))
		var tint:=ok if have==need else warn
		Swatches.draw(self,k,Rect2(p+Vector2(-1,-18),Vector2(36,36)))
		var number:="%d/%d"%[have,need]
		var available:=289.-measure(number,18,SMALL)
		clipped(p+Vector2(45,-3),w.item(k),19,available,CERAMIC)
		copy(p+Vector2(338,-3),number,18,tint,SMALL,1.)
		draw_rect(Rect2(p.x+45,p.y+13,293.,3.),SLATE)
		draw_rect(Rect2(p.x+45,p.y+13,293.*have/maxi(1,need),3.),tint)
	if extra:clipped(p+Vector2(45,37),"+ %d more    /    Orders"%extra,18,284,MUTED)

func _survey_focus()->Dictionary:
	var target:Dictionary=w.focus
	if not target.has("id") or not target.has("pos") or target.get("amount",1)==0:return {}
	# The live tool offer takes over when the selected deposit is under the aim.
	if target.id==w._held or is_same(target.id,w._resource.get("id")):return {}
	return target

func _goal_advice(focus:Dictionary,local:bool)->String:
	if w.work.tool!="" or w.work.mast:return ""
	if w.career.objective(w)=="You can craft a frame":
		return _craft_hint("Craft a structural frame")
	if not focus.is_empty():
		var recipe:Dictionary=w.net.recipes.get(w.resume_recipe,{})
		if not local and recipe.get("maker")=="field" and recipe.inputs.has(focus.item):
			return _craft_hint("Resume "+recipe.name)
		return ""
	if local or not w.focus.is_empty():return ""
	return w.career.advice(w)

func _craft_hint(action:String)->String:
	var binding:=FieldJob.craft_control(w)
	if binding==w.controls.hint("craft"):return binding+"   "+action
	return w.controls.hint("wheel")+"   Field kit → Craft"

func _header_left()->float:
	var left:=34.
	for window in _windows:
		if window.has_area() and window.position.y<70. and window.position.x<100. and window.end.x<center.x-60.:
			left=maxf(left,window.end.x+18.)
	return left

func _upper_slot(dim:Vector2,start:=92.,right:=false)->Rect2:
	var left:=_header_left()
	var x:=span.x-dim.x-34. if right else clampf(center.x-dim.x*.5,left,span.x-dim.x-34.)
	var box:=Rect2(Vector2(x,start),dim)
	var limit:=center.y-42.
	while box.end.y<=limit:
		var next_y:=box.position.y
		for window in _windows:
			if window.grow(8.).intersects(box):next_y=maxf(next_y,window.end.y+8.)
		if next_y==box.position.y:return box
		box.position.y=next_y
	return Rect2()

func _at_pin(pin:Dictionary,feet:Vector3)->bool:
	if feet.distance_squared_to(pin.pos)>=2.5*2.5:return false
	var site:Variant=pin.get("site",pin.get("id"))
	if site is int and w.hab.pieces.get(site,{}).get("kind")=="hearth":
		# The lock knows which side of its rails the engineer is on.
		# Leave the bearing active until the hatch can be approached.
		return not w.hab.lock_control(site,feet).get("ramp",false)
	return true

func _bearing_reading(pos:Vector3,at_pin:bool)->Dictionary:
	var delta:Vector3=pos-w.actor.position
	var bearing:=fposmod(rad_to_deg(atan2(delta.x,-delta.z)),360.)
	var turn:=wrapf(bearing-_az,-180.,180.)
	var direction:=Vector2.UP.rotated(deg_to_rad(turn))
	var cue:="Turn %s %d°"%["left" if turn<0. else "right",roundi(absf(turn))]
	var metric:="%03d°   ·   %s"%[Sounding.bearing(delta),Sounding.distance(delta.length())]
	if absf(delta.y)>8.:metric+="   ·   %+.0f m vertical"%delta.y
	if absf(turn)<=12.:
		cue="Straight ahead"
		direction=Vector2.UP
	elif absf(turn)>=168.:
		cue="Turn around"
		direction=Vector2.DOWN
	if at_pin:
		cue="At pin"
		metric=Sounding.distance(delta.length())
		direction=Vector2.ZERO
	return {"text":metric+"   ·   "+cue,"direction":direction}

func _scan_controls(focused:=true)->String:
	# Resolve these at draw time so a switch of device or a remap updates the offer.
	if sub.begins_with("Stock at "):
		return "%s   ·   Hold %s + %s   Find stock"%[sub.get_slice("   ·   ",0),w.controls.hint("survey"),w.controls.scan_hint("stock")]
	var bindings:=PackedStringArray([w.controls.hint("map")+"   Survey map"])
	if w.returns.size()>1:
		if w.controls.pad:
			bindings.append("Hold %s + %s   Next contact"%[w.controls.hint("survey"),w.controls.scan_hint("next")])
		else:
			var prev:bool=w.controls.keys.find_key(KEY_BRACKETLEFT)==null
			var next:bool=w.controls.keys.find_key(KEY_BRACKETRIGHT)==null
			if prev and next:bindings.append("[ ]   Cycle")
			elif prev:bindings.append("[   Previous contact")
			elif next:bindings.append("]   Next contact")
	if focused and not showing_receipt():bindings.append(w.controls.hint("back")+"   Clear focus")
	return "   ·   ".join(bindings)

func _bearings(focus:Dictionary,pin:Dictionary,shared:bool,at_valve:=false)->void:
	if focus.is_empty() and pin.is_empty():return
	var inset:=72.
	var limit:=minf(630.,span.x-_header_left()-34.)
	if at_valve:limit=minf(limit,maxf(280.,center.x-147.))
	var rows:Array[Dictionary]=[]
	if not focus.is_empty():
		var echo:Dictionary=w.readings.get(focus.id,{})
		var title:String=w.item(focus.item)+"   ·   "+Sounding.NAMES.get(focus.kind,"Find")
		if echo.get("depth",0.)>=.5:title+=" ↓%.0f m"%echo.depth
		if shared:title+="   ·   Pinned"
		var reading:=_bearing_reading(focus.pos,false)
		if focus.kind in ["seam","sample","frost"]:
			var method:String=w.book.Seam.method(w,focus.item,true)
			if method!="":
				# An elevation change can fill the direction line before the
				# extraction method. Keep the tool together on the name line.
				var suffix:="   ·   "+method
				if measure(reading.text+suffix,20)>limit-inset and measure(title+suffix,24,strong)<=limit-inset:
					title+=suffix
				else:reading.text+=suffix
		rows.append({"title":title,"reading":reading,"ink":ok})
	if not pin.is_empty() and not shared:
		var here:=_at_pin(pin,w.actor.position)
		rows.append({"title":"Pin   ·   "+pin.name,"reading":_bearing_reading(pin.pos,here),"ink":warn})
	var note:=_scan_controls() if not at_valve and not focus.is_empty() and duration>0. and _scan_notice else ""
	var wide:=330.
	for row in rows:
		var row_width:=maxf(measure(row.title,24,strong),measure(row.reading.text,20))+inset
		wide=maxf(wide,row_width)
	wide=maxf(wide,measure(note,19)+38.)
	wide=minf(wide,limit)
	# Keep deep or pinned contacts readable even when both lines are long.
	# Only the survey contact can wrap. Its pin gets a separate row below.
	var contact:=PackedStringArray()
	var spill:=0.
	if not focus.is_empty() and measure(rows[0].reading.text,20)>wide-inset:
		var bearing:String=rows[0].reading.text
		contact=wrap_text(bearing,20,wide-inset)
		# Keep an extraction method such as "Hand mining" in one piece.
		if contact.size()>1 and "   ·   " in bearing:
			var parts:=bearing.rsplit("   ·   ",true,1)
			if measure(parts[0],20)<=wide-inset and measure(parts[1],20)<=wide-inset:contact=parts
		spill=24.*maxi(0,contact.size()-1)
	var lines:=wrap_text(note,19,wide-36.) if note!="" else PackedStringArray()
	var box:=_upper_slot(Vector2(wide,60.*rows.size()+spill+(lines.size()*24.+9. if not lines.is_empty() else 0.)),92.,at_valve)
	if not box.has_area() and at_valve:
		# Large captions can fill the entire upper lane. A single contact
		# still fits above the coupling control, below the sweep and dial.
		var lower:=Rect2(span.x-wide-34.,_bubble_top-68.-spill,wide,60.+spill)
		if lower.position.y>=center.y+72. and not _windows.any(func(other):return other.grow(6.).intersects(lower)):
			box=lower
	if not box.has_area() and not lines.is_empty():
		# The bearing remains when a hazard or a large caption takes the shortcut space.
		lines.clear()
		box=_upper_slot(Vector2(wide,60.*rows.size()+spill))
	if not box.has_area() and not at_valve:
		# A two-line oxygen warning and two contacts can exceed the space
		# above the reticle at 125%. Keep both readings together opposite
		# the suit gauge, clear of local actions, the quick bar and speech.
		var height:=60.*rows.size()+spill
		var lower:=Rect2(span.x-wide-34.,_bubble_top-height-8.,wide,height)
		while lower.position.y>=center.y+52.:
			var y:=lower.position.y
			for reserved in _windows:
				if reserved.grow(8.).intersects(lower):
					y=minf(y,reserved.position.y-8.-height)
			if y==lower.position.y:
				box=lower
				break
			lower.position.y=y
	if not box.has_area():return
	_windows.append(box)
	_plaque(box)
	var p:=box.position+Vector2(56.,17.)
	for i in rows.size():
		var row:=rows[i]
		if i>0:line(p-Vector2(42.,17.),Vector2(box.end.x-14.,p.y-17.),EDGE,1.)
		var at:=p+Vector2(-27,13)
		var dir:Vector2=row.reading.direction
		if dir==Vector2.ZERO:_mark("pin",at,20.,row.ink)
		else:chevron(at,dir,10.,row.ink,3.)
		clipped(p,row.title,24,wide-inset,row.ink,strong)
		if i==0 and not contact.is_empty():
			for j in contact.size():clipped(p+Vector2(0,27+24*j),contact[j],20,wide-inset,CERAMIC)
			p.y+=spill
		else:clipped(p+Vector2(0,27),row.reading.text,20,wide-inset,CERAMIC)
		p.y+=60.
	if not lines.is_empty():
		line(p-Vector2(42.,17.),Vector2(box.end.x-14.,p.y-17.),EDGE,1.)
		for note_line in lines:
			clipped(Vector2(box.position.x+18.,p.y),note_line,19,wide-36.,MUTED)
			p.y+=24.

func _bearing_marker(pos:Vector3,tint:Color,pin:bool)->void:
	var camera:Camera3D=w._optics.presentation_camera(w.camera)
	if camera.is_position_behind(pos):return
	var point:=camera.unproject_position(pos)/units
	var viewport:=Rect2(24,92,span.x-48,span.y-144)
	if not viewport.has_point(point):return
	# Two nearly coincident markers get small leaders to their actual projections.
	for offset in [Vector2.ZERO,Vector2(0,-34),Vector2(34,0),Vector2(-34,0)]:
		var at:Vector2=point+offset
		var area:=Rect2(at-Vector2.ONE*15.,Vector2.ONE*30.)
		if not viewport.encloses(area):continue
		if w.mining_t>0. and at.distance_to(center)<44.:continue
		if offset!=Vector2.ZERO and _windows.any(func(other):return other.intersects(area.expand(point))):continue
		if _used_markers.any(func(other):return other.intersects(area)):continue
		_used_markers.append(area)
		if offset!=Vector2.ZERO:line(point,at,Color(tint,.7),1.5)
		# Open centres keep the actual scene and reticle visible through the marks.
		for i in 4:
			var a:=Vector2.UP.rotated(i*PI*.5+(0. if pin else PI*.25))
			var corner:=at+a*13.
			for side in [-1.,1.]:
				var end:=corner+(a.rotated(side*PI*.75))*7.
				line(corner,end,INK,4.)
				line(corner,end,tint,2.)
		return

func _marker(pos:Vector3,label:String,tint:Color)->void:
	var camera:Camera3D=w._optics.presentation_camera(w.camera)
	var rect:=Rect2(78,221,span.x-156,span.y-498)
	var offset:Vector3=pos-camera.global_position
	var dist:=offset.length()
	if dist<1.:return
	var pt:Vector2
	var tip:Vector2
	if camera.is_position_behind(pos):
		var sign_x:=1 if camera.global_basis.x.dot(offset)>0 else -1
		pt=center+Vector2(sign_x*span.x*.5,0)
	else:
		pt=camera.unproject_position(pos)/units
	var outside:=not rect.has_point(pt)
	if outside:
		tip=(pt-center).normalized()
		pt=pt.clamp(rect.position,rect.end)
	var metric:=Sounding.distance(dist)
	if absf(offset.y)>8:metric+="  %+.0f m"%offset.y
	var s:=label+"   "+metric
	var wid:=measure(s,24,SMALL)+26.
	var box:=Rect2(clampf(pt.x-wid*.5,30.,span.x-wid-30.),pt.y+23,wid,44)
	var origin:=pt
	# A pin takes precedence over cargo and scanner echoes. Reserve the
	# whole label and symbol so points on the same bearing stay distinct.
	var found:=false
	for row in [0,1,-1,2,-2,3,-3,4,-4]:
		pt.y=origin.y+row*84.
		if pt.y<rect.position.y or pt.y>rect.end.y:continue
		box.position.y=pt.y+23.
		var zone:=box.expand(pt-Vector2(20,20)).expand(pt+Vector2(20,20))
		if outside:zone=zone.expand(pt+tip*27.).grow(8.)
		else:zone=zone.grow(4.)
		var crowded:=false
		for used in _used_markers:
			if used.intersects(zone):
				crowded=true
				break
		if crowded:continue
		_used_markers.append(zone)
		found=true
		break
	if not found:return
	if outside:chevron(pt+tip*27,tip,7.,tint,3.)
	elif pt!=origin:
		line(origin,pt,Color(tint,.5),1.5)
		draw_circle(origin,3.,tint)
	var r:=17
	draw_circle(pt,r+3,INK)
	for i in 4:
		line(pt+Vector2.UP.rotated(i*PI/2)*r,pt+Vector2.RIGHT.rotated(i*PI/2)*r,tint,2.)
	draw_circle(pt,3,tint)
	_plaque(box,GLASS,6.,false)
	copy(box.get_center(),s,24,tint,SMALL,.5)

func _markers(focus:Dictionary,pin:Dictionary,shared:bool)->void:
	_used_markers.append_array(_windows)
	# The map pin has priority, including when it is also the survey contact.
	if not pin.is_empty() and not (w.actor.comfortable and pin.pos.distance_to(w.actor.position)>12.):
		_bearing_marker(pin.pos+Vector3.UP*.4,warn,true)
	if not focus.is_empty() and not shared:
		_bearing_marker(focus.pos+Vector3.UP*.55,ok,false)
	# Keep the cut progress ring and projection cursor clear of labels.
	_used_markers.append(Rect2(center.x-.2*span.x,center.y-.18*span.y,.4*span.x,.36*span.y))
	if not w.home_site.is_empty():
		if pin.is_empty() or pin.pos.distance_squared_to(w.home_site.pos)>1.:
			_marker(w.home_site.pos,"Hearth site",warn)
	var pinned:Variant=w.pilot.pin.get("id")
	if _cargo_refresh<=0. or _case_count!=w.caches.size() or not is_same(_case_pin,pinned):
		_cargo_labels=cargo_groups()
		_cargo_refresh=.25
		_case_count=w.caches.size()
		_case_pin=pinned
	for group in _cargo_labels:
		var label:="Lost pack "+CaseList.case_number(group) if group.rescue else "Rations" if group.rations else "Cargo"
		if group.count>1:label+=" ×%d"%group.count
		_marker(group.pos+Vector3.UP*.6,label,ok if group.rescue else PAPER)

func cargo_groups()->Array:
	# A row of dropped stacks used to fill the visor with identical labels.
	# Keep the actual cases separate in the world, inventory and map.
	var nearby:=[]
	var pinned:Variant=w.pilot.pin.get("id")
	# The map's Cases shortcut can replace the nearest lost pack with
	# any chosen pack, even if it is behind the player or far away.
	var guided:bool=w.caches.get(pinned,{}).get("rescue",false)
	for cache in w.caches.values():
		if is_same(cache.id,pinned) or (guided and cache.rescue):continue
		var dist:float=cache.pos.distance_squared_to(w.actor.position)
		var rations:bool=cache.get("rescue_cache",false)
		if rations and dist>32.*32.:continue
		if dist<=250.*250. or cache.rescue:
			nearby.append({"id":cache.id,"pos":cache.pos,"rescue":cache.rescue,"rations":rations,"dist":dist,"count":1})
	nearby.sort_custom(func(a,b):
		if a.rescue!=b.rescue:return a.rescue
		if a.dist!=b.dist:return a.dist<b.dist
		return a.id>b.id)
	var groups:=[]
	var ordinary:=0
	for candidate in nearby:
		var merged:=false
		for group in groups:
			if candidate.rescue==group.rescue and candidate.rations==group.rations and candidate.pos.distance_squared_to(group.pos)<=4.5*4.5:
				group.count+=1
				merged=true
				break
		if merged:continue
		if candidate.rescue and not groups.is_empty():continue
		if not candidate.rescue:
			if ordinary==3:continue
			ordinary+=1
		groups.append(candidate)
	return groups

func route_target()->Dictionary:
	if not w.freight.riding or w.pilot.pin.is_empty():return {}
	var pin:Dictionary=w.pilot.pin
	# Always measure from the vehicle. The chase camera can move many
	# metres while the rover stays parked at the same set of coordinates.
	var pos:Vector3=w.freight.rover.global_position if w.freight.driving else w.actor.position
	var reading:Dictionary=w.freight.trail_reading()
	var point:Vector3=reading.get("aim",pin.pos)
	var delta:Vector3=point-pos
	var bearing:=fposmod(rad_to_deg(atan2(delta.x,-delta.z)),360.)
	return {"pos":point,"name":pin.name,"range":reading.get("remaining",delta.length()),"bearing":bearing,"trace":reading}

func _trace_marks(guide:Dictionary)->void:
	var camera:Camera3D=w._optics.presentation_camera(w.camera)
	var dir:float=w.pilot.pin.trace
	var route=w.freight.trace
	var clip:=Rect2(56,202,span.x-112,span.y-490)
	var silhouette:=Rect2()
	if w.freight.chase:
		var pose:Transform3D=w._optics.presentation_rover(w.freight.rover)
		silhouette.position=camera.unproject_position(pose.origin)/units
		for x in [-1.8,1.8]:
			for z in [-2.85,2.85]:
				for y in [.1,2.9]:
					silhouette=silhouette.expand(camera.unproject_position(pose*Vector3(x,y,z))/units)
		silhouette=silhouette.grow(12.)
	var last:=Vector2.INF
	for distance in [8.,14.,22.,32.,45.,60.]:
		var at:float=guide.s+distance*dir
		if at<0. or at>route.length:break
		var point:Vector3=route.sample(at)+Vector3.UP*.32
		if camera.is_position_behind(point):continue
		var px:Vector2=camera.unproject_position(point)/units
		if not clip.has_point(px) or silhouette.has_point(px) or px.distance_to(last)<15.:continue
		if duration>0. and absf(px.x-center.x)<span.x*.5-450. and px.y<330.:continue
		last=px
		var radius:float=clampf(11.-distance*.14,3.,10.)
		var ahead:Vector3=route.sample(at+4.*dir)+Vector3.UP*.32
		var arrow:=camera.unproject_position(ahead)/units-px
		var facing:=Vector2.UP.rotated(clampf(atan2(arrow.x,maxf(.25,-arrow.y)),-1.1,1.1))
		chevron(px,facing,radius,INK,6.)
		chevron(px,facing,radius,ok,3.)

func _ride_pin()->void:
	var target:=route_target()
	if target.is_empty():return
	var metres:float=target.range
	var metric:="%.2f km"%(metres*.001) if metres>=1000. else "%d m"%roundi(metres)
	var bearing:="%03d°"%posmod(roundi(target.bearing),360)
	var line2:=bearing+"    /    "+metric
	var guide:Dictionary=target.trace
	var guided:=not guide.is_empty()
	var tint:=warn
	if guided:
		if guide.rejoin:line2="Rejoin   /   %.0f m"%guide.drift
		else:
			tint=ok
			line2="Arrived" if guide.arrived else "Trail   /   "+metric
	var panel:=_upper_slot(Vector2(390.,70.))
	if not panel.has_area():return
	_windows.append(panel)
	_plaque(panel)
	var diff:=wrapf(target.bearing-_az,-180.,180.)
	var dir:=Vector2.UP.rotated(deg_to_rad(diff))
	var indicator:=panel.position+Vector2(35.,35.)
	draw_circle(indicator,21.,INK)
	if metres>5. and not guide.get("arrived",false):chevron(indicator+dir*7,dir,11.,tint,3.)
	else:draw_circle(indicator,7.,ok)
	clipped(panel.position+Vector2(70,20),target.name,20,305,PAPER,strong)
	copy(panel.position+Vector2(70,49),line2,18,tint,SMALL)
	if guided and not guide.rejoin:
		if not guide.arrived:_trace_marks(guide)
		return
	var camera:Camera3D=w._optics.presentation_camera(w.camera)
	if metres<5. or camera.is_position_behind(target.pos):return
	var pt:Vector2=camera.unproject_position(target.pos)/units
	if not Rect2(56,202,span.x-112,span.y-490).has_point(pt):return
	if duration>0. and absf(pt.x-center.x)<span.x*.5-450. and pt.y<330.:return
	draw_circle(pt,15,INK)
	for i in 4:
		line(pt+Vector2.UP.rotated(i*PI/2)*12,pt+Vector2.RIGHT.rotated(i*PI/2)*12,warn,2.)
	draw_circle(pt,3,warn)

func _compass(pin:Dictionary)->void:
	var f:Vector3=-w._optics.presentation_camera(w.camera).global_basis.z
	_az=fposmod(rad_to_deg(atan2(f.x,-f.z)),360.)
	_windows.append(_heading(_az,_header_left(),pin))

func _terminals()->void:
	# Screen-space leaders stay legible in the translucent model, even at
	# oblique angles where an intake and outlet overlap in projection.
	var camera:Camera3D=w._optics.presentation_camera(w.camera)
	var visible_area:=Rect2(38,185,span.x-76,minf(span.y-458.,_bubble_top-202.))
	var used:Array[Rect2]=[]
	for port in w.work.terminals:
		if camera.is_position_behind(port.pos):continue
		var pin:=camera.unproject_position(port.pos)/units
		if not visible_area.grow(90.).has_point(pin):continue
		var power:bool=port.kind=="power"
		var tint:=Color("ffe090") if power else Color("ffad6c") if port.out else Color("8ce4ff")
		var label:="POWER" if power else "OUT" if port.out else "IN"
		if port.kind=="pipe":label=w.work.pipe_label(port)+"  "+label
		if port.get("suggested",false):
			label="NEXT  "+label
			tint=ok
		if w.work.tool=="link" and port.has("id"):
			label+="   "+w.work.port_label(port.id)
		var dim:=Vector2(42.+measure(label,22,SMALL),39.)
		var side:=1. if pin.x>=center.x else -1.
		var pos:=pin+Vector2(33 if side>0 else -33-dim.x,-66 if port.out else 29)
		var box:=Rect2(pos.clamp(visible_area.position,visible_area.end-dim),dim)
		for other in used:
			if other.grow(5.).intersects(box):box.position.y=other.end.y+7.
		if box.end.y>visible_area.end.y:continue
		used.append(box)
		var tip:=pin.clamp(box.position,box.end)
		line(pin,tip,INK,5.)
		line(pin,tip,tint,2.)
		draw_circle(pin,9.,INK)
		draw_circle(pin,5.,tint)
		draw_rect(box,Color("07121af4"))
		draw_rect(box,tint,false,1.5)
		copy(box.get_center(),label,22,tint,SMALL,.5,true)

func _prompt(label:String,detail:String,ink:Color,y:float,top:=false,at_valve:=false)->void:
	var compact:bool=span.x<1920.
	var gutter:=minf(472. if top else 423.,span.x*.22)
	var lead:=""
	var icon:=""
	var section:=""
	if not top and w.work.tool=="":
		var button:String=w.controls.hint("use")
		if label.begins_with(button+"   "):
			lead=button
			label=label.substr(button.length()).strip_edges()
		if w._target in w.works.sites:
			icon=w.works.sites[w._target].kind
			section="design"
		elif w._target in w.caches:
			icon="inventory"
		elif w._resource.get("kind")=="clast":
			icon="tools"
		elif w._resource.has("item"):
			icon=w._resource.item
			section="item"
	elif not top and w.work.tool=="place":
		icon=w.work.kind
		section="design"
	elif not top and w.work.tool=="link":
		icon=w.work.kind
	if compact and _cap_h>0. and not top:
		if lead!="":label=lead+"   "+label
		lead=""
		icon=""
	var keywidth:=maxf(54.,measure(lead,25,strong)+24.)+16. if lead!="" else 0.
	var symbol:=65. if icon!="" else 0.
	var strip:=symbol+keywidth+44.
	var from_x:=_header_left() if top else 423.
	var maxw:=minf(span.x-2.*gutter,span.x-from_x-34.)
	if top and at_valve:maxw=minf(maxw,maxf(280.,center.x-147.))
	if compact and _cap_h>0. and not top:maxw=span.x-from_x-34.
	var width:=minf(maxw,maxf(360,maxf(measure(label,27,strong),measure(detail,24))+strip))
	var lines:=PackedStringArray()
	if detail!="":
		if measure(detail,24)<=width-strip:lines.append(detail)
		else:
			var key:=str(roundi(width-strip))+"|"+detail
			if not _text_lines.has(key):
				if _text_lines.size()>64:_text_lines.clear()
				_text_lines[key]=wrap_text(detail,24,width-strip)
			lines=_text_lines[key]
	var step:float=26.0 if compact else 29.0
	var gap:float=6.0 if compact else 14.0
	var bottom:=_dock-4.-(gap+_cap_h if _cap_h>0. else 0.)
	var aim_clear:=center.y+span.y*.18
	var detail_y:=31. if top else 38.
	var body_height:=76. if top else 92. if compact else 98.
	var count:=mini(lines.size(),5)
	if not top:
		count=clampi(1+floori((bottom-aim_clear-body_height)/step),0,count)
	var boxh:=body_height+step*(count-1) if count>0 else 56. if top else 68.
	var box:Rect2
	if top:
		box=_upper_slot(Vector2(width,boxh),y,at_valve)
		if not box.has_area() and count>0 and _urgent(label):
			count=0
			box=_upper_slot(Vector2(width,56.),y,at_valve)
		if not box.has_area():return
	else:
		var x:=clampf(center.x-width*.5,from_x,span.x-width-34.)
		box=Rect2(x,minf(maxf(y,aim_clear),bottom-boxh),width,boxh)
	_windows.append(box)
	if not top:_bubble_top=minf(_bubble_top,box.position.y)
	_plaque(box,Color("10191ff5"))
	var p:=box.position+Vector2(22,27)
	if lead!="":
		var keybox:=Rect2(p.x-7,box.get_center().y-23,keywidth-16.,46)
		_plaque(keybox,CERAMIC,6.,false)
		copy(keybox.get_center(),lead,25,ENAMEL,strong,.5)
		p.x+=keywidth
	if icon!="":
		var tile:=Rect2(p.x-4,box.get_center().y-27,54,54)
		if section=="design":Prints.draw(self,icon,tile)
		elif section=="item":Swatches.draw(self,icon,tile)
		else:_mark(icon,tile.get_center(),38.,ink)
		p.x+=symbol
	if not lead and not icon:
		draw_rect(Rect2(box.position.x+6,box.position.y+10,4,box.size.y-26),ink)
		draw_rect(Rect2(box.position.x+6,box.end.y-12,4,4),ink)
	var title_size:=27
	while title_size>20 and measure(label,title_size,strong)>width-strip:title_size-=1
	clipped(p,label,title_size,width-strip,ink,strong)
	for i in count:
		clipped(p+Vector2(0,detail_y+step*i),lines[i],24,width-strip,TEXT)

func _trailer_image()->void:
	# The cab's screen sits below the horizon and can be cropped as pitch
	# or FOV changes. Reuse its existing texture while the rear feed is live.
	var image:Texture2D=w.freight.console.rear_image()
	if not image:return
	var width:=minf(480.,span.x*.27)
	var pos:=Vector2(center.x-width*.5,178. if not w.pilot.pin.is_empty() else 90.)
	if duration>0. or exposure.active:pos.y+=108.
	var box:=Rect2(pos,Vector2(width,width*.5))
	draw_rect(box.grow(5.),DARK)
	draw_rect(box.grow(2.),ok,false,2.)
	draw_set_transform((pos+Vector2(width,0))*units,0.,Vector2(-units,units))
	draw_texture_rect(image,Rect2(Vector2.ZERO,box.size),false)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*units)

func _approach()->void:
	# The landing strip is a radar altimeter and a four-valve witness.
	# Both readings follow the same braking curve as the capsule.
	var altitude:float=w.Arrival.height(w.descent)
	var rate:float=w.Arrival.velocity(w.descent)
	var contact:bool=w.descent<=w.Arrival.HOLD
	var accent:=ok if contact else warn
	var edge:=maxf(48.,center.x-892.)
	var far:=span.x-edge
	draw_rect(Rect2(0,0,span.x,76),INK)
	_mark("polar",Vector2(edge+18,38),43.,warn)
	copy(Vector2(edge+55,38),"NADIR",29,PAPER,strong)
	draw_rect(Rect2(edge+172,23,2,30),LIP)
	copy(Vector2(edge+203,38),w.sector(),28,TEXT)
	var action:="Skip descent"
	var key:String=w.controls.hint("use")
	var key_width:=maxf(44.,measure(key,24,strong)+22.)
	var pad:=far-measure(action,24)-17.-key_width
	draw_rect(Rect2(pad,18,key_width,40),CERAMIC)
	copy(Vector2(pad+key_width*.5,38),key,24,INK,strong,.5)
	copy(Vector2(far,38),action,24,CERAMIC,null,1.)
	var y:=span.y-55.
	draw_rect(Rect2(0,y-55,span.x,110),INK)
	var status:="Surface contact" if contact else ("Final approach" if altitude<25. else "Powered descent")
	for i in 4:
		var at:=Vector2(edge+10+24*(i%2),y-12+24*(i/2))
		draw_circle(at,9.,accent,false,2.4,true)
		var jet:Node3D=w.arrival.outlets[w.Arrival.BELLS[i]].field
		if jet.visible:draw_circle(at,5.,accent,true,-1.,true)
	copy(Vector2(edge+70,y-19),"ONE-WAY LANDER",20,MUTED,SMALL)
	copy(Vector2(edge+69,y+13),status,31,accent,strong)
	var left:=edge+411.
	var right:=far-459.
	var ratio:=1.-clampf(rate/w.Arrival.velocity(w.TOUCHDOWN),0.,1.)
	var cursor:=lerpf(left,right,ratio)
	draw_rect(Rect2(left,y+3,right-left,2),SLATE)
	draw_rect(Rect2(left,y+3,cursor-left,2),accent)
	for i in 41:
		var x:=lerpf(left,right,i/40.)
		var high:=15. if i%5==0 else 5.
		draw_rect(Rect2(x-1,y-high-3,2,high),accent if x<=cursor else LIP)
	draw_colored_polygon(PackedVector2Array([Vector2(cursor,y+7),Vector2(cursor-9,y+20),Vector2(cursor+9,y+20)]),accent)
	for i in 2:
		var x:=far-235.+i*235.
		var unit:="m/s" if i else "m"
		var value:="%.1f"%rate if i else ("%.1f"%altitude if altitude>=1. else "%.2f"%altitude)
		copy(Vector2(x,y-21),"DESCENT" if i else "HEIGHT",20,MUTED,SMALL,1.)
		copy(Vector2(x,y+14),unit,24,CERAMIC,null,1.)
		copy(Vector2(x-measure(unit,24)-10,y+14),value,36,PAPER,SMALL,1.)

func _draw()->void:
	if capturing:cap_texts.clear()
	_windows.clear()
	_used_markers.clear()
	if not w or not w.live or get_tree().paused:return
	_draw_field()
	if _archive_time>0. and _archive_flight==w.port.in_flight() and shipment_notice().is_empty():_draw_archive()

# F5 and F9 also work over a live map, work order, minimal visor or flight.
# Keep their feedback outside the field queue and clear of the downlink rails.
func _draw_archive()->void:
	var h:=size.y*get_viewport().get_final_transform().y.length()
	layout(Vector2(1152,648),clampf(720./maxf(1.,h),1.,1.333))
	var px:=23
	var width:=minf(span.x-80.,maxf(measure(_archive_label,25,strong),measure(_archive_detail,px))+60.)
	var lines:=wrap_text(_archive_detail,px,width-48.)
	var y:=91. if _archive_flight else span.y*.29
	var area:=Rect2(center.x-width*.5,y,width,54.+lines.size()*29.)
	var ink:=Color("9fdfc5") if _archive_label=="Colony saved" else Color("ffa063")
	draw_rect(area,Color("101a20fa"))
	draw_rect(Rect2(area.position,Vector2(5.,area.size.y)),ink)
	copy(Vector2(center.x,y+26.),_archive_label,25,ink,strong,.5)
	for i in lines.size():
		copy(Vector2(center.x,y+56.+i*29.),lines[i],px,PAPER,null,.5)

func _rescue_watch()->void:
	if not w.get("expeditions"):return
	var party=w.expeditions
	var state:String=party.story.rescue
	if state not in ["window","escort"]:return
	var panel:=_upper_slot(Vector2(285.,68.),25.,true)
	if not panel.has_area():return
	_windows.append(panel)
	_plaque(panel)
	var left:=ceili(party.story.left)
	var tint:=warn if left<=90 else ok
	var title:="Reach the refuge" if state=="window" else ("Both in reach" if party.together() else "Team   ·   %d m"%ceili(party.convoy.distance()))
	copy(panel.position+Vector2(13,26),title,21,tint,strong)
	copy(panel.position+Vector2(13,53),"Transfer   /   %02d : %02d"%[floori(left/60.),left%60],20,Color.WHITE,strong)

func _draw_field()->void:
	if w.book.visible or w.map.visible:
		if w.descent<=0. and not w.port.in_flight() and not (w.get("orbit") and w.orbit.away()):exposure.draw(self,true)
		return
	# Protect the secondary type on sub-630-line windows. The player's
	# scale and our ordinary narrow-window fit still apply independently.
	var screen_height:=size.y*get_viewport().get_final_transform().y.length()
	layout(Vector2(1152,648),clampf(720./maxf(1.,screen_height),1.,1.333))
	if w.get("orbit") and w.orbit.voyage.film:
		w.orbit.voyage.film.draw(self)
		return
	if w.get("orbit") and w.orbit.broadcast.film:
		w.orbit.broadcast.draw(self,w)
		return
	if w.get("orbit") and w.orbit.away():
		w.orbit.draw(self)
		return
	if w.descent>0.:
		_approach()
		return
	if w.port.in_flight():
		w.port.draw(self)
		return
	if minimal or w.wheel.visible:
		exposure.draw(self,true)
		return
	if w.work.tool=="link" and not w.freight.riding and not w.freight.train:
		SiteReadout.route_trace(self,w.work)
	var seated:bool=w.freight.train!=0
	var on_foot:bool=not w.freight.riding and not w.work.mast
	var advancing:bool=w.fast>0
	var navigating:bool=on_foot and not advancing and w.work.tool=="" and not w.work.remote
	# The bound field offer already passed the valve's reach and sight test.
	# Keep the pressure dial clear without dismissing either tracked target.
	var valve:bool=w.survival.station!=0 or exposure.valve_target(w)
	var crossing:bool=navigating and w.guiding_hatch
	var focus:=_survey_focus() if navigating else {}
	var pin:Dictionary=w.pilot.pin if w.pilot.pin.has("pos") else {}
	if navigating and pin:pin=w.works.walk_pin(pin,w.actor.position)
	var shared:bool=not focus.is_empty() and is_same(focus.id,pin.get("id"))
	var station_prompt:=false
	var local:bool=w.prompt!=""
	if w.prompt.ends_with("   /   Fabricating") and (not focus.is_empty() or not pin.is_empty() or guidance==2 and not w.sandbox):local=false
	if navigating and flashes and w.pulse>13.9:
		# The sweep is scene feedback. The instrument faces cover its arc.
		var t:=15.-float(w.pulse)
		draw_arc(center,25+t*400,0,TAU,100,Color(ok,clampf((1.-t)*.6,0.,.6)),2.,true)
	if seated:
		_windows.append(RailBoard.draw(self))
		exposure.draw(self)
	else:
		var survey:=scope.read(w) if w.work.mast else {}
		# Goal upper left, thin compass across the top; coordinates, the key
		# directory and the parts list live in Orders/checklist, not here.
		var clock_shown:=false
		if showing_receipt():_windows.append(MissionPlate.receipt(self,w.career.era))
		elif not advancing and w.welcome_delay<=0.:
			var advice:=_goal_advice(focus,local) if guidance==2 else ""
			_windows.append(_programme(w.career.name_for(),guidance,advice))
			clock_shown=guidance>0 and w.career.showing_home_test
		if not advancing:_compass({} if navigating else pin)
		_rescue_watch()
		exposure.draw(self)
		var instruments:=Scope.face(self,survey) if survey.get("remote",false) else _vitals(exposure.showing_protection,clock_shown)
		_windows.append(instruments)
		if w.freight.driving:
			_inclinometer(instruments.position-Vector2(0,80))
			if w.freight.carrier:_trailer_image()
			_ride_pin()
			_boulder_marker()
	var bar:=_quickbar()
	if bar.has_area():_windows.append(bar)
	var dock:=bar.position.y-12. if bar.has_area() else span.y-34.
	_bubble_top=dock
	_dock=dock
	var compact:=span.x<1920.
	var cpad:=8. if compact else 24.
	var cgap:=6. if compact else 14.
	var cpx:=roundi(21*caption_scale)
	var c_left:=maxf(423. if compact else 34.,_header_left())
	var cwide:=minf(808. if compact else minf(808.,span.x*.56),span.x-c_left-62.)
	var caption_lines:=wrap_text(caption,cpx,cwide) if radio_t>0. and subtitles and caption!="" else PackedStringArray()
	var caption_height:=caption_lines.size()*cpx*1.22+cpad if not caption_lines.is_empty() else 0.
	var field_caption:bool=caption_height>0. and not advancing and w.work.tool!=""
	var action:bool=advancing or (not seated and local) or (on_foot and (w.actor.line_blocked>0. or w.actor.pipe_contact>0. or w.actor.crouched or w.actor.tucked))
	var action_height:=92. if compact else 98.
	var upper_caption:=field_caption or (action and caption_height>dock-4.-cgap-center.y-span.y*.18-action_height)
	_cap_h=0. if upper_caption else caption_height
	if advancing:
		var mode:="Grid watch" if w.daylight.supervision.enabled else "Shift"
		if w._service_shift:mode="Pad %03d"%w._service_watch.pad
		elif not w._kit_shift.is_empty():mode="Kit   ·   Cell %03d"%w._kit_shift.site
		_prompt("%s   ×%d   ·   "%[mode,w.fast]+w.daylight.time_text(w._advance),w.controls.hint("use")+"   Return to real time",warn,dock-90)
	elif not w.work.tool.is_empty() and w.work.tool!="drive":
		var projection:=SiteReadout.draw(self,dock)
		_windows.append(projection)
		_bubble_top=projection.position.y
	elif w.work.tool!="":
		var footer:String=w.work.footer()
		var px:=18 if measure(footer,18,SMALL)<span.x-870. else 16
		var rows:=wrap_text(footer,px,span.x-870.,SMALL)
		var height:=rows.size()*px*1.3+16.
		var width:=minf(span.x-846.,measure(footer,px,SMALL)+38.)
		var box:=Rect2(center.x-width*.5,dock-height,width,height)
		_windows.append(box)
		_plaque(box,GLASS,6.,false)
		paragraph(Vector2(center.x,box.position.y+8+px*.65),footer,px,span.x-870.,CERAMIC,SMALL,1.3,.5)
		_dock=box.position.y
		_prompt(w.work.title,w.work.subtitle,warn if w.work.problem!="" else ok,box.position.y-93.)
	elif w.actor.line_blocked>0. and on_foot:
		var line:="Cable" if w.actor.overhead_cable else "Pipe"
		_prompt(line+" too low","Back up or sidestep to a higher span",warn,dock-90)
	elif w.actor.pipe_contact>0. and not w.actor.crouched and on_foot:
		var line:="cable" if w.actor.overhead_cable else "pipe"
		_prompt(w.controls.hint("slow")+"   Duck under "+line,"Hold Precision and walk forward",warn,dock-90)
	elif local and not seated:
		station_prompt=w.works.sites.get(w._target,{}).get("kind")=="oxy_station"
		var title:String=w.prompt
		var detail:String=w.detail
		var use:String=w.controls.hint("use")+"   "
		# The survey runs every 0.13 s. Keep the only fill percentage on
		# the live wrist meter and show remaining time at the control.
		if station_prompt and w.survival.station==w._target and w._target in w.net.machines and title==use+"Disconnect suit":
			detail=w.book.LifePanel.valve_note(w,w._target,w.net.machines[w._target].powered)
		if not w._resource.is_empty():
			if title.begins_with(use+"Mine   /   "):
				title=use+"Hold to mine   ·   "+w.item(w._resource.item)
				detail=detail.replace("   ·   Hold to extract","")
			elif title.begins_with(use+"Recover   /   "):
				title=use+"Hold to recover   ·   "+w.item(w._resource.item)
				detail=detail.replace("   ·   Hold to extract","")
		_prompt(title,detail,PAPER,center.y+215.)
	elif w.actor.tucked and on_foot:
		_prompt("Knees tucked","Move clear before standing",PAPER,dock-90)
	elif w.actor.crouched and on_foot:
		_prompt("Crouched","Move clear and release Precision to stand",PAPER,dock-90)
	var repeated:bool=w.work.tool!="" and ((headline=="Cannot place" and w.work.problem==sub) or headline=="First breath")
	# Keep the live suit warning and bearings. An entry toast can outlast
	# the fault if grid power or water arrives while the notice is open.
	var entry:bool=headline=="Breathable" and not _scan_notice
	if entry and exposure.showing_dock_issue:repeated=true
	# An early use reports the bearing and distance at that instant. The
	# live station prompt follows the player around to the coupling.
	if station_prompt and headline.begins_with("Valve ") and headline.ends_with(" m"):repeated=true
	if station_prompt and w.survival.station and headline=="Connected   ·   Stay at the valve":repeated=true
	if headline=="Installed" and w.work.installed and w.work.tool=="place":repeated=true
	if caption_height>0.:
		var dy:=dock-4.-caption_height
		if upper_caption:dy=maxf(92.,minf(center.y-64.,_bubble_top-cgap)-caption_height)
		var x:=clampf(center.x-cwide*.5-14.,c_left,span.x-cwide-62.)
		var subtitles_box:=Rect2(x,dy,cwide+28.,caption_height)
		if valve and upper_caption and navigating:
			# Reserve the strip below the coupling for speech. The pressure
			# dial is above the reticle, exactly where field captions usually sit.
			var candidate:=Rect2(x,_bubble_top-cgap-caption_height,cwide+28.,caption_height)
			if candidate.position.y>=center.y+52. and not _windows.any(func(other):return other.grow(4.).intersects(candidate)):
				subtitles_box=candidate
				dy=candidate.position.y
		_windows.append(subtitles_box)
		_plaque(subtitles_box,DARK)
		for i in caption_lines.size():
			copy(Vector2(subtitles_box.get_center().x,dy+cpad*.5+cpx*(.61+1.22*i)),caption_lines[i],cpx,PAPER,null,.5)
	var urgent:=_urgent(headline)
	if duration>0. and urgent and not repeated:
		_prompt(headline,sub,warn,92.,true,valve)
	if navigating:
		if not valve and not crossing:_bearings(focus,pin,shared)
		elif duration>0. and _scan_notice and _scan_had_focus:
			# A fresh recipe scan needs immediate feedback even with the
			# valve under the reticle. Keep the dial and its action clear.
			_bearings(focus,{},false,true)
	if duration>0. and not advancing and not urgent and not repeated and not field_caption:
		if not _scan_notice:_prompt(headline,w.survival.stow_note() if entry and w.actor.comfortable else sub,ok,92.,true,valve or station_prompt)
		elif navigating and not _scan_had_focus:
			_prompt("No "+w.item(w.pilot.preferred).to_lower()+" returns",_scan_controls(false),ok,92.,true,valve)
	if navigating and duration<=0. and not valve and w.actor.vault_available and not upper_caption:
		if w.actor.crouched:
			_prompt(w.controls.hint("jump")+"   Vault conveyor","Release "+w.controls.hint("slow")+" and jump with the pack folded",ok,92.,true)
		else:
			_prompt(w.controls.hint("jump")+"   Cross conveyor","Face straight across the low span and jump",ok,92.,true)
	if not w.freight.riding and not advancing:
		if w.work.tool=="":
			if navigating and not valve and not crossing:_markers(focus,pin,shared)
			draw_circle(center,4.5,INK)
			draw_circle(center,2.3,PAPER)
		else:
			_terminals()
			draw_arc(center,7,0,TAU,20,INK,4.)
			draw_arc(center,7,0,TAU,20,PAPER,2.)
	if w.mining_t>0. and not advancing:
		draw_arc(center,25,-PI*.5,TAU*w.mining_t-PI*.5,48,ok,4.)
