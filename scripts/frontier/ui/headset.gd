extends "res://scripts/ui/drawing.gd"
## Shared instrument faces. The visor reads the same world as the field
## manual, with no simulation or inventory state maintained in the renderer.
const Marks:=preload("res://scripts/frontier/ui/marks.gd")
const Swatches:=preload("res://scripts/frontier/ui/swatches.gd")
const Prints:=preload("res://scripts/frontier/ui/prints.gd")
const Programme:=preload("res://scripts/frontier/ui/programme_view.gd")
const Hotkeys:=preload("res://scripts/frontier/ui/shortcuts.gd")
const Draft:=preload("res://scripts/frontier/ui/draft.gd")
const CERAMIC:=Color("ebe8dc")
const ENAMEL:=Color("151e23")
const SLATE:=Color("27373f")
const LIP:=Color("7d8d90")
const MINT:=Color("87e2c3")
const ORANGE:=Color("ff793d")
const MUTED:=Color("bec9c6")
const GLASS:=Color("10181de8")
const EDGE:=Color("84a1a680")
const NOTCH:=Color("0a0f12")
const BEARINGS:=["N","NE","E","SE","S","SW","W","NW"]
var w:Node
var ok:=MINT
var warn:=ORANGE
var contrast:=false
var _air:={}
var _air_age:=-1.
var _air_id:=0
var _using_dash:=false
var _ring_fast:=PackedVector2Array()
var _ring_slow:=PackedVector2Array()

func _ready()->void:
	super()
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in range(51):
		var ray:=Vector2.DOWN.rotated(deg_to_rad(35.+i*5.8))
		var marks:=_ring_slow if i%5==0 else _ring_fast
		marks.append(ray*(41. if i%5==0 else 45.))
		marks.append(ray*49.)

func _plaque(box:Rect2,colour:=GLASS,r:=10.,edge:=true)->void:
	var p:=box.position
	var z:=box.end
	var points:=PackedVector2Array([p,Vector2(z.x-r,p.y),Vector2(z.x,p.y+r),z,
		Vector2(p.x+r,z.y),Vector2(p.x,z.y-r)])
	draw_colored_polygon(points,Color(colour,1.) if contrast else colour)
	if edge:
		points.append(p)
		draw_polyline(points,Color(LIP if contrast else EDGE),1.4,true)

func _mark(key:String,at:Vector2,side:float,tint:=CERAMIC)->void:
	Marks.draw(self,key,Rect2(at-Vector2.ONE*side*.5,Vector2.ONE*side),tint)

func _drilled(at:Vector2)->void:
	draw_circle(at,4.,NOTCH,true,-1.,true)
	draw_circle(at,3.,LIP,true,-1.,true)
	draw_line(at-Vector2(-1.6,1.6),at+Vector2(-1.6,1.6),ENAMEL,1.6,true)

func _ticks(at:Vector2,width:float,value:float,ink:Color,count:=14,thickness:=6.)->void:
	var len:=width/count
	var n:=clampi(ceili(value*count),0,count)
	for i in count:
		draw_rect(Rect2(at.x+len*i,at.y,len-2,thickness),ink if i<n else Color("48565b"))

func _reading(at:Vector2,mark:String,value:String,ratio:float,ink:Color,title:="",width:=162.)->void:
	_mark(mark,at+Vector2(11,4),27.,ink)
	if title!="":copy(at+Vector2(37,0),title,16,MUTED,SMALL)
	copy(at+Vector2(width+34,0),value,20,CERAMIC,strong,1.)
	_ticks(at+Vector2(34,15),width,ratio,ink)

func _instrument(at:Vector2,ratio:float,tint:Color,mark:String,value:String,legend:String)->void:
	draw_circle(at,67.,NOTCH,true,-1,true)
	draw_arc(at,67.,0,TAU,90,LIP,1.65,true)
	draw_arc(at,61.,0,TAU,90,SLATE,6.,true)
	var a:=deg_to_rad(125.)
	var b:=deg_to_rad(290.)
	draw_arc(at,56.,a,a+b,78,Color("3c494d"),8.,true)
	var r:=clampf(ratio,0.,1.)
	if r>0.:
		draw_arc(at,56.,a,a+b*r,78,tint,7.,true)
		draw_circle(at+Vector2.RIGHT.rotated(a+b*r)*56.,4.,CERAMIC,true,-1,true)
	draw_set_transform(at*units,0.,Vector2.ONE*units)
	draw_multiline(_ring_slow,Color("b7c8c7"),1.8,true)
	draw_multiline(_ring_fast,Color("778689"),1.,true)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*units)
	_mark(mark,at+Vector2(0,-23),24.,tint)
	copy(at+Vector2(0,6),value,27 if value.length()>=5 else 32,CERAMIC,strong,.5)
	copy(at+Vector2(0,34),legend,16,tint,SMALL,.5)

func _location()->Rect2:
	var p:Vector3=w.actor.position
	var label:String=w.sector()
	var light:float=rad_to_deg(asin(clampf(w.lighting.direction.y,-1.,1.)))
	var box:=Rect2(34,30,362,84)
	var at:=box.position
	_plaque(box)
	_plaque(Rect2(at+Vector2(6,6),Vector2(70,72)),CERAMIC,8.,false)
	_mark("polar",at+Vector2(41,33),42.,ENAMEL)
	copy(at+Vector2(41,62),"S  %02d"%(w.Manifest.DISTRICTS.find(label)+1),16,ENAMEL,SMALL,.5)
	clipped(at+Vector2(90,27),label,25,256,CERAMIC,strong)
	var coords:="E %+.0f   N %+.0f"%[p.x,-p.z]
	copy(at+Vector2(90,60),coords,18,MUTED,SMALL)
	_drilled(at+Vector2(345,65))
	var hint:String=w.daylight.hint.replace("RIDGE SHADOW    /    SUN IN ","SUN IN ").replace("RIDGE SHADOW    /    CHECK RESERVES","RIDGE SHADOW")
	var info:="%.1f°"%light if hint=="" else "%.1f°   %s"%[light,hint]
	var shade:=Rect2(at+Vector2(10,84),Vector2(maxf(126,measure(info,17,SMALL)+67.),36))
	_plaque(shade,Color("10181ddd"),7,false)
	_mark("sun",shade.position+Vector2(21,18),24.,warn if hint!="" else CERAMIC)
	copy(shade.position+Vector2(43,18),info,17,warn if hint!="" else CERAMIC,SMALL)
	return box.merge(shade)

func _programme(name:String,guidance:int,advice:String)->Rect2:
	if guidance==0:return Rect2()
	var number:int=w.career.era+1
	var sandbox:bool=w.sandbox
	var title:String="Sandbox" if sandbox else name
	var task:String=w.career.objective(w)
	var width:=minf(420.,span.x*.32)
	var first_choice:=number==1 and not sandbox and guidance==2 and advice.contains("Choose a project")
	var suggestion:bool=first_choice and w.pilot.project=="oxy_station"
	if suggestion:task="Oxygen station"
	var lines:=wrap_text(task,30,width-98.,strong)
	var info:=wrap_text(advice,24,width-36.) if guidance==2 and advice!="" else PackedStringArray()
	# Give the action its own row when it fits the existing advice space.
	# Read live bindings even while the career text awaits its next refresh.
	var key:=""
	var orders:=""
	if not info.is_empty():
		if first_choice:
			key=w.controls.hint("survey")
			orders=w.controls.hint("log")+" Orders"
			info=PackedStringArray(["Scan for iron","Suggested start" if suggestion else "Hearth first"])
		elif advice.contains("   "):
			var lead:=advice.get_slice("   ",0)
			if lead in [w.controls.hint("survey"),w.controls.hint("craft"),w.controls.hint("wheel"),w.controls.hint("use"),w.controls.hint("log")]:
				var rows:=wrap_text(advice.substr(lead.length()),24,width-36.-tag_width(lead)-12.)
				if rows.size()<=info.size():
					key=lead
					info=rows
	var cap:=22+lines.size()*34
	var height:=42+cap+(info.size()*30+12 if info.size() else 0)
	var box:=Rect2(34.,30.,width,height)
	_plaque(box)
	var p:=box.position
	var tint:=warn if not sandbox else ok
	if sandbox:
		_plaque(Rect2(p+Vector2(10,10),Vector2(60,60)),tint,8,false)
		_mark("build",p+Vector2(40,40),36,ENAMEL)
	else:
		# Keep the badge alongside the first line when the task wraps.
		Programme.patch(self,Rect2(p+Vector2(3,4),Vector2(75,75)),number-1,false)
		# The patch carries its own number. Drop the duplicate serial
		# before sacrificing the end of a long programme name.
		var heading:="%02d  /  %s"%[number,title.to_upper()]
		if number<=9 and measure(heading,21,SMALL)<=width-98.:title=heading
	Draft.fit(self,p+Vector2(84,23),title.to_upper(),21,width-98.,tint,SMALL)
	var y:=56.
	for line_text in lines:
		clipped(p+Vector2(84,y),line_text,30,width-98.,CERAMIC,strong)
		y+=34.
	if info.size():
		y+=3.
		line(p+Vector2(18,y-14),p+Vector2(width-18.,y-14),EDGE,1.)
		var x:=18.
		if key!="":x+=keycap(p+Vector2(x,y+8),key,20,ENAMEL,ok)+12.
		for i in info.size():
			var at:=p+Vector2(x,y+8)
			if orders!="" and i==1:
				var right:=p.x+width-18.
				copy(Vector2(right,at.y),orders,20,CERAMIC,null,1.)
				clipped(at,info[i],20,right-at.x-measure(orders,20)-12.,MUTED)
			else:
				copy(at,info[i],24,ok if key!="" else TEXT)
			if orders!="":x=18.
			y+=30.
	return box

func _heading(azimuth:float,left:float,pin:Dictionary)->Rect2:
	# Swing the tape beneath a fixed sight. Half-winds and ten-degree
	# ticks never print across the numerical window.
	var length:=clampf(center.x-left-12.,65.,290.)
	var y:=48.
	var x:=center.x
	fade(Rect2(x-length-12,y-34,length+12,63),CLEAR,Color("091116eb"))
	fade(Rect2(x,y-34,length+12,63),Color("091116eb"),CLEAR)
	var step:=length/65.
	var marks:=PackedVector2Array()
	for i in range(-13,15):
		var angle:=floori(azimuth/5.)*5+i*5
		var dx:=(angle-azimuth)*step
		if absf(dx)>length or absf(dx)<50.:continue
		var cardinal:=angle%45==0
		var p:=Vector2(x+dx,y+15)
		marks.append(p)
		marks.append(p-Vector2(0,15 if cardinal else 10 if angle%10==0 else 5))
		if cardinal and absf(dx)>62.:
			var label:String=BEARINGS[posmod(angle/45,8)]
			copy(p-Vector2(0,31),label,22 if label.length()==1 else 17,warn if angle%360==0 else CERAMIC,strong,.5,true)
	draw_multiline(marks,Color("dce2dd"),1.7,true)
	_plaque(Rect2(x-47,24,94,42),Color("0c1319fc"),7)
	copy(Vector2(x,45),"%03d°"%posmod(roundi(azimuth),360),23,CERAMIC,SMALL,.5)
	draw_colored_polygon(PackedVector2Array([Vector2(x-8,68),Vector2(x+8,68),Vector2(x,78)]),warn)
	if pin.has("pos"):
		var delta:Vector3=pin.pos-w.actor.position
		var deg:=rad_to_deg(atan2(delta.x,-delta.z))
		var off:=wrapf(deg-azimuth,-180.,180.)*step
		var pos:=Vector2(x+clampf(off,-length,length),74.)
		if absf(off)>length:chevron(pos,Vector2.RIGHT*signf(off),7.,warn,3.)
		elif absf(off)>15.:_mark("pin",pos,21.,warn)
	return Rect2(x-length-12.,y-34.,2.*(length+12.),72.)

func _aux_strip(at:Vector2,mark:String,label:String,tint:Color=CERAMIC,value:=-1.)->Rect2:
	var height:=43. if value>=0. else 36.
	var width:=maxf(220.,measure(label,18,SMALL)+61.)
	var box:=Rect2(at.x,at.y-height,width,height)
	_plaque(box,Color("10181dec"),6.,false)
	_mark(mark,box.position+Vector2(21,height*.5),24,tint)
	copy(box.position+Vector2(42,18),label,18,tint,SMALL)
	if value>=0.:_ticks(box.position+Vector2(42,32),width-54,value,tint,22,4.)
	return box

func _cabin()->Dictionary:
	if not w.actor.comfortable:return {}
	var id:int=w.hab.zone_at(w.actor.position)
	if _air_id!=id or w.elapsed-_air_age>=.5 or w.elapsed<_air_age:
		_air_id=id
		_air_age=w.elapsed
		_air=w.hab.inspect(id)
	return _air

func _flight_meter(at:Vector2)->Rect2:
	var jet=w.flight_pack
	var remaining:float=w.pilot.propellant
	var tone:=warn if jet.automatic or remaining<jet.reserve+7. else ok
	var box:=Rect2(at-Vector2(0,81),Vector2(362,81))
	_plaque(box,GLASS,9.)
	var p:=box.position
	_mark("jet",p+Vector2(24,21),27.,tone)
	var mode:="Auto-land" if jet.automatic else "Flight pack"
	copy(p+Vector2(46,20),mode,22,tone,strong)
	copy(p+Vector2(345,20),"%.1f s"%remaining,22,CERAMIC,SMALL,1.)
	_ticks(p+Vector2(16,39),330,remaining/180.,tone,44,5.)
	if not w.unlimited:
		var x:=p.x+16.+330.*clampf(jet.reserve/180.,0.,1.)
		draw_rect(Rect2(x-2,p.y+35,4,13),CERAMIC)
	var height:="No return" if is_inf(jet.height) else ("%.1f m"%jet.height if jet.height<100. else "%.0f m"%jet.height)
	var speed:float=w.actor.velocity.y
	var arrow:="Up" if speed>.09 else ("Down" if speed<-.09 else "Hold")
	copy(p+Vector2(16,62),"AGL  "+height,19,TEXT,SMALL)
	copy(p+Vector2(345,62),arrow+"  %.1f m/s"%absf(speed),19,TEXT,SMALL,1.)
	return box

func walking_clock()->String:
	return "ON FOOT   "+w.return_walk.duration(w.return_walk.walking_seconds(w))

func _vitals(showing_protection:=false,clock_shown:=false)->Rect2:
	_using_dash=w.freight.driving and not w.freight.chase and w.freight.console.speed_in_view(w.camera,4. if _using_dash else 16.)
	var left:=20. if _using_dash else 159.
	var box:=Rect2(35,span.y-187.,left+217.,153.)
	var p:=box.position
	var centre:=p+Vector2(79,77)
	var ticks:=p+Vector2(left,69)
	var top:=p+Vector2(left,26)
	var signpos:=p+Vector2(7,-5)
	var pad:=box
	var notice:String="" if showing_protection else w.survival.status_hint(clock_shown)
	if w.survival.station:notice="O₂ connected   ·   %d%%"%w.pilot.oxygen_percent()
	if notice!="" and not w.freight.riding:
		pad=pad.merge(_aux_strip(signpos,"links" if w.survival.station else "home",notice,ok if w.survival.station else warn))
		signpos.y-=40.
	_plaque(box,Color("111a1ef2"),13.)
	_drilled(p+Vector2(15,14))
	_drilled(box.end-Vector2(14,12))
	line(p+Vector2(left-1.,45),p+Vector2(left+196.,45),EDGE,1.5)
	var load:float=w.pilot.load_kg()
	var cap:float=w.flight_pack.LIMIT_KG if w.thrust else w.pilot.load_limit
	if w.freight.riding:
		var info:Dictionary=w.freight.instruments()
		var speed:float=info.speed
		if not _using_dash:
			_instrument(centre,absf(speed)/info.get("limit",16.),warn if speed<-.2 else ok,
				"speed",str(roundi(speed*3.6)),"km/h")
		clipped(top,info.name,18,200,CERAMIC,SMALL)
		if w.freight.driving:
			var power:float=w.freight.indicated_kw
			var display:="%.0f%%"%(info.charge*100.)
			_reading(ticks,"battery",display,info.charge,ok if info.charge>.15 else warn,"TRACTION")
			var flow:="REGEN" if power<-.1 else "DRAW"
			pad=pad.merge(_aux_strip(signpos,"power","%s   %.1f kW"%[flow,absf(power)],ok if power<-.1 else CERAMIC))
			signpos.y-=40.
			load=w.freight.rover.load_kg
			if w.freight.carrier:load+=w.freight.carrier.payload
			cap=w.freight.capacity()
		else:
			_reading(ticks,"oxygen",w.return_walk.duration(w.return_walk.reserve_seconds(w)),w.pilot.oxygen_fraction(),ok if w.pilot.oxygen_fraction()>.30 else warn,"RIDING")
		# Moving the same tank from the cab to a walking suit increases its
		# draw. Keep the dismount estimate visible beside charge and cargo.
		var tint:Color=warn if w.pilot.oxygen_fraction()<=.30 else CERAMIC
		pad=pad.merge(_aux_strip(signpos,"helmet",walking_clock(),tint))
	elif w.actor.comfortable:
		var here:=_cabin()
		var pressure:float=here.get("pressure",0.)
		if here.get("safe",false):
			_instrument(centre,pressure,ok,"pressure","%d%%"%roundi(100.*pressure),"AIR")
			copy(top,"O₂ %.1f%%   %.1f°C"%[here.oxygen*100.,here.temperature],19,ok,SMALL)
		else:
			_instrument(centre,w.pilot.oxygen_fraction(),ok,"home","EVA","RACK")
			copy(top,"BREATHABLE",19,ok,SMALL)
		var stored:float=minf(w.pilot.oxygen_fraction(),w.pilot.charge)
		_reading(ticks,"helmet","Ready" if stored>.9999 else "%d%%"%floori(stored*100.),stored,ok,"SUIT")
	else:
		var urgent:bool=not w.survival.station and w.return_walk.urgent
		var low:bool=not w.survival.station and w.pilot.oxygen_fraction()<.30
		var time:int=w.return_walk.reserve_seconds(w)
		_instrument(centre,w.pilot.oxygen_fraction(),warn if low or urgent else ok,
			"helmet",w.return_walk.duration(time),"O₂")
		if urgent or (not w.survival.station and w.return_walk.safe and w.return_walk.distance>45.):
			var note:String=("Valve   ~" if w.return_walk.valve else "Airlock   ~")+w.return_walk.duration(w.return_walk.seconds) if w.return_walk.safe else "No oxygen source"
			pad=pad.merge(_aux_strip(signpos,"walk",note,warn if urgent else CERAMIC))
			signpos.y-=40.
		if w.thrust:
			pad=pad.merge(_flight_meter(signpos))
		elif w.pilot.propellant>0.:
			pad=pad.merge(_aux_strip(signpos,"jet","Flight    %.0f s"%w.pilot.propellant,ok,w.pilot.propellant/180.))
		var mode:="SPRINT   /   2× O₂" if w.pilot.sprinting else "EVA   /   VACUUM"
		if w.actor.crouched:mode="EVA   /   CROUCH"
		elif w.work.mast:mode="SURVEY MAST"
		elif w.thrust:mode="EVA   /   FLIGHT"
		copy(top,mode,18,warn if urgent else CERAMIC,SMALL)
		if w.pilot.lamp:_mark("light",top+Vector2(182,0),24,warn)
		_reading(ticks,"battery","%d%%"%roundi(w.pilot.charge*100.),w.pilot.charge,ok if w.pilot.charge>.15 else warn,"CELL")
	var text:="%.0f / %.0f kg"%[load,cap] if w.freight.driving else "%.1f / %.0f kg"%[load,cap]
	_reading(ticks+Vector2(0,47),"weight" if w.freight.driving else "pack",text,load/cap,warn if load/cap>.91 else CERAMIC)
	# A dedicated engraved health strip keeps the instrument's geometry
	# stable when load, remaining air and cockpit information change.
	var health:float=w.pilot.health
	var tone:Color=warn if health<=50. else ok
	var left_edge:=Vector2(p.x+6,box.end.y+3)
	var bottom:=Rect2(left_edge,Vector2(box.size.x-12.,28.))
	_plaque(bottom,Color("10181dec"),4.,false)
	var plus:=left_edge+Vector2(14,14)
	draw_rect(Rect2(plus-Vector2(2,7),Vector2(4,14)),tone)
	draw_rect(Rect2(plus-Vector2(7,2),Vector2(14,4)),tone)
	copy(left_edge+Vector2(29,13),str(w.pilot.health_points()),17,CERAMIC,strong)
	_ticks(left_edge+Vector2(74,10),bottom.size.x-86.,health*.01,tone,20,8.)
	return pad.merge(bottom)

func _legend()->Rect2:
	var actions:Array=w.shortcuts()
	if not w.freight.riding and w.work.tool=="" and not w.work.mast:
		actions.insert(2,["right" if w.controls.pad else "inventory","Inventory"])
		actions.insert(3,["quick","Quick build"])
	var p:=Vector2(span.x-35,span.y-53)
	# The physical starboard monitor occupies the bottom quarter of the
	# windshield view. Leave its clearance reading and guide lines visible.
	if w.freight.driving and not w.freight.chase:p.y=span.y*.735
	var occupied:=Rect2(p,Vector2.ZERO)
	for i in actions.size():
		var pair:Array=actions[actions.size()-1-i]
		var key:String=pair[2] if pair.size()>2 else Hotkeys.dial_key(w.controls) if pair[0]=="quick" else w.controls.hint(pair[0])
		var width:=maxf(42.,measure(key,18,strong)+19.)
		var label:String=pair[1]
		if pair[0]=="survey":label="Scan  ·  hold"
		var r:=Rect2(p-Vector2(width,16),Vector2(width,32))
		var area:=Rect2(r.position-Vector2(measure(label,20,strong)+32.,0.),Vector2(measure(label,20,strong)+32.,32.))
		draw_rect(area,Color("0c1319db") if contrast else Color("0c1319a8"))
		fade(Rect2(area.position-Vector2(26,0),Vector2(26,32)),CLEAR,Color("0c1319db") if contrast else Color("0c1319a8"))
		copy(p-Vector2(width+13,0),label,20,PAPER,strong,1.,true)
		_plaque(Rect2(r.position+Vector2(0,3),r.size),Color("56636a"),5.,false)
		_plaque(r,MINT if pair.size()>2 else CERAMIC,5.,false)
		copy(r.get_center(),key,18,ENAMEL,strong,.5)
		occupied=occupied.merge(area).merge(r)
		p.y-=42.
	return occupied

func _quickbar()->Rect2:
	if w.freight.riding or w.fast>0:return Rect2()
	if w.work.tool!="" and w.work.tool!="place":return Rect2()
	var bars=w.pilot.bars
	var slots:=[]
	for i in range(1,11):
		if w.pilot.hotbar.has(i%10) and w.pilot.hotbar[i%10] in Prints.ORDER:slots.append(i%10)
	if slots.is_empty():
		var any:=false
		for row in bars.slots:
			if not row.is_empty():any=true;break
		if not any:return Rect2()
	var title:String=bars.names[bars.active]
	if slots.is_empty():title+="   /   Empty"
	var hint:="" if w.controls.pad else Hotkeys.turn_key(w.controls)
	var available:=span.x-858.
	var label_width:=clampf(measure(title,23,Draft.TITLE)+35.+(tag_width(hint,18)+8. if hint else 0.),151.,363.)
	# Stack the name only where putting it beside the slots would make a
	# full row of design prints too small to identify.
	var stacked:=slots.size()*62.+label_width>available
	var wide:=minf(70.,(available-(0. if stacked else label_width))/maxi(1,slots.size()))
	var dim:=Vector2(wide*slots.size()+label_width+12,wide+12)
	if stacked:dim=Vector2(wide*slots.size()+12,wide+54.)
	if slots.is_empty():dim.y=64.
	var where:=Rect2(Vector2(center.x-dim.x*.5,span.y-dim.y-25),dim)
	_plaque(where,Color("111a1ef2"),8.)
	var start:=where.position+Vector2(8,8)
	var left:=start.x+8.
	var right:=where.end.x-13. if stacked else start.x+label_width-12.
	var y:=start.y+(13. if stacked else (dim.y-12.)*.5-8.)
	if hint:left+=Draft.key(self,Vector2(left,y),hint,true)+12.
	Draft.fit(self,Vector2(left,y),title,23,right-left-(78. if stacked else 0.),CERAMIC,Draft.TITLE)
	var ruler:=Vector2(right-74.,y-3.) if stacked else Vector2(start.x+8.,y+22.)
	var step:float=(74. if stacked else right-ruler.x)/bars.names.size()
	for i in bars.names.size():
		Draft.rule(self,ruler+Vector2.RIGHT*i*step,step-4.,warn if i==bars.active else SLATE,6.)
	start+=Vector2(0.,42.) if stacked else Vector2(label_width,0.)
	for j in slots.size():
		var idx:int=slots[j]
		var key:String=w.pilot.hotbar[idx]
		var selected:bool=w.work.tool=="place" and w.work.kind==key
		var box:=Rect2(start+Vector2.RIGHT*j*wide,Vector2.ONE*(wide-4.))
		draw_rect(box,Color("3c494c") if selected else SLATE)
		Prints.draw(self,key,box.grow(-2.))
		if selected:draw_rect(box,warn,false,2.5)
		var label:=Rect2(box.position,Vector2(22,22))
		draw_rect(label,warn if selected else CERAMIC)
		copy(label.get_center(),str(idx),17,ENAMEL,strong,.5)
	return where
