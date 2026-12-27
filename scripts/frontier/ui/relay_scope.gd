extends RefCounted
## A construction camera is a separate point of view. Its focal point,
## supply envelope and depot bearings must never use the operator's boots.
const Relay:=preload("res://scripts/frontier/sim/relay_access.gd")
const REACH:=Relay.REACH
const RADIUS:=Relay.Supply.RADIUS

var _source:=0
var _revision:=-1
var _ids:=PackedInt32Array()

func read(w:Node)->Dictionary:
	var tool=w.work
	var id:int=tool.mast
	if not id or not w.works.sites.has(id):return {}
	var base:Vector3=w.works.sites[id].pos
	var stamp:bool=tool.tool=="stamp" and not tool._active.is_empty()
	var point:Vector3=tool._active.front().pos if stamp else tool.focus
	var data:={"id":id,"base":base,"point":point,"distance":base.distance_to(point),
		"remote":tool.remote!=0,"target":stamp,"nodes":[],"linked":0,"nearest":0,
		"nearest_m":INF,"supply":0,"toward":0,"shift":INF,"paid":{}}
	if not data.remote:return data
	# Cache only geometry and IDs. Power, range and the matching contents
	# can change when a load arrives or the user moves the drawing.
	if _source!=id or _revision!=w.works.revision:
		_source=id
		_revision=w.works.revision
		_ids.clear()
		for site:Dictionary in w.works.sites.values():
			if site.kind=="depot" and site.pos.distance_to(base)<=RADIUS:_ids.append(site.id)
	var receipt:Dictionary=tool._proposal.get("receipt",{}) if stamp else {}
	var need:Dictionary=receipt.get("missing",{})
	for line in receipt.get("lines",[]):data.paid[line.id]=true
	var score:=0
	for k in _ids:
		if not w.works.sites.has(k) or not w.works.power(k):continue
		var pos:Vector3=w.works.sites[k].pos
		var metres:=pos.distance_to(point)
		var within:=metres<=RADIUS
		var node:={"pos":pos,"id":k,"within":within,"paid":data.paid.has(k)}
		data.nodes.append(node)
		if within:data.linked+=1
		if metres<data.nearest_m:
			data.nearest=k
			data.nearest_m=metres
		if node.paid and not data.supply:data.supply=k
		if within or need.is_empty():continue
		var stock:Dictionary=w.net.machines[k].stock
		var units:=0
		for key in need:units+=mini(need[key],stock.get(key,0))
		if not units or units<score or (units==score and metres-RADIUS>=data.shift):continue
		score=units
		data.toward=k
		data.shift=metres-RADIUS
	return data

static func screen(delta:Vector3,yaw:float)->Vector2:
	# Godot +Z is south. A clockwise camera turn rotates the plan left.
	return Vector2(delta.x,delta.z).rotated(yaw)

static func location(b,d:Dictionary)->Rect2:
	var box:=Rect2(34,30,362,84)
	var p:=box.position
	b._plaque(box)
	b._plaque(Rect2(p+Vector2(6,6),Vector2(70,72)),b.CERAMIC,8.,false)
	b._mark("mast",p+Vector2(41,31),41.,b.ENAMEL)
	b.copy(p+Vector2(41,62),"%03d"%d.id,18,b.ENAMEL,b.SMALL,.5)
	var mode:="Remote" if d.remote else "Local"
	if d.target:mode+="   /   Anchor"
	else:mode+="   /   Focus"
	b.clipped(p+Vector2(90,26),mode,25,252,b.CERAMIC,b.strong)
	b.copy(p+Vector2(90,59),"E %+.0f   N %+.0f"%[d.point.x,-d.point.z],18,b.MUTED,b.SMALL)
	b._drilled(p+Vector2(345,65))
	var level:="%.0f m   /   %02d° DOWN"%[b.w.work.altitude,roundi(-rad_to_deg(b.w.work.tilt))]
	var tab:=Rect2(p+Vector2(10,84),Vector2(b.measure(level,17,b.SMALL)+66.,36.))
	b._plaque(tab,Color("10181ddd"),7,false)
	b._mark("trace",tab.position+Vector2(21,18),24.,b.ok)
	b.copy(tab.position+Vector2(43,18),level,17,b.CERAMIC,b.SMALL)
	return box.merge(tab)

static func face(b,d:Dictionary)->Rect2:
	# Only a remote operator with breathable air exchanges the suit dials
	# for a radar. The game closes this camera on a lost pressure circuit.
	var box:=Rect2(35,b.span.y-199.,376,165)
	b._plaque(box,Color("111a1ef2"),13.)
	var p:=box.position
	var c:=p+Vector2(85.,82.)
	var yaw:float=b.w.work.direction
	var scale:=65./REACH
	var cursor:=c+screen(d.point-d.base,yaw).limit_length(REACH)*scale
	b.draw_circle(c,65.,b.NOTCH)
	b.draw_arc(c,65.,0.,TAU,72,b.LIP,2.,true)
	for i in 24:
		var dir:=Vector2.UP.rotated(yaw+i*TAU/24.)
		b.line(c+dir*65.,c+dir*(54. if i%6==0 else 60.),b.MUTED if i%6==0 else b.LIP,1.7)
	b.copy(c+Vector2.UP.rotated(yaw)*74.,"N",15,b.CERAMIC,b.strong,.5)
	var ring:int=d.toward if d.toward else d.supply if d.supply else d.nearest
	for node in d.nodes:
		if node.id!=ring:continue
		var offset:=screen(node.pos-d.base,yaw)*scale
		var height:float=d.point.y-node.pos.y
		var reach:=sqrt(maxf(0.,RADIUS*RADIUS-height*height))*scale
		if reach<1.:break
		# Only the portion inside the mast's working radius is useful.
		var last:=offset+Vector2.RIGHT*reach
		for i in 72:
			var step:=offset+Vector2.from_angle((i+1)*TAU/72.)*reach
			if last.length_squared()<4225. and step.length_squared()<4225.:
				b.line(c+last,c+step,Color(b.warn if d.toward else b.ok,.76),1.8)
			last=step
	b.line(c+Vector2(-7,0),c+Vector2(7,0),b.LIP,2.)
	b.line(c+Vector2(0,-7),c+Vector2(0,7),b.LIP,2.)
	for node in d.nodes:
		var dot:=c+screen(node.pos-d.base,yaw)*scale
		var ink:Color=b.warn if node.id==d.toward else b.ok if node.within else b.LIP
		b.draw_rect(Rect2(dot-Vector2.ONE*6.,Vector2.ONE*12.),b.NOTCH)
		b.draw_rect(Rect2(dot-Vector2.ONE*4.,Vector2.ONE*8.),ink)
		if node.id==d.toward:b.line(cursor,dot,b.warn,2.3)
	b.draw_arc(cursor,8.,0.,TAU,18,b.NOTCH,5.,true)
	b.draw_arc(cursor,8.,0.,TAU,18,b.PAPER,2.7,true)
	var q:=p+Vector2(169,25)
	var message:="Depot range" if not ring else "Depot %03d"%ring
	var line2:="No supply" if not ring else "%.1f m away"%d.nearest_m
	var tint:Color=b.CERAMIC
	if d.toward:
		message="Stock at %03d"%ring
		line2="%.1f m to range"%(ceilf(d.shift*10.)/10.)
		tint=b.warn
	elif d.supply:
		message="Pay from %03d"%ring
		if d.paid.size()>1:message="%d depots pay"%d.paid.size()
		line2="In reach"
		tint=b.ok
	elif d.nearest and not d.linked:tint=b.warn
	b.clipped(q,message,23,192,tint,b.strong)
	b.clipped(q+Vector2(0,30),line2,18,193,b.MUTED,b.SMALL)
	b.line(q+Vector2(-1,53),q+Vector2(185,53),b.EDGE,1.4)
	b.copy(q+Vector2(0,76),"Mast radius",20,b.CERAMIC,b.strong)
	b.clipped(q+Vector2(0,107),"%.1f / %.0f m"%[d.distance,REACH],20,186,b.warn if d.distance>REACH else b.ok,b.SMALL)
	b._drilled(p+Vector2(14,14))
	b._drilled(box.end-Vector2(14,12))
	return box
