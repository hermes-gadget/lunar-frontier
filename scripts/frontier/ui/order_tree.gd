extends RefCounted
## Preserve a single allocation across the entire bill. Opening a branch
## must not re-price it as though the other orders didn't exist.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Methods:=preload("res://scripts/frontier/industry/parts_forecast.gd")
const STOCK:=["free","arriving","pending"]
var expanded:={}
var _orders:Array[Dictionary]=[]

# A funded job counts towards the forecast but has no part to pick up yet.
# Only finished goals need collecting. Ingredients can stay in their machines.
static func pickup(w:Node,local:Dictionary,item:String,need:int)->int:
	if need<=0 or local.free.get(item,0)<need:return 0
	if item not in w.net.items or w.net.items[item].fluid or w.ops.is_rare(item):return 0
	return maxi(0,need-int(local.immediate.get(item,0)))

func rows(b,plan:Dictionary,local:Dictionary,offers:Dictionary={})->void:
	var state:=_order_state(b)
	expanded=state.expanded
	var allocated:=allocations(plan,local)
	var visible:={}
	for node in plan.tree.values():_add(b,node,local,allocated,visible,"",0,offers)
	var previous:Variant=state.visible.find_key(b.selected)
	if previous is String:
		# A refreshed quote can cover a branch and remove its ingredients.
		# Keep focus on its surviving parent instead of recycling the row slot.
		if not visible.has(previous):b.note_index=0
		while previous!="" and not visible.has(previous):
			previous=previous.left(previous.rfind("/"))
		b.selected=visible.get(previous,0)
	state.visible=visible

func _order_state(b)->Dictionary:
	var active:Array=[b.context]
	for entry in b.history:
		if entry[0]=="plan":active.append(entry[1])
	for i in range(_orders.size()-1,-1,-1):
		if not active.any(func(context):return is_same(context,_orders[i].context)):
			_orders.remove_at(i)
	for state in _orders:
		if is_same(state.context,b.context) and state.tab==b.tab:return state
	var state:={"context":b.context,"tab":b.tab,"expanded":{},"visible":{}}
	_orders.append(state)
	return state

static func split(local:Dictionary,item:String,count:int)->Dictionary:
	var share:={}
	for kind in STOCK:
		var used:=mini(count,local[kind].get(item,0))
		share[kind]=used
		count-=used
	share.planned=count
	return share

static func _allocate(remaining:Dictionary,item:String,count:int)->Dictionary:
	var share:=split(remaining,item,count)
	for kind in STOCK:
		if share[kind]:remaining[kind][item]-=share[kind]
	return share

static func allocations(plan:Dictionary,local:Dictionary)->Dictionary:
	# Match the quote's stock consumption order. It reserves finished
	# components first, then visits every ingredient, including closed branches.
	var remaining:={}
	for kind in STOCK:remaining[kind]=local[kind].duplicate()
	var result:={}
	for node in plan.tree.values():
		var claimed:=mini(node.n,local.forecast.get(node.item,0))
		var share:=_allocate(remaining,node.item,claimed)
		# The root's used counter can include this item's use as an
		# ingredient in earlier branches. Its shortfall is per branch.
		share.planned=node.n-node.required-claimed
		result["/"+node.item]=share
	for node in plan.tree.values():_allocate_children(node,"/"+node.item,remaining,result)
	return result

static func _allocate_children(node:Dictionary,path:String,remaining:Dictionary,result:Dictionary)->void:
	for child in node.children:
		var slot:String=path+"/"+child.item
		result[slot]=_allocate(remaining,child.item,child.n-child.required)
		_allocate_children(child,slot,remaining,result)

func _add(b,node:Dictionary,local:Dictionary,allocated:Dictionary,visible:Dictionary,path:String,level:int,offers:Dictionary)->void:
	var w:Node=b.w
	var item:String=node.item
	var slot:=path+"/"+item
	var id:="chain/"+item+slot
	var share:Dictionary=allocated[slot]
	var component:bool=b.tab==1 and level==0
	var opened:bool=node.recipe!="" and (component or expanded.has(id))
	var title:String="   ".repeat(mini(3,level))+("↳  " if level else "")+w.item(item)
	var mark:="%d short"%node.required if node.required else "×%d"%node.n
	var later:bool=share.arriving>0 or share.pending>0 or share.planned>0
	var label:="Covered by nearby stock"
	var action:="Sources"
	var other:=""
	var take:=pickup(w,local,item,node.n) if level==0 and not node.required and not later else 0
	if node.recipe:
		var r:Dictionary=w.net.recipes[node.recipe]
		var tool:String="Suit" if r.maker=="field" else w.net.cards.get(r.maker,{}).get("name",r.maker.capitalize())
		# The right edge counts missing units. The planned batches may
		# produce extra parts, as with three filters from two suit batches.
		label=batch_output(node.runs,r.outputs[item])+"   ·   "+tool
		action="Collapse" if opened else "Expand"
		other="Craft" if r.maker=="field" else "Compare"
		if component:
			action="View recipe" if r.maker=="field" else "Compare methods"
			other="Find stock"
	elif node.required>0:
		label="Need %d more"%node.required
		var gate:int=b.Locator.survey_gate(w,item)
		if gate>=0:label="Survey in "+w.career.ERAS[gate]
		action="See unlock" if gate>=0 else "Scan" if b.Locator.can_scan(w,item) else "Methods"
		if component:other="Find stock"
		elif action=="Methods":other="Sources"
	elif later:label="Covered by forecast" if not share.planned else "Uses planned output"
	elif take>0:
		label="Collect %d nearby"%take
		action="Find stock"
	var source:Dictionary=offers.get(item,{}) if node.required>0 and not node.recipe else {}
	if source:
		label="%d needed   ·   %d at %s"%[node.required,source.available,b.distance_text(source.distance)]
		other=action
		action="Find stock"
	var index:int=b.rows.size()
	b.row(id,title,label,"",action,other,mark,b.OKAY if not node.required and not later and not take else b.TEXT,
		{"node":node,"local":local,"level":level,"allocation":share,"pickup":take,"offer":source})
	if b.rows.size()>index:visible[slot]=index
	if opened:
		for child in node.children:_add(b,child,local,allocated,visible,slot,level+1,offers)

func invoke(b,id:String,aux:bool)->void:
	var entry:Dictionary=b.current()
	if entry.get("id")!=id:return
	var n:Dictionary=entry.details.node
	var w:Node=b.w
	if n.recipe:
		if b.tab==1 and entry.details.level==0:
			if aux:b.child("sources",{"item":n.item,"exclude":0})
			elif w.net.recipes[n.recipe].maker=="field":w.open_recipe(n.recipe,true)
			else:b.MethodReview.open(b,[n.item])
		elif not aux:
			if expanded.has(id):expanded.erase(id)
			else:expanded[id]=true
			b.rebuild()
		elif w.net.recipes[n.recipe].maker=="field":w.open_recipe(n.recipe,true)
		else:b.MethodReview.open(b,[n.item])
	elif not aux and entry.details.offer:b.Locator.find(b,n.item,n.required,"plan")
	elif (aux and not entry.details.offer) or n.required==0:b.child("sources",{"item":n.item,"exclude":0})
	elif b.Locator.survey_gate(w,n.item)>=0:b.Seam.unlock(b,b.Locator.survey_gate(w,n.item))
	elif b.Locator.can_scan(w,n.item):b.maker.scan_bill(b,n.item)
	else:b.child("catalog",{"output":n.item,"unlocked_only":true})

static func batch_output(runs:int,each:int)->String:
	return "1 batch makes %d"%each if runs==1 else "%d batches make %d"%[runs,runs*each]

static func duration(seconds:float)->String:
	if seconds>=86400.:return "%.1f d"%(seconds/86400.)
	if seconds>=3600.:return "%.1f h"%(seconds/3600.)
	if seconds>=600.:return "%.1f min"%(seconds/60.)
	return "%.1f s"%seconds

static func stock_table(b,r:Rect2,item:String,local:Dictionary,share:Dictionary,caption:String)->void:
	var labels:=[["Free on site","free"],["Incoming, unallocated","arriving"],["Funded output","pending"]]
	if share.planned:labels.append(["From this plan","planned"])
	labels.append(["Committed to jobs","committed"])
	var right:=r.end.x
	var mid:=r.position.x+r.size.x*.744
	D.fit(b,Vector2(mid,r.position.y+12.),caption,20,r.size.x*.24,D.NOTE,b.strong,1.)
	D.fit(b,Vector2(right,r.position.y+12.),"Nearby",20,r.size.x*.23,D.NOTE,b.strong,1.)
	var y:=r.position.y+28.
	D.rule(b,Vector2(r.position.x,y),r.size.x)
	var step:=(r.end.y-y)/labels.size()
	for metric in labels:
		var kind:String=metric[1]
		var count:int=share.get(kind,0)
		var available:Dictionary=local.get(kind,{})
		var p:=Vector2(r.position.x,y+step*.5)
		D.fit(b,p,metric[0],23,r.size.x*.48,D.INK)
		D.fit(b,Vector2(mid,p.y),"–" if kind=="committed" else str(count),25,r.size.x*.24,D.INK if count else D.NOTE,D.TITLE,1.)
		D.fit(b,Vector2(right,p.y),"–" if kind=="planned" else str(available.get(item,0)),25,r.size.x*.23,D.NOTE,D.TITLE,1.)
		y+=step
		D.rule(b,Vector2(r.position.x,y),r.size.x,D.FAINT)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var n:Dictionary=e.details.node
	var local:Dictionary=e.details.local
	var item:String=n.item
	var recipe:Dictionary=w.net.recipes.get(n.recipe,{})
	var maker:String=recipe.get("maker","")
	var title:String="Suit fabricator" if maker=="field" else w.net.cards.get(maker,{}).get("name","Supply")
	D.heading(b,r,title,w.item(item))
	var top:=r.position+Vector2(0.,127.)
	var side:=clampf(r.size.y*.24,113.,174.)
	var image:=Rect2(top,Vector2.ONE*side)
	Art.study(b,image,item)
	var at:=top+Vector2(side+26.,22.)
	var width:=r.end.x-at.x
	var raw:bool=b.Locator.can_scan(w,item)
	var take:int=e.details.get("pickup",0)
	var status:="Collect %d"%take if take else "Covered"
	if n.required:
		if recipe:status="%d short"%n.required
		elif raw:status="Find %d"%n.required
		else:status="%d still needed"%n.required
	D.fit(b,at,status,38,width,D.INK,D.TITLE)
	D.fit(b,at+Vector2.DOWN*39.,"%d covered    /    %d needed"%[n.n-n.required,n.n],23,width,D.NOTE)
	if recipe:
		var yield_per_run:int=recipe.outputs[item]
		var use:=batch_output(n.runs,yield_per_run)+"    /    "+duration(n.runs*recipe.seconds)+" nominal"
		if maker!="field" and not local.ready.get(maker,false):use+="    ·    Check station"
		D.fit(b,at+Vector2.DOWN*74.,use,22,width,D.NOTE,b.strong)
		D.fit(b,at+Vector2.DOWN*104.,"%d per batch    ·    %.2f per min at nominal speed"%[yield_per_run,60.*yield_per_run/recipe.seconds],22,width,D.NOTE)
	var y:=maxf(image.end.y,at.y+126.)+16. if recipe else image.end.y+16.
	var table:=Rect2(Vector2(r.position.x,y),Vector2(r.size.x,minf(237.,r.end.y-y-77.)))
	stock_table(b,table,item,local,e.details.allocation,"This branch")
	var brief:="Open Sources to locate stock."
	if recipe:
		var parts:=[]
		for child in n.children:parts.append("%d %s"%[child.n,w.item(child.item)])
		brief="Inputs    "+"    +    ".join(parts)
	elif e.details.offer:
		var source:Dictionary=e.details.offer
		brief="%s   ·   %d free"%[b.Locator.where(w,source),source.available]
		if source.offline:brief+="   ·   Offline"
	elif n.required:brief=b.Locator.survey_hint(w,item) if item in w.net.book.RAW else "Check production methods or look for existing stock."
	elif e.details.allocation.planned:brief="Other runs in this plan supply the planned output."
	elif e.details.allocation.arriving or e.details.allocation.pending:
		brief="Collect incoming and funded output once it is available."
	elif take:
		var place:="machine storage"
		if local.cases.get(item,0)>=take:place="a nearby case" if take==1 else "nearby cases"
		elif local.cases.get(item,0)>0:place="machines and cases"
		brief="Choose Find stock to locate %d in %s. Move them to your pack or a local depot."%[take,place]
	y=table.end.y+16.
	D.note(b,Rect2(Vector2(r.position.x,y),Vector2(r.size.x,r.end.y-y)),brief,22)
