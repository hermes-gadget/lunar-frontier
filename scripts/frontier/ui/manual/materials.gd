extends RefCounted
## The index contains only methods and buildings the pilot has unlocked.
## Keep definitions for the life of this page. The selected stock drawing
## takes a new snapshot on each ordinary ledger rebuild.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const T:=preload("res://scripts/frontier/ui/manual/topics.gd")
const Routes:=preload("res://scripts/frontier/ui/manual/routes.gd")
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
const PREFIX:="part_"
const ENTRY:={"steps":[["Source"],["Uses"],["Stock"]],"keys":[["search","Search materials"]]}
const DEFAULT:="wire"
const EQUIPMENT:={"cell":"cell","oxygen_pack":"gas","tank_mk2":"gas","tank_mk3":"gas",
	"ration":"health","meal":"health","produce":"health"}
const EMERGENCY:=["field_cell","field_liner","field_cartridge","field_regulator"]
const VEHICLES:={"terminal":"tern","station":"rail","hopper":"hopper"}

static func _entry(index:Dictionary,key:String)->Dictionary:
	return index.get_or_add(key,{"methods":[],"uses":[]})

static func _other_uses(w,index:Dictionary)->void:
	# Links, freight and launch manifests consume parts without a recipe.
	for kind in w.net.LINKS:
		if kind=="pipe":
			_entry(index,"cable").uses.append(["link",kind,1,24,"hose"])
			if w.era()<3:continue
		elif kind!="power" and w.era()<1:continue
		var span:=60 if kind=="power" else 24
		var cost:Dictionary=w.net.material_cost(kind,span,w.work.tier)
		for key in cost:_entry(index,key).uses.append(["link",kind,cost[key],span])
	for mode in VEHICLES:
		if w.works.cards[mode].era>w.era():continue
		for key in w.freight.transit.VEHICLE[mode]:_entry(index,key).uses.append(["vehicle",mode])
	if w.era()>=w.works.cards.pad.era:
		for key in w.port.PARTS:_entry(index,key).uses.append(["manifest","pad"])

static func catalogue(b)->Dictionary:
	var w=b.w
	var token:=[w.career.era,w.sandbox,w.net.learned.hash(),w.work.tier,w.career.contract]
	if b.context.get("catalogue_token")==token:return b.context.catalogue
	var index:={}
	for key in w.net.book.PULSE_ERA:
		if w.era()<w.net.book.PULSE_ERA[key]:continue
		_entry(index,key).methods.append(["scan",key])
	for key in EQUIPMENT:_entry(index,key).uses.append(["equipment",EQUIPMENT[key]])
	_entry(index,"ration").methods.append(["landing"])
	if not index.has("frost"):_entry(index,"frost").methods.append(["scan","frost"])
	if not w.sandbox:
		for key in w.career.demand():_entry(index,key).uses.append(["shipment",key])
	for design in w.works.cards:
		var card:Dictionary=w.works.cards[design]
		if card.era>w.era():continue
		for key in card.cost:_entry(index,key).uses.append(["design",design])
	_other_uses(w,index)
	for rule in w.net.recipes.values():
		if not w.sandbox and (rule.era>w.era() or (rule.alternate and not w.net.learned.has(rule.id))):continue
		for key in rule.outputs:
			if key in w.net.book.PULSE_ERA and w.net.book.PULSE_ERA[key]>w.era():continue
			var methods:Array=_entry(index,key).methods
			var source:=["recipe",rule.id]
			if rule.maker=="field":methods.push_front(source)
			else:methods.append(source)
		for key in rule.inputs:_entry(index,key).uses.append(["recipe",rule.id])
	for key in index.keys():
		if index[key].methods.is_empty() or w.ops.is_rare(key):index.erase(key)
	b.context.catalogue_token=token
	b.context.catalogue=index
	return index

static func search(b,query:String,matches:Array)->void:
	if query.length()<2:return
	var words:=query.split(" ",false)
	var step:=0
	if words.size()>1:
		var modes:={"make":0,"recipe":0,"source":0,"use":1,"uses":1,"stock":2,"stored":2}
		for i in [0,words.size()-1]:
			if words[i] in modes:
				step=modes[words[i]]
				words.remove_at(i)
				break
	var term:=" ".join(words)
	if term.is_empty():return
	for key in catalogue(b):
		var name:=T.terms(b.w.item(key)).strip_edges()
		var alias:=T.terms(key).strip_edges()
		var rating:=0
		if term==name or term==alias:rating=500
		elif name.begins_with(term) or alias.begins_with(term):rating=220
		elif T.contains_words(" "+name+" "+alias,words):rating=95
		if rating:matches.append([PREFIX+key,step,rating])

static func _recipe(rule:Dictionary)->Dictionary:
	if rule.maker=="field":
		return {"page":"craft","tab":"Emergency" if rule.id in EMERGENCY else "All recipes","key":rule.id,"title":"Open recipe"}
	return {"page":"catalog","tab":"All","key":rule.id,"title":"View process"}

static func _target(key:String,fluid:bool)->Dictionary:
	var args:={"item":key}
	if fluid:args.exclude=0
	return {"page":"sources","tab":null,"key":"","title":"Find locations","args":args}

static func _picker(b,id:String,step:int,rows:Array)->Dictionary:
	if rows.size()<2:return {}
	var store:=id+"_"+str(step)
	var index:int=b.context.get("settings",{}).get(store,0)%rows.size()
	return {"store":store,"name":"Uses" if step else "Methods","values":range(rows.size()),
		"value":index,"index":index,"label":"%d of %d"%[index+1,rows.size()],"catalogue":true}

static func populate(b,id:String,step:int,landing:bool)->void:
	var key:=id.trim_prefix(PREFIX)
	var w=b.w
	var item:Dictionary=w.net.items[key]
	var index:Dictionary=catalogue(b)[key]
	var rows:Array=index.methods if step==0 else index.uses if step==1 else []
	var picker:=_picker(b,id,step,rows)
	var entry:Array=rows[picker.get("index",0)] if rows else []
	var dest:=_target(key,item.fluid)
	var copy:=""
	var quote:={}
	if step==2:
		copy="Find locations lists stored stock. Local stock is in depots or parked rovers within 22 m. Take goods from machines, cases or drawers before building."
		if item.fluid:copy="Find locations lists tanks, machine buffers and sealed cases. Pipe from installed stores. Recover a sealed case into a nearby reservoir."
	elif not entry:
		entry=["store","tank" if item.fluid else "depot"]
		copy="No unlocked design or process calls for this material. Store it until needed. Find locations shows where you already have supplies."
	elif entry[0]=="landing":
		copy="Your landing kit includes five emergency rations. There is no field recipe. Grow food to replace this supply."
		dest={"page":"inventory","tab":"Equipment","key":"health","title":"Health"}
	elif entry[0]=="scan":
		copy="With tools stowed, hold Survey to choose this mineral. Aim at an exposed deposit and hold Interact to mine. A suit batch can run during the scan."
		if key=="frost":
			copy="Select shallow ice in Survey. Place an oxygen station over a patch. The probe draws water directly from the ice, so you can leave the ice in place."
		elif not w.net.hand_mineable(key):
			var machine:String=w.works.cards[w.net.extractor_for(key)].name
			copy="This mineral has no hand samples. Open Mining kit from a survey return. Install a %s from %s."%[machine.to_lower(),w.career.ERAS[w.net.extraction_era(key)]]
		dest={"page":"reference","tab":"Field","key":"scan","title":"Scanner guide","args":{"id":0,"settings":{"scan":key}}}
	elif entry[0]=="equipment":
		copy="Keep this supply in your field pack. Open Equipment to check the quantity you carry before leaving shelter."
		if entry[1]=="health":copy="Enter a breathable room and open Health in the Pack to eat. Produce restores 35 health. Meals and rations restore full health."
		if entry[1]=="gas":copy="Use a powered oxygen station or Hearth dock to fit suit equipment. Gas cartridges for pressurising rooms do not fit an EVA tank."
		dest={"page":"inventory","tab":"Equipment","key":entry[1],"title":"Equipment"}
	elif entry[0]=="design":
		copy="Quantities are for one installation. In Build, select a missing part to open its recipe or process. Check local stock before placing."
		dest={"page":"build","tab":"Available","key":entry[1],"title":"View design"}
	elif entry[0]=="link":
		var label:String=b.Projects.LINK[entry[1]][0].to_lower()
		if entry.size()>4 and entry[4]=="hose":label="water hose"
		elif entry[1]!="power":label="tier %d "%w.work.tier+label
		copy="The first %d m of a %s needs %d × %s. Check the full route cost before placing the far end."%[entry[3],label,entry[2],item.name]
		dest={"page":"links","tab":null,"key":entry[1],"title":"View link"}
	elif entry[0]=="vehicle":
		copy="The quantity shown is for one vehicle. Supply the cargo origin when you start a service or add a vehicle. New rail lines also need track."
		dest={"page":"dispatch","tab":null,"key":"","title":"Freight"}
	elif entry[0]=="shipment":
		quote=w.career.handover(w)
		copy="Move within 13 m of Hearth or a construction depot to hand over goods. The desk checks your pack and nearby storage. Partial deliveries count."
		if quote.near:copy="Review the shipment in Orders or Programme. The receipt draws from your pack, parked rovers and depots within 22 m of the handover desk."
		if not quote.due.has(key):copy="You have delivered the full amount of this part. Check Programme for other supplies or unfinished objectives."
		dest={"page":"orders","tab":"Shipment","key":"plan/"+key,"title":"View shipment"}
	elif entry[0]=="manifest":
		copy="This quantity covers one flight. Check the pad manifest for other requirements and the amount already loaded."
		dest={"page":"port","tab":"Operations","key":"","title":"Spaceport"}
	else:
		var rule:Dictionary=w.net.recipes[entry[1]]
		dest=_recipe(rule)
		if step==1:copy="The amount shown is for one cycle. Open the recipe to check other inputs and anything else it makes."
		elif rule.maker=="field":copy="Craft takes ingredients from your pack. Check the amount, then confirm Fabricate. You can travel and scan while the batch runs."
		elif rule.inputs.is_empty():copy="Install the extractor on a suitable seam. The time shown is for one cycle at normal speed."
		else:copy="The drawing shows one standard cycle. Open the process for power requirements, other outputs and planning."
	if landing and step==0:
		copy="Search for a part by name, such as ‘frame’. Try ‘uses wire’ for its uses or ‘stock basalt’ to see where you have it."
		dest.title="Example recipe"
	var title:String="Material lookup" if landing else item.name
	var note:="Search by part name" if landing else "Material    /    "+("Fluid" if item.fluid else "Solid cargo")
	var details:={"step":step,"item":key,"example":picker,"entry":entry,"destination":dest}
	if not quote.is_empty():details.quote=quote
	b.row(id,title,note,copy,["Show uses","Check stock","Show source"][step],dest.title,"",b.TEXT,details)

static func quantities(w,key:String)->Dictionary:
	var stored:Dictionary=Locator.summary(w,key,0,true).get(key,{})
	var total:int=stored.get("qty",0)
	if w.net.items[key].fluid:
		return {"total":total,"locations":stored.get("places",0),"nearest":stored.get("nearest",INF)}
	var pack:int=w.pilot.cargo.get(key,0)
	var local:int=w.works.available(w.actor.position).get(key,0)-pack
	return {"pack":pack,"nearby":local,"other":total-local,"storage":total}

static func _stock(b,r:Rect2,key:String,e:Dictionary)->void:
	if not e.details.has("quantities"):e.details.quantities=quantities(b.w,key)
	var amount:Dictionary=e.details.quantities
	var labels:Array
	var title:String
	if amount.has("total"):
		var close:String=b.distance_text(amount.nearest) if amount.locations else "None"
		labels=[["sites","All sites",str(amount.total)],["locator","Stock locations",str(amount.locations)],["pin","Nearest",close]]
		title="Fluid storage"
	else:
		labels=[["pack","In your pack",str(amount.pack)],["depot","Local depot or rover",str(amount.nearby)],["inventory","Other storage",str(amount.other)]]
		title="%d in storage"%amount.storage
	A.item(b,key,A.at(r,.201,.427),minf(r.size.x*.369,r.size.y*.75))
	A.caption(b,A.at(r,.201,.877),title,r.size.x*.393,D.NOTE)
	var left:=A.at(r,.459,.128)
	var span:=r.size.x*.527
	var high:=r.size.y*.248
	for i in labels.size():
		var line:Array=labels[i]
		var p:=left+Vector2.DOWN*high*i
		if i:D.rule(b,p,span)
		p.y+=high*.5
		if line[0]=="depot":A.machine(b,"depot",p+Vector2.RIGHT*29.,minf(high,66.))
		else:A.symbol(b,line[0],p+Vector2.RIGHT*29.,42.,D.NOTE)
		var count:=minf(span*.29,b.measure(line[2],30,D.TITLE)+21.)
		D.fit(b,p+Vector2.RIGHT*74.,line[1],24,span-76.-count,D.INK,b.strong)
		D.fit(b,p+Vector2.RIGHT*span,line[2],30,count,D.RED,D.TITLE,1.)

static func _inputs(b,r:Rect2,recipe:Dictionary,title:String)->void:
	var p:=r.position+Vector2(27.,34.)
	if recipe.maker=="field":A.symbol(b,"craft",p,46.,D.NOTE)
	else:A.machine(b,recipe.maker,p,63.)
	D.fit(b,p+Vector2.RIGHT*47.,title,29,r.size.x-77.,D.INK,D.TITLE)
	var y:=r.position.y+77.
	if recipe.inputs.size()==1:
		var part:String=recipe.inputs.keys()[0]
		D.rule(b,Vector2(r.position.x,y),r.size.x)
		var mid:=Vector2(r.get_center().x,(y+A.at(r,0,.79).y)*.5)
		A.item(b,part,mid,minf(r.size.x*.614,r.size.y*.79-77.))
		A.caption(b,A.at(r,.5,.879),"%s   × %d"%[b.w.item(part),recipe.inputs[part]],r.size.x)
		return
	var h:float=(r.size.y-77.)/recipe.inputs.size()
	for part in recipe.inputs:
		D.rule(b,Vector2(r.position.x,y),r.size.x)
		A.part_line(b,Rect2(r.position.x,y,r.size.x,h),part,recipe.inputs[part])
		y+=h

static func _source(b,r:Rect2,key:String,entry:Array)->void:
	var left:=r.grow_individual(0,0,-r.size.x*.517,0)
	var result:=A.at(r,.79,.416)
	var caption:=""
	if entry[0]=="landing":
		A.symbol(b,"inventory",A.at(left,.5,.42),r.size.y*.415,D.NOTE)
		A.caption(b,A.at(left,.5,.884),"Landing kit",left.size.x)
		caption="5 per landing"
	elif entry[0]=="scan":
		var p:=A.at(left,.331,.75)
		var h:=r.size.y*.637
		D.rule(b,Vector2(left.position.x,p.y),left.size.x,D.NOTE,3.)
		A.Ground.suit_figure(b,p,h,true)
		A.symbol(b,"scanner",A.at(left,.773,.361),r.size.y*.229,D.GREEN)
		A.caption(b,A.at(left,.5,.884),"Material scanner",left.size.x)
		caption="Survey return"
	else:
		var recipe:Dictionary=b.w.net.recipes[entry[1]]
		var count:int=recipe.outputs[key]
		var maker:String=recipe.maker
		var title:String="Field fabricator" if maker=="field" else b.w.works.cards[maker].name
		if recipe.inputs:_inputs(b,left,recipe,title)
		else:
			A.machine(b,maker,A.at(left,.5,.398),minf(left.size.x*.932,left.size.y*.773))
			A.caption(b,A.at(left,.5,.878),title,left.size.x)
		var duration:float=recipe.seconds
		if maker=="field" and b.w.career.has("processing"):duration*=.5
		caption="%d per %.1f s"%[count,duration]
	A.arrow(b,A.at(r,.517,.446),A.at(r,.604,.446),D.GREEN,4.)
	A.item(b,key,result,minf(r.size.x*.349,r.size.y*.724))
	A.caption(b,A.at(r,.79,.879),caption,r.size.x*.373,D.GREEN,30)

static func _shipment(b,r:Rect2,key:String,quote:Dictionary)->void:
	var need:int=b.w.career.demand()[key]
	var due:int=quote.due.get(key,0)
	var sent:=need-due
	var ready:int=quote.giving.get(key,0)
	var label:="Hearth or a depot"
	if quote.id:
		A.item(b,key,A.at(r,.078,.44),r.size.x*.162)
		A.arrow(b,A.at(r,.178,.44),A.at(r,.236,.44),D.GREEN if quote.near else D.NOTE,3.5,not quote.near)
		A.machine(b,quote.site.kind,A.at(r,.367,.44),minf(r.size.x*.247,r.size.y*.687))
		label=b.w.works.site_name(quote.id)+"    /    "+b.distance_text(quote.distance)
	else:
		A.machine(b,"hearth",A.at(r,.12,.44),r.size.x*.235)
		A.machine(b,"depot",A.at(r,.367,.44),r.size.x*.235)
	A.caption(b,A.at(r,.242,.855),label,r.size.x*.485,D.INK)
	var x:=A.at(r,.53,0).x
	var width:=r.size.x*.456
	var title:=Vector2(x,A.at(r,0,.133).y)
	A.symbol(b,"orders",title+Vector2.RIGHT*22.,42.)
	D.fit(b,title+Vector2.RIGHT*59.,"Current shipment",29,width-62.,D.INK,D.TITLE)
	var gauge:=Vector2(x,A.at(r,0,.25).y)
	var unit:=width/need
	D.rule(b,gauge,width,D.FAINT,17.)
	if sent:D.rule(b,gauge,unit*sent,D.GREEN,17.)
	if ready:D.rule(b,gauge+Vector2.RIGHT*sent*unit,unit*ready,D.ORANGE,17.)
	for i in range(1,need):D.rule(b,gauge+Vector2.RIGHT*(unit*i-1.),2.,D.PAPER,17.)
	var lines:=[["Delivered","%d / %d"%[sent,need],D.GREEN],["Ready here",str(ready),D.INK],["Short here",str(due-ready),D.RED if due>ready else D.INK]]
	if not quote.near:
		lines[1]=["In your pack",str(quote.available.get(key,0)),D.INK]
		lines[2]=["Still due",str(due),D.RED if due else D.INK]
	for i in lines.size():
		var p:=Vector2(x,A.at(r,0,.437+.211*i).y)
		if i:D.rule(b,p-Vector2.DOWN*r.size.y*.104,width)
		D.fit(b,p,lines[i][0],24,width*.62,D.NOTE,b.strong)
		D.fit(b,p+Vector2.RIGHT*width,lines[i][1],31,width*.369,lines[i][2],D.TITLE,1.)

static func _use(b,r:Rect2,key:String,entry:Array)->void:
	var point:=A.at(r,.745,.431)
	var size:=minf(r.size.x*.396,r.size.y*.742)
	var count:=1
	var label:=""
	match entry[0]:
		"store":
			label=b.w.works.cards[entry[1]].name
			A.machine(b,entry[1],point,size)
		"link":
			A.Route.diagram(b,r,entry[1],0,"")
			return
		"vehicle":
			count=b.w.freight.transit.VEHICLE[entry[1]][key]
			label=b.w.freight.transit.CLASS[entry[1]]
			Routes.vehicle(b,VEHICLES[entry[1]],point,size)
		"manifest":
			count=b.w.port.PARTS[key]
			label=b.w.works.cards.pad.name
			A.machine(b,"pad",point,size)
		"design":
			count=b.w.works.cards[entry[1]].cost[key]
			label=b.w.works.cards[entry[1]].name
			A.machine(b,entry[1],point,size)
		"recipe":
			var recipe:Dictionary=b.w.net.recipes[entry[1]]
			count=recipe.inputs[key]
			var output:String=recipe.outputs.keys()[0]
			label=b.w.item(output)
			A.item(b,output,point,size)
		"equipment":
			A.Ground.suit_figure(b,A.at(r,.74,.779),r.size.y*.714)
			label="Suit equipment"
	A.item(b,key,A.at(r,.199,.431),size*.876)
	A.arrow(b,A.at(r,.389,.431),A.at(r,.509,.431),D.GREEN,4.)
	if entry[0]=="store":A.caption(b,A.at(r,.199,.88),"Keep in storage",r.size.x*.348,D.NOTE)
	else:A.caption(b,A.at(r,.199,.88),"× %d"%count,r.size.x*.348,D.RED,32)
	A.caption(b,A.at(r,.745,.88),label,r.size.x*.482)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var key:String=e.details.item
	var entry:Array=e.details.entry
	if not entry:_stock(b,r,key,e)
	elif e.details.step==0:_source(b,r,key,entry)
	elif e.details.has("quote"):_shipment(b,r,key,e.details.quote)
	else:_use(b,r,key,entry)
