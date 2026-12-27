extends RefCounted
## Flight programme. Patches and checkpoint strips use the actual career
## chapter. Choosing a locked era previews its requirements, never grants it.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
const BADGES:=["helmet","structure","production","gas","links","seam","power","port","jet","moon"]
const DYES:=["688ea4","5d9782","cb7449","4c92a3","bf853f","9078aa","688f65","cd734b","c65839","647d9c"]

static func _polygon(b,c:Vector2,radius:float,points:Array,ink:Color)->void:
	var path:=PackedVector2Array()
	for p in points:path.append(c+Vector2(p[0],p[1])*radius)
	b.draw_colored_polygon(path,ink)
	path.append(path[0])
	b.draw_polyline(path,ink,1.,true)

static func patch(b,r:Rect2,era:int,locked:bool)->void:
	var p:=r.get_center()
	var scale:=minf(r.size.x,r.size.y)*.49
	var dye:=S.RIM if locked else Color(DYES[era])
	var outline:=[[0,-1],[.67,-.85],[.94,-.38],[.94,.45],[.54,.77],[0,1],[-.54,.77],[-.94,.45],[-.94,-.38],[-.67,-.85]]
	for level in [[1.,S.DEEP],[.966,S.SHELL],[.927,S.DEEP],[.875,dye],[.819,S.BODY]]:
		_polygon(b,p,scale*level[0],outline,level[1])
	for mark in [[-.46,-.41],[.55,-.26],[-.63,-.13],[.35,-.52]]:
		var star:=p+Vector2(mark[0],mark[1])*scale
		b.draw_circle(star,maxf(1.,scale*.017),S.SHELL)
	b.draw_arc(p+Vector2(.07,.185)*scale,.59*scale,3.26,5.65,31,Color(dye,.58),1.5,true)
	var width:=scale*.78
	S.Marks.draw(b,BADGES[era],Rect2(p-Vector2(width*.5,scale*.55),Vector2.ONE*width),S.SHELL)
	var horizon:=[[-.76,.22],[-.35,.065],[.08,.33],[.41,.14],[.76,.32],[.76,.365],[.45,.62],[0,.81],[-.45,.62],[-.76,.365]]
	_polygon(b,p,scale,horizon,dye)
	_polygon(b,p,scale,[[-.76,.36],[-.44,.27],[-.15,.39],[.37,.25],[.76,.35],[.76,.365],[.45,.62],[0,.81],[-.45,.62]],S.DEEP)
	var text:="LF  %02d"%(era+1) if era<9 else "LUNA"
	b.copy(p+Vector2.DOWN*.52*scale,text,clampi(roundi(scale*.22),15,23),S.SHELL,b.SMALL,.5)

static func _road(b,r:Rect2,era:int,live:int)->void:
	var count:=Career.ERAS.size()
	var width:=r.size.x/count
	for i in count:
		var rect:=Rect2(r.position.x+i*width,r.position.y,width-4.,r.size.y)
		var act:=i==era
		var ink:=S.DEEP if act else S.READY if i<live else S.SECOND
		b.draw_rect(rect,S.SHELL if act else S.DEEP)
		var line:=Rect2(rect.position.x,rect.end.y-4.,rect.size.x,4.)
		b.draw_rect(line,S.ACCENT if act else S.READY if i<live else S.KEY)
		var tag:="%02d"%(i+1) if i<9 else "∞"
		b.copy(rect.get_center()-Vector2(0,2),tag,19,ink,b.strong,.5)
		if i>live and rect.size.x>=68.:
			S.Marks.draw(b,"lock",Rect2(rect.end.x-21.,rect.position.y+9.,17.,17.),ink)

static func draw(b,r:Rect2,e:Dictionary,notes:Callable,pager:Callable)->bool:
	if b.page=="port":
		_port(b,r,e,notes)
		return true
	if b.page!="orders" or b.tab==4 or b.w.sandbox or e.id=="haul":return false
	var w:Node=b.w
	var duty=w.career
	var live:int=duty.era
	var era:=live
	if b.tab==2 or b.tab==3:
		if not e.id.is_valid_int():return false
		era=int(e.id)
	var p:=r.position
	var side:=clampf(r.size.y*.27,126.,190.)
	var compact:bool=b.tab==2 and r.size.y<573.
	if compact:side=98.
	patch(b,Rect2(p,Vector2.ONE*side),era,era>live)
	var x:=side+30.
	var cap:=r.size.x-x
	var level:="ERA  %02d   /   09"%(era+1) if era<9 else "AFTER DEPARTURE"
	if era>live:level+="    ·    LOCKED"
	elif era<live:level+="    ·    COMPLETE"
	S.fit(b,p+Vector2(x,side*.162),level,19,cap,S.ACCENT,b.SMALL)
	S.fit(b,p+Vector2(x,side*.415),Career.ERAS[era],32,cap,S.TEXT,b.strong)
	var detail:String=e.note
	if b.tab==0:
		var goals:=0
		var done:=0
		for row in b.rows:
			if row.readout in ["OPEN","DONE"]:goals+=1
			if row.readout=="DONE":done+=1
		detail="%d of %d objectives met"%[done,goals]
	elif b.tab==1:
		var requested:int=w.net.total(duty.demand())
		detail="%d / %d delivered"%[w.net.total(duty.deliveries),requested] if requested else "Infrastructure qualification"
	elif b.tab==3:detail="Delivered after "+e.note
	S.fit(b,p+Vector2(x,side*.69),detail,22,cap,S.SECOND,b.strong)
	var strip:=Rect2(p.x,p.y+side+13.,r.size.x,39.)
	_road(b,strip,era,live)
	var body:=r.grow_individual(0,-side-82.,0,0)
	if b.tab==2:
		_unlocks(b,body,era,notes,pager)
		return true
	if b.tab==3:
		notes.call(b,body,e.description)
		return true
	var title:=body.position+Vector2(0,18)
	var label:String=e.readout
	var status:float=b.measure(label,21,b.strong)+24. if label else 0.
	S.fit(b,title,e.name,29,body.size.x-status,S.TEXT,b.strong)
	if label:b.copy(title+Vector2(body.size.x,0),label,21,S.lamps(b,e,false),b.strong,1.)
	body=body.grow_individual(0,-59.,0,0)
	if b.tab==1 and e.details.has("quote"):
		_shipment(b,body,e,notes)
		return true
	var advice:String=e.description.trim_prefix(e.note).strip_edges()
	if e.note:
		var lines:PackedStringArray=b.wrap_text(e.note,22,body.size.x,b.strong)
		for text in lines:
			b.copy(body.position+Vector2(0,14),text,22,S.LACK if label=="OPEN" else S.SECOND,b.strong)
			body=body.grow_individual(0,-29.,0,0)
		body=body.grow_individual(0,-19.,0,0)
	notes.call(b,body,advice)
	return true

static func _unlock_grid(b,r:Rect2,keys:Array,pager:Callable)->void:
	var cols:=5 if r.size.x>746. else 4
	var rows:=maxi(1,floori((r.size.y+4.)/109.))
	if keys.size()>rows*cols:
		rows=maxi(1,floori((r.size.y-53.)/109.))
		pager.call(b,r,ceili(float(keys.size())/(rows*cols)))
		r=r.grow_individual(0,0,0,-54.)
	var page_size:=rows*cols
	var first:int=b.note_index*page_size if keys.size()>page_size else 0
	var span:=(r.size+Vector2(5.,4.))/Vector2(cols,rows)
	for i in mini(page_size,keys.size()-first):
		var key:String=keys[i+first]
		var box:=Rect2(r.position+Vector2(i%cols,i/cols)*span,span-Vector2(5.,4.))
		b.draw_rect(box,Color(S.DEEP,.68))
		var name:String=b.w.works.cards[key].name
		var lines:PackedStringArray=b.wrap_text(name,18,box.size.x-12.)
		var count:=mini(lines.size(),2)
		var screen:=box.grow_individual(-4,-4,-4,-(count*21+7))
		S.Prints.draw(b,key,screen)
		for j in count:
			S.fit(b,Vector2(box.get_center().x,screen.end.y+12.+21.*j),lines[j],18,box.size.x-11.,S.TEXT,b.typeface,.5,16)

static func _unlocks(b,r:Rect2,era:int,notes:Callable,pager:Callable)->void:
	var line:String=Career.FOCUS[era]
	var n:int=b.wrap_text(line,22,r.size.x).size()
	var height:=n*30.+20.
	notes.call(b,Rect2(r.position,Vector2(r.size.x,height)),line)
	var designs:=[]
	for card in b.w.works.cards:
		if b.w.works.cards[card].era==era:designs.append(card)
	if not designs.is_empty():_unlock_grid(b,r.grow_individual(0,-height,0,0),designs,pager)

static func _shipment(b,r:Rect2,e:Dictionary,notes:Callable)->void:
	var w:Node=b.w
	var quote:Dictionary=e.details.quote
	var demand:Dictionary=w.career.demand()
	var one:bool=e.id.begins_with("plan/")
	if one:
		var key:String=e.id.trim_prefix("plan/")
		demand={key:demand[key]}
	var held:bool=e.id=="deliver"
	var p:=r.position+Vector2(0,14)
	if held:
		S.fit(b,p,e.note,21,r.size.x,S.SECOND,b.strong)
		p.y+=38.
	var span:=r.size.x
	var label:="Sent / Need"
	b.copy(p,"Cargo",19,S.TEXT,b.strong)
	b.copy(p+Vector2(span-156,0),label,19,S.SECOND,b.strong,1.)
	b.copy(p+Vector2(span,0),"Here" if quote.near else "In pack",19,S.SECOND,b.strong,1.)
	S.rule(b,p+Vector2(0,21),span)
	p.y+=21.
	var h:=clampf((r.end.y-p.y-111.)/maxi(1,demand.size()),45.,76.)
	for item in demand:
		var y:=p.y+h*.5
		var sent:int=w.career.deliveries.get(item,0)
		var available:int=quote.available.get(item,0)
		var need:int=demand[item]
		var color:=S.READY if sent>=need else S.LACK
		S.Parts.draw(b,item,Rect2(p.x,p.y+4.,h-8.,h-8.))
		S.fit(b,Vector2(p.x+h+7.,y),w.item(item),21,span-h-288.,S.TEXT)
		b.copy(Vector2(r.end.x-156.,y),"%d / %d"%[sent,need],22,color,b.strong,1.)
		b.copy(Vector2(r.end.x,y),str(available),22,S.TEXT,b.strong,1.)
		p.y+=h
		S.band(b,Rect2(p.x,p.y-4.,span,4.),float(sent)/need,color)
	var advice:String=e.description
	if one:
		advice=e.description.get_slice("\n\n",1)
		if quote.near:advice="In pack    %d    /    Nearby    %d\n"%[w.pilot.cargo.get(e.id.trim_prefix("plan/"),0),quote.available.get(e.id.trim_prefix("plan/"),0)-w.pilot.cargo.get(e.id.trim_prefix("plan/"),0)]+advice
	elif held:
		advice="Bring cargo within 13 m of Hearth or a construction depot."
		if quote.near:advice="Uses your pack first, then parked rovers and depots within 22 m of this desk. Partial deliveries count."
		if quote.missing.is_empty() and not quote.near:advice+=" Your pack holds the complete order."
	notes.call(b,Rect2(p+Vector2(0,18),Vector2(span,r.end.y-p.y-18.)),advice)

static func _port(b,r:Rect2,e:Dictionary,notes:Callable)->void:
	var w:Node=b.w
	var port=w.port
	var logbook:bool=b.tab==1
	var id:int=b.subject()
	var duty:Dictionary=port.manifests.get(id,{})
	var flight:int=port.flights+1
	if e.id.begins_with("replay_"):flight=int(e.id.get_slice("_",1))
	var ready:bool=not duty.is_empty() and port.loaded(id)
	var accent:=S.READY if ready or logbook else S.LACK
	var p:=r.position
	var side:=clampf(r.size.y*.3,118.,191.)
	var device:=Rect2(p,Vector2.ONE*side)
	if logbook:
		patch(b,device,7 if flight<3 else 8,false)
	else:
		S.window(b,device)
		S.reticle(b,device)
		S.Prints.draw(b,"pad",device.grow(-5.))
	var at:=p+Vector2(side+24.,0)
	var width:=r.end.x-at.x
	var tag:="HARRIER    /    %02d"%flight
	if not logbook and id:tag+="     ·     PAD  %03d"%id
	S.fit(b,at+Vector2(0,side*.135),tag,19,width,S.ACCENT,b.SMALL)
	S.fit(b,at+Vector2(0,side*.418),e.name,30,width,S.TEXT,b.strong)
	var hint:PackedStringArray=b.wrap_text(e.note,21,width,b.strong)
	for i in mini(hint.size(),2):
		S.fit(b,at+Vector2(0,side*.703+24.*i),hint[i],21,width,accent,b.strong)
	p.y+=side+23.
	S.rule(b,p,r.size.x)
	p.y+=24.
	if not logbook and not duty.is_empty():
		var load:String="Launch cargo"
		b.copy(p,load,19,S.TEXT,b.strong)
		var status:String="Automatic" if duty.automatic else "Loading" if duty.loading else "Manual"
		var cap:=r.size.x
		b.copy(p+Vector2(cap,0),status,19,S.SECOND,b.strong,1.)
		p.y+=21.
		var h:=clampf((r.end.y-p.y-137.)/3.,46.,79.)
		for key in port.PARTS:
			var required:int=port.PARTS[key]
			var count:int=duty.stock.get(key,0)
			var ink:=S.READY if count>=required or w.unlimited else S.LACK
			var row:=p+Vector2(0,h*.5)
			if e.id=="stock_"+key:b.draw_rect(Rect2(p,Vector2(cap,h-2.)),S.KEY)
			S.Parts.draw(b,key,Rect2(p.x+5.,p.y+3.,h-7.,h-7.))
			S.fit(b,row+Vector2(h+16.,0),w.item(key),21,cap*.53-h-22.,S.TEXT,b.strong)
			var amount:="∞" if w.unlimited else "%d / %d"%[count,required]
			b.copy(row+Vector2(cap,0),amount,22,ink,b.strong,1.)
			S.band(b,Rect2(row+Vector2(cap*.55,-5.),Vector2(cap*.259,10.)),1. if w.unlimited else float(count)/required,ink,12)
			p.y+=h
			S.rule(b,p,cap,S.RIM)
		p.y+=22.
	notes.call(b,Rect2(p,Vector2(r.size.x,r.end.y-p.y)),e.description)
