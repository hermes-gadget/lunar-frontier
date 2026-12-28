extends RefCounted
## 26-spec §5 compact Orders leaves (reference px × 2.5 = book U):
## a detail leaf showing the selected next step and routes first, then paged
## instructions, and a separate index leaf reached from the labelled
## Objectives control or Left. Back from detail returns to the same index row.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const ProgrammeView:=preload("res://scripts/frontier/ui/programme_view.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")

static func draw(b)->void:
	if b.tab!=0:return
	var leaf:String=str(b.context.get("oc_leaf","detail"))
	_header(b)
	_tabs(b)
	if leaf=="index":_index(b)
	else:_detail(b)

static func _header(b)->void:
	var w:Node=b.w
	var era:int=int(w.career.era)
	var title:String="Mars"
	if era>=0 and era<Career.ERAS.size():title=str(Career.ERAS[era])
	var goals:int=0
	var done:=0
	for c in w.career.checks(w):
		goals+=1
		if c.get("done",false):done+=1
	D.fit(b,Vector2(40.,88.),title,60,560.,D.LIGHT,D.TITLE,0.,44.)
	D.fit(b,Vector2(640.,90.),"%d of %d objectives met"%[done,goals],40,600.,D.NOTE,b.strong,0.,30.)
	var back:=Rect2(1690.,30.,200.,110.)
	b.area(back,"back")
	b.draw_rect(back,D.LIFT if b.hovered=="back" else D.PAPER)
	b.draw_rect(back,D.INK,false,2.)
	D.fit(b,back.get_center(),"Back",44,160.,D.INK,b.strong,.5,34.)

static func _tabs(b)->void:
	var count:int=b.tabs.size()
	if count==0:return
	var width:float=minf(360.,(1860.-12.*float(count-1))/float(count))
	for i in count:
		var label:String=str(b.tabs[i])
		if label=="Current batch":label="Batch"
		var tid:String="tab/"+str(i)
		var box:=Rect2(30.+i*(width+12.),160.,width,110.)
		b.area(box,tid)
		if b.tab==i:
			b.draw_rect(box,D.LIFT)
			b.draw_rect(Rect2(box.position.x,box.end.y-5.,width,5.),D.ORANGE)
		elif b.hovered==tid:b.draw_rect(box,D.LIFT)
		D.fit(b,box.get_center(),label,38,width-20.,D.LIGHT if b.tab==i else D.NOTE,D.TITLE,.5,30.)

static func _detail(b)->void:
	var w:Node=b.w
	var e:Dictionary=b.current()
	if e.is_empty():return
	var L:=40.
	var R:=1880.
	var y:=300.
	var is_tool:bool=e.details.get("tool",false)
	D.fit(b,Vector2(L,y+16.),str(e.name),48,R-L,D.LIGHT,D.TITLE,0.,36.)
	y+=62.
	if is_tool:
		var body:Array=b.wrap_text(str(e.description),36,R-L,b.strong)
		for i in mini(4,body.size()):
			D.fit(b,Vector2(L,y+8.),body[i],36,R-L,D.INK,b.strong,0.,30.)
			y+=42.
		var cbtn:=Rect2(L,y+14.,520.,110.)
		b.area(cbtn,"next/compare")
		_draw_button(b,cbtn,"Compare",b.detail_focus==0,"next/compare")
		_footer(b,false,"")
		return
	# Primary and secondary verbs, 110 high.
	var data:Dictionary=e.details
	var primary:Dictionary=data.get("primary",{})
	var secondary:Dictionary=data.get("secondary",{})
	var stop:=0
	var dfocus:=int(b.detail_focus)
	var pverb:String=str(primary.get("verb",""))
	if pverb!="":
		var pb:=Rect2(L,y,900.,110.)
		b.area(pb,"next/primary")
		_draw_button(b,pb,pverb,dfocus==stop,"next/primary")
		stop+=1
		var sverb:String=str(secondary.get("verb",""))
		if sverb!="":
			var sb:=Rect2(L+912.,y,900.,110.)
			b.area(sb,"aux")
			_draw_button(b,sb,sverb,dfocus==stop,"aux")
			stop+=1
		y+=126.
	# Routes: measured 110-U seats, wrapping to a second row.
	var rx:=L
	var row_h:=126.
	var rlist:Array=ProgrammeView.next_routes(b,e)
	var started:=true
	for route in rlist:
		var rlabel:String=str(route.label)
		var tw:float=maxf(280.,b.measure(rlabel,40,b.strong)+64.)
		if rx+tw>R:
			y+=row_h
			rx=L
		var rb:=Rect2(rx,y,tw,110.)
		var rid:String="next/"+str(route.id)
		b.area(rb,rid)
		_draw_button(b,rb,rlabel,dfocus==stop,rid)
		stop+=1
		rx+=tw+12.
	y+=row_h+8.
	# Paged instructions below the lane.
	var lines:PackedStringArray=b.wrap_text(str(e.description),34,R-L,b.strong)
	var per:=2
	var pages_n:=maxi(1,ceili(float(lines.size())/float(per)))
	var pg:=clampi(int(b.context.get("oc_page",0)),0,pages_n-1)
	b.context.oc_page=pg
	var box:=Rect2(L,y,R-L,maxf(120.,890.-y))
	b.draw_rect(box,D.LIFT)
	b.draw_rect(box,D.INK,false,2.)
	var show_n:=0
	var ly:=y+46.
	for i in range(pg*per,mini(lines.size(),(pg+1)*per)):
		D.fit(b,Vector2(L+18.,ly),lines[i],34,R-L-36.,D.LIGHT,b.strong,0.,30.)
		ly+=46.
		show_n+=1
	_footer(b,pages_n>1,"%d–%d of %d"%[pg*per+1,mini(lines.size(),(pg+1)*per),lines.size()],dfocus)

static func _draw_button(b,box:Rect2,label:String,focused:bool,id:String)->void:
	var hot:bool=b.hovered==id
	b.draw_rect(box,D.INK if not (focused or hot) else D.LIFT)
	b.draw_rect(box,D.FOCUS if (focused or hot) else D.INK,false,3. if (focused or hot) else 2.)
	D.fit(b,box.get_center(),label,40,box.size.x-28.,D.LIGHT,b.strong,.5,32.)

static func _footer(b,page:bool,label:String,dfocus:=0)->void:
	var obj:=Rect2(40.,940.,460.,110.)
	b.area(obj,"oc/index")
	b.draw_rect(obj,D.PAPER)
	b.draw_rect(obj,D.INK,false,2.)
	D.fit(b,obj.get_center(),"Objectives",40,420.,D.INK,b.strong,.5,32.)
	if page:
		var prev:=Rect2(1560.,940.,110.,110.)
		var next:=Rect2(1684.,940.,110.,110.)
		var pg:=int(b.context.get("oc_page",0))
		_arrow(b,"oc/page/0",prev,pg>0,"◀")
		_arrow(b,"oc/page/1",next,true,"▶")
		D.fit(b,Vector2(1300.,995.),label,36,240.,D.NOTE,b.strong,1.,28.)

static func _arrow(b,id:String,box:Rect2,enabled:bool,glyph:String)->void:
	b.area(box,id)
	b.draw_rect(box,D.PAPER)
	b.draw_rect(box,D.INK if enabled else D.FAINT,false,2.)
	D.fit(b,box.get_center(),glyph,44,90.,D.INK if enabled else D.NOTE,null,.5,32.)

static func _index(b)->void:
	var rows:Array=b.rows
	if rows.is_empty():return
	var per:=3
	var pages_n:=maxi(1,ceili(float(rows.size())/float(per)))
	var pg:=clampi(int(b.context.get("oc_index_page",0)),0,pages_n-1)
	b.context.oc_index_page=pg
	var y:=300.
	for i in range(pg*per,mini(rows.size(),(pg+1)*per)):
		var e:Dictionary=rows[i]
		var box:=Rect2(34.,y,1852.,196.)
		var rid:String="oc/row/"+str(e.id)
		b.area(box,rid)
		var sel:bool=i==b.selected
		b.draw_rect(box,D.PAPER)
		b.draw_rect(box,D.INK if sel else D.RULE,false,4. if sel else 2.)
		if sel:b.draw_rect(Rect2(box.position,Vector2(8.,box.size.y)),D.ORANGE)
		var status:String=str(e.readout)
		if status.length()>=4 and status.to_upper()==status and status.is_valid_identifier():status=status.capitalize()
		D.fit(b,Vector2(box.position.x+26.,y+62.),str(e.name),44,1300.,D.INK,D.TITLE,0.,34.)
		D.fit(b,Vector2(box.position.x+26.,y+122.),str(e.note),36,1300.,D.NOTE,b.strong,0.,28.)
		if status!="":D.fit(b,Vector2(box.end.x-24.,y+68.),status,40,300.,D.INK,b.strong,1.,30.)
		if e.details.get("tool",false):
			D.fit(b,Vector2(box.end.x-24.,y+128.),"Compare",36,300.,D.INK,b.strong,1.,28.)
		y+=208.
	if pages_n>1:
		_arrow(b,"oc/ipage/0",Rect2(1560.,940.,110.,110.),pg>0,"◀")
		_arrow(b,"oc/ipage/1",Rect2(1684.,940.,110.,110.),pg+1<pages_n,"▶")
		D.fit(b,Vector2(1300.,995.),"%d–%d of %d"%[pg*per+1,mini(rows.size(),(pg+1)*per),rows.size()],36,240.,D.NOTE,b.strong,1.,28.)
