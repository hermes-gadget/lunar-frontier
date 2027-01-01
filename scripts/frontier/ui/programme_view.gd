extends RefCounted
## Programme book. The archive and the programme use the same insignia.
## Era numbers preview the unlocked designs without changing the colony.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const FreightGoal:=preload("res://scripts/frontier/ui/freight_goal.gd")
const Service:=preload("res://scripts/frontier/ui/service_view.gd")
const Trials:=preload("res://scripts/frontier/port/service_trials.gd")
const Room:=preload("res://scripts/frontier/ui/room_sheet.gd")
const ObjectivePlates:=preload("res://scripts/frontier/ui/objective_plates.gd")
const Objectives:=preload("res://scripts/frontier/ui/objectives.gd")
const INSIGNIA:=preload("res://assets/identity/insignia.svg")

static func patch(b,r:Rect2,era:int,locked:bool)->void:
	var side:=minf(r.size.x,r.size.y)
	var rect:=Rect2(r.get_center()-Vector2.ONE*side*.5,Vector2.ONE*side)
	var src:=Rect2((era%5)*480,(era/5)*480,480,480)
	var c:=Color(.75,.78,.81) if locked else Color.WHITE
	b.draw_texture_rect_region(INSIGNIA,rect,src,c)
	if side>=107.:
		var text:="LF  %02d"%(era+1) if era<9 else "LUNA"
		var size:=clampi(roundi(side*.106),13,37)
		b.copy(rect.get_center()+Vector2.DOWN*side*.268,text,size,Color("fff4d7"),D.TITLE,.5)


static func icon(era:int)->Array:
	return ["patch",INSIGNIA,Rect2((era%5)*480,(era/5)*480,480,480)]

static func _road(b,r:Rect2,era:int,live:int)->void:
	var count:=Career.ERAS.size()
	var width:=r.size.x/count
	for i in count:
		var rect:=Rect2(r.position.x+i*width,r.position.y,width,r.size.y)
		var id:="era/"+str(i)
		b.area(rect,id)
		var active:=i==era
		var colour:=D.GREEN if i<live else D.INK if i==live else D.NOTE
		if b.hovered==id:b.draw_rect(rect,D.LIGHT)
		var rail:=Rect2(rect.position.x+2.,rect.end.y-6.,width-4.,6.)
		b.draw_rect(rail,D.ORANGE if active else D.GREEN if i<live else D.FAINT)
		var tag:="%02d"%(i+1) if i<9 else "∞"
		var at:=rect.get_center()-Vector2(0,5)
		if i==live+1 and not b.w.career.project and Career.proven(live,b.w.net.produced):
			b.draw_circle(at+Vector2(17.,0),5.,D.GREEN)
		elif i>maxi(live,b.w.career.project) and width>=65.:
			D.Marks.draw(b,"lock",Rect2(at+Vector2(10.,-10.),Vector2.ONE*18.),colour)
			at.x-=10.
		b.copy(at,tag,24,D.RED if active else colour,b.strong if active else b.typeface,.5)

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if b.page=="port":
		if b.context.get("turnaround",false):Service.draw(b,r,e)
		elif b.context.get("checklist",false):_checks(b,r,e)
		elif e.details.has("trial"):_trial(b,r,e)
		else:_port(b,r,e)
		return true
	if b.page!="orders":return false
	if b.tab==4:
		_crew(b,r,e)
		return true
	if b.tab in [0,1] and e.details.get("tool",false):
		_tool(b,r,e)
		return true
	if b.w.sandbox or e.id=="haul":return false
	var duty=b.w.career
	var live:int=duty.era
	if b.tab==0:
		_objective(b,r,e,live)
		return true
	var era:=live
	var preview:bool=b.tab==2
	var archive:bool=b.tab==3
	if preview or archive:
		if not e.id.is_valid_int():return false
		era=int(e.id)
		if era<0 or era>=Career.ERAS.size():return false
	var level:="Era %02d    /    09"%(era+1) if era<9 else "After departure"
	var state:="Locked" if era>live else "Complete" if era<live else "Current"
	var offer:Dictionary=e.details.get("offer",{})
	if preview and offer.get("ready",false):state="In progress" if offer.active else "Ready to start"
	if archive:level="Mission archive"
	elif b.tab==1 and live==9:level="Contract %03d"%(duty.contract+1)
	if b.tab==1:state="Flight" if e.id in ["flight_review","flight_receipt","orbit_work"] else "Shipment"
	var heading:String=Career.SURFACE[duty.surface_slot].name if b.tab==1 and live==9 else Career.ERAS[era]
	var available:bool=offer.get("ready",false) or era<=live
	D.heading(b,r,level,heading,state,D.RED if not available else D.NOTE if era==live else D.GREEN)
	var p:=r.position+Vector2.DOWN*131.
	var side:=clampf(r.size.y*.228,142.,208.)
	patch(b,Rect2(p,Vector2.ONE*side),era,not available)
	var at:=p+Vector2(side+28.,0)
	var cap:=r.end.x-at.x
	var title:String=e.name
	var detail:String=e.note
	var value:=-1.
	var tint:=S.lamps(b,e,true)
	if preview:
		title=e.note
		detail="Available after the preceding era" if era>live else "Designs available to this colony"
		if offer:detail=offer.progress+"   ·   "+b.w.works.cards[offer.design].name
		if era==9:detail="Free play   ·   Optional surface and tanker contracts"
		elif era==8:detail="Maintain service through the Mars transfer"
	elif archive:
		title="Completed after "+e.note
		detail="Colony time at handover"
	elif b.tab==1 and e.id=="flight_receipt":
		detail="Crew watch   ·   %d / 300 s"%mini(300,int(duty.stable))
		value=clampf(duty.stable/300.,0.,1.)
	elif b.tab==1 and e.id=="flight_review":
		var flight:Dictionary=e.details.flight
		detail="Pad %03d"%flight.pad if flight.pad else "No pad commissioned"
	elif b.tab==1 and e.id!="orbit_work":
		var requested:int=b.w.net.total(duty.demand())
		var sent:int=b.w.net.total(duty.deliveries)
		detail="%d / %d delivered"%[sent,requested] if requested else "Infrastructure qualification"
		value=float(sent)/requested if requested else -1.
	var projects:=preview and _research_unlocks(b,at,side,cap,era,title)
	if not projects:D.fit(b,at+Vector2(0,side*.278),title,37,cap,D.INK,D.TITLE)
	var tag:String=e.readout if not preview and not archive else ""
	if tag.is_valid_identifier() and tag==tag.to_upper():tag=tag.capitalize()
	var extra:float=minf(cap*.42,b.measure(tag,22,b.strong)+20.) if tag else 0.
	if not projects:D.fit(b,at+Vector2(0,side*.575),detail,23,cap-extra,D.NOTE)
	if tag:D.fit(b,Vector2(r.end.x,at.y+side*.575),tag,22,extra-10.,tint,b.strong,1.)
	if value>=0.:F.band(b,Rect2(at+Vector2(0,side*.8),Vector2(cap,9.)),value,D.GREEN)
	var strip:=Rect2(p.x,p.y+side+12.,r.size.x,53.)
	_road(b,strip,era,live)
	var body:=r.grow_individual(0,r.position.y-strip.end.y-26.,0,0)
	if preview:_unlocks(b,body,era,e.details.get("intro",Career.FOCUS[era]))
	elif archive:_receipt(b,body,e,era)
	elif b.tab==1 and e.id=="flight_review":_flight_summary(b,body,e)
	elif b.tab==1 and e.details.has("quote"):_shipment(b,body,e)
	else:
		var advice:String=e.description.trim_prefix(e.note).strip_edges()
		if e.note and e.note!=detail:
			var lines:PackedStringArray=b.wrap_text(e.note,25,body.size.x,b.strong)
			for text in lines:
				b.copy(body.position+Vector2(0,16),text,25,D.RED if e.readout=="OPEN" else D.GREEN,b.strong)
				body=body.grow_individual(0,-32.,0,0)
			body=body.grow_individual(0,-18.,0,0)
		D.note(b,body,advice,24,D.INK)
	return true

# The destination and quantities come from one pad, exactly as in Flight
# checks. This summary is read-only, even when every circuit is ready.
static func _flight_summary(b,r:Rect2,e:Dictionary)->void:
	var flight:Dictionary=e.details.flight
	var status:=Rect2(r.position,Vector2(r.size.x,62.))
	b.draw_rect(status,D.INK)
	b.draw_rect(Rect2(status.position,Vector2(7.,62.)),D.MINT if flight.ready else D.ORANGE)
	D.fit(b,status.position+Vector2(22.,31.),e.note,29,status.size.x-40.,D.LIGHT,b.strong)
	var stock:=r.grow_individual(0,-76.,0,0)
	var width:=stock.size.x/3.
	var side:=clampf(stock.size.y-96.,46.,minf(174.,width*.73))
	var y:=stock.position.y+side*.5
	for i in flight.required.size():
		var key:String=flight.required.keys()[i]
		var x:float=stock.position.x+width*(i+.5)
		Art.specimen(b,key,Vector2(x,y),side)
		D.fit(b,Vector2(x,y+side*.5+21.),b.w.item(key),24,width-12.,D.INK,b.strong,.5)
		var n:int=flight.stock[key]
		var due:int=flight.required[key]
		D.fit(b,Vector2(x,y+side*.5+56.),"%d / %d loaded"%[n,due],26,width-12.,D.GREEN if n>=due else D.NOTE,D.TITLE,.5)

static func requirements_target(b,e:Dictionary)->Dictionary:
	var data:Dictionary=e.details
	for action in [data.get("primary",{}),data.get("secondary",{})]:
		if action.get("page","")=="plan":
			return {"page":"plan","args":action.get("args",{}).duplicate()}
	return {}

static func craft_target(w:Node,e:Dictionary)->String:
	var data:Dictionary=e.details
	for action in [data.get("primary",{}),data.get("secondary",{})]:
		if action.get("page","")=="craft":return str(action.get("args",{}).get("recipe",""))
	if e.get("id","")=="goal/craft":return Objectives._field_recipe(w)
	return ""

static func build_target(b,e:Dictionary)->String:
	var w:Node=b.w
	var data:Dictionary=e.details
	for action in [data.get("primary",{}),data.get("secondary",{})]:
		if action.get("page","") in ["build","plan"]:
			var key:String=str(action.get("args",{}).get("design",""))
			if key!="" and w.works.cards.has(key):return key
	match str(data.get("objective","")):
		"hearth":return "hearth"
		"flight":return "pad"
		"work":return "workbench"
		"process":
			var maker:String=w.net.recipes.get(data.get("subject",""),{}).get("maker","")
			return maker if maker in w.works.cards else ""
	return ""

# The paid Mars objective still owns two live actions while the
# settlement recovers. It no longer needs construction or cargo.
static func _watch_receipt(e:Dictionary)->bool:
	return e.get("id","")=="flight/mars" and e.get("readout","")=="DONE"

static func next_routes(b,e:Dictionary)->Array:
	if _watch_receipt(e):return []
	var routes:Array=[]
	if not requirements_target(b,e).is_empty():routes.append({"id":"requirements","label":"Requirements"})
	var data:Dictionary=e.details
	var obj:String=str(data.get("objective",""))
	var id:String=str(e.get("id",""))
	if id=="freight" and data.has("crew_route"):routes.append(data.crew_route)
	var craftable:bool=craft_target(b.w,e)!=""
	if craftable:routes.append({"id":"craft","label":"Craft"})
	var buildable:bool=build_target(b,e)!=""
	if buildable:routes.append({"id":"build","label":"Build"})
	var packable:bool=obj in ["hearth","process","sample","craft","shipment","mine","work","flight"] or id in ["goal/delivery"] or id.begins_with("surface")
	if packable:routes.append({"id":"pack","label":"Pack"})
	var mappable:bool=obj in ["mine","sample","rover","drive","flight","hearth"] or id.begins_with("design/mast") or id.begins_with("mine")
	if mappable:routes.append({"id":"map","label":"Map"})
	return routes

static func next_stops(b,e:Dictionary)->Array:
	var out:Array=[]
	# The wide summary hides finished actions. The compact leaf keeps them
	# available for revisiting the tools, so its buttons must also take focus.
	if e.get("readout","")=="DONE" and not _watch_receipt(e) and not b.compact_instrument():return []
	if e.get("details",{}).get("tool",false):return ["next/compare"]
	var d:Dictionary=e.get("details",{})
	if str(d.get("primary",{}).get("verb",""))!="":out.append("next/primary")
	if str(d.get("secondary",{}).get("verb",""))!="":out.append("next/aux")
	for route in next_routes(b,e):out.append("next/"+str(route.id))
	out.append("next/plate")
	return out

static func _next_step(b,r:Rect2,e:Dictionary)->float:
	var w:Node=b.w
	var x:=r.position.x
	var y:=r.position.y
	var stop:=0
	var dfocus:=int(b.get("detail_focus"))
	# The two lines of headings previously shared a baseline at 720p.
	# A shipment is a bill, separate from the available actions below.
	var goods:Dictionary=w.career.outstanding()
	if goods.is_empty():
		b.copy(Vector2(x,y+14.),"Next step",21,D.NOTE,b.strong)
		y+=40.
	else:
		var caption:="Shipment due"
		var left:float=x+b.measure(caption,21,b.strong)+30.
		var cell:float=(r.end.x-left)/goods.size()
		var mid:=y+23.
		b.copy(Vector2(x,mid),caption,21,D.NOTE,b.strong)
		for key:String in goods:
			D.Parts.draw(b,key,Rect2(left,mid-20.,40.,40.))
			var amount:="%d × %s"%[goods[key],w.item(key)]
			D.fit(b,Vector2(left+48.,mid),amount,23,cell-58.,D.INK,b.strong,0.,18)
			left+=cell
		y+=58.
	var data:Dictionary=e.details
	var primary:Dictionary=data.get("primary",{})
	var secondary:Dictionary=data.get("secondary",{})
	var label:String=str(primary.get("verb",""))
	if label!="":
		var bw:float=minf(r.size.x,maxf(216.,b.measure(label,27,b.strong)+132.))
		var box:=Rect2(x,y,bw,66.)
		b.area(box,"next/primary")
		var hot:bool=b.hovered=="next/primary" or dfocus==stop
		b.draw_rect(box,D.INK if not hot else D.LIFT)
		if hot:b.draw_rect(box,D.FOCUS,false,2.)
		var kx:float=box.position.x+12.
		if dfocus==stop:kx+=D.key(b,Vector2(kx,box.get_center().y),"A" if b.inputs.pad else "Enter",true)+8.
		D.fit(b,Vector2(kx,box.get_center().y),label,27,box.end.x-kx-8.,D.LIGHT,b.strong)
		if dfocus==stop:b.draw_rect(box.grow(4.),D.FOCUS,false,2.5)
		stop+=1
		var bx:=box.end.x+12.
		var slabel:String=str(secondary.get("verb",""))
		if slabel!="":
			var sw:float=maxf(216.,b.measure(slabel,27,b.strong)+72.)
			if bx+sw>r.end.x:
				y+=78.
				bx=x
			var sbox:=Rect2(bx,y,sw,66.)
			b.area(sbox,"aux")
			var shot:bool=b.hovered=="aux" or dfocus==stop
			b.draw_rect(sbox,D.LIGHT if shot else D.PAPER)
			b.draw_rect(sbox,D.INK if shot else Color(D.INK,.4),false,2.)
			if dfocus==stop:b.draw_rect(sbox.grow(4.),D.FOCUS,false,2.5)
			stop+=1
			D.fit(b,sbox.get_center(),slabel,27,sbox.size.x-24.,D.INK,b.strong,.5)
		y+=78.
	var rx:=x
	var routes:Array=next_routes(b,e)
	if routes.is_empty() and stop==0:stop=0
	var row_starts:Array=[]
	var row_started:=true
	for route in routes:
		var rlabel:String=route.label
		var tw:float=maxf(66.,b.measure(rlabel,24,b.strong)+36.)
		if rx+tw>r.end.x:
			y+=78.
			rx=x
			row_started=true
		if row_started:row_starts.append(stop)
		row_started=false
		var rid:String="next/"+route.id
		var rbox:=Rect2(rx,y,tw,66.)
		b.area(rbox,rid)
		var on:bool=b.hovered==rid or dfocus==stop
		b.draw_rect(rbox,D.LIGHT if on else D.PAPER)
		b.draw_rect(rbox,D.INK if on else Color(D.INK,.4),false,2.)
		D.fit(b,rbox.get_center(),rlabel,24,rbox.size.x-20.,D.INK,b.strong,.5,18.)
		if dfocus==stop:b.draw_rect(rbox.grow(4.),D.FOCUS,false,2.5)
		stop+=1
		rx+=tw+12.
	e.details["route_row_starts"]=row_starts
	y+=78.
	D.rule(b,Vector2(x,y),r.size.x,D.RULE)
	return y-r.position.y+12.

static func _objective(b,r:Rect2,e:Dictionary,era:int)->void:
	var checks:Array=b.w.career.checks(b.w)
	var goals:=checks.size()
	var done:=0
	for check in checks:
		if check.get("done",false):done+=1
	var group:String="Era %02d    /    "%(era+1)+Career.ERAS[era] if era<9 else "After departure"
	var status:="%d of %d objectives met"%[done,goals] if era<9 else "Optional contracts"
	var badge:=112.
	var title:=r
	if r.size.x>=b.measure(e.name,32,D.TITLE)+badge+170.:
		patch(b,Rect2(r.position,Vector2.ONE*badge),era,false)
		title=title.grow_individual(-badge-18.,0,0,0)
	D.heading(b,title,group,e.name,status,D.GREEN if done==goals and goals else D.NOTE)
	var body:=r.grow_individual(0,-137.,0,-70.)
	var stops:Array=next_stops(b,e)
	if not stops.is_empty() and not e.details.get("tool",false) and (e.details.has("primary") or not next_routes(b,e).is_empty()):
		body=body.grow_individual(0,-_next_step(b,body,e),0,0)
	if e.id=="continuity":FreightGoal.draw_continuity(b,body,e)
	elif e.id=="freight":FreightGoal.draw(b,ObjectivePlates.freight(b,body,e.details),e)
	else:ObjectivePlates.draw(b,body,e)
	if int(b.get("detail_focus"))==stops.size()-1 and stops.size()>0:
		b.draw_rect(Rect2(body.position.x-8.,body.position.y-8.,body.size.x+16.,body.size.y+16.),D.FOCUS,false,2.5)
	_road(b,Rect2(r.position.x,r.end.y-54.,r.size.x,54.),era,era)

static func _tool(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var duty=b.w.career
	var goals:=0
	var done:=0
	for check in w.career.checks(w):
		goals+=1
		if check.get("done",false):done+=1
	var group:String="Era %02d    /    09"%(clampi(int(duty.era),0,8)+1) if int(duty.era)<9 else "After departure"
	var status:String="%d of %d objectives met"%[mini(done,goals),goals] if goals>0 else "No objectives this era"
	D.heading(b,r,group,"Haul estimate",status,D.NOTE)
	var p:=r.position+Vector2.DOWN*131.
	var side:=clampf(r.size.y*.228,142.,208.)
	patch(b,Rect2(p,Vector2.ONE*side),clampi(int(duty.era),0,8),false)
	var at:=p+Vector2(side+28.,0)
	var cap:=r.end.x-at.x
	D.fit(b,at+Vector2(0,side*.30),"Planning tool   ·   Not counted in objectives",23,cap,D.NOTE)
	var strip:=Rect2(p.x,p.y+side+12.,r.size.x,53.)
	_road(b,strip,int(duty.era),int(duty.era))
	var body:=r.grow_individual(0,r.position.y-strip.end.y-26.,0,0)
	D.note(b,body,e.description,24,D.INK)
	var fy:=body.end.y-66.
	var btn:=Rect2(body.end.x-220.,fy,220.,66.)
	b.area(btn,"next/compare")
	var on:bool=b.hovered=="next/compare" or int(b.get("detail_focus"))==0
	b.draw_rect(btn,D.INK if not on else D.LIFT)
	if on:b.draw_rect(btn.grow(4.),D.FOCUS,false,2.5)
	D.fit(b,btn.get_center(),"Compare",27,196.,D.LIGHT,b.strong,.5)
	D.fit(b,Vector2(body.position.x,fy+21.),"Open the era's Haul estimate. This does not change any objective.",18,body.size.x-210.,D.NOTE)

static func _research_unlocks(b,p:Vector2,height:float,width:float,era:int,title:String)->bool:
	# Completing an era does not purchase its research. Keep the project
	# names beside the patch so the design grid retains every paging slot.
	var fitted:=PackedStringArray()
	var pending:=PackedStringArray()
	for key in Career.TECH:
		var tech:Array=Career.TECH[key]
		if tech[0]!=era:continue
		if b.w.career.has(key):fitted.append(tech[1])
		else:pending.append(tech[1])
	if fitted.is_empty() and pending.is_empty():return false
	var locked:bool=era>b.w.era()
	var hint:String="Research after "+Career.ERAS[era-1] if locked else "Research"
	if locked and b.current().details.get("offer",{}).get("ready",false):hint="Start early to open research"
	D.fit(b,p+Vector2.DOWN*height*.17,title,37,width,D.INK,D.TITLE)
	var at:=p+Vector2.DOWN*height*.43
	D.Marks.draw(b,"research",Rect2(at-Vector2(0,15),Vector2.ONE*30.),D.NOTE)
	D.fit(b,at+Vector2.RIGHT*40.,hint,24,width-40.,D.NOTE,b.strong)
	var y:=height*(.67 if fitted and pending else .74)
	if fitted:
		D.fit(b,p+Vector2.DOWN*y,"Installed   /   "+", ".join(fitted),26,width,D.GREEN,D.TITLE)
		y+=height*.212
	if pending:
		var state:="Locked" if locked else "Available"
		D.fit(b,p+Vector2.DOWN*y,state+"   /   "+", ".join(pending),26,width,D.RED if locked else D.INK,D.TITLE)
	return true

static func _unlocks(b,r:Rect2,era:int,line:String)->void:
	var n:int=b.wrap_text(line,23,r.size.x).size()
	var height:=n*30.+18.
	D.note(b,Rect2(r.position,Vector2(r.size.x,height)),line,23,D.INK)
	var keys:=[]
	for card in b.w.works.cards:
		if b.w.works.cards[card].era==era:keys.append(card)
	if not keys:return
	# Put the first buildable chain in view, before architectural options.
	var groups:={3:["purifier","electrolyser","tank","pump"],4:["tracking","separator"],
		5:["bore","roadheader","iris","fission"],6:["cold","pad"]}
	var leading:Array=[]
	for key in groups.get(era,[]):
		if key in keys:leading.append(key)
	for key in leading:keys.erase(key)
	keys=leading+keys
	r=r.grow_individual(0,-height,0,0)
	var cols:=5 if r.size.x>965. else 4
	var rows:=maxi(1,floori((r.size.y+4.)/136.))
	if keys.size()>rows*cols:
		rows=maxi(1,floori((r.size.y-53.)/136.))
		F.pager(b,r,ceili(float(keys.size())/(rows*cols)))
		r=r.grow_individual(0,0,0,-54.)
	var page_size:=rows*cols
	var first:int=b.note_index*page_size if keys.size()>page_size else 0
	var span:=r.size/Vector2(cols,rows)
	for i in mini(page_size,keys.size()-first):
		var key:String=keys[i+first]
		var box:=Rect2(r.position+Vector2(i%cols,i/cols)*span,span)
		if i%cols==0:D.rule(b,box.position,r.size.x,D.RULE)
		if era<=b.w.era():
			var id:="unlocked/%d/%s"%[b.note_index,key]
			var button:=box.grow(-4.)
			b.area(button,id)
			if b.hovered==id:b.draw_rect(button,D.LIGHT)
			if b.detail_focus==i or b.hovered==id:b.draw_rect(button,D.FOCUS,false,3.)
		var name:String=b.w.works.cards[key].name
		var lines:PackedStringArray=b.wrap_text(name,20,box.size.x-12.,b.strong)
		var count:=mini(lines.size(),2)
		var screen:=box.grow_individual(-5,-8,-5,-(count*23+8))
		D.Prints.draw(b,key,screen)
		for j in count:
			var caption:String=lines[j] if j==0 else " ".join(lines.slice(1))
			D.fit(b,Vector2(box.get_center().x,screen.end.y+12.+23.*j),caption,20,box.size.x-11.,D.INK,b.strong,.5,16)

static func _receipt(b,r:Rect2,e:Dictionary,era:int)->void:
	var list:Dictionary=e.details.get("delivered",{})
	if not list:
		D.note(b,r,"Infrastructure qualification\n\n"+Career.FOCUS[era],24,D.INK)
		return
	b.copy(r.position+Vector2(0,14),"Delivered at handover",23,D.INK,b.strong)
	D.rule(b,r.position+Vector2(0,39.),r.size.x)
	var step:=minf(99.,(r.size.y-42.)/list.size())
	var p:=r.position+Vector2(0,40.+step*.5)
	for key in list:
		Art.specimen(b,key,p+Vector2.RIGHT*step*.5,step-7.)
		D.fit(b,p+Vector2(step+15.,0),b.w.item(key),24,r.size.x-step-164.,D.INK)
		b.copy(Vector2(r.end.x,p.y),"× %d"%list[key],29,D.GREEN,D.TITLE,1.)
		D.rule(b,p+Vector2(0,step*.5),r.size.x,D.FAINT)
		p.y+=step

static func _shipment(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var quote:Dictionary=e.details.quote
	var demand:Dictionary=w.career.demand()
	var one:bool=e.id.begins_with("plan/")
	if one:
		var key:String=e.id.trim_prefix("plan/")
		demand={key:demand[key]}
	var held:bool=e.id=="deliver"
	var p:=r.position+Vector2(0,14)
	var span:=r.size.x
	if held:
		D.Marks.draw(b,"pin",Rect2(p-Vector2(0,15),Vector2.ONE*30),D.NOTE)
		D.fit(b,p+Vector2(41,0),e.note,22,span-42.,D.NOTE,b.strong)
		p.y+=47.
	b.copy(p,"Cargo",21,D.INK,b.strong)
	var columns:=[span*.634,span*.806,span]
	for i in 3:
		var label:String=["Sent / Need","Here" if quote.near else "In pack","Short"][i]
		b.copy(p+Vector2(columns[i],0),label,20,D.NOTE,b.strong,1.)
	D.rule(b,p+Vector2(0,23),span)
	p.y+=23.
	var h:=clampf((r.end.y-p.y-111.)/maxi(1,demand.size()),50.,98.)
	for item in demand:
		var y:=p.y+h*.5
		var sent:int=w.career.deliveries.get(item,0)
		var available:int=quote.available.get(item,0)
		var need:int=demand[item]
		var short:int=quote.missing.get(item,0)
		var color:=D.GREEN if sent>=need else D.NOTE
		Art.specimen(b,item,Vector2(p.x+h*.5,y),h-8.)
		D.fit(b,Vector2(p.x+h+10.,y),w.item(item),23,columns[0]-h-130.,D.INK)
		b.copy(Vector2(p.x+columns[0],y),"%d / %d"%[sent,need],25,color,D.TITLE,1.)
		b.copy(Vector2(p.x+columns[1],y),str(available),25,D.INK,D.TITLE,1.)
		b.copy(Vector2(r.end.x,y),str(short) if short else "–",25,D.RED if short else D.GREEN,D.TITLE,1.)
		p.y+=h
		F.band(b,Rect2(p.x,p.y-4.,span,4.),float(sent)/need,D.GREEN)
	var advice:String=e.description
	if one:
		advice=e.description.get_slice("\n\n",1)
		if quote.near:advice=e.note+"\n"+advice
	elif held:
		advice="Bring cargo within 13 m of Hearth or a construction depot."
		if quote.near:advice="Hand over from your pack first, then parked rovers and depots within 22 m of this desk. Partial deliveries count."
		if quote.missing.is_empty() and not quote.near:advice+=" Your pack holds the complete order."
	D.note(b,Rect2(p+Vector2(0,22),Vector2(span,r.end.y-p.y-22.)),advice,22)

static func _crew(b,r:Rect2,e:Dictionary)->void:
	var parts:Array=[]
	if e.id in b.w.works.SUITES:parts=b.w.works.SUITES[e.id].parts
	elif e.id.begins_with("design/"):parts.append(e.id.trim_prefix("design/"))
	D.heading(b,r,"Crew quarters and workspaces",e.name,e.readout,S.lamps(b,e,true))
	var stage:=r.grow_individual(0,-156.,0,0)
	if e.details.has("supply"):
		_pressure(b,stage,e)
		return
	if parts:
		var width:=r.size.x/parts.size()
		var height:=minf(stage.size.y*.52,width-28.)
		for i in parts.size():
			var k:String=parts[i]
			var box:=Rect2(stage.position+Vector2(width*i,0),Vector2(width,height))
			D.Prints.draw(b,k,box.grow_individual(-13,0,-13,0))
			D.fit(b,Vector2(box.get_center().x,box.end.y+21.),b.w.works.cards[k].name,25,width-17.,D.INK,D.TITLE,.5,17)
			if i:b.copy(Vector2(box.position.x,box.get_center().y),"+",32,D.NOTE,D.TITLE,.5)
		stage=stage.grow_individual(0,-height-64.,0,0)
	D.rule(b,stage.position,stage.size.x)
	D.fit(b,stage.position+Vector2(0,33),e.note,25,stage.size.x,D.INK,b.strong)
	D.note(b,stage.grow_individual(0,-70.,0,0),e.description,24,D.INK)

static func _pressure(b,r:Rect2,e:Dictionary)->void:
	var data:Dictionary=e.details
	var side:=minf(r.size.x*.35,r.size.y*.41)
	var left:=Rect2(r.position,Vector2.ONE*side)
	Art.study(b,left,"cartridge" if data.needed else "air")
	var axis:=Vector2(left.end.x+34.,left.get_center().y)
	var width:=r.end.x-axis.x
	var gap:="Air supplied" if data.filling else "%d units short"%ceili(data.gap-.001)
	D.fit(b,axis-Vector2.DOWN*side*.22,gap,41,width,D.GREEN if data.filling else D.RED,D.TITLE)
	D.fit(b,axis,"Room pressure   /   %.0f%%"%(100.*data.pressure),25,width,D.INK,b.strong)
	var bar:=Rect2(axis+Vector2.DOWN*side*.14,Vector2(width,13.))
	b.draw_rect(bar,D.RULE)
	bar.size.x*=clampf(data.pressure,0.,1.)
	b.draw_rect(bar,D.GREEN)
	var edge:=Vector2(r.position.x,left.end.y+26.)
	D.rule(b,edge,r.size.x)
	D.fit(b,edge+Vector2.DOWN*37.,b.w.works.site_name(data.site),27,r.size.x,D.INK,b.strong)
	D.note(b,r.grow_individual(0,-side-96.,0,0),e.description,23,D.INK)

static func _trial(b,r:Rect2,e:Dictionary)->void:
	var data:Dictionary=e.details
	var trial:int=data.trial
	var job:Dictionary=Trials.JOBS[trial]
	var current:Dictionary=data.active
	var best:Dictionary=data.best
	var mark:="Print earned" if data.earned else "Optional"
	D.heading(b,r,"Service trials    /    %02d"%[trial+1],e.name,mark,D.GREEN if data.earned else D.NOTE)
	var body:=r.grow_individual(0,-145.,0,0)
	var picture:=Rect2(body.position,Vector2(body.size.x*.42,minf(body.size.y*.63,body.size.x*.51)))
	Room.proof(b,picture,Room.Editions.FLEET+trial)
	var x:=picture.end.x+24.
	var width:=body.end.x-x
	var h:=picture.size.y
	var y:=picture.position.y
	D.fit(b,Vector2(x,y+h*.07),e.note,32,width,D.INK,D.TITLE)
	D.rule(b,Vector2(x,y+h*.16),width,D.INK,2.)
	var first:="Best time" if not best else "Best    /    Flights %02d–%02d"%[best.start,best.finish]
	D.fit(b,Vector2(x,y+h*.26),first,22,width,D.NOTE,b.strong)
	D.fit(b,Vector2(x,y+h*.39),Trials.stamp(best.time) if best else "No time yet",48,width,D.GREEN if data.earned else D.INK,D.TITLE)
	D.rule(b,Vector2(x,y+h*.515),width)
	var heading:="Next attempt"
	var time:="Ready to start"
	var detail:="Deliver one paid load to begin."
	if current:
		heading="Time left    /    Flight %02d"%current.flight
		time=Trials.stamp(current.left)
		if trial==1:detail="Leave from a pad other than %03d."%current.pad
		elif trial==2:detail="%d of 3 delivered this watch"%current.done
		else:detail="Use any supplied pad."
	D.fit(b,Vector2(x,y+h*.615),heading,22,width,D.NOTE,b.strong)
	D.fit(b,Vector2(x,y+h*.755),time,43,width,D.INK,D.TITLE)
	D.fit(b,Vector2(x,y+h*.91),detail,21,width,D.INK,b.strong)
	var note:=Vector2(body.position.x,picture.end.y+16.)
	D.rule(b,note,body.size.x,D.INK,2.)
	note.y+=17.
	var terms:="Paid deliveries start the clock. Replays give no credit."
	if b.w.port.free_load() and not data.earned:terms="Only paid loads count towards trials. Free supplies break the run."
	elif data.earned:terms="Hang "+str(job.print)+" in a cabin under Wall print. A faster run replaces your record."
	D.note(b,Rect2(note,Vector2(body.size.x,body.end.y-note.y)),e.description+" "+terms,23,D.INK)

static func _port(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var port=w.port
	var logbook:bool=b.tab==1
	var id:int=b.subject()
	var duty:Dictionary=port.manifests.get(id,{})
	var flight:int=port.flights+1
	if e.id.begins_with("replay_"):flight=int(e.id.get_slice("_",1))
	var ready:bool=not duty.is_empty() and b.context.get("cleared",false)
	var tag:="Harrier    /    Flight %02d"%flight
	var state:="Pad %03d    /    %s"%[id,"Cleared" if ready else "Hold"] if id else "Spaceport"
	if logbook:
		tag="Harrier    /    Flight log"
		state="Delivered" if e.id.begins_with("replay_") else ""
	D.heading(b,r,tag,e.name,state,D.GREEN if ready or logbook else D.NOTE)
	var p:=r.position+Vector2.DOWN*144.
	var side:=clampf(r.size.y*.257,145.,230.)
	var device:=Rect2(p,Vector2.ONE*side)
	if logbook:patch(b,device,7 if flight<3 else 8 if flight==3 else 9,false)
	else:D.Prints.draw(b,"pad",device)
	var at:=p+Vector2(side+24.,0)
	var width:=r.end.x-at.x
	var text:String=e.note
	var accent:=D.INK
	if e.id in ["launch","crew","select"]:
		var okay:bool=e.id=="launch" and ready
		if e.id=="crew":okay=port._crew_hold()==""
		if e.id=="select":okay=e.details.get("online",false) and not text.begins_with("Cooling")
		accent=D.GREEN if okay else D.RED
	var hint:PackedStringArray=b.wrap_text(text,27,width,b.strong)
	var y:=at.y+side*.5-(hint.size()-1)*17.
	for part in hint:
		D.fit(b,Vector2(at.x,y),part,27,width,accent,b.strong)
		y+=34.
	p.y+=side+22.
	D.rule(b,p,r.size.x)
	p.y+=29.
	var records:bool=e.id.begins_with("replay_")
	if (not logbook and not duty.is_empty()) or records:
		var manifest:Dictionary=e.details.spent if records else duty.stock
		var nothing:bool=records and manifest.is_empty()
		var status:="Delivered" if records else "Automatic" if duty.automatic else "Loading" if duty.loading else "Manual"
		if nothing:status="Unlimited materials"
		elif not records and port.free_load():status="Unlimited supply"
		var cap:=r.size.x
		b.copy(p,"Orbital delivery" if records else "Launch cargo",22,D.INK,b.strong)
		b.copy(p+Vector2(cap,0),status,21,D.NOTE,b.strong,1.)
		p.y+=28.
		var h:=clampf((r.end.y-p.y-155.)/3.,52.,98.)
		for key in port.PARTS:
			var required:int=port.PARTS[key]
			var count:int=manifest.get(key,0)
			var ink:=D.GREEN if count>=required or nothing else D.RED
			var row:=p+Vector2(0,h*.5)
			if e.id=="stock_"+key:
				b.draw_rect(Rect2(p,Vector2(cap,h)),D.LIGHT)
				b.draw_rect(Rect2(p,Vector2(5,h)),D.ORANGE)
			Art.specimen(b,key,row+Vector2(h*.5+7.,0),h-6.)
			D.fit(b,row+Vector2(h+16.,0),w.item(key),22,cap*.54-h-22.,D.INK,b.strong)
			var amount:="∞" if nothing else "× %d"%count if records else "%d / %d"%[count,required]
			b.copy(row+Vector2(cap-6.,0),amount,26,ink,D.TITLE,1.)
			F.band(b,Rect2(row+Vector2(cap*.56,-5.),Vector2(cap*.25,10.)),1. if nothing else float(count)/required,ink,required)
			p.y+=h
			D.rule(b,p,cap,D.RULE)
		p.y+=25.
	var advice:String=e.details.note if records else e.description
	D.note(b,Rect2(p,Vector2(r.size.x,r.end.y-p.y)),advice,23,D.INK)

static func _checks(b,r:Rect2,e:Dictionary)->void:
	var data:Dictionary=e.details
	var go:bool=data.go
	var accent:=D.GREEN if go else D.RED
	var label:="Flight %02d    /    Pad %03d"%[b.w.port.flights+1,b.subject()] if b.subject() else "Flight %02d"%(b.w.port.flights+1)
	D.heading(b,r,label,e.name,"Pass" if go else "Hold",accent)
	var stage:=r.grow_individual(0,-152.,0,0)
	var side:=minf(stage.size.y*.395,r.size.x*.39)
	var box:=Rect2(stage.position,Vector2.ONE*side)
	if data.has("kind"):D.Prints.draw(b,data.kind,box)
	elif data.has("item"):Art.study(b,box,data.item)
	else:D.Marks.draw(b,data.get("icon","port"),box.grow(-side*.209),accent)
	var left:=box.end.x+28.
	var span:=r.end.x-left
	var hint:PackedStringArray=b.wrap_text(e.note,32,span,D.TITLE)
	var y:=box.get_center().y-(hint.size()-1)*20.
	if data.has("item"):y-=32.
	for line in hint:
		D.fit(b,Vector2(left,y),line,32,span,accent,D.TITLE)
		y+=41.
	if data.has("item"):
		F.band(b,Rect2(left,y-6.,span,11.),float(data.loaded)/data.required,accent,data.required)
		var supply:="Unlimited stock" if b.w.port.free_load() else "%d ready within 110 m"%data.ready
		D.fit(b,Vector2(left,y+40.),supply,23,span,D.NOTE,b.strong)
	var p:=Vector2(r.position.x,box.end.y+34.)
	D.rule(b,p,r.size.x)
	p.y+=33.
	var failed:=0
	for row in b.rows:
		if not row.details.go:failed+=1
	var total:int=b.rows.size()
	var line:="Cleared   ·   %d checks"%total if not failed else "Hold   ·   %d of %d passed"%[total-failed,total]
	b.copy(p,line,24,D.INK,b.strong)
	b.copy(p+Vector2(r.size.x,0),"Selected    /    %02d"%(b.selected+1),21,D.NOTE,b.strong,1.)
	p.y+=38.
	var width:=r.size.x/total
	for i in total:
		var pos:=p+Vector2(i*width,0.)
		var row:Dictionary=b.rows[i]
		var tint:=D.GREEN if row.details.go else D.RED
		var rect:=Rect2(pos,Vector2(width-4.,34.))
		# The original list rows own the click targets. This strip is
		# also usable when a small display hides checks below the fold.
		var ctl:String="inspection/"+row.id
		b.area(rect.grow_individual(0,8.,0,8.),ctl)
		if b.hovered==ctl or b.selected==i:b.draw_rect(rect,D.LIGHT)
		b.draw_rect(Rect2(pos,Vector2(width-4.,6.)),tint)
		D.Marks.draw(b,"checkmark" if row.details.go else "close",Rect2(rect.get_center()-Vector2(13.,9.),Vector2.ONE*26.),tint)
		if b.selected==i:b.draw_rect(Rect2(pos+Vector2(0,36.),Vector2(width-4.,4.)),D.INK)
	D.note(b,Rect2(p+Vector2(0,76.),Vector2(r.size.x,r.end.y-p.y-76.)),e.description,24,D.INK)
