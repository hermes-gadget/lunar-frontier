extends RefCounted
## 26-spec §5 compact Orders leaves (reference px × 2.5 = book U):
## a detail leaf showing the selected next step and routes first, then paged
## instructions, and a separate index leaf reached from the labelled
## Objectives control or Left. Back from detail returns to the same index row.
const INDEX_ROWS:=3
const D:=preload("res://scripts/frontier/ui/draft.gd")
const ProgrammeView:=preload("res://scripts/frontier/ui/programme_view.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")

const Equipment:=preload("res://scripts/frontier/ui/equipment_elevation.gd")
const Line:=preload("res://scripts/frontier/sim/first_line.gd")

# The 1920 × 1080 instrument already fits the available window at both
# settings. Scale the type inside each control and page the reading.
static func _px(b,base:int)->int:
	return roundi(base*clampf(float(b.interface_scale),1.,1.25))

static func _extra_height(b)->float:
	return clampf(b.span.y-1080.,0.,360.)

static func draw(b)->void:
	if b.tab!=0:return
	# Legibility is independent of cabin lighting and bright terrain.
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("141f24"))
	var leaf:String=str(b.context.get("oc_leaf","detail"))
	var checks:Array=b.w.career.checks(b.w)
	_header(b,checks)
	_tabs(b)
	if leaf=="index":_index(b)
	elif b.w.career.era==1 and b.current().get("id","") in ["mine/ore","make/press","goal/belt","goal/delivery"]:_foundations(b,checks)
	else:_detail(b)

static func _header(b,checks:Array)->void:
	var w:Node=b.w
	var era:int=int(w.career.era)
	var title:String="Mars"
	if era>=0 and era<Career.ERAS.size():title=str(Career.ERAS[era])
	var goals:int=0
	var done:=0
	for c in checks:
		goals+=1
		if c.get("done",false):done+=1
	D.fit(b,Vector2(40.,88.),title,_px(b,60),560.,D.LIGHT,D.TITLE,0.,44.)
	var progress:="%d of %d goals complete" if era==1 else "%d of %d objectives met"
	D.fit(b,Vector2(640.,90.),progress%[done,goals],_px(b,40),900.,D.LIGHT,b.strong,0.,30.)
	var back:=Rect2(1690.,30.,200.,110.)
	b.area(back,"back")
	b.draw_rect(back,D.LIFT if b.hovered=="back" else D.PAPER)
	b.draw_rect(back,D.INK,false,2.)
	D.fit(b,back.get_center(),"Back",_px(b,44),160.,D.INK,b.strong,.5,34.)

static func _tabs(b)->void:
	var count:int=b.tabs.size()
	if count==0:return
	var width:float=minf(340.,(1860.-20.*float(count-1))/float(count))
	for i in count:
		var label:String=str(b.tabs[i])
		if label=="Current batch":label="Batch"
		var tid:String="tab/"+str(i)
		var box:=Rect2(30.+i*(width+20.),160.,width,110.)
		b.area(box,tid)
		if b.tab==i:
			b.draw_rect(box,D.LIFT)
			b.draw_rect(Rect2(box.position.x,box.end.y-5.,width,5.),D.ORANGE)
		elif b.hovered==tid:b.draw_rect(box,D.LIFT)
		D.fit(b,box.get_center(),label,_px(b,38),width-20.,D.LIGHT,D.TITLE,.5,30.)

## The compact leaf hides the index. Show what Confirm actually does even
## while focus is still on the underlying row. Hover is preview only.
static func confirm_target(b,e:Dictionary)->String:
	var stops:=ProgrammeView.next_stops(b,e)
	if b.detail_focus>=0:
		return stops[b.detail_focus] if b.detail_focus<stops.size() else ""
	if e.get("verb","")=="":return ""
	if e.details.get("tool",false):return "next/compare"
	return "next/primary" if "next/primary" in stops else ""

# A production target, a belt arrival and a handover are independent
# records. An item in a depot has not necessarily been handed over.
static func _line_progress(b,checks:Array,extra:float)->void:
	var w:Node=b.w
	var goals:={}
	for c in checks:goals[c.topic]=c
	var ore:="%d / %d"%[w.net.produced.get("ore",0),Career.EXTRACTION[1].ore]
	var stages:=[
		["digger","Ore mined",ore,goals["mine/ore"].done],
		["press","Frames pressed",goals["make/press"].note,goals["make/press"].done],
		["depot","First belt arrival","Received" if goals.belt.done else "Pending",goals.belt.done]]
	D.rule(b,Vector2(56.,632.),1808.)
	for i in stages.size():
		var x:=54.+i*626.
		var stage:Array=stages[i]
		var colour:=D.GREEN if stage[3] else D.INK
		if extra>=170.:
			# At 4:3 place the values below larger drawings of the machines.
			var cx:=x+269.
			var size:=extra+6.
			D.Prints.draw(b,stage[0],Rect2(cx-size*.5,647.,size,size))
			D.fit(b,Vector2(cx,691.+extra),stage[1],_px(b,38),524.,D.NOTE,b.strong,.5)
			D.fit(b,Vector2(cx,754.+extra),stage[2],_px(b,48),524.,colour,D.TITLE,.5)
		else:
			D.Prints.draw(b,stage[0],Rect2(x,648.+extra*.5,152.,152.))
			D.fit(b,Vector2(x+164.,691.+extra*.5),stage[1],_px(b,34),374.,D.NOTE,b.strong,0.,32.)
			D.fit(b,Vector2(x+164.,754.+extra*.5),stage[2],_px(b,44),374.,colour,D.TITLE,0.,36.)
		if i==2:break
		var tip:=Vector2(x+606.,(650. if extra>=170. else 722.)+extra*.5)
		b.draw_line(tip-Vector2(64.,0.),tip,D.NOTE,5.,true)
		b.draw_polyline(PackedVector2Array([tip-Vector2(19.,17.),tip,tip-Vector2(19.,-17.)]),D.NOTE,5.,true)
	var due:Dictionary=w.career.demand()
	var delivered:Dictionary=w.career.deliveries
	b.draw_rect(Rect2(30.,810.+extra,1860.,110.),D.LIFT)
	D.fit(b,Vector2(62.,865.+extra),"Delivered",_px(b,40),408.,D.LIGHT,D.TITLE)
	var x:=546.
	for key in ["frame","tiles"]:
		D.Parts.draw(b,key,Rect2(x,820.+extra,90.,90.))
		var label:String="Frames" if key=="frame" else "Tiles"
		D.fit(b,Vector2(x+112.,865.+extra),"%s   %d / %d"%[label,delivered.get(key,0),due[key]],_px(b,40),500.,D.MINT if delivered.get(key,0)>=due[key] else D.LIGHT,b.strong)
		x+=660.

static func _guide(b,e:Dictionary)->String:
	if e.id in ["mine/ore","make/press","goal/belt"]:
		if e.id=="goal/belt" and e.readout=="DONE":
			return "A frame reached storage.\nReview the shipment at Hearth or a depot."
		var path:=Line.trace(b.w.net)
		var fault:=Line.outage(b.w.net,path)
		if fault:return fault.info
		if e.id!="mine/ore" and (path.get("digger",0) or path.get("depot",0)):
			if e.id=="make/press" and b.w.career.counts.get("stored",0)>0:
				return "A frame reached storage.\nKeep the press supplied until the order is ready."
			return Line.material_routes(path).info
	match e.id:
		"mine/ore":
			if e.readout=="DONE":return "The miner produced its first parcel. Send iron breccia to a powered press."
			for m in b.w.net.machines.values():
				if not Line.accepts(m,"digger"):continue
				if Equipment.power_needed(b.w,m):
					return "Check the kit list for power options for miner %03d.\nThen select Connect power at its rear breaker."%m.id
				if not m.powered or not m.enabled or m.tripped:
					return "Inspect miner %03d for a fault. Only ore produced by a machine counts."%m.id
				return "Keep miner %03d running until the first parcel of iron breccia is ready."%m.id
			return "Check the kit for a miner and a power source.\nSurvey for iron breccia, then build on the seam and connect power."
		"make/press":return "Check the recipe for a structural frame.\nFeed iron breccia into a powered press and clear its output."
		"goal/belt":return "Run a belt from the press outlet to a depot.\nPower both machines and send one frame."
		"goal/delivery":return "Review the shipment within 13 m of Hearth or a depot.\nYou can deliver the frames and tiles in separate trips."
	return e.description

static func _foundations(b,checks:Array)->void:
	var e:Dictionary=b.current()
	var target:=confirm_target(b,e)
	var extra:=_extra_height(b)
	b.draw_rect(Rect2(30.,290.,1860.,630.+extra),D.PAPER)
	D.fit(b,Vector2(60.,337.),e.name,_px(b,50),1410.,D.INK,D.TITLE,0.,42.)
	if e.readout=="DONE":
		D.fit(b,Vector2(1860.,337.),"Complete",_px(b,38),360.,D.GREEN,b.strong,1.)
	var px:=_px(b,36)
	var lines:PackedStringArray=b.wrap_text(_guide(b,e),px,1800.,b.strong)
	var pages:=maxi(1,ceili(lines.size()/2.))
	var pg:=clampi(int(b.context.get("oc_page",0)),0,pages-1)
	b.context.oc_page=pg
	for i in range(pg*2,mini(lines.size(),pg*2+2)):
		b.copy(Vector2(60.,403.+(i%2)*56.),lines[i],px,D.INK,b.strong)
	# Use the same action IDs and focus order as the full programme.
	var actions:Array=[["next/primary",e.verb]]
	if e.aux!="":actions.append(["aux",e.aux])
	for route in ProgrammeView.next_routes(b,e):
		actions.append(["next/"+str(route.id),route.label])
	var widths:=[]
	var spare:=1820.-20.*(actions.size()-1)
	for action in actions:
		var width:float=maxf(202.,b.measure(action[1],_px(b,40),b.strong)+44.)
		if action[0]=="next/primary":width+=160.
		widths.append(width)
		spare-=width
	var x:=50.
	for i in actions.size():
		var id:String=actions[i][0]
		var box:=Rect2(x,502.,widths[i]+spare/actions.size(),110.)
		b.area(box,id)
		_draw_button(b,box,actions[i][1],target==("next/aux" if id=="aux" else id),id,id=="next/primary")
		x=box.end.x+20.
	_line_progress(b,checks,extra)
	_footer(b,pages>1,"Instructions  %d / %d"%[pg+1,pages],pages,extra)
	# Narrow route buttons keep their full label when the focus moves.
	# For those controls the confirm key sits in the footer.
	if target!="" and target!="next/primary":
		var plate:=target=="next/plate"
		if plate:b.draw_rect(Rect2(42.,295.,1836.,192.),D.NOTE,false,4.)
		var key:="A" if b.inputs.pad else "Enter"
		var prompt:="Return to goal"
		for action in actions:
			if action[0]==target or (target=="next/aux" and action[0]=="aux"):
				prompt=action[1]
				break
		D.fit(b,Vector2(540.,995.+extra),key+"   "+prompt,_px(b,34),516.,D.LIGHT,b.strong,0.,28.)

static func _detail(b)->void:
	var w:Node=b.w
	var e:Dictionary=b.current()
	if e.is_empty():return
	var L:=40.
	var R:=1880.
	# Opaque leaf backing so copy never sits directly on the world.
	var extra:=_extra_height(b)
	var paper:=Rect2(30.,290.,1860.,640.+extra)
	b.draw_rect(paper,D.PAPER)
	b.draw_rect(paper,D.RULE,false,2.)
	var y:=432.
	var target:=confirm_target(b,e)
	var is_tool:bool=e.details.get("tool",false)
	D.fit(b,Vector2(L+14.,329.),str(e.name),_px(b,48),R-L-28.,D.INK,D.TITLE,0.,36.)
	var status_txt:String="Status   ·   "+str(e.note)
	if is_tool:status_txt="Planning tool   ·   Not counted in objectives"
	elif e.id in ["flight/mars","flight/trial","orbital"]:
		var launch_pad:=int(e.details.get("subject",0))
		status_txt=ProgrammeView.ObjectivePlates.flight_status(w.port,launch_pad,e)
	D.fit(b,Vector2(L+14.,389.),status_txt,_px(b,36),R-L-28.,D.NOTE,b.strong,0.,28.)
	if is_tool:
		var body:PackedStringArray=b.wrap_text(str(e.description),_px(b,36),R-L-36.,b.strong)
		var per_t:=maxi(2,floori((320.+extra)/60.))
		var pages_t:=maxi(1,ceili(float(body.size())/float(per_t)))
		var pg_t:=clampi(int(b.context.get("oc_page",0)),0,pages_t-1)
		b.context.oc_page=pg_t
		var ty:=y+36.
		for i in range(pg_t*per_t,mini(body.size(),(pg_t+1)*per_t)):
			D.fit(b,Vector2(L+18.,ty),body[i],_px(b,36),R-L-36.,D.INK,b.strong,0.,30.)
			ty+=60.
		var cbtn:=Rect2(R-540.,796.+extra,520.,110.)
		b.area(cbtn,"next/compare")
		_draw_button(b,cbtn,"Compare",target=="next/compare","next/compare")
		_footer(b,pages_t>1,"%d–%d of %d"%[pg_t*per_t+1,mini(body.size(),(pg_t+1)*per_t),body.size()],pages_t,extra)
		return
	# Primary and secondary verbs, 110 high.
	var data:Dictionary=e.details
	var primary:Dictionary=data.get("primary",{})
	var secondary:Dictionary=data.get("secondary",{})
	var pverb:String=str(primary.get("verb",""))
	if pverb!="":
		var pb:=Rect2(L,y,900.,110.)
		b.area(pb,"next/primary")
		_draw_button(b,pb,pverb,target=="next/primary","next/primary")
		var sverb:String=str(secondary.get("verb",""))
		if sverb!="":
			var sb:=Rect2(L+920.,y,900.,110.)
			b.area(sb,"aux")
			_draw_button(b,sb,sverb,target=="next/aux","aux")
		y+=124.
	# Reserve a key cap on every route without pushing the manifest down.
	var rx:=L
	var rlist:Array=ProgrammeView.next_routes(b,e)
	var widths:Array[float]=[]
	var lane:=R-L-18.*maxi(0,rlist.size()-1)
	var required:=0.
	for route in rlist:
		var extent:=maxf(300.,b.measure(str(route.label),_px(b,40),b.strong)+176.)
		widths.append(extent)
		required+=extent
	for i in rlist.size():
		var route:Dictionary=rlist[i]
		var rlabel:String=str(route.label)
		var tw:float=widths[i]*minf(1.,lane/required)
		var rb:=Rect2(rx,y,tw,110.)
		var rid:String="next/"+str(route.id)
		b.area(rb,rid)
		_draw_button(b,rb,rlabel,target==rid,rid)
		rx+=tw+18.
	if rlist:y+=124.
	# Pages: instructions first; freight then pages its manifest 2 rows per page
	# with the heading repeated (never a compressed plate).
	var box:=Rect2(L+12.,y,R-L-24.,paper.end.y-14.-y)
	var brief:=ProgrammeView.Objectives.instructions(b,e)
	var lines:PackedStringArray=b.wrap_text(brief,_px(b,34),box.size.x-28.,b.strong)
	var per_t:=maxi(2,floori((box.size.y-58.)/56.))
	var inst_pages:=maxi(1,ceili(float(lines.size())/float(per_t)))
	var pad:=int(e.details.get("subject",0))
	var cargo_keys:Array=[]
	var cargo_stock:Dictionary={}
	var delivered:bool=e.id=="flight/mars" and e.readout=="DONE" and w.port.history.size()>=3
	if delivered:
		var receipt:Dictionary=w.port.history[2]
		cargo_stock=receipt.spent
		pad=receipt.pad
		for k in w.port.PARTS:cargo_keys.append(k)
	elif e.id=="flight/mars" and pad>0 and w.port.manifests.has(pad):
		cargo_stock=w.port.manifests[pad].get("stock",{})
		for k in w.port.PARTS:cargo_keys.append(k)
	var cargo_pages:=maxi(0,ceili(float(cargo_keys.size())/2.))
	var pages_n:=inst_pages+cargo_pages
	var pg:=clampi(int(b.context.get("oc_page",0)),0,pages_n-1)
	b.context.oc_page=pg
	if target=="next/plate":
		b.draw_rect(box,D.NOTE,false,4.)
		D.fit(b,Vector2(box.end.x-14.,box.end.y-30.),("A" if b.inputs.pad else "Enter")+"   Return to objective",_px(b,30),640.,D.NOTE,b.strong,1.,28.)
	var ly:=box.position.y+34.
	if pg<inst_pages:
		for i in range(pg*per_t,mini(lines.size(),(pg+1)*per_t)):
			D.fit(b,Vector2(box.position.x+14.,ly),lines[i],_px(b,34),box.size.x-28.,D.INK,b.strong,0.,30.)
			ly+=56.
	else:
		var cp:=pg-inst_pages
		var title:="Sent from pad %03d"%pad if delivered else "On pad %03d"%pad
		D.fit(b,Vector2(box.position.x+14.,ly),title+"   ·   Manifest",_px(b,36),box.size.x-28.,D.INK,b.strong,0.,30.)
		ly+=57.
		for i in range(cp*2,mini(cargo_keys.size(),(cp+1)*2)):
			var k:String=str(cargo_keys[i])
			var row:=Rect2(box.position.x+14.,ly-27.,box.size.x-28.,54.)
			b.draw_rect(row,D.LIFT)
			D.fit(b,Vector2(row.position.x+12.,ly),str(w.item(k)),_px(b,36),row.size.x-260.,D.LIGHT,b.strong,0.,30.)
			D.fit(b,Vector2(row.end.x-12.,ly),"%d / %d"%[int(cargo_stock.get(k,0)),int(w.port.PARTS[k])],_px(b,36),230.,D.LIGHT,D.TITLE,1.,30.)
			ly+=61.
	var flabel:String=""
	if pg<inst_pages:
		flabel="%d–%d of %d"%[pg*per_t+1,mini(lines.size(),(pg+1)*per_t),lines.size()]
		if cargo_pages>0 and pg+1==inst_pages:flabel+=" instructions · Next: Manifest"
	else:
		flabel="%s %d/%d"%["On pad manifest",pg-inst_pages+1,cargo_pages]
	_footer(b,pages_n>1,flabel,pages_n,extra)

static func _draw_button(b,box:Rect2,label:String,focused:bool,id:String,inline_key:=true)->void:
	var hot:bool=b.hovered==id
	b.draw_rect(box,D.LIFT if hot else D.INK)
	var content:=box.grow(-12.)
	if focused:b.draw_rect(box.grow(-3.),D.ORANGE,false,6.)
	if focused and inline_key:
		var key:="A" if b.inputs.pad else "Enter"
		var cap:=Rect2(box.position+Vector2(22.,24.),Vector2(70. if b.inputs.pad else _px(b,100),62.))
		b.draw_rect(cap,D.PAPER)
		D.fit(b,cap.get_center(),key,_px(b,32),cap.size.x-10.,D.INK,b.strong,.5,28.)
		content=content.grow_individual(-cap.size.x-20.,0.,0.,0.)
	elif hot and not focused:
		b.draw_rect(box.grow(-4.),D.SILVER,false,3.)
	D.fit(b,content.get_center(),label,_px(b,40),content.size.x,D.LIGHT,b.strong,.5,32.)

static func _footer(b,page:bool,label:String,pages_n:=1,extra:=0.)->void:
	b.context.oc_pages=pages_n
	var obj:=Rect2(40.,940.+extra,460.,110.)
	b.area(obj,"oc/index")
	b.draw_rect(obj,D.PAPER)
	b.draw_rect(obj,D.INK,false,2.)
	D.fit(b,obj.get_center(),"All goals" if b.w.career.era==1 else "Objectives",_px(b,40),420.,D.INK,b.strong,.5,32.)
	if page:
		var prev:=Rect2(1550.,940.+extra,110.,110.)
		var next:=Rect2(1680.,940.+extra,110.,110.)
		var pg:=int(b.context.get("oc_page",0))
		_arrow(b,"oc/page/0",prev,pg>0,"◀")
		_arrow(b,"oc/page/1",next,pg+1<pages_n,"▶")
		var lane:=Rect2(520.,955.+extra,1020.,80.)
		b.draw_rect(lane,D.INK)
		b.draw_rect(lane,D.INK,false,2.)
		D.fit(b,Vector2(1532.,995.+extra),label,_px(b,36),990.,D.PAPER,b.strong,1.,28.)

static func _arrow(b,id:String,box:Rect2,enabled:bool,glyph:String)->void:
	if enabled:b.area(box,id)
	b.draw_rect(box,D.PAPER)
	b.draw_rect(box,D.INK if enabled else D.FAINT,false,2.)
	D.fit(b,box.get_center(),glyph,_px(b,44),90.,D.INK if enabled else D.NOTE,null,.5,32.)

static func _index(b)->void:
	var rows:Array=b.rows
	if rows.is_empty():return
	# The visible page always follows the row Enter/A will open, including after a live rebuild.
	var per:=INDEX_ROWS
	var pages_n:=maxi(1,ceili(float(rows.size())/float(per)))
	var pg:=clampi(int(b.selected/per),0,pages_n-1)
	var extra:=_extra_height(b)
	var stride:=208.+extra/3.
	var y:=300.
	for i in range(pg*per,mini(rows.size(),(pg+1)*per)):
		var e:Dictionary=rows[i]
		var box:=Rect2(34.,y,1852.,stride-(20. if b.w.career.era==1 else 12.))
		var mid:=box.get_center().y
		var rid:String="oc/row/"+str(e.id)
		b.area(box,rid)
		var sel:bool=i==b.selected
		b.draw_rect(box,D.PAPER)
		b.draw_rect(box,D.INK if sel else D.RULE,false,4. if sel else 2.)
		if sel:b.draw_rect(Rect2(box.position,Vector2(8.,box.size.y)),D.ORANGE)
		var status:String=str(e.readout)
		if status.length()>=4 and status.to_upper()==status and status.is_valid_identifier():status=status.capitalize()
		D.fit(b,Vector2(box.position.x+26.,mid-36.),str(e.name),_px(b,44),1300.,D.INK,D.TITLE,0.,34.)
		D.fit(b,Vector2(box.position.x+26.,mid+24.),str(e.note),_px(b,36),1300.,D.NOTE,b.strong,0.,28.)
		if status!="":D.fit(b,Vector2(box.end.x-24.,mid-30.),status,_px(b,40),300.,D.INK,b.strong,1.,30.)
		if e.details.get("tool",false):
			D.fit(b,Vector2(box.end.x-24.,mid+30.),"Compare",_px(b,36),300.,D.INK,b.strong,1.,28.)
		y+=stride
	if pages_n>1:
		_arrow(b,"oc/ipage/0",Rect2(1560.,940.+extra,110.,110.),pg>0,"◀")
		_arrow(b,"oc/ipage/1",Rect2(1690. if b.w.career.era==1 else 1684.,940.+extra,110.,110.),pg+1<pages_n,"▶")
		D.fit(b,Vector2(1500.,995.+extra),"Page %d / %d"%[pg+1,pages_n],_px(b,36),460.,D.LIGHT,b.strong,1.,28.)
