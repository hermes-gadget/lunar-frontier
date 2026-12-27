extends RefCounted
## A survey card is a snapshot. In particular its secondary command can
## change when the power grid sheds a depot while the operator is reading.
const Access:=preload("res://scripts/frontier/sim/relay_access.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const ACTION:={"local":"Local view","remote":"Remote view","loads":"Check grid","plan":"Plan depot",
	"depot":"Mark depot","lab":"See Robotics","home":"Mark airlock","":""}

static func _distance(metres:float,limit:float)->String:
	if metres>limit and metres<limit+.05:return ">%.0f m"%limit
	return "%.1f m"%metres if metres<100. else "%.0f m"%metres

static func _status(q:Dictionary)->String:
	match q.issue:
		"power":return "Mast offline"
		"visit":return "Visit first"
		"depot":
			if not q.depot:return "No depot"
			return "Depot too far" if q.gap>Access.Supply.RADIUS else "Depot offline"
		"research":return "Needs Robotics"
		"air":return "Return indoors"
		"riding":return "Disembark"
		"project":return "Finish placement"
	return "Remote view" if q.remote else "Local view"

static func _action(w:Node,q:Dictionary)->String:
	match q.issue:
		"power":
			var m:Dictionary=w.net.machines.get(q.id,{})
			if m.get("bus") in w.net.grid.networks:return "loads"
		"depot":return "depot" if q.gap<=Access.Supply.RADIUS else "plan"
		"research":return "lab"
		"air":
			if w.return_walk.safe:return "home"
		"":return "remote" if q.remote else "local"
	return ""

static func _advice(w:Node,q:Dictionary)->String:
	match q.issue:
		"power":return "Restore power to mast %03d. Local survey works within 36 m of a powered mast."%q.id
		"visit":return "Approach within 16 m of the mast to register a first visit. A local view alone does not count."
		"depot":
			if q.gap<=Access.Supply.RADIUS:return "Restore power at depot %03d. Remote survey requires a powered depot within 22 m of the mast."%q.depot
			return "Build and power a depot within 22 m of the mast. Stock it with parts for your saved designs."
		"research":return "Install Robotics at an Analysis bench. Bring a drive controller and survey optics to the lab."
		"air":
			if not w.return_walk.safe:return "No usable airlock. Check the seal, pressure and air reserve. Operate the mast from a breathable room."
			return "Return to a breathable room to operate the mast. You can use any pressurised base."
		"riding","project":return Access.reason(q.issue,q.id)
	if not q.remote:return "Within 36 m, use the local camera and your usual build tools. The checks above apply to remote survey."
	if not q.designs:return "You can survey now. Record installed pieces in the Design library on foot before building from home."
	if w.unlimited:return "Use a saved design within 36 m of the mast. Unlimited supplies cover the parts."
	if not q.stock:return "You can survey now. Stock the linked depot with parts to place a saved design."
	return "Keep the design within 36 m of the mast. Its first piece must be within 22 m of each supplying depot."

static func row(b,id:int,station:=false)->void:
	var w:Node=b.w
	var q:=Access.report(w,id)
	if not q:return
	q.action=_action(w,q)
	q.mast_name=w.works.site_name(id)
	q.depot_name=w.works.sites.get(q.depot,{}).get("label","")
	q.lock=w.return_walk.id
	var ix:int=w.pilot.checklist.get("template",0 if q.designs==1 else -1)
	if q.remote and not q.issue and not w.unlimited and ix>=0 and ix<q.designs:
		q.design=w.works.templates[ix].name
		q.cost=w.works.template_bill(ix)
		q.shortage=Access.Supply.shortfall(q.cost,q.stock)
	var note:="%03d   /   "%id+_status(q)
	var label:String=ACTION[q.action]
	b.row("mast" if station else str(id),"Survey view" if station else q.mast_name,note,_advice(w,q),
		label if station else "Mark mast","" if station else label,_distance(q.metres,Access.REACH),b.WARN if q.issue else b.OKAY,{"relay":q})

static func _focus(b,key:String)->void:
	for i in b.rows.size():
		if b.rows[i].id==key:
			b.choose(i)
			b._reveal()
			return

static func invoke(b)->void:
	var w:Node=b.w
	var shown:Dictionary=b.current().details.relay
	var q:=Access.report(w,shown.id)
	if not q:
		b.tip(Access.reason("gone",shown.id))
		return
	if shown.action=="home":w.return_walk.update(w,true)
	var action:=_action(w,q)
	if action!=shown.action or q.issue!=shown.issue or q.remote!=shown.remote:
		b.tip(Access.reason(q.issue,q.id) if q.issue else "View changed. Check the new range.")
		return
	match action:
		"depot":
			if q.depot!=shown.depot:
				b.tip("Nearest depot changed. Check its number.")
				return
			b.maker._pin(b,q.depot)
		"plan":b.child("plan",{"design":"depot","n":1})
		"home":
			if w.return_walk.id!=shown.lock:
				b.tip("Airlock changed. Check the return route.")
				return
			w.return_walk.mark(w)
			b.close()
		"loads":
			b.child("loads",{"id":q.id})
			_focus(b,str(q.id))
		"lab":
			b.child("research")
			if b.tab:b.change_tab(-b.tab)
			_focus(b,"tech/robotics")
		"remote","local":
			if w.work.survey(q.id):b.close()

static func _connection(b,r:Rect2,q:Dictionary)->void:
	var side:=minf(r.size.x*.24,r.size.y-41.)
	var mast:=Rect2(r.position+Vector2(r.size.x*.17-side*.5,0.),Vector2.ONE*side)
	var depot:=Rect2(mast.position+Vector2.RIGHT*r.size.x*.66,mast.size)
	D.Prints.draw(b,"mast",mast)
	D.Prints.draw(b,"depot",depot,Color.WHITE if q.depot else Color(1.,1.,1.,.25))
	var start:=Vector2(mast.end.x+9.,mast.get_center().y)
	var width:=depot.position.x-start.x-9.
	var ink:=D.GREEN if q.stores and q.online else D.RED
	if q.stores and q.online:D.rule(b,start,width,ink,2.)
	else:b.draw_dashed_line(start,start+Vector2.RIGHT*width,D.NOTE,2.,10.)
	for end in [start,start+Vector2.RIGHT*width]:
		b.line(end-Vector2.DOWN*8.,end+Vector2.DOWN*8.,ink,2.)
	var mid:=start+Vector2.RIGHT*width*.5
	var label:=_distance(q.gap,Access.Supply.RADIUS) if q.depot else "No depot"
	D.fit(b,mid-Vector2.DOWN*29.,label,34,width,ink,D.TITLE,.5)
	D.fit(b,mid+Vector2.DOWN*26.,"Nearest supply   /   22 m limit" if q.stores else "22 m limit",22,width,D.NOTE,b.strong,.5)
	var y:=r.end.y-19.
	var name:="Mast %03d    /    "%q.id+("On" if q.online else "Off")
	D.fit(b,Vector2(mast.get_center().x,y),name,23,r.size.x*.34,D.GREEN if q.online else D.RED,b.strong,.5)
	var target:="Depot %03d    /    "%q.depot+("On" if q.powered else "Off") if q.depot else "Depot required"
	if q.depot_name:D.fit(b,Vector2(mid.x,y),q.depot_name,22,r.size.x*.31,D.NOTE,b.strong,.5)
	D.fit(b,Vector2(depot.get_center().x,y),target,23,r.size.x*.34,D.GREEN if q.powered else D.RED,b.strong,.5)

static func _check(b,pos:Vector2,width:float,title:String,status:String,ok:bool,required:bool)->void:
	var tint:=D.GREEN if ok else D.RED if required else D.NOTE
	D.fit(b,pos,title,21,width,D.NOTE,b.strong)
	D.Marks.draw(b,"check" if ok else "close" if required else "less",Rect2(pos+Vector2(-5.,19.),Vector2.ONE*36.),tint)
	D.fit(b,pos+Vector2(34.,37.),status,25,width-38.,tint,D.TITLE)

static func _design(b,p:Vector2,width:float,q:Dictionary)->void:
	var message:="Parts in stock at mast"
	if q.shortage:
		message="Short   /   "+b.w.goods(q.shortage) if q.shortage.size()<=2 else "%d parts short"%b.w.net.total(q.shortage)
	D.fit(b,p+Vector2.DOWN*14.,q.design,25,width*.43,D.INK,b.strong)
	D.fit(b,p+Vector2(width,14.),message,23,width*.55,D.RED if q.shortage else D.GREEN,b.strong,1.)
	D.fit(b,p+Vector2.DOWN*51.,"Use depots within 22 m of the first piece. Keep all pieces within 36 m of the mast.",23,width,D.NOTE)

static func _source(origins:Dictionary)->String:
	if origins.size()==1:return "Depot %03d"%origins.keys()[0]
	if origins.size()>2:return "%d depots"%origins.size()
	var parts:=PackedStringArray()
	for id in origins:parts.append("%03d ×%d"%[id,origins[id]])
	return "   /   ".join(parts)

static func _stock(b,r:Rect2,q:Dictionary)->void:
	var w:Node=b.w
	var count:int=w.net.total(q.stock)
	var label:="Remote stock    /    %d powered depot%s"%[q.stores,"" if q.stores==1 else "s"]
	D.rule(b,r.position,r.size.x,D.INK,2.)
	D.fit(b,r.position+Vector2.DOWN*28.,label,24,r.size.x*.7,D.INK,b.strong)
	D.fit(b,Vector2(r.end.x,r.position.y+28.),"%d item%s"%[count,"" if count==1 else "s"],24,r.size.x*.29,D.INK,D.TITLE,1.)
	var area:=r.grow_individual(0,-56.,0,0)
	if not count:
		var hint:="Stock this depot with the parts in your saved design." if q.stores else "No powered depots within 22 m of this mast."
		D.note(b,area,hint+" Your pack, vehicles and cargo in transit stay separate.",24)
		return
	var keys:Array=q.stock.keys()
	keys.sort()
	for key in q.get("cost",{}):
		if key in q.stock:
			keys.erase(key)
			keys.push_front(key)
	var page_size:=6
	var pages:=ceili(float(keys.size())/page_size)
	var start:=0
	if pages>1:
		F.pager(b,area,pages)
		area=area.grow_individual(0,0,0,-51.)
		start=b.note_index*page_size
	var width:=area.size.x/3.
	var step:=minf(72.,area.size.y*.5)
	for i in mini(page_size,keys.size()-start):
		var k:String=keys[start+i]
		var point:=area.position+Vector2(i%3*width,(.5+floorf(i/3.))*step)
		var side:=minf(49.,step)
		D.Parts.draw(b,k,Rect2(point-Vector2.DOWN*side*.5,Vector2.ONE*side))
		var line:=point+Vector2.RIGHT*(side+8.)
		if q.stores>1:
			D.fit(b,line+Vector2.DOWN*12.,_source(q.origins[k]),20,width-side-22.,D.NOTE)
			line.y-=12.
		D.fit(b,line,"×%d   %s"%[q.stock[k],w.item(k)],22,width-side-22.,D.INK)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var q:Dictionary=e.details.relay
	var group:String=("Remote" if q.remote else "Local")+" survey    /    "+e.readout+" away"
	D.heading(b,r,group,q.mast_name,"View blocked" if q.issue else "View ready",D.RED if q.issue else D.GREEN)
	var pair:=Rect2(r.position+Vector2.DOWN*122.,Vector2(r.size.x,clampf(r.size.y-536.,185.,240.)))
	_connection(b,pair,q)
	var p:=Vector2(r.position.x,pair.end.y+16.)
	D.rule(b,p,r.size.x,D.RULE)
	p.y+=30.
	var width:=r.size.x/3.
	_check(b,p,width,"First visit","Registered" if q.visited else "Within 16 m",q.visited,q.remote)
	_check(b,p+Vector2.RIGHT*width,width,"Robotics","Sandbox" if b.w.sandbox else "Fitted" if q.robotics else "Research",q.robotics,q.remote)
	_check(b,p+Vector2.RIGHT*width*2.,width,"Operator","Breathable room" if q.air else "In suit",q.air,q.remote)
	p.y+=70.
	if q.has("design"):_design(b,p,r.size.x,q)
	else:D.note(b,Rect2(p,Vector2(r.size.x,72.)),e.description,23,D.INK)
	p.y+=84.
	_stock(b,Rect2(p,Vector2(r.size.x,r.end.y-p.y)),q)
