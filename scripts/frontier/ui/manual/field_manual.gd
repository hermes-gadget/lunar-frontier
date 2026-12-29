extends RefCounted
## Reference is a normal ledger page. Only the example step lives here.
## Going to a real desk page uses the regular history stack and never
## equips a tool, commits an order or changes the installation on view.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const T:=preload("res://scripts/frontier/ui/manual/topics.gd")
const Art:=preload("res://scripts/frontier/ui/manual/figures.gd")
const Materials:=preload("res://scripts/frontier/ui/manual/materials.gd")
const Examples:=preload("res://scripts/frontier/ui/manual/examples.gd")
const Field:=preload("res://scripts/frontier/ui/manual/field.gd")
const Home:=preload("res://scripts/frontier/ui/manual/home.gd")
const Build:=preload("res://scripts/frontier/ui/manual/build.gd")
const Factory:=preload("res://scripts/frontier/ui/manual/factory.gd")
const Systems:=preload("res://scripts/frontier/ui/manual/systems.gd")
const Routes:=preload("res://scripts/frontier/ui/manual/routes.gd")
const LABELS:={"desk":"Orders","craft":"Craft","links":"Connect","orders":"Programme","dispatch":"Freight",
	"locator":"Stock finder","inventory":"Pack","packing":"Packing list","research":"Research",
	"build":"Construction","earth":"Earthworks","blueprints":"Design library","sites":"Settlements",
	"grid":"Power forecast","catalog":"Process index","hotbar":"Hotbars","shift":"Shift clock","port":"Spaceport",
	"vehicle":"Route recorder"}

# Most shortcuts open an instrument. When a tool is still unavailable,
# take the reader to its unlock requirement instead of a different tool.
static func _destination(b,id:String,step:int)->Dictionary:
	var page:String=T.ARTICLES[id].link
	var tab:Variant=null
	var key:=""
	var title:=""
	var args:={"id":0}
	match id:
		"breath":
			if step==0:
				tab="All recipes"
				key="field_frame"
			elif step==1:page="desk"
			else:
				page="build"
				key=b.w.Job.project(b.w) if b.w.Job.opening(b.w) else "hearth"
				tab=b.w.works.cards[key].category
		"scan":
			if step>0 and Field._mineral(b)=="frost":
				page="build"
				tab="Production"
				key="oxy_station"
			elif step==2:
				page="earth"
				key="dig"
		"reserve":
			tab="Equipment"
			key=["gas","cell","walk"][step]
			title="Equipment"
		"gear":
			tab="Equipment"
			key="health" if step==2 else "gas"
			title="Equipment"
		"work":
			if step==0:page="desk"
			else:tab="Shipment" if step==1 else "Unlocks"
		"controls":
			page="reference"
			key=["reserve","project","work"][step]
			title=["Suit reserves","Placement","Finding work"][step]
		"continuity":
			if step==0:
				tab="History"
				title="Programme history"
			elif step==1:
				page="build"
				tab="Available"
			elif b.w.sandbox:
				page="port"
				tab="Operations"
			elif b.w.career.era==9:
				tab="Shipment"
				title="Surface contracts"
			else:
				tab="Unlocks"
				key="9"
				title="Free play preview"
		"seal":
			tab="Emergency"
			key=["field_liner","field_regulator","field_cartridge"][step]
			title="Spare parts"
		"shade":
			match step:
				0:
					page="inventory"
					tab="Equipment"
					key="gas"
					title="Suit oxygen"
				1:key="1"
				2:
					page="reference"
					key="proof"
					title="Prove Hearth"
		"proof":
			var home:int=b.w.works.nearest("hearth",b.w.actor.position)
			if home in b.w.net.machines:
				args.id=home
				page="life"
				key=["water","power","home"][step]
				title="Life support"
			else:title="Current order"
		"lock":
			page="reference"
			key="interlock"
			title="Hatch checks"
		"interlock":
			if step==2:
				page="craft"
				tab="Emergency"
				key="field_cartridge"
				title="Cartridge"
			else:
				page="reference"
				key="lock" if step==0 else "rooms"
				title="Lock cycle" if step==0 else "Sealed rooms"
		"rooms":
			tab="Pressure"
			key=["pressure_wall","bulkhead","air_plant"][step]
		"refit":
			tab="Pressure"
			key=["pressure_port","air_plant","air_reservoir"][step]
		"crew":tab="Crew"
		"watch":
			var home:int=b.w.works.nearest("hearth",b.w.actor.position)
			if b.w.era()<3:
				tab="Unlocks"
				key="3"
				title="Water and Air"
			elif home in b.w.net.machines:
				page="district"
				args.id=home
				tab="Relief" if step==2 else "Watch"
				title="District watch"
			else:tab="Crew"
		"food":
			if step==2:
				page="inventory"
				tab="Equipment"
				key="health"
				title="Health"
			else:
				tab="Furnishings"
				key="greenhouse" if step==0 else "mess"
		"programme","trial","coolant":
			var site:int=b.w.works.nearest("press",b.w.actor.position)
			if site in b.w.net.machines and id!="coolant":
				page="industry_panel"
				args.id=site
				tab="Rules" if id=="programme" else "Live" if not step else "Trials"
				title="Production meter"
			else:
				tab="All"
				key="press"
		"services":
			if step==2:
				page="reference"
				key="lines"
				title="Line types"
		"furnish":
			tab="Furnishings"
			key=["bunk","workbench","greenhouse"][step]
		"supply":
			if step==2:page="locator"
		"earth":key=["dig","fill","grade"][step]
		"passage":key="tunnel"
		"hotbars":
			if step==0:
				page="build"
				tab="Available"
				key="hearth"
		"relocate":
			tab="Utilities"
			key="dismantle" if step==2 else "relocate"
		"ports","lines":
			key="belt" if id=="ports" else ["belt","lift","pipe"][step]
			var era:=3 if key=="pipe" else 1
			if b.w.era()<era and not b.w.sandbox:
				page="orders"
				tab="Unlocks"
				key=str(era)
				title="Unlocks"
		"orders":
			tab="All"
			key="press"
		"stalls":
			if step<2:page="locator"
		"forecast":
			if step==1:page="shift"
			elif step==2 and not b.w.sandbox and b.w.era()<6:
				page="orders"
				tab="Unlocks"
				key="6"
				title="Industrial Independence"
		"relay":tab="Masts"
		"tern":
			if step==1:
				if b.w.freight.vehicle:
					page="vehicle"
					args.id=b.w.freight.vehicle
					key="inspect_drive" if b.w.freight.stretch.active() and not b.w.freight.recording else "record"
				else:
					page="build"
					tab="Vehicles"
					key="kestrel"
					title="Kestrel design"
		"rail":
			if step==1:tab="Signals"
		"flight":
			if step==0:
				tab="Technology"
				key="tech/orbit"
			else:
				page="inventory"
				tab="Equipment"
				key="thrust"
				title="Equipment"
		"launch":
			if b.w.era()<7:
				page="orders"
				tab="Unlocks"
				key="7"
				title="Gateway unlocks"
			else:
				var pad:int=b.w.port._pad()
				args.id=pad
				if step==0:
					args.checklist=true
					title="Flight checks"
				elif step==2 and pad:
					args.turnaround=true
					title="Service watch"
				else:tab="Operations"
	if page=="grid" and b.w.era()<1:
		page="orders"
		tab="Unlocks"
		key="1"
		title="Foundations unlocks"
	if page=="reference":tab=T.CHAPTERS[T.ARTICLES[key].chapter]
	return {"page":page,"tab":tab,"key":key,"title":title if title else LABELS[page],"args":args}

static func article(b,id:String,step:=0)->void:
	var topic:Dictionary=T.ARTICLES[id]
	b.child("reference",{"examples":{id:{"step":step,"query":""}}})
	b.change_tab(topic.chapter-b.tab)
	for i in b.rows.size():
		if b.rows[i].id==id:
			b.choose(i)
			b._reveal()
			return

static func _find(b)->Array:
	var query:=T.terms(b.query).strip_edges()
	var words:=query.split(" ",false)
	var matches:=[]
	for id in T.ARTICLES:
		var t:Dictionary=T.ARTICLES[id]
		if not query:
			if t.chapter==b.tab:matches.append([id,0,0])
			continue
		var title:=T.terms(t.title)
		var text:=title+T.terms(t.note+" "+t.terms+" "+T.CHAPTERS[t.chapter])
		var score:=0
		var step:=0
		for i in t.steps.size():
			var fragment:=T.terms(t.steps[i][0]+" "+t.steps[i][1])
			var n:=0
			if id=="controls":
				var labels:=T.terms(Field.control_terms(i))
				fragment+=labels
				# Prefer an exact control over incidental mentions or a word
				# prefix, e.g. Back in the desk versus backpack on foot.
				if (labels+" ").contains(" "+query+" "):n+=1
			text+=fragment
			for word in words:
				if fragment.contains(" "+word):n+=1
			if n>score:
				step=i
				score=n
		if T.contains_words(text,words):
			var rank:=3 if title.contains(" "+query) else 2 if T.contains_words(title,words) else 1 if text.contains(" "+query) else 0
			matches.append([id,step,rank*100+score])
	if query:
		Materials.search(b,query,matches)
		matches.sort_custom(func(a,c):return a[2]>c[2])
	elif b.tab==0:
		matches.append([Materials.PREFIX+Materials.DEFAULT,0,0])
	return matches

static func populate(b)->void:
	b.heading("Field manual","Reference",T.CHAPTERS)
	var matches:=_find(b)
	# Match step text and aliases across all chapters once, bypassing the
	# ledger's ordinary label-only filter while it appends the visible rows.
	var query:String=b.query
	b.query=""
	for entry in matches:
		var id:String=entry[0]
		var selected:Dictionary=b.context.get("examples",{}).get(id,{})
		var step:int=selected.step if selected.get("query")==query else entry[1]
		if id.begins_with(Materials.PREFIX):
			Materials.populate(b,id,step,query.is_empty())
			continue
		var t:Dictionary=T.ARTICLES[id]
		var info:String=T.CHAPTERS[t.chapter]+"    /    "+t.note if query else t.note
		var action:="Next panel" if step<t.steps.size()-1 else "First panel"
		var dest:=_destination(b,id,step)
		var description:String=t.steps[step][1]
		if id=="scan":description=Field.scanner_note(b,step,description)
		b.row(id,t.title,info,description,action,dest.title,"",b.TEXT,{"step":step,"destination":dest,"example":Examples.setup(b,id,step)})
	b.query=query

static func _step(b,e:Dictionary,next:int)->void:
	var article:Dictionary=Materials.ENTRY if e.details.has("item") else T.ARTICLES[e.id]
	b.context.get_or_add("examples",{})[e.id]={"step":posmod(next,article.steps.size()),"query":b.query}
	b.rebuild()

static func jump(b,id:String)->void:
	var e:Dictionary=b.current()
	if e.get("id")!=id.get_slice("/",1):return
	var step:=int(id.get_slice("/",2))
	var control:=id.get_slice("/",3)
	if control in ["more","less","sector"]:
		if e.details.step!=step or e.details.example.is_empty():return
		var by:int=1 if control=="more" else -1
		if control=="sector":by=int(id.get_slice("/",4))-e.details.example.index
		Examples.change(b,by)
	else:_step(b,e,step)

static func adjust(b,by:int)->void:
	var e:Dictionary=b.current()
	if not e.is_empty():_step(b,e,e.details.step+by)

static func invoke(b,_id:String,aux:bool)->void:
	if not aux:
		adjust(b,1)
		return
	var dest:Dictionary=b.current().details.destination
	if dest.page=="reference" and not b.history.is_empty() and b.history.back()[0]=="reference":
		# Cross-references share a single return address, even when moving
		# back and forth between the operating and fault illustrations.
		if dest.get("args",{}).has("settings"):
			b.context.get_or_add("settings",{}).merge(dest.args.settings,true)
			b.context.get_or_add("examples",{}).erase(dest.key)
		b.change_tab(b.tabs.find(dest.tab)-b.tab)
	elif dest.get("args",{}).get("checklist",false):
		b.w.port.open_checklist(b,dest.args.id)
	else:
		b.child(dest.page,dest.get("args",{"id":0}))
		if dest.tab in b.tabs:b.change_tab(b.tabs.find(dest.tab)-b.tab)
	if dest.key:
		for i in b.rows.size():
			if b.rows[i].id==dest.key:
				b.choose(i)
				b._reveal()
				break

static func _picture(b,id:String)->Array:
	if id.begins_with(Materials.PREFIX):
		return ["item",id.trim_prefix(Materials.PREFIX)] if b.query else ["mark","catalog"]
	var icon:String=T.ARTICLES[id].icon
	return ["mark",icon]

static func _index(b,left:Rect2)->void:
	var chapter:int=b.tab
	if b.query:b.tab=-1
	var list:=F.heading(b,left,"reference")
	b.tab=chapter
	if b.query:
		var count:="1 match" if b.rows.size()==1 else "%d matches"%b.rows.size()
		D.fit(b,list.position+Vector2(12.,16.),count+"    /    "+b.query,22,list.size.x-25.,D.SILVER,b.strong)
		list=list.grow_individual(0,-43.,0,0)
	var rows:int=5 if b.query else maxi(5,b.rows.size())
	F.index(b,list,_picture,list.size.y/rows-.1)
	if b.message or b.searching:
		F.footer(b,left)
		return
	var pad:bool=b.inputs.pad
	var at:=Vector2(left.position.x,left.end.y-34.)
	var tight:=left.size.x<521.
	var captions:=[["D-pad ↑↓" if pad else "↑ ↓","Topic"],["D-pad ←→" if pad else "← →","Step"],["LB RB" if pad else "Q E","Tab"]]
	for pair in captions:
		at.x+=D.key(b,at,pair[0],true)+7.
		b.copy(at,pair[1],20,D.SILVER)
		at.x+=b.measure(pair[1],20)+(11. if tight else 27.)

static func _choices(b,r:Rect2,e:Dictionary,t:Dictionary)->void:
	var width:float=(r.size.x+8.)/t.steps.size()
	for i in t.steps.size():
		var tab:=Rect2(r.position+Vector2.RIGHT*width*i,Vector2(width-8.,r.size.y))
		var active:bool=i==e.details.step
		var id:=Art.choice(e.id,i)
		b.area(tab,id)
		if active or b.hovered==id:b.draw_rect(tab,D.LIGHT if b.hovered==id else D.FAINT)
		D.rule(b,tab.position,tab.size.x,D.ORANGE if active else D.RULE,4. if active else 1.5)
		var p:=Vector2(tab.position.x+16.,tab.get_center().y+1.)
		b.copy(p,"%02d"%(i+1),21,D.RED if active else D.NOTE,D.TITLE)
		D.fit(b,p+Vector2.RIGHT*39.,t.steps[i][0],26,tab.size.x-64.,D.INK,D.TITLE)

static func _legends(b,r:Rect2,items:Array)->void:
	var at:=r.position
	var label:String={"seams":"Scanner","search":"Manual"}.get(items[0][0],"In play")
	if b.current().id=="hotbars" and items[0][0]=="adjust":label="Hotbars"
	b.copy(at,label,23,D.NOTE,D.TITLE)
	at.x+=b.measure(label,23,D.TITLE)+14.
	b.line(at-Vector2.DOWN*14.,at+Vector2.DOWN*14.,D.RULE,2.)
	at.x+=21.
	var w:=(r.end.x-at.x)/items.size()
	for item in items:
		var key:=Art.binding(b,item[0])
		var offset:=D.key(b,at,key)+10.
		D.fit(b,at+Vector2.RIGHT*offset,item[1],21,w-offset-14.,D.NOTE,b.strong)
		at.x+=w

static func draw(b)->void:
	var sheets:=F.leaves(b,.371)
	_index(b,sheets[0])
	var r:Rect2=sheets[1]
	var e:Dictionary=b.current()
	if e.is_empty():
		D.heading(b,r,"Field manual","No matching topics")
		D.note(b,r.grow_individual(0,-161.,0,0),"Try a material, a tool or a symptom. For example, search for ore, scanner or blocked.",24,D.INK)
		return
	var material:bool=e.details.has("item")
	var t:Dictionary=Materials.ENTRY if material else T.ARTICLES[e.id]
	var i:int=e.details.step
	var diagram:=r.grow_individual(0,-144.,0,-338.)
	if material:
		var item:Dictionary=b.w.net.items[e.details.item]
		var category:="Fluid" if item.fluid else "Solid cargo"
		D.heading(b,r,"Material lookup    /    "+category,item.name,"%.2f kg each"%item.kg)
		Materials.draw(b,diagram,e)
	else:
		var status:="Step %d of %d"%[i+1,t.steps.size()]
		D.heading(b,r,T.CHAPTERS[t.chapter]+"    /    "+t.note,e.name,status)
		if e.id in Systems.Papers:Systems.draw(b,diagram,e.id,i)
		else:
			match t.chapter:
				0:Field.draw(b,diagram,e.id,i)
				1:Home.draw(b,diagram,e.id,i)
				2:Build.draw(b,diagram,e.id,i)
				3:Factory.draw(b,diagram,e.id,i)
				4:Routes.draw(b,diagram,e.id,i)
	_choices(b,Rect2(r.position.x,r.end.y-314.,r.size.x,68.),e,t)
	D.note(b,Rect2(r.position.x,r.end.y-230.,r.size.x,99.),e.description,24,D.INK)
	var keys:Array=t.steps[i][2] if t.steps[i].size()>2 else t.keys
	if e.id=="scan" and i==2 and Field.industrial(b):keys=[["build","Construction"],["map","Atlas"]]
	if e.details.example.is_empty():_legends(b,Rect2(r.position.x,r.end.y-106.,r.size.x,0.),keys)
	else:Examples.draw(b,Rect2(r.position.x,r.end.y-130.,r.size.x,51.),e)
	D.actions(b,Rect2(r.position.x,r.end.y-63.,r.size.x,63.),e)
