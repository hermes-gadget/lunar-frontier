extends RefCounted
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Sheet:=preload("res://scripts/frontier/ui/assembly_sheet.gd")
const Route:=preload("res://scripts/frontier/ui/route_sheet.gd")
const Actions:=preload("res://scripts/frontier/ui/kit_actions.gd")
const Profile:=preload("res://scripts/frontier/ui/cut_section.gd")
const Design:=preload("res://scripts/frontier/ui/design_pages.gd")
const Trim:=preload("res://scripts/frontier/hab/catalog.gd")
const ICONS:={"style":"structure","paint":"furnishings","width":"swap","height":"lift","length":"links",
	"grade":"earth","tier":"pace","isolate":"floor","east":"swap","north":"pin","elevation":"lift",
	"reset":"rotate","selection":"build","dig":"earth","fill":"deposit","tunnel":"structure",
	"undo":"back","first_runs":"batch","first_recipe":"production","new":"blueprints",
	"save":"blueprints","delete":"dismantle","erase":"dismantle","materials":"packing","place":"build","edge":"links"}

static func picture(b,id:String)->Array:
	if b.page=="tools" and id.begins_with("quick/"):
		var name:String=b.w.pilot.hotbar.get(int(id.get_slice("/",1)),"")
		return ["design",name] if name!="" else ["mark","more"]
	if b.page=="blueprints" and id.is_valid_int():
		return ["design",b.w.works.templates[int(id)].parts[0].kind]
	if b.page=="earth" and id=="roadheader":return ["design",id]
	var key:=id.get_slice("/",0)
	return ["mark",ICONS.get(key,key if key in D.Marks.IDS else "tools")]

static func draw(b,r:Rect2,e:Dictionary)->void:
	var kit=b.w.work
	var option:bool=b.page=="tools" and b.tab==0
	if b.page=="links" or (option and kit.tool=="link" and e.id in ["tier","filter"]):
		Route.draw(b,r,e,e.id if b.page=="links" else kit.kind)
		return
	var context:String=b.title
	var detail:=""
	if option:
		context=b.w.works.cards[kit.kind].name if kit.tool=="place" else Design.BRUSH.get(kit.kind,b.title)
		if kit.tool=="stamp":context=b.w.works.templates[kit.plan_index].name
		if kit.tool=="earth":detail="%.1f m³ loose spoil"%b.w.ops.spoil
		if kit.tool=="link":context=Design.LINK[kit.kind][0]
		if e.id=="isolate":detail="Example section"
		if kit.tool=="drive":
			context=b.w.works.cards.roadheader.name
			detail="%d strokes"%kit.course.count if kit.course.count>1 else "1 stroke"
	elif b.page=="earth":
		context=e.note
		if e.id!="roadheader":detail="%.1f m³ loose spoil"%b.w.ops.spoil
	elif b.page=="tools":context=b.tabs[b.tab]
	elif b.page=="template":context=b.title
	if e.id in ["sample","dismantle"]:detail="Example"
	if e.id=="undo":detail=e.note
	D.heading(b,r,context,e.name,detail)
	D.actions(b,Rect2(r.position.x,r.end.y-63.,r.size.x,63.),e,b.projection_plan())
	var stage:=r.grow_individual(0,-150.,0,-94. if e.verb else 0.)
	if e.id in ["new","selection","blueprints"] and not option:
		_example(b,stage,e)
	elif e.id in ["sample","dismantle"]:Actions.sample(b,stage,e)
	elif e.id in ["settings","reset"]:Actions.presets(b,stage,e)
	elif e.id=="undo":Actions.undo(b,stage,e)
	elif b.page=="earth" and e.id=="roadheader":_skid(b,stage,e)
	elif (b.page=="earth" and e.id in Design.BRUSH) or (option and kit.tool=="earth" and e.id in ["width","height","length","grade"]):
		Profile.excavation(b,stage,e.id if b.page=="earth" else kit.kind,e.id)
	elif b.page=="tools" and b.tab==1:_quick(b,stage,e)
	elif option and kit.tool=="drive":Profile.drive(b,stage,e)
	elif option:
		match e.id:
			"style":_pattern(b,stage)
			"paint":_paint(b,stage)
			"east","north","elevation","isolate":Profile.positioning(b,stage,e.id)
			"first_recipe","first_runs":_batch(b,stage,e)
			_:_action(b,stage,e)
	else:_action(b,stage,e)

static func _choice(b,tile:Rect2,id:String,active:bool)->void:
	b.area(tile,id)
	var hot:bool=b.hovered==id
	if active or hot:b.draw_rect(tile,D.LIGHT if hot else D.FAINT)
	D.rule(b,Vector2(tile.position.x,tile.end.y-4.),tile.size.x,D.ORANGE if active else D.RULE,5. if active else 1.5)

static func _pattern(b,r:Rect2)->void:
	var kit=b.w.work
	var mode:String=kit.style
	var shape:=r.grow_individual(0,0,0,-271.)
	var dims:Vector2i={"single":Vector2i(1,1),"line":Vector2i(4,1),"rectangle":Vector2i(4,3),"perimeter":Vector2i(4,3)}[mode]
	var extent:=Vector2(dims.x+dims.y*.86,dims.x*.47+dims.y*.54)
	var pitch:=minf((shape.size.x-220.)/extent.x,(shape.size.y-66.)/extent.y)
	var x:=Vector2(1.,.47)*pitch
	var z:=Vector2(-.86,.54)*pitch
	var corner:=shape.get_center()-(x*dims.x+z*dims.y)*.5-Vector2.DOWN*7.
	var start:=corner+(x+z)*.5
	var end:=corner+x*(dims.x-.5)+z*(dims.y-.5)
	for j in dims.y:
		for i in dims.x:
			if mode=="perimeter" and j==1 and i in [1,2]:continue
			_plate(b,corner+x*i+z*j,x,z)
	_flag(b,start,"Anchor",false)
	if dims.x>1:_flag(b,end,"End",true)
	var rows:=Rect2(r.position.x,shape.end.y+14.,r.size.x,123.)
	var width:=(r.size.x+9.)*.25
	for i in 4:
		var name:String=Design.MODES[i]
		var active:bool=mode==name
		var tile:=Rect2(rows.position+Vector2.RIGHT*i*width,Vector2(width-9.,rows.size.y))
		_choice(b,tile,"tool/style/"+str(i),active)
		var center:=tile.get_center()
		for u in 4:
			for v in 3:
				var first:bool=(v==1 if i<2 else v==0) and u==(1 if i==0 else 0)
				var covers:bool=first or [false,v==1,true,v!=1 or u==0 or u==3][i]
				var box:=Rect2(center+Vector2((u-2)*19.,v*19.-48.),Vector2.ONE*16.)
				if covers:b.draw_rect(box,D.ORANGE if first else D.INK)
				else:b.draw_rect(box,D.RULE,false,1.4)
		D.fit(b,center+Vector2.DOWN*30.,name.capitalize(),26,width-20.,D.INK,D.TITLE,.5)
	var description:={"single":"Place one piece at the projected position.",
		"line":"Set the first piece, then aim along the row and place its far end. The longer axis sets the direction.",
		"rectangle":"Set the first corner and aim at the opposite corner to fill the entire area.",
		"perimeter":"Set opposite corners. Only the outside edge is built."}
	var text:String=description[mode]
	if kit.tool!="place" or kit.kind not in b.w.hab.catalog:text+=" The pattern applies to modular building pieces."
	elif mode!="single":text+=" Use "+b.w.controls.hint("back")+" to release the anchor."
	D.note(b,r.grow_individual(0,-r.size.y+105.,0,0),text,24,D.INK)

static func _plate(b,p:Vector2,x:Vector2,z:Vector2)->void:
	var t:=Vector2.DOWN*clampf(x.x*.13,9.,25.)
	var corners:=[p,p+x,p+x+z,p+z]
	for i in [1,2]:
		var a:Vector2=corners[i]
		var c:Vector2=corners[i+1]
		b.draw_colored_polygon(PackedVector2Array([a,c,c+t,a+t]),D.STEEL if i==1 else D.NOTE)
		b.draw_polyline(PackedVector2Array([a,a+t,c+t,c]),D.INK,2.,true)
		for k in 3:
			var v:Vector2=a.lerp(c,.2+.3*k)
			var u:Vector2=(c-a)*.14
			b.line(v-u+t*.53,v+t*.53,D.INK,4.)
		var stripe:Vector2=c.lerp(a,.08)
		b.line(stripe+t*.16,stripe+t*.83,D.ORANGE,4.)
	b.draw_colored_polygon(PackedVector2Array(corners),D.FAINT)
	b.draw_polyline(PackedVector2Array([p,p+x,p+x+z,p+z,p]),D.INK,2.,true)
	for point:Vector2 in corners:
		var bolt:=point.lerp(p+(x+z)*.5,.18)
		b.draw_circle(bolt,clampf(x.length()*.023,2.,5.),D.NOTE,true,-1.,true)
	b.line(p+x*.18+z*.24,p+x*.82+z*.24,D.RULE,1.4)

static func _flag(b,p:Vector2,label:String,right:bool)->void:
	var dir:=-1. if not right else 1.
	var mid:=p+Vector2(43.*dir,-51.)
	var at:=mid+Vector2.RIGHT*dir*78.
	b.line(p,mid,D.RED,2.)
	b.line(mid,at,D.RED,2.)
	b.draw_circle(p,9.,D.LIGHT,true,-1.,true)
	b.draw_circle(p,6.,D.ORANGE,true,-1.,true)
	b.copy(at-Vector2.DOWN*21.,label,23,D.RED,b.strong,1. if right else 0.)

static func _paint(b,r:Rect2)->void:
	var kit=b.w.work
	var sample:=r.grow_individual(0,0,0,-254.)
	if kit.tool=="place":Sheet.model_diagram(b,sample,kit.kind)
	else:_plate(b,sample.get_center()-Vector2(23.,143.),Vector2(260.,122.),Vector2(-217.,139.))
	var extent:=(r.size.x+6.)/Trim.PAINT.size()
	for i in Trim.PAINT.size():
		var tile:=Rect2(r.position.x+i*extent,sample.end.y+22.,extent-6.,118.)
		var active:bool=i==kit.paint
		_choice(b,tile,"tool/paint/"+str(i),active)
		var tone:=Color(Trim.PAINT[i])
		var swatch:=tile.grow_individual(-5.,-6.,-5.,-52.)
		b.draw_rect(swatch,tone)
		if active:D.Marks.draw(b,"checkmark",Rect2(swatch.get_center()-Vector2.ONE*18.,Vector2.ONE*36.),D.INK if tone.get_luminance()>.32 else D.LIGHT)
		D.fit(b,Vector2(tile.get_center().x,tile.end.y-29.),Design.COLOURS[i],22,tile.size.x-8.,D.INK,b.strong,.5)
	var message:="Choose the trim for new pieces. Installed buildings keep their finish."
	if kit.tool=="stamp":message="Saved designs keep their original finish. This colour applies to new individual pieces."
	D.note(b,r.grow_individual(0,-r.size.y+88.,0,0),message,24,D.INK)

static func _quick(b,r:Rect2,e:Dictionary)->void:
	var slot:=int(str(e.id).get_slice("/",1))
	var existing:String=b.w.pilot.hotbar.get(slot,"")
	var active:String=b.w.work.kind if b.w.work.tool=="place" else ""
	var text:="Choose a design from the catalogue to assign it to this slot."
	if active!="":
		text="Assign the current projection to slot %d."%slot
		if existing!="":text="Equip the saved piece or replace it with the current projection."
	var names:=[existing,active]
	var half:=r.size.x*.5
	var y:=r.get_center().y-65.
	for i in 2:
		var p:=Vector2(r.position.x+half*(i+.5),y)
		var side:=minf(half*.79,r.size.y-302.)
		var box:=Rect2(p-Vector2.ONE*side*.5,Vector2.ONE*side)
		b.copy(Vector2(p.x,r.position.y+35.),"Saved" if not i else "In hand",23,D.NOTE,b.strong,.5)
		var name:String=names[i]
		if name!="":D.Prints.draw(b,name,box)
		else:D.Marks.draw(b,"more",box.grow(-side*.28),D.RULE)
		var title:String=b.w.works.cards[name].name if not name.is_empty() else "Empty" if not i else "Catalogue"
		D.fit(b,Vector2(p.x,r.end.y-182.),title,33,half-29.,D.INK,D.TITLE,.5)
	b.chevron(Vector2(r.get_center().x,y),Vector2.LEFT,17.,D.ORANGE,6.)
	D.rule(b,Vector2(r.position.x,r.end.y-129.),r.size.x)
	D.note(b,r.grow_individual(0,-r.size.y+104.,0,0),text,24,D.INK)

static func _batch(b,r:Rect2,e:Dictionary)->void:
	var kit=b.w.work
	var recipe:Dictionary=b.w.net.recipes[kit.first_recipe]
	var times:int=maxi(1,kit.first_runs)
	var top:=r.position+Vector2.DOWN*28.
	D.fit(b,top,recipe.name,35,r.size.x*.53,D.INK,D.TITLE)
	var figures:="%.1f s    /    %.2f kW"%[recipe.seconds*times,recipe.kw]
	D.fit(b,Vector2(r.end.x,top.y),figures,28,r.size.x*.46,D.NOTE,D.TITLE,1.)
	var body:=r.grow_individual(0,-82.,0,-169.)
	var mid:=body.get_center()
	var side:=minf(r.size.x*.26,body.size.y)
	D.Prints.draw(b,kit.kind,Rect2(mid-Vector2.ONE*side*.5,Vector2.ONE*side))
	for output in 2:
		var group:Dictionary=recipe.outputs if output else recipe.inputs
		var width:=r.size.x*.306
		var p:=body.position+Vector2.RIGHT*(r.size.x-width if output else 0.)
		var n:=maxi(group.size(),1)
		var row:=minf(100.,(body.size.y-60.)/n)
		b.copy(p+Vector2.DOWN*21.,"Products" if output else "Inputs",23,D.NOTE,b.strong)
		for i in group.size():
			var key:String=group.keys()[i]
			var cell:=Rect2(p+Vector2.DOWN*(49.+i*row),Vector2(width,row))
			D.rule(b,cell.position,width)
			var y:=cell.get_center().y
			var d:=minf(row-6.,75.)
			D.Parts.draw(b,key,Rect2(p.x,y-d*.5,d,d))
			var label:String="%d × "%(group[key]*times)+b.w.item(key)
			D.fit(b,Vector2(p.x+d+8.,y),label,23,width-d-11.,D.INK,b.strong)
		b.chevron(mid+Vector2.RIGHT*(1. if output else -1.)*r.size.x*.172,Vector2.RIGHT,12.,D.RED,4.)
	var mode:="Continuous" if kit.first_runs==0 else "%d cycles"%times if times>1 else "1 cycle"
	b.copy(Vector2(r.position.x,r.end.y-140.),mode,29,D.INK,D.TITLE)
	D.rule(b,Vector2(r.position.x,r.end.y-111.),r.size.x)
	var text:String=e.description if e.id=="first_recipe" else "Stop after this order. Reset for continuous production." if kit.first_runs else "Each machine repeats this recipe as long as it has materials and power."
	D.note(b,r.grow_individual(0,-r.size.y+94.,0,0),text,23,D.INK)

static func _skid(b,r:Rect2,e:Dictionary)->void:
	var card:Dictionary=b.w.works.cards.roadheader
	var specs:=r.grow_individual(0,0,0,-311.)
	var side:=minf(specs.size.x*.45,specs.size.y)
	var center:=Vector2(specs.position.x+specs.size.x*.225,specs.get_center().y)
	D.Prints.draw(b,"roadheader",Rect2(center-Vector2.ONE*side*.5,Vector2.ONE*side))
	var labels:=["Stroke","Tether","Cutting load"]
	var values:=["%d m"%Profile.Course.TRAVEL,"%d m"%(Profile.Course.TRAVEL*Profile.Course.LIMIT),"%d kW"%Profile.Course.LOAD]
	var step:=minf(85.,specs.size.y/3.)
	var col:=Vector2(specs.get_center().x,center.y-step)
	for i in 3:
		var at:=col+Vector2.DOWN*i*step
		D.rule(b,at+Vector2.DOWN*step*.5,specs.size.x*.5)
		b.copy(at,labels[i],24,D.NOTE,b.strong)
		b.copy(Vector2(r.end.x,at.y),values[i],34,D.INK,D.TITLE,1.)
	var text:="Face the cut. Connect power behind the skid and fit radiators. Inspect the skid to survey a tunnel or grade."
	D.note(b,Rect2(r.position.x,specs.end.y+19.,r.size.x,93.),text,23,D.INK)
	Sheet.bill(b,r.grow_individual(0,-r.size.y+181.,0,0),card.cost,e.details.stock,b.w.unlimited)

static func _action(b,r:Rect2,e:Dictionary)->void:
	var active:String=b.w.work.kind
	var id:String=e.id
	var sample:String="mast" if id=="mast" else active
	var box:=r.grow_individual(0,0,0,-maxf(207.,r.size.y*.37))
	if id=="earth":Profile.Ground.draw(b,box,"dig",Vector3.ONE*2.,0.,"")
	elif id=="links":Route.diagram(b,box,"belt" if b.w.era()>=1 else "power",0,"")
	elif sample in D.Prints.ORDER:D.Prints.draw(b,sample,box.grow(-14.))
	else:D.Marks.draw(b,picture(b,id)[1],box.grow(-66.),D.NOTE)
	D.rule(b,Vector2(r.position.x,box.end.y+13.),r.size.x)
	D.note(b,r.grow_individual(0,-box.size.y-41.,0,0),e.description,25,D.INK)

static func _example(b,r:Rect2,e:Dictionary)->void:
	# An annotated example distinguishes links copied into the design from
	# external terminals, which must be connected at the new site.
	var demo:=r.grow_individual(0,-26.,0,-195.)
	var center:=demo.get_center()
	var extents:=Vector2(demo.size.x*.73,demo.size.y*.73)
	var boundary:=Rect2(center-extents*.5,extents)
	b.draw_rect(boundary,Color("d5dbd0"))
	for i in 4:
		var a:=boundary.position+Vector2(extents.x if i in [1,2] else 0.,extents.y if i>=2 else 0.)
		var step:Vector2=[Vector2.RIGHT*extents.x,Vector2.DOWN*extents.y,Vector2.LEFT*extents.x,Vector2.UP*extents.y][i]
		b.draw_dashed_line(a,a+step,D.NOTE,2.,12.,true,true)
	var radius:=minf(extents.x*.2,extents.y*.39)
	var a:=center-Vector2.RIGHT*extents.x*.25
	var z:=center+Vector2.RIGHT*extents.x*.25
	b.line(a,z,D.INK,8.)
	b.line(a,z,Color("c9872d"),4.)
	b.line(center,center-Vector2.DOWN*59.,D.NOTE,2.)
	b.copy(center-Vector2.DOWN*82.,"Internal lead",23,D.INK,b.strong,.5)
	b.line(z,Vector2(demo.end.x-20.,z.y),D.GREEN,6.)
	D.Prints.draw(b,"solar",Rect2(a-Vector2.ONE*radius,Vector2.ONE*radius*2.))
	D.Prints.draw(b,"press",Rect2(z-Vector2.ONE*radius,Vector2.ONE*radius*2.))
	var socket:=Vector2(boundary.end.x,z.y)
	b.draw_circle(socket,12.,D.GREEN,true,-1.,true)
	b.draw_circle(socket,6.,D.PAPER,true,-1.,true)
	var anchor:=Vector2(demo.position.x+1.,a.y-52.)
	var corner:=Vector2(anchor.x+88.,anchor.y)
	b.line(a,corner,D.RED,2.)
	b.line(corner,anchor,D.RED,2.)
	b.draw_circle(a,9.,D.LIGHT,true,-1.,true)
	b.draw_circle(a,6.,D.ORANGE,true,-1.,true)
	b.copy(anchor-Vector2.DOWN*21.,"Anchor",23,D.RED,b.strong)
	var note:=socket+Vector2(40.,50.)
	b.line(socket,note,D.NOTE,2.)
	b.copy(note+Vector2.DOWN*23.,"Reconnect",23,D.INK,b.strong,.5)
	D.rule(b,Vector2(r.position.x,demo.end.y+3.),r.size.x)
	var text:String=e.description
	if e.id=="new":
		text="Select the anchor first, then the other pieces. Press "+b.w.controls.hint("survey")+" to review. Internal connections and recipes travel with the design. Reconnect the external lines after placement."
	D.note(b,r.grow_individual(0,-r.size.y+153.,0,0),text,24,D.INK)
