extends RefCounted
## A second corner opens a priced drawing. The cutter, jacks and shell
## studies are separate choices and cannot place or modify each other.
const Pads:=preload("res://scripts/frontier/sim/pad_survey.gd")
const Hall:=preload("res://scripts/frontier/sim/hall_plans.gd")
const MODES:=["line","rectangle","perimeter"]
const LABELS:={"line":"Row","rectangle":"Filled area","perimeter":"Perimeter"}
const PAGES:={"pattern":"Dimensions and cost","supports":"Footing survey","grade":"Cut and fill","air":"Air and pressure"}

static func pattern(b)->void:
	var w:Node=b.w
	var kit=w.work
	var cells:Vector3i=w.hab.cell_count(kit.anchor,kit.far_corner,kit.style)
	var c:={"mode":"pattern","anchor":kit.anchor.duplicate(),"count":cells,"style":kit.style,"remote":kit.remote,"links":[]}
	_price(w,c)
	b.open("outlines",c)

static func _price(w:Node,c:Dictionary)->void:
	var end:Vector3=c.anchor.pos+Vector3(c.count)*w.hab.cell_span(c.anchor)
	c.count=w.hab.cell_count(c.anchor,end,c.style)
	c.parts=w.hab.cell_range(c.anchor,end,c.style)
	var q:Dictionary=w.works.proposal(c.parts,c.remote)
	c.cost=q.cost
	c.problem=q.error
	c.receipt=q.get("receipt",{})
	c.missing=c.receipt.get("missing",{})
	c.points=[]
	if c.problem.begins_with("Needs support"):
		for part in c.parts:
			if w.hab.shape(part)=="floor" and not w.hab.rooted(part):c.points.append(part.pos)

static func adjust(b,delta:int)->void:
	var c:Dictionary=b.context
	var key:String=b.current().id
	if key=="shape":
		c.style=MODES[posmod(MODES.find(c.style)+delta,3)]
	elif key in ["x","z"]:
		var axis:=0 if key=="x" else 2
		var n:int=c.count[axis]
		var count:=clampi(absi(n)+delta,0,31)
		c.count[axis]=count*(-1 if n<0 else 1)
		if c.style=="line":c.count[2-axis]=0
	else:return
	_price(b.w,c)
	b.message=""
	b.rebuild()

static func study(b,mode:String,parts:Array,links:Array,remote:int)->void:
	var w:Node=b.w
	var c:={"mode":mode,"parts":parts.duplicate(true),"links":links.duplicate(true),"remote":remote,"cost":{},"missing":{},"points":[]}
	match mode:
		"supports":
			var q:=Pads.supports(w,parts,links,remote)
			c.report=q
			c.points=q.unsupported
			c.problem=q.problem
			c.cost=q.total
			c.labels={"cost":w.goods(q.cost),"total":w.goods(q.total)}
			c.missing=q.missing
		"grade":
			var q:=Pads.grade(w,parts,remote)
			c.report=q
			c.problem=q.error
		"air":
			var q:=Hall.inspect(w,parts,links)
			c.report=q
			c.points=q.openings+q.feed_at
	b.child("outlines",c)

static func populate(b)->void:
	var c:Dictionary=b.context
	var w:Node=b.w
	b.heading(w.works.cards[c.parts.front().kind].name,"Construction",[],false)
	var q:Dictionary=c.get("report",{})
	match c.mode:
		"pattern":
			b.row("install","Build %d pieces"%c.parts.size(),"Spend the parts shown","","Build")
			b.row("shape","Pattern",LABELS[c.style],"","Cycle")
			var size:Vector3=w.hab.dims(c.anchor)
			var span:Vector3=w.hab.cell_span(c.anchor)
			var wall:bool=w.hab.shape(c.anchor) in ["wall","rail"] and c.style=="line"
			for i in [0,2]:
				if wall and size[i]<size[2-i]:continue
				var n:=absi(c.count[i])
				var cells:="1 cell" if n==0 else "%d cells"%(n+1)
				b.row("x" if i==0 else "z","East–west" if i==0 else "North–south","%s    /    %.1f m"%[cells,n*span[i]+size[i]],"","Increase","Decrease")
			b.row("later","Save outline","Finish in sections when supplied","","Save")
			if w.hab.shape(c.anchor)=="floor":
				b.row("supports","Check footings","Locate unsupported plates and price jacks","","Survey")
				b.row("grade","Cut and fill","Inspect terrain changes only","","Preview")
			b.row("air","Seal analysis","Vacuum by default","","Inspect")
		"supports":
			b.row("fit","Build with jacks","%d unsupported    /    %d jacks"%[q.unsupported.size(),q.supports.size()],"","Build")
			b.row("later","Save supported layout","Store the floor and its jacks together","","Save")
			b.row("grade","Compare grading","Cut and fill instead of placing jacks","","Preview")
			b.row("return","Leave unchanged","Return to layout","","Back")
		"grade":
			b.row("cut","Grade ground only","%.1f m³ cut    /    %.1f m³ fill"%[q.cut,q.fill],"","Confirm" if c.get("arm",false) else "Review")
			b.row("return","Keep original terrain","No parts or charge spent","","Back")
		"air":
			b.row("return","Return to layout","Vacuum unless sealed and supplied","","Back")
			b.row("locate","Mark openings","%d gaps    /    %d service penetrations"%[q.openings.size(),q.ports],"","Locate")
			b.row("airbill","Life support","%.0f m³    /    %.0f air    /    %.2f kW"%[q.volume,q.air,q.load],"","Details")
			b.row("hull","Enclosure","Rated plates, walls, roofs, locks and ports","","Guide")

static func _finish(b,message:String)->void:
	var kit=b.w.work
	kit.anchor.clear()
	kit.nudge=Vector3.ZERO
	kit.locked=false
	kit._previous={}
	kit._timer=0.
	kit._cooldown=0.
	b.finish(message)

static func invoke(b,id:String,aux:=false)->void:
	var c:Dictionary=b.context
	var w:Node=b.w
	var q:Dictionary=c.get("report",{})
	if aux and not id in ["x","z"]:return
	match id:
		"return":b.back()
		"shape","x","z":adjust(b,-1 if aux else 1)
		"supports","grade","air":study(b,id,c.parts,c.links,c.remote)
		"install":
			if c.problem:b.tip(c.problem);return
			if c.missing:b.tip("Need "+w.goods(c.missing)+"    /    Save outline to build later");return
			var check:Dictionary=w.works.proposal(c.parts,c.remote)
			if check.get("receipt")!=c.receipt or check.error:
				_price(w,c)
				b.tip("Site or cost changed. Check the new estimate.")
				return
			var err:String=w.works.place(c.parts,c.remote)
			if err:b.tip(err);return
			w.work._built=w.works.history_item(-1).ids
			_finish(b,"Built %d pieces"%c.parts.size())
		"later":
			if c.problem:b.tip(c.problem);return
			b.child("outlines",{"mode":"trace","parts":q.parts if c.mode=="supports" else c.parts,"links":c.links,"remote":c.remote,"cost":c.cost,"missing":c.missing})
		"fit":
			var err:=Pads.build_supported(w,q)
			if err:b.tip(err)
			else:_finish(b,"Footings and floor installed")
		"cut":
			if q.error:b.tip(q.error);return
			if not c.get("arm",false):
				c.arm=true
				b.tip("Confirm to cut the shaded ground. Floor placement stays separate.")
				return
			var err:=Pads.apply_grade(w,q)
			if err:
				c.arm=false
				b.tip(err)
			else:
				b.back()
				if b.page=="outlines" and b.context.mode=="pattern":_price(w,b.context)
				b.tip("Ground graded    /    Review support before placing the floor")
		"locate":
			if not c.points:b.tip("No openings located");return
			w.work.outlines.mark(c.points)
			b.finish("Openings marked for 45 seconds")
		"airbill":
			var rows:=[["Room volume","%.0f m³    /    %d room%s"%[q.volume,q.rooms.size(),"" if q.rooms.size()==1 else "s"]],["First fill","%.0f air    /    %.0f seconds at rated output"%[q.air,q.seconds]],["Reserve","%.0f units   ·   %.0f additional air needed"%[q.reserve,q.gap]],["Circulation","%.2f kW continuous"%q.load],["First fill demand","%.2f kW total    /    +%.2f kW pump"%[q.peak,q.pump]],["Air plants","%d installed    /    %d room%s without a plant"%[q.plants,q.unserved,"" if q.unserved==1 else "s"]]]
			b.child("change",{"operation":"summary","name":"Life support estimate","summary":rows})
		"hull":
			b.child("change",{"operation":"summary","name":"Closing a hall","summary":[["Factory panels","Ordinary cladding leaves the hall in vacuum. Use pressure-rated floors, walls and roofs."],["Access","Use a sealed lock for EVA access. Close any open shutter."],["Service entries","Run cables, belts and pipes through rated service panels."],["Supply","Connect an air plant in each isolated room. Supply air, filling power and continuous circulation."],["Entry","The suit comes off inside a safe pressurised space."]]})

static func summary(c:Dictionary)->Array:
	var q:Dictionary=c.get("report",{})
	match c.mode:
		"grade":return ["Cut %.1f m³    /    Fill %.1f m³"%[q.cut,q.fill],"%.1f%% suit charge    /    %.1f m³ extra spoil"%[q.charge*100.,q.need],q.advice,q.error!=""]
		"supports":return ["Extra    "+bills(c,"cost"),"Full price    "+bills(c,"total"),q.advice,q.error!=""]
		"air":return ["%.0f m³   /   %.0f air   /   %.2f kW continuous"%[q.volume,q.air,q.load],"%.2f kW first fill    ·    "%q.peak+("Rated" if q.rated else "Rated panels required"),q.advice,not q.rated or not q.sealed]
	return []

static func bills(c:Dictionary,key:String)->String:
	return c.get("labels",{}).get(key,"—")
