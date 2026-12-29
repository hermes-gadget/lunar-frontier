extends RefCounted
## These little exercises have no equipment target. Each value lives only
## in the manual's ledger context and survives a trip to a related page.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const Radial:=preload("res://scripts/frontier/ui/radial.gd")
const Profile:=preload("res://scripts/frontier/transit/profile.gd")

static func _select(b,id:String,name:String,values:Array,initial)->Dictionary:
	var saved:Variant=b.context.get("settings",{}).get(id,initial)
	var index:=maxi(0,values.find(saved))
	var value:Variant=values[index]
	var label:=""
	match id:
		"scan","hopper":label=b.w.item(value)
		"rooms":label="%d decks"%value if value>1 else "1 deck"
		"refit":label="%d × %d m"%[value,value]
		"passage":label="%+d%%"%value if value else "Level"
		"orders":label="%d runs"%value if value>1 else "1 run"
		"automatic":label="Keep %d%%"%value
		"hotbars":label="Slot %d"%value
	return {"name":name,"values":values,"index":index,"value":value,"label":label}

static func setup(b,id:String,step:int)->Dictionary:
	match id:
		"scan":
			if step:return {}
			var entries:=[]
			for key in Radial.ORES:
				if b.w.sandbox or key=="frost" or b.w.era()>=b.w.net.book.PULSE_ERA[key]:entries.append(key)
			return _select(b,id,"Survey target",entries,b.w.pilot.preferred)
		"rooms":
			if step==2:return _select(b,id,"Empty hall",[1,2,3,4],1)
		"refit":
			if step==1:return _select(b,id,"Footprint",[8,16,32,64],8)
		"passage":
			if step==1:return _select(b,id,"Tunnel grade",[-15,-10,-5,0,5,10,15],-10)
		"orders":
			if step==1:return _select(b,id,"Batch size",[1,2,3,4,5],3)
		"automatic":
			if step==0:return _select(b,id,"Bank reserve",[25,50,75],50)
		"hopper":
			if step==2:return _select(b,id,"Cargo",["ore","chassis","hauler"],"ore")
		"hotbars":
			if step==2:return _select(b,id,"Quick build",[1,2,3,4,5,6,7,8,9,0],1)
	return {}

static func change(b,by:int)->bool:
	var e:Dictionary=b.current()
	if e.is_empty() or e.details.example.is_empty():return false
	var demo:Dictionary=e.details.example
	var index:=posmod(demo.index+by,demo.values.size())
	b.context.get_or_add("settings",{})[demo.get("store",e.id)]=demo.values[index]
	b.rebuild()
	return true

static func pressure_bill(w,decks:int)->Dictionary:
	# One-storey, empty rated enclosure, with at most one auxiliary lock.
	var floor_size:Vector3=w.works.cards.pressure_floor.size
	var wall:Vector3=w.works.cards.pressure_wall.size
	var volume:=decks*floor_size.x*floor_size.z*wall.y
	var air:=volume+maxf(w.hab.LOCK_VOLUME,volume*.25)
	return {"volume":volume,"cartridges":ceili(air/w.hab.AIR_PACK.cartridge)}

static func hall(w,side:int)->Dictionary:
	var height:float=w.works.cards.pressure_wall.size.y*(3 if side==64 else 2 if side==32 else 1)
	var volume:=height*side*side
	var load:float=w.hab.circulation(volume)
	return {"height":height,"volume":volume,"reserve":volume*.25,"kw":load,"peak":load+w.hab.pump_load(volume)}

static func _button(b,r:Rect2,id:String,right:bool)->void:
	var label:String=("RT" if right else "LT") if b.inputs.pad else ("PgDn" if right else "PgUp")
	b.area(r,id)
	var hot:bool=b.hovered==id and not b.inputs.pad
	b.draw_rect(r,D.LIGHT if hot else D.FAINT)
	var center:=r.get_center()
	var sign:=1. if right else -1.
	b.chevron(center-Vector2.RIGHT*sign*31.,Vector2.RIGHT*sign,7.,D.RED if hot else D.INK,3.5)
	var cap:=maxf(29.,b.measure(label,20 if b.inputs.pad else 18,b.strong)+14.)
	D.key(b,center+Vector2(sign*15.-cap*.5,0.),label)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var demo:Dictionary=e.details.example
	var p:=r.position+Vector2.DOWN*r.size.y*.5
	var space:=minf(518.,r.size.x*.621)
	var icon:=A.choice(e.id,e.details.step)
	var left:=Rect2(r.end.x-space,r.position.y,109.,r.size.y)
	var right:=Rect2(r.end.x-109.,r.position.y,109.,r.size.y)
	var label:String=demo.name if demo.get("catalogue",false) else "Example    /    "+demo.name
	D.fit(b,p,label,24,r.size.x-space-14.,D.NOTE,D.TITLE)
	_button(b,left,icon+"/less",false)
	_button(b,right,icon+"/more",true)
	var midpoint:=left.get_center().lerp(right.get_center(),.5)
	var ink:=D.INK
	if e.id=="passage" and absf(demo.value*.01)>Profile.MAX_GRADE:ink=D.RED
	A.caption(b,midpoint,demo.label,space-233.,ink)
