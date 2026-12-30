extends RefCounted
## Installation strip. Read the cached proposal from the actual projector;
## the strip never performs another collision or supply query.
const D:=preload("res://scripts/frontier/ui/draft.gd")

static func draw(b,dock:float)->Rect2:
	var w:Node=b.w
	var kit=w.work
	var projection:bool=kit.tool in ["place","stamp"]
	var has_site:bool=projection and not kit._active.is_empty()
	var missing:Dictionary=kit.shortage()
	var ready:bool=kit.installed or kit.problem==""
	var tone:Color=b.ok if ready else Color("ffcd7d") if missing else b.warn
	var name:String=kit.title
	var detail:String=kit.subtitle
	var stage:=""
	var facts:=PackedStringArray()
	var bill:={}
	var mark:=kit.tool as String
	if projection:
		name=w.works.cards[kit.kind].name if kit.tool=="place" else w.works.templates[kit.plan_index].name
		if kit.tool=="place" and not kit.moving and kit.first_recipe!="" and kit.recipes.size()>1:
			name+="    /    "+w.net.recipes[kit.first_recipe].name
			if kit.first_runs>0:name+=" ×%d"%kit.first_runs
		if kit.tool=="stamp":
			mark="blueprints"
			if kit.terminals:name+="    /    %d external"%kit.terminals.size()
		var group:bool=kit.tool=="place" and kit.kind in w.hab.catalog and kit.style!="single"
		if group:name+="    /    "+kit.style.capitalize()+" ×%d"%maxi(1,kit._active.size())
		stage="Ready" if ready else "Blocked"
		if missing:stage="%d short"%w.net.total(missing)
		if kit.installed:
			stage="Installed"
			detail="Aim elsewhere to place another."
		elif not has_site:detail=kit.problem
		else:
			var pos:Vector3=kit._active[0].pos
			facts.append("%.1f m"%pos.distance_to(w.camera.global_position))
			facts.append("%03d°"%posmod(kit.yaw*90,360))
			if kit._offset!=0.:facts.append("%+.2f m"%kit._offset)
			if kit.locked:facts.append("Locked")
			elif kit._fine:facts.append("Precision")
			elif kit.guides:facts.append("Aligned   ·   "+w.controls.hint("slow")+"   Release")
			if missing:
				bill=missing
				detail=kit._proposal.get("supply_label","")
			elif ready and not kit.moving and kit._proposal.has("receipt"):
				bill=kit._proposal.receipt.paid
				detail=kit.subtitle.get_slice("    /    ",0)
		if kit.moving:
			name="Move   /   "+name
			stage="Review" if kit.problem=="" else "Move"
			detail=kit.subtitle if kit.problem=="" else kit.problem
			bill={}
		elif kit.repeat_build:name+="    /    Repeat"
		if has_site and kit.kind in w.daylight.SOLAR:
			var sample:Vector3=kit._active.front().pos+Vector3.UP*w.works.cards[kit.kind].size.y*.7
			name+="    /    "+("Sunlit" if w.daylight.light(w,sample)>0. else "Ridge shadow")
		if w.marking_home and kit.kind=="hearth" and has_site and kit.problem=="":
			stage="Free preview"
			missing={}
			bill=kit._proposal.get("landing",{})
			detail=kit.subtitle
			tone=b.ok
	elif kit.tool=="earth":
		stage="Clear" if ready else "Blocked"
		mark="earth"
		if not ready:detail=kit.problem
	elif kit.tool=="link":
		mark=kit.kind
		if kit.start and not kit.target:
			name=kit.kind.capitalize()+"    /    From "+kit.port_label(kit.start)
		if kit.reviewing_route():stage="Auto route"
		elif kit.via:stage="%d point%s"%[kit.via.size(),"" if kit.via.size()==1 else "s"]
		if not ready:detail=kit.problem
	elif kit.tool=="selection":mark="build"
	if name=="":name="Field kit"
	# The gloves track vertical FOV. Keep the raised wrist scanner and
	# the pointing fingertips clear, even on a wider or taller display.
	var left:=maxf(425.,b.center.x-b.span.y*.331)
	# The gauge occupies only the left corner. Reserve the right glove,
	# not a second gauge, when the visor is set to its largest size.
	var right:=minf(b.span.x-38.,b.center.x+b.span.y*.49)
	# At maximum scale the default safe span would lose the entire bill
	# and the height/lock keys. Borrow the glove margin, never the reticle.
	if right-left<710.:right=minf(b.span.x-24.,left+710.)
	var width:=minf(980.,right-left)
	var usable:=width-46.
	var stage_span:float=b.measure(stage,27,D.TITLE)+28. if stage else 0.
	var stacked:bool=stage_span>0. and b.measure(name,21,D.TITLE)>width-113.-stage_span
	var row_span:float=32. if stacked else 0.
	if kit.tool=="link" and b.measure(name,19,D.TITLE)>width-113. and kit.start and kit.target and kit.start!=kit.target:
		name=kit.port_label(kit.start)+(" ↔ " if kit.kind=="power" else " → ")+kit.port_label(kit.target)
	var goods:=_parts(b,bill,usable,detail)
	var rows:=PackedStringArray()
	if goods.is_empty() and detail!="" and detail!=name:rows=b.wrap_text(detail,22,usable)
	var count:=maxi(goods.size(),mini(3,rows.size()))
	var commands:=_commands(b,usable,kit,not missing.is_empty())
	var key_lines:=_arrange(b,commands,usable)
	var extra:=maxi(0,key_lines.size()-1)*36.
	var warning:String=kit.access.get("warning","") if ready else ""
	var sun:Dictionary=kit.solar_outlook if has_site and kit.kind in ["solar","tracking","iris"] else {}
	var shared:Dictionary=kit.shared_parts
	var notices:=int(not warning.is_empty())+int(not sun.is_empty())
	var fixed:=row_span+extra+(38. if shared else 0.)
	# At the highest visor scale make room for the ground beneath the
	# reticle. Reclaim the lower margin and gutters, keeping every legend
	# and the size of the type. Never move down over an open hotbar.
	var compact:bool=dock-(fixed+125.+notices*36.+count*(42. if goods else 29.))<b.center.y+54.
	var heading:=54. if compact else 66.
	var notice_h:=30. if compact else 36.
	var part_h:=35. if compact else 42.
	if compact and is_equal_approx(dock,b.span.y-34.):dock=b.span.y-10.
	var h:=fixed+heading+(54. if compact else 59.)+notices*notice_h+count*(part_h if goods else 29.)
	var box:=Rect2((left+right-width)*.5,dock-h,width,h)
	b.draw_rect(box,Color("0e181dfb") if b.contrast else Color("121e24f5"))
	b.draw_rect(Rect2(box.position,Vector2(6.,box.size.y)),tone)
	var p:=box.position+Vector2(21.,27. if compact else 31.)
	var icon:=Rect2(p-Vector2(0.,24. if compact else 28.),Vector2.ONE*(48. if compact else 60.))
	if kit.tool=="place":D.Prints.draw(b,kit.kind,icon)
	else:D.Marks.draw(b,mark,icon.grow(-12.),tone)
	var x:=box.end.x-20.
	if stage:
		b.copy(Vector2(x,p.y),stage,27,tone,D.TITLE,1.)
		x-=stage_span
	var title:Vector2=p+Vector2.RIGHT*72.
	var avail:=x-title.x
	var metrics:="    ".join(facts)
	var title_span:float=0. if stacked else b.measure(name,26,D.TITLE)+23.
	while not facts.is_empty() and b.measure(metrics,22)+title_span>avail:
		facts.remove_at(0)
		metrics="    ".join(facts)
	if not metrics.is_empty():
		b.copy(Vector2(x,p.y+1.),metrics,22,D.SILVER,null,1.)
		avail-=b.measure(metrics,22)+23.
	if stacked:
		D.fit(b,box.position+Vector2(24.,heading+12.),name,26,usable,D.LIGHT,D.TITLE)
	else:D.fit(b,title,name,32,avail,D.LIGHT,D.TITLE)
	var at:=box.position+Vector2(24.,heading+row_span)
	if warning:
		D.fit(b,at+Vector2(0.,15.),warning,23,usable,Color("ffca77"),b.strong)
		at.y+=notice_h
	if sun:
		var ink:Color=b.ok if sun.lit else Color("ffca77")
		D.Marks.draw(b,"solar",Rect2(at,Vector2.ONE*27.),ink)
		D.fit(b,at+Vector2(39.,15.),sun.text,23,usable-40.,ink,b.strong)
		at.y+=notice_h
	if goods:
		for line in goods:
			var px:=at.x
			for item in line:
				if item.key!="":
					var side:=part_h-2.
					D.Parts.draw(b,item.key,Rect2(px,at.y,side,side))
					px+=side+5.
				b.copy(Vector2(px,at.y+(part_h-2.)*.5),item.title,21,D.LIGHT if not missing else Color("ffe3ad"))
				px+=b.measure(item.title,21)+20.
			at.y+=part_h
	else:
		for i in count:
			var text:String=rows[i] if i<2 or rows.size()<=3 else " ".join(rows.slice(2))
			D.fit(b,at+Vector2.DOWN*(15.+i*29.),text,22,usable,D.LIGHT if ready else tone)
	if shared:
		var marker:=Vector2(box.position.x+23.,box.end.y-75.-extra)
		var amber:=Color("ffcd7d")
		D.Marks.draw(b,"warning",Rect2(marker-Vector2(0.,14.),Vector2.ONE*28.),amber)
		var buyer:="Station %03d needs"%shared.destination if shared.orders==1 else "%d stations need"%shared.orders
		var note:="Queued work    /    %s %d × %s"%[buyer,shared.units,w.item(shared.item)]
		D.fit(b,marker+Vector2(40.,0),note,22,usable-40.,amber,b.strong)
	D.rule(b,Vector2(box.position.x+21.,box.end.y-49.-extra),width-42.,D.STEEL)
	_hints(b,Vector2(box.position.x+21.,box.end.y-23.-extra),key_lines)
	if has_site and not kit.anchor.is_empty():_anchor(b,kit.anchor.pos,box.position.y)
	return box

static func _parts(b,bill:Dictionary,width:float,source:String)->Array:
	if bill.is_empty():return []
	var pieces:=[]
	if source!="":pieces.append({"key":"","title":source})
	for key in bill:pieces.append({"key":key,"title":"%d × "%bill[key]+b.w.item(key)})
	var lines:=[[]]
	var used:=0.
	for entry in pieces:
		if entry.key=="" and b.measure(entry.title,21)>width*.57:entry.title="Local stock"
		var size:float=b.measure(entry.title,21)+(0. if entry.key=="" else 45.)
		if used+size>width and used>0.:
			lines.append([])
			used=0.
		lines.back().append(entry)
		used+=size+20.
	if lines.size()==2 and lines[0].size()>lines[1].size()+1:
		var last:Dictionary=lines[0].back()
		var next:float=b.measure(last.title,21)+(0. if last.key=="" else 45.)
		if used+next<=width:lines[1].push_front(lines[0].pop_back())
	if lines.size()<=2:return lines
	# Keep the named leading parts, even when a blueprint has dozens.
	# The parts plan lists the rest. Never silently reduce them to icons.
	var visible:Array=lines[0]
	var cut:int=pieces.size()-visible.size()
	var cue:="Open parts plan"
	var next_item:Dictionary=lines[1][0]
	if cut>1 and b.measure(next_item.title,21)+65.+b.measure("+ %d   ·   %s"%[cut-1,cue],21)<=width:
		return [visible,[next_item,{"key":"","title":"+ %d   ·   %s"%[cut-1,cue]}]]
	return [visible,[{"key":"","title":"+ %d more   ·   %s"%[cut,cue]}]]

static func link_keys(input,kit)->Array:
	var action:String=input.hint("action")
	if kit.hose_inside():return [[input.hint("back"),"Stow hose to use airlock"]]
	if kit.linked_hose or (kit.power_receipt and kit.start) or (not kit.start and (not kit.target or kit.problem!="")):
		return [[input.hint("back"),kit.back_action()]]
	if kit.power_receipt:return [[action,"Pick source"],[input.hint("back"),"Put away"]]
	if not kit.start:return [[action,"Pick source"]]
	var keys:=[]
	# Missing a terminal must never silently add a support.
	if kit.target and kit.problem=="":keys.append([action,"Connect"])
	if kit.reviewing_route():
		keys.append([input.hint("back"),"Restore points"])
		return keys
	if kit.route_option():
		keys.append([action,"Preview auto"])
		if kit.can_add_support():keys.append([input.hint("survey"),"Add support"])
		keys.append([input.hint("back"),"Undo support"])
		return keys
	if kit.can_add_support():
		var mark:String=input.hint("survey")
		keys.append([mark,"Add support"])
	if input.pad or kit._fine:
		var turn:String=input.hint("left")+" / "+input.hint("right")
		keys.append([turn if kit._fine else input.hint("slow")+" + "+turn,"Height"])
	else:
		keys.append(["Wheel","Height"])
		keys.append([input.hint("slow"),"Precision"])
	if kit.kind in ["belt","lift"]:
		keys.append([input.hint("back"),"Undo support" if kit.via else "Clear source"])
	return keys

static func _commands(b,width:float,kit,shortage:bool)->Array:
	var input=b.w.controls
	var keys:=[]
	var title:="Review" if kit.moving else "Mark site" if b.w.marking_home else "Place"
	var array:bool=kit.tool=="place" and kit.style!="single" and kit.kind in b.w.hab.catalog and kit.kind!="hearth"
	if array:title="First corner" if kit.anchor.is_empty() else "Size & cost"
	if kit.tool=="earth":title="Cut" if kit.kind in ["tunnel","dig"] else "Fill" if kit.kind=="fill" else "Grade"
	if kit.installed:keys.append([input.hint("back"),kit.back_action()])
	elif kit.crossing_line():keys.append([input.hint("action"),"Review detour"])
	elif array:keys.append([input.hint("action"),title])
	elif shortage:keys.append([input.hint("wheel")+" → "+("RS" if input.pad else "P"),"Plan parts"])
	elif kit.tool in ["place","stamp","earth"]:keys.append([input.hint("action"),title])
	match kit.tool:
		"place","stamp","earth":
			var rotate:String=input.hint("left")+" "+input.hint("right")
			if kit._fine:
				keys.append([input.hint("left"),"Lower"])
				keys.append([input.hint("right"),"Raise"])
			elif kit.tool!="earth" or kit.kind not in ["dig","fill"]:keys.append([rotate,"Rotate"])
			keys.append([input.hint("survey"),"Unlock" if kit.locked else "Lock aim" if width>680. else "Lock"])
			if not kit._fine:
				if not input.pad:keys.append(["Wheel","Height"])
				if kit.anchor.is_empty():keys.append([input.hint("slow"),"Precision"])
		"link":keys=link_keys(input,kit)
		"selection":
			if kit.selection_mode=="piece":
				keys.append([input.hint("action"),"Deselect" if kit.target in kit.selection else "Select"])
				keys.append([input.hint("wheel"),"Area"])
			else:keys.append([input.hint("action"),"Start corner" if not kit.anchor else "Add area"])
			keys.append([input.hint("survey"),"Review"])
		_:keys.append([input.hint("action"),kit.tool.capitalize()])
	return keys

static func _arrange(b,keys:Array,width:float)->Array:
	var lines:=[[]]
	var used:=0.
	for item in keys:
		var key_width:=D.key_width(b,item[0])
		var extent:float=key_width+b.measure(item[1],21)+9.
		if used>0. and used+extent>width:
			lines.append([])
			used=0.
		lines.back().append(item)
		used+=extent+19.
	return lines

static func _hints(b,origin:Vector2,lines:Array)->void:
	for row in lines:
		var p:=origin
		for item in row:
			p.x+=D.key(b,p,item[0],true)+9.
			b.copy(p,item[1],21,D.LIGHT)
			p.x+=b.measure(item[1],21)+19.
		origin.y+=36.

# Use the projected endpoints of the quote the player is actually buying. The
# idle projector also draws a height ruler, which is never a part of the route.
static func route_trace(b,kit)->void:
	var path:PackedVector3Array=kit.preview_path()
	if path.size()<2:return
	var camera:Camera3D=b.w._optics.presentation_camera(b.w.camera)
	var window:=Rect2(Vector2.ZERO,b.span).grow(10.)
	var strokes:Array[PackedVector2Array]=[]
	for i in range(1,path.size()):
		var segment:=project_segment(camera,b.units,window,path[i-1],path[i])
		if segment.size()==2:strokes.append(segment)
	if strokes.is_empty():return
	var blocked:bool=kit.path_blocked()
	var feed:bool=kit.kind in ["belt","lift","pipe"]
	var color:=Color("ffdc86") if not feed or not kit.problem.is_empty() else Color("8affdf")
	if blocked:color=Color("ff9263")
	var outline:=Color("08151ef0")
	# A dark keyline keeps the stroke visible against both sunlit soil and shade.
	for edge in strokes:
		b.line(edge[0],edge[1],outline,10.)
	for edge in strokes:
		var delta:Vector2=edge[1]-edge[0]
		var span:=delta.length()
		if blocked and span>=30.:
			var dashes:=maxi(2,roundi(span/27.))
			for n in dashes:
				var t:=float(n)/dashes
				b.line(edge[0]+delta*t,edge[0]+delta*(t+.68/dashes),color,4.)
		else:b.line(edge[0],edge[1],color,4.)
	if not feed:return
	for edge in strokes:
		var delta:Vector2=edge[1]-edge[0]
		if delta.length()<78.:continue
		var count:=maxi(1,roundi(delta.length()/175.))
		var tip:=delta.normalized()*10.
		for i in count:
			var mid:=edge[0]+delta*((i+.5)/count)
			var wing:=tip.orthogonal()*1.1
			for side:Vector2 in [wing,-wing]:
				b.line(mid-tip+side,mid+tip,outline,11.)
			for side:Vector2 in [wing,-wing]:
				b.line(mid-tip+side,mid+tip,color,5.)

# Clip in front of the lens before projecting. A bend behind the engineer can
# otherwise mirror the route and make a receiving port look like an outlet.
static func project_segment(camera:Camera3D,units:float,window:Rect2,a:Vector3,b:Vector3)->PackedVector2Array:
	var cut:=PackedVector2Array()
	var eyes:=camera.get_camera_transform()
	var za:float=eyes.basis.z.dot(eyes.origin-a)-camera.near
	var zb:float=eyes.basis.z.dot(eyes.origin-b)-camera.near
	if za<0. and zb<0.:return cut
	if za<0.:a=a.lerp(b,za/(za-zb))
	elif zb<0.:b=b.lerp(a,zb/(zb-za))
	var head:=camera.unproject_position(a)/units
	var delta:=camera.unproject_position(b)/units-head
	if not head.is_finite() or not delta.is_finite():return cut
	var lo:=0.
	var hi:=1.
	for axis in 2:
		if absf(delta[axis])<.001:
			if head[axis]<window.position[axis] or head[axis]>window.end[axis]:return cut
			continue
		var u:float=(window.position[axis]-head[axis])/delta[axis]
		var v:float=(window.end[axis]-head[axis])/delta[axis]
		lo=maxf(lo,minf(u,v))
		hi=minf(hi,maxf(u,v))
		if lo>=hi:return cut
	if (hi-lo)*delta.length()>1.:
		cut.append(head+lo*delta)
		cut.append(head+hi*delta)
	return cut

static func _anchor(b,point:Vector3,top:float)->void:
	var camera:Camera3D=b.w._optics.presentation_camera(b.w.camera)
	if camera.is_position_behind(point):return
	var p:Vector2=camera.unproject_position(point)/b.units
	if p.y<205. or p.y>top-40.:return
	p.x=clampf(p.x,39.,b.span.x-39.)
	b.draw_circle(p,16.,D.INK,true,-1.,true)
	b.draw_circle(p,12.,Color("ffcf77"),true,-1.,true)
	b.draw_circle(p,5.,D.INK,true,-1.,true)
