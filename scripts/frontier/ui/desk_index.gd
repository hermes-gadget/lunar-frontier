extends RefCounted
## Fieldwork is always the first column, engineering the second. Filtering
## reflows both columns in exactly the order used by controller navigation.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")

static func draw(b,map)->void:
	var body:=F.leaves(b,.565)
	var r:Rect2=body[0]
	var sheet:Rect2=body[1]
	b.capacity=21
	b.top=0
	var at:=r.position+Vector2(0,54)
	b.badge(at+Vector2(30.,0.),32.,D.PAPER,D.ORANGE)
	b.copy(at+Vector2.RIGHT*82.,"Field desk",42,D.LIGHT,D.TITLE)
	var width:=minf(348.,r.size.x*.44)
	F.search(b,Rect2(r.end.x-width,at.y-27.,width,54.))
	D.rule(b,r.position+Vector2.DOWN*100.,r.size.x,D.STEEL)
	_directory(b,r.grow_individual(0.,-126.,0.,-76.))
	D.rule(b,Vector2(r.position.x,r.end.y-66.),r.size.x,D.STEEL)
	if b.searching or b.message!="":F.footer(b,r)
	else:
		var p:=Vector2(r.position.x,r.end.y-34.)
		for pair in [["D-pad" if b.inputs.pad else "↑ ↓ ← →","Select"],["Y" if b.inputs.pad else "/","Search"]]:
			p.x+=D.key(b,p,pair[0],true)+12.
			b.copy(p,pair[1],20,D.SILVER)
			p.x+=b.measure(pair[1],20)+34.
	var e:Dictionary=b.current()
	if e.is_empty():
		map.hide()
		D.heading(b,sheet,"Field desk","No matches")
		D.note(b,sheet.grow_individual(0.,-164.,0.,0.),"Search for a tool or clear the search to return to all tools.",25)
	else:_brief(b,sheet,e,map)

static func _directory(b,r:Rect2)->void:
	var count:int=b.rows.size()
	if not count:return
	var n:=ceili(count*.5)
	var width:float=floorf((r.size.x-22.)*.5) if count>1 else r.size.x
	var step:=floorf((r.size.y-49.)/maxi(9,n))
	var divider:=Vector2(r.position.x+width+11.,r.position.y)
	if count>1:b.draw_line(divider,Vector2(divider.x,r.end.y-7.),D.STEEL,1.6)
	if b.query=="":
		b.copy(r.position+Vector2(14.,12.),"Fieldwork",25,D.SILVER,b.strong)
		b.copy(r.position+Vector2(width+36.,12.),"Engineering",25,D.SILVER,b.strong)
	else:
		b.copy(r.position+Vector2(14.,12.),"%d match%s"%[count,"" if count==1 else "es"],24,D.SILVER)
	for i in count:
		var e:Dictionary=b.rows[i]
		var p:=r.position+Vector2((i/n)*(width+22.),49.+(i%n)*step)
		var hit:=Rect2(p,Vector2(width,step-3.))
		var id:String="row/"+e.id
		b.area(hit,id,i)
		var focus:bool=i==b.selected
		var hover:bool=b.hovered==id
		if focus or hover:
			b.draw_rect(hit,D.LIFT if focus else Color("24373d"))
			b.draw_rect(Rect2(p,Vector2(6.,hit.size.y)),D.ORANGE if focus else D.SILVER)
			b.chevron(Vector2(hit.end.x-21.,hit.get_center().y),Vector2.RIGHT,8.,D.LIGHT,2.7)
		var side:=minf(51.,step-16.)
		var y:=hit.get_center().y
		S.stamp(b,Rect2(p.x+21.,y-side*.5,side,side),"pin" if e.id=="pinned" else e.id,D.ORANGE if focus or e.id=="pinned" else D.SILVER)
		var start:=Vector2(p.x+side+40.,y)
		var available:=hit.end.x-start.x-35.
		var detail:bool=step>=73. and available>=290.
		D.fit(b,start-Vector2(0.,14. if detail else 0.),e.name,30,available,D.LIGHT,D.TITLE)
		if detail:D.fit(b,start+Vector2.DOWN*16.,e.note,20,available,D.SILVER)

static func _brief(b,r:Rect2,e:Dictionary,map)->void:
	var w:Node=b.w
	D.heading(b,r,"Sandbox" if w.sandbox else w.career.name_for(),w.sector())
	var chart:=Rect2(r.position+Vector2.DOWN*140.,Vector2(r.size.x,roundf(r.size.y*.31)))
	map.present(b,chart)
	var y:=chart.end.y+39.
	var pilot=w.pilot
	var states:=[["oxygen","Air",pilot.reserve/pilot.EVA_SECONDS],["battery","Charge",pilot.charge],["pack","Pack",pilot.load_kg()/pilot.load_limit]]
	var cell:=floorf((r.size.x+26.)/3.)
	for i in 3:
		var state:Array=states[i]
		var at:=Vector2(r.position.x+i*cell,y)
		var value:String="%.1f kg"%pilot.load_kg() if i==2 else "%d%%"%roundi(state[2]*100)
		var col:=D.RED if (state[2]>.92 if i==2 else state[2]<.3) else D.GREEN
		D.Marks.draw(b,state[0],Rect2(at.x,at.y-18.,36.,36.),D.NOTE)
		if cell>196.:D.fit(b,at+Vector2(43.,0.),state[1],20,cell*.407-12.,D.NOTE)
		D.fit(b,at+Vector2(cell-26.,0.),value,27,(cell-26.)*.55,col,D.TITLE,1.)
		D.rule(b,at+Vector2.DOWN*29.,cell-26.,D.FAINT,8.)
		D.rule(b,at+Vector2.DOWN*29.,(cell-26.)*clampf(state[2],0.,1.),col,8.)
	var point:=Vector2(r.position.x,y+87.)
	var status:String=w.career.objective(w)
	if not pilot.pin.is_empty():status="Marked   /   "+pilot.pin.name
	elif w.sandbox:status="Unlimited materials" if w.unlimited else "Local supplies"
	D.fit(b,point,status,24,r.size.x,D.INK,b.strong)
	D.rule(b,point+Vector2.DOWN*43.,r.size.x,D.INK,3.)
	D.fit(b,point+Vector2.DOWN*95.,e.name,41,r.size.x,D.INK,D.TITLE)
	var text:=Rect2(point+Vector2.DOWN*136.,Vector2(r.size.x,r.end.y-point.y-221.))
	D.note(b,text,e.description,23,D.NOTE)
	F.actions(b,r,e)
