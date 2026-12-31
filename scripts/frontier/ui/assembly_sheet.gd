extends RefCounted
## Dimension leaders follow the very same orthographic camera as the
## miniature. Measurements use the nominal footprint of the installed piece.
const D:=preload("res://scripts/frontier/ui/draft.gd")

static func draw(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var card:Dictionary=w.works.cards[e.id]
	var locked:bool=card.era>w.era()
	var missing:int=w.net.total(e.details.missing)
	var title:String=card.name
	var legend:String=card.category+"    /    "+w.career.ERAS[card.era]
	if e.id=="hearth" and b.thumbnail(e.id):
		legend+="    /    "+hearth_aspect(b.showroom.camera.basis)
	var status:="Locked    /    Era %02d"%(card.era+1) if locked else ""
	if e.verb=="Preview":status="%d %s short"%[missing,"part" if missing==1 else "parts"]
	elif e.verb=="Place":status="Ready  ·  Confirm on site"
	D.heading(b,r,legend,title,status,D.RED if locked or missing else D.GREEN)
	var controls:=Rect2(r.position.x,r.end.y-63.,r.size.x,63.)
	var free_preview:bool=e.id=="hearth" and e.verb=="Preview"
	var actions:=e
	if free_preview:
		actions=e.duplicate()
		actions.verb="Preview site (free)"
	if b.context.has("cost_item"):_part_actions(b,controls,actions)
	else:D.actions(b,controls,actions,true,missing>0 and not locked and not free_preview)
	var cost:Dictionary=e.details.get("bill",card.cost)
	var rows:=_bill_rows(b,r,cost)
	var step:=clampf((r.size.y-615.)/maxi(1,rows),42.,60.)
	var bill_area:=Rect2(r.position.x,controls.position.y-84.-rows*step,r.size.x,60.+rows*step)
	bill(b,bill_area,cost,e.details.stock,w.unlimited)
	var body:=Rect2(r.position.x,r.position.y+122.,r.size.x,bill_area.position.y-r.position.y-141.)
	var gap:=30.
	# Leave both turn keys and the full viewing angle beside the model.
	var x:=minf(floorf(body.size.x*.68),body.size.x-gap-225.)
	var model:=Rect2(body.position,Vector2(x,body.size.y))
	var aside:=body.grow_individual(-x-gap,0,0,0)
	var measured:=model_diagram(b,model,e.id)
	var specs:={}
	if not measured:specs["Base"]="%.1f × %.1f m"%[card.size.x,card.size.z]
	specs["Height"]="%.1f m"%card.size.y
	if card.get("kw",0.)>0.:specs["Load"]="%.2f kW"%card.kw
	var text:=aside.grow_individual(0,-9.,0,-(specs.size()*45.+86.))
	D.note(b,text,e.description,24,D.INK)
	var y:=aside.end.y-specs.size()*45.-46.
	for key in specs:
		D.rule(b,Vector2(aside.position.x,y-23.),aside.size.x)
		D.fit(b,Vector2(aside.position.x,y),key,22,aside.size.x*.36,D.NOTE)
		D.fit(b,Vector2(aside.end.x,y),specs[key],22,aside.size.x*.64,D.INK,b.strong,1.)
		y+=45.
	var turn:=Rect2(aside.position.x,aside.end.y-60.,aside.size.x,60.)
	rotate_controls(b,turn)

static func _part_actions(b,r:Rect2,e:Dictionary)->void:
	# Enter/A now belongs to the material. Keep the pointer's explicit
	# apply target in place without advertising the wrong shortcut.
	var aux:=minf(255.,r.size.x*.31)
	var plan:=minf(254.,r.size.x*.309)
	var apply:=Rect2(r.position,Vector2(r.size.x-aux-plan-24.,r.size.y))
	b.area(apply,"apply")
	if b.hovered=="apply":b.draw_rect(apply,D.LIGHT)
	b.draw_rect(apply,D.STEEL,false,2.)
	D.fit(b,apply.get_center(),e.verb,24,apply.size.x-16.,D.INK,b.strong,.5)
	D.button(b,Rect2(apply.end.x+12.,r.position.y,plan,r.size.y),"design_plan","Plan parts","RS" if b.inputs.pad else "P")
	D.button(b,Rect2(r.end.x-aux,r.position.y,aux,r.size.y),"aux",e.aux,"X")

static func part_action(b,key:String)->String:
	var data:Dictionary=b.current().get("details",{})
	if data.get("missing",{}).has(key) and data.get("offers",{}).has(key):return "Find"
	return "Recipe" if b.w.Job.recipe(b.w,key)!="" else "Catalog"

static func _bill_rows(b,r:Rect2,cost:Dictionary)->int:
	# A single list preserves the labels and Recipe buttons for starter
	# kits on a narrow sheet. Larger bills keep the shorter two columns.
	if b.page=="build" and r.size.x<760. and cost.size()<=4:return cost.size()
	return ceili(cost.size()*.5)

static func material_cells(b,r:Rect2,cost:Dictionary)->Dictionary:
	var rows:=_bill_rows(b,r,cost)
	var cols:=2 if rows<cost.size() else 1
	var gap:=28.
	var width:=(r.size.x-gap*(cols-1))/cols
	var step:=(r.size.y-58.)/maxi(1,rows)
	var cells:={}
	for key in cost:
		var i:=cells.size()
		var pos:=r.position+Vector2((width+gap)*floori(float(i)/rows),58.+(i%rows)*step)
		var cell:=Rect2(pos,Vector2(width,step))
		cells[key]=cell
		# Outside Build, unknown IDs fall through to the page's main action.
		if b.page=="build":b.area(cell,"cost/"+key)
	return cells

static func bill(b,r:Rect2,cost:Dictionary,stock:Dictionary,unlimited:bool)->void:
	D.rule(b,r.position,r.size.x,D.INK,2.6)
	var p:=r.position+Vector2.DOWN*32.
	b.copy(p,"Materials",31,D.INK,D.TITLE)
	var build:bool=b.page=="build"
	var focus:String=b.context.get("cost_item","") if build else ""
	if build:
		var note:="← →   Choose part     A   Open" if b.inputs.pad else "Click a part   or   ← →   then Enter"
		if r.size.x<715.:note="← →   Part    A   Open" if b.inputs.pad else "Click a part   ·   ← →  Enter"
		if b.context.has("assign_slot"):note="Click a part for details"
		elif focus!="":
			var action:=part_action(b,focus)
			note=("A   " if b.inputs.pad else "Enter   ")+action+"   ·   "+b.w.item(focus)
			if action=="Find":
				var offer:Dictionary=b.current().details.offers[focus]
				note+="   ×%d   ·   %s"%[offer.available,b.distance_text(offer.distance)]
		D.fit(b,p+Vector2(183,0),note,22,r.size.x-335.,D.NOTE,b.strong)
	b.copy(Vector2(r.end.x,p.y),"Unlimited" if unlimited else "Have / Need",22,D.NOTE,null,1.)
	var cells:=material_cells(b,r,cost)
	for key in cost:
		var required:int=cost[key]
		var held:int=stock.get(key,0)
		var enough:bool=held>=required or unlimited
		var ink:=D.GREEN if enough else D.RED
		var cell:Rect2=cells[key]
		var pos:=cell.position
		var width:=cell.size.x
		var step:=cell.size.y
		var hot:bool=build and b.hovered=="cost/"+key
		if hot or focus==key:
			b.draw_rect(cell,D.LIGHT)
			if focus==key:b.draw_rect(cell.grow(-2.),D.INK,false,2.5)
		D.rule(b,pos,width,D.RULE,1.)
		var side:=minf(48. if build and width<420. else 60.,step-3.)
		var y:=pos.y+step*.5
		D.Parts.draw(b,key,Rect2(pos.x,y-side*.5,side,side))
		var amount:=str(required) if unlimited else "%d / %d"%[held,required]
		var space:=minf(width*.36,maxf(39. if unlimited else 68.,b.measure(amount,25,D.TITLE)+11.))
		var x:=pos.x+side+12.
		var slim:=build and width<350.
		var extra:=110. if build and not slim else 28.
		_material_name(b,Vector2(x,y),b.w.item(key),pos.x+width-space-extra-5.-x,step)
		D.fit(b,Vector2(pos.x+width-extra,y),amount,25,space,ink,D.TITLE,1.)
		if slim:
			var tail:=Vector2(cell.end.x-14.,y)
			if enough and not (hot or focus==key):D.Marks.draw(b,"check",Rect2(tail-Vector2(10.,10.),Vector2(20.,20.)),ink)
			else:b.chevron(tail,Vector2.RIGHT,5.,D.INK,3.)
			continue
		if enough and not (hot or focus==key):D.Marks.draw(b,"check",Rect2(pos.x+width-22.,y-10.,20.,20.),ink)
		if build:
			var button:=Rect2(pos.x+width-100.,pos.y+4.,96.,step-8.)
			var highlight:bool=hot or focus==key
			if highlight or not enough:b.draw_rect(button,Color("ff995b") if highlight else D.DARK)
			var colour:=D.INK if highlight else D.GREEN if enough else D.LIGHT
			D.fit(b,button.get_center()-Vector2(8,0),part_action(b,key),20,76.,colour,b.strong,.5)
			if enough and not highlight:continue
			b.chevron(Vector2(button.end.x-13.,y),Vector2.RIGHT,4.,colour,2.)
		elif not enough:b.draw_rect(Rect2(pos.x+width-16.,y-3.,13.,6.),ink)

# Preserve the full part name at the narrowest scale. A recipe is still
# one hit area across the image, both lines, quantity and arrow.
static func _material_name(b,p:Vector2,label:String,width:float,step:float)->void:
	if b.measure(label,19)<=width:
		D.fit(b,p,label,23,width,D.INK)
		return
	var size:=mini(22,floori((step-4.)*.43))
	var lines:PackedStringArray=b.wrap_text(label,size,width)
	while lines.size()>2 and size>16:
		size-=1
		lines=b.wrap_text(label,size,width)
	if lines.size()!=2:
		D.fit(b,p,label,22,width,D.INK,null,0.,16)
		return
	var dy:=minf(step*.22,size*.56)
	for i in 2:
		D.fit(b,p+Vector2(0.,-dy if i==0 else dy),lines[i],size,width,D.INK,null,0.,16)

static func hearth_aspect(camera:Basis)->String:
	# The yaw-zero Hearth ramp is on local -Z. Project it on the camera's
	# right axis so the cue follows the actual view including its initial offset.
	var side:=camera.x.dot(Vector3.FORWARD)
	if absf(side)<.15:return "Ramp facing you" if camera.z.z<0. else "Rear collar facing you"
	return "Ramp on left" if side<0. else "Ramp on right"

static func view_label(angle:float)->String:
	return "View %d°"%posmod(roundi(rad_to_deg(angle)),360)

static func rotate_controls(b,r:Rect2)->void:
	for i in 2:
		var left:bool=i==0
		var id:="turn_left" if left else "turn_right"
		var box:=Rect2(r.position.x if left else r.end.x-60.,r.position.y,60.,r.size.y)
		b.area(box,id)
		b.draw_rect(box,D.LIGHT if b.hovered==id else D.FAINT)
		var key:=("LT" if left else "RT") if b.inputs.pad else ("Z" if left else "R")
		b.chevron(box.get_center()-Vector2.DOWN*12.,Vector2.LEFT if left else Vector2.RIGHT,7.,D.INK,3.)
		D.fit(b,box.get_center()+Vector2.DOWN*10.,key,27,box.size.x-6.,D.INK,b.strong,.5)
	# The showroom orbits the design. It never sets field placement yaw.
	D.fit(b,r.get_center()-Vector2.DOWN*13.,view_label(b._angle),22,r.size.x-128.,D.INK,b.strong,.5)
	D.fit(b,r.get_center()+Vector2.DOWN*13.,"Rotate",26,r.size.x-128.,D.NOTE,b.strong,.5)

static func model_diagram(b,r:Rect2,key:String)->bool:
	var image:Texture2D=b.thumbnail(key)
	if not image:
		D.Prints.draw(b,key,r.grow(-22.))
		return false
	var view=b.showroom
	var rect:Rect2=view.projected
	var box:AABB=b.w.works.box({"kind":key,"pos":Vector3.ZERO,"yaw":0})
	box.position.y=minf(box.position.y,view.base_y)
	var side:Vector3=view.camera.basis.z
	var corner:=Vector3(box.end.x if side.x>0 else box.position.x,box.position.y,box.end.z if side.z>0 else box.position.z)
	var edge:=Vector3(box.position.x if side.x>0 else box.end.x,box.position.y,box.position.z if side.z>0 else box.end.z)
	var points:=PackedVector2Array()
	for p in [corner,Vector3(edge.x,edge.y,corner.z),edge,Vector3(corner.x,edge.y,edge.z)]:
		var sample:Vector2=view.on_sheet(p)
		rect=rect.expand(sample)
		points.append(sample)
	var inner:=r.grow_individual(-52.,-3.,-52.,-61.)
	var scale:=minf(inner.size.x/maxf(1.,rect.size.x),inner.size.y/maxf(1.,rect.size.y))
	var origin:=inner.get_center()-rect.get_center()*scale
	points=Transform2D(0.,Vector2.ONE*scale,0.,origin)*points
	b.draw_colored_polygon(points,Color("202a3118"))
	# The front edges belong to the mounting plane, even on an open truss.
	for i in 4:b.line(points[i],points[(i+1)%4],D.RULE,1.35)
	b.draw_texture_rect(image,Rect2(origin,Vector2(image.get_size())*scale),false)
	_measure(b,points[0],points[1],box.size.x)
	_measure(b,points[0],points[3],box.size.z)
	return points[0].distance_to(points[1])>=94. and points[0].distance_to(points[3])>=94.

static func _measure(b,a:Vector2,c:Vector2,value:float)->void:
	if a.distance_to(c)<94.:return
	var d:=a.direction_to(c)
	var n:=d.orthogonal()
	if n.y<0:n=-n
	var p:=a+n*34.
	var q:=c+n*34.
	b.line(a+n*6.,p+n*10.,D.NOTE,1.5)
	b.line(c+n*6.,q+n*10.,D.NOTE,1.5)
	b.line(p,q,D.NOTE,1.5)
	for end in [p,q]:
		b.line(end-(d+n)*5.,end+(d+n)*5.,D.INK,2.5)
	var text:="%.1f m"%value
	var extent:=Vector2(b.measure(text,20,b.strong)+10.,27.)
	var at:=p.lerp(q,.5)
	b.draw_rect(Rect2(at-extent*.5,extent),D.PAPER)
	b.copy(at,text,20,D.NOTE,b.strong,.5)
