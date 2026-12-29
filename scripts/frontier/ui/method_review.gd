extends RefCounted
## Every candidate prices the same complete order against the same local
## stock. Only Use in plan writes the choice, and only into the open plan.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Forecast:=preload("res://scripts/frontier/industry/parts_forecast.gd")

static func open(b,items:Array)->void:
	if items.is_empty():return
	b.child("method_review",{"order":b.context.duplicate(true),"items":items.duplicate()})

static func _maker(w:Node,recipe:Dictionary)->String:
	return "Suit fabricator" if recipe.maker=="field" else w.works.cards[recipe.maker].name

static func _time(plan:Dictionary)->float:
	var total:=0.
	for n in plan.seconds.values():total+=n
	return total

static func _offer(b,item:String,key:String,method:String,base:Dictionary,local:Dictionary,goals:Dictionary)->void:
	var w:Node=b.w
	var recipe:Dictionary=w.net.recipes[method]
	var choice:="" if key=="auto" else key
	var order:Dictionary=b.context.order
	var candidate:=Forecast.configure(order,item,choice)
	var plan:=Forecast.plan(w,local,candidate,goals)
	var rates:=Forecast.rates(w,method,item)
	var maker:=_maker(w,recipe)
	var installed:bool=recipe.maker=="field" or rates.ready>0
	var name:String="Automatic" if key=="auto" else recipe.name
	var selected:bool=order.get("preferred",{}).get(item,"")==choice
	var note:=maker
	if not installed:note+=("   ·   Offline" if rates.installed else "   ·   Build first")
	var cost:float=plan.kw_seconds/3600.
	var difference:float=(plan.kw_seconds-base.kw_seconds)/3600.
	var details:={"item":item,"method":method,"maker":maker,"rates":rates,"choice":choice,
		"plan":plan,"seconds":_time(plan),"delta":_time(plan)-_time(base),"kwh":cost,"kw_delta":difference}
	var action:="Back to plan" if selected else "Use automatic" if key=="auto" else "Use in plan"
	b.row(key,name,note,"",action,"","ACTIVE" if selected else "",b.OKAY if installed else b.WARN,details)

static func populate(b)->void:
	var w:Node=b.w
	var parts:Array=b.context.items
	var titles:Array=parts.map(func(k):return w.item(k)) if parts.size()>1 else []
	b.heading("Compare methods","Advisory plan",titles,false)
	var item:String=parts[b.tab]
	var local:Dictionary=w.works.workshop_stock(w.actor.position)
	var order:Dictionary=b.context.order
	var goals:Dictionary=w.works.target_items(order)
	var plan:=Forecast.plan(w,local,order,goals)
	var choices:=Forecast.choices(w,item)
	if not choices:
		b.row("back","No unlocked method",w.item(item),"","Back to plan")
		return
	var auto:=Forecast.configure(order,item,"")
	var method:String=Forecast.methods(w,local,auto).get(item,"")
	if method not in choices:
		var standard:=Forecast.plan(w,local,auto,goals)
		for id in standard.runs:
			if id in choices and item in Forecast.outputs(standard,id):
				method=id
				break
	if method in choices:_offer(b,item,"auto",method,plan,local,goals)
	if choices.size()==1 and method in choices and item not in order.get("preferred",{}):return
	for id in choices:_offer(b,item,id,id,plan,local,goals)

static func invoke(b,id:String)->void:
	if b.current().get("id")!=id or not b.history:return
	if id=="back":b.back();return
	var offer:Dictionary=b.current().details
	var item:String=offer.item
	if offer.method not in Forecast.choices(b.w,item):
		b.tip("Methods changed. Review the plan.")
		return
	var parent:Array=b.history.back()
	if parent[0]!="plan" or parent[1]!=b.context.order:
		b.tip("The order changed. Return to the bill.")
		return
	var selected:=Forecast.configure(b.context.order,item,offer.choice)
	var changed:bool=selected!=parent[1]
	b.back()
	if not changed:return
	# Never mutate a pinned order through a shared Dictionary reference.
	b.context=selected
	b.tab=0
	b.clear_page()
	b.rebuild(false)
	b.tip("Estimate updated   ·   Track the bill to update machine suggestions")

static func _value(b,r:Rect2,row:int,name:String,value:String,colour:Color)->void:
	var p:=r.position+Vector2(0,(row+.5)*r.size.y/4.)
	var left:=r.size.x*.31
	D.fit(b,p,name,22,left-12.,D.NOTE,b.strong)
	D.fit(b,p+Vector2.RIGHT*left,value,23,r.size.x-left,colour,b.strong)
	D.rule(b,Vector2(r.position.x,p.y+r.size.y/8.),r.size.x,D.FAINT)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	if not e.details.has("rates"):
		D.heading(b,r,e.note,e.name)
		return
	var q:Dictionary=e.details
	var rates:Dictionary=q.rates
	var item:String=q.item
	var recipe:Dictionary=w.net.recipes[q.method]
	var hand:bool=recipe.maker=="field"
	var per:int=recipe.outputs[item]
	D.heading(b,r,q.maker,w.item(item),"Advisory")
	var top:=r.position+Vector2.DOWN*124.
	var side:=minf(190.,maxf(115.,r.size.y*.258))
	var picture:=Rect2(top,Vector2.ONE*side)
	if hand:Art.study(b,picture,item)
	else:D.Prints.draw(b,recipe.maker,picture)
	var point:=top+Vector2(side+26.,20.)
	var width:=r.end.x-point.x
	var nominal:float=rates.rated if hand else rates.nominal
	D.fit(b,point,"%.2f / min"%nominal,39,width,D.INK,D.TITLE)
	var summary:="%d per run   ·   "%per+("current suit rate" if hand else "one machine at nominal speed")
	D.fit(b,point+Vector2.DOWN*37.,summary,22,width,D.NOTE)
	var state:="One batch at a time" if hand else "%d nearby   ·   %d ready   ·   %d configured"%[rates.installed,rates.ready,rates.configured]
	D.fit(b,point+Vector2.DOWN*69.,state,22,width,D.NOTE if rates.ready else D.RED,b.strong)
	var meter:="Choose this recipe at the machine"
	if hand:meter="Uses your field pack"
	elif not rates.installed:meter="Build "+q.maker+" to use this method"
	elif rates.meters:
		meter="Measured %.2f / min   ·   %.0f s sampled"%[rates.actual,rates.seconds]
	elif rates.configured:meter="No matching output samples"
	D.fit(b,point+Vector2.DOWN*100.,meter,22,width,D.INK,b.strong)
	var y:=maxf(picture.end.y,point.y+111.)+10.
	var table:=Rect2(r.position.x,y,r.size.x,maxf(135.,r.end.y-y-76.))
	D.rule(b,table.position,table.size.x)
	_value(b,table,0,"Per run",w.goods(recipe.inputs),D.INK)
	var missing:Dictionary=q.plan.missing
	_value(b,table,1,"Order shortfall",w.goods(missing),D.RED if missing else D.INK)
	_value(b,table,2,"Total work","%.1f s   (%+.1f s)"%[q.seconds,q.delta],D.INK)
	_value(b,table,3,"Total energy","%.3f kWh   (%+.3f kWh)"%[q.kwh,q.kw_delta],D.INK)
	var foot:="Estimates cover the whole order at nominal speeds. Nothing is queued."
	if q.plan.unavailable:foot="No usable chain for this selection. Check the missing ingredients."
	elif rates.short:
		var key:String=rates.short
		foot="%s    Incoming %.1f/min    ·    Rated demand %.1f/min"%[w.item(key),rates.feed.get(key,0.),rates.need[key]]
	D.note(b,Rect2(r.position.x,table.end.y+12.,r.size.x,r.end.y-table.end.y-12.),foot,22)
