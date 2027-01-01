extends RefCounted
const Workshop:=preload("res://scripts/frontier/ui/build_desk.gd")
const CraftBench:=preload("res://scripts/frontier/ui/craft_bench.gd")
const PressFaceScript:=preload("res://scripts/frontier/ui/press_face.gd")
var press_face
## The house instrument, tool index, category rail and launcher. Transaction
## details are in desk_cards.gd. Both layers read the actual menu rows.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Cargo:=preload("res://scripts/frontier/ui/cargo_sheet.gd")
const Cards:=preload("res://scripts/frontier/ui/desk_cards.gd")
const Relay:=preload("res://scripts/frontier/ui/relay_sheet.gd")
const FieldIndex:=preload("res://scripts/frontier/ui/desk_index.gd")
const Map:=preload("res://scripts/frontier/ui/desk_map.gd")
const PAGE_MARK:={
	"method_review":"plan",
	"district":"crew","jurisdiction":"crew","life":"oxygen","industry_panel":"production",
	"seam":"seam",
	"capacity":"belt",
	"retrofit":"pressure","reline":"pressure",
	"rules":"power",
	"station":"production","plan":"plan","configure":"production","cargo":"inventory",
	"vehicle":"vehicles","template":"blueprints","shipment":"orders","control":"settings",
	"intake":"limits","drain":"pipe","inputs":"inputs","sources":"locator","selection":"build",
	"first_recipe":"config","hotbar":"favourites","haul":"haul","transfer":"swap","loads":"grid",
}
const ROW_MARK:={
	"life":"oxygen","water":"pipe","valve":"pipe","meter":"power","home":"home","couple":"oxygen",
	"reclaim":"oxygen",
	"retrofit":"pressure","reline":"pressure","sleeve":"pressure","seam":"pin","estimate":"plan",
	"rules":"power",
	"toggle":"switch","on":"switch","switch":"switch","connect":"links","forecast":"grid",
	"limits":"limits","remove":"dismantle","mark":"pin","priority":"importance","hand":"deposit",
	"load":"deposit","cargo":"inventory","bill":"plan","price":"plan","trip":"packing","gas":"gas","thrust":"jet",
	"hull":"pressure","air":"oxygen","supply":"deposit","supply_next":"forward","make_room":"withdraw",
	"charge":"battery","cell":"battery","dock":"power","carrier":"haul","upgrade":"service",
	"handover":"deposit","clear":"cancel","confirm":"check","undo":"back","pressure":"pressure",
	"clinic":"clinic","kit":"pack","controls":"settings","objective":"orders","return":"back",
	"recent":"recent","rename":"rename","shield":"pressure","stamp":"blueprints","template":"blueprints",
	"quick":"favourites","slot":"favourites","crew":"crew","inventory":"pack","pause":"pause",
	"first_recipe":"config","first_runs":"batch","heat":"temperature","line":"links",
}
const LINK_MARK:={"power":"power","belt":"belt","pipe":"pipe","lift":"lift"}
var map:Map

func setup(b)->void:
	map=Map.new()
	map.setup(b)
	press_face=PressFaceScript.new()

func draw(b)->void:
	if b.page!="desk" or b.lettering.active:map.hide()
	if b.page=="reference":
		b.Manual.draw(b)
		return
	if Workshop.draw(b):return
	if b.page=="craft":
		CraftBench.draw(b)
		return
	if b.page=="station" and b.tab==0 and press_face.applies(b.w,b.subject()):
		press_face.draw(b)
		return
	if b.page=="grid":
		b.powerinst.draw(b)
		return
	if b.page=="desk":
		FieldIndex.draw(b,map)
		return
	if b.manifest.active(b) or b.page in ["equipment","inventory"]:
		Cargo.draw(b)
		return
	if b.page=="research":
		Cards.Research.draw(b)
		return
	var ratio:=.4 if b.page in ["craft","inventory","plan","configure","dispatch"] else .376
	var sheets:=F.leaves(b,ratio)
	var left:=sheets[0]
	var r:=sheets[1]
	var label:String=b.title
	if b.page=="catalog" and b.context.has("ingredient"):
		label="Uses for "+b.w.item(b.context.ingredient)
	var frame:=F.heading(b,left,PAGE_MARK.get(b.page,b.page),label)
	if b.page=="craft":
		b.manifest.mass(b,Rect2(frame.position,Vector2(frame.size.x,77.)))
		frame=frame.grow_individual(0,-78.,0,0)
	var remaining:=F.index(b,frame,_picture,86. if b.page in ["catalog","configure","plan","craft","port"] else 81.)
	if b.page=="port" and b.context.get("turnaround",false) and b.current().get("id","")!="back":
		Cards.Programme.Service.clock(b,remaining)
	if b.page=="dispatch" and b.rows and remaining.size.y>89.:
		Cards.Freight.alignment(b,remaining.grow_individual(0,-15.,0,0))
	if b.amount_edit:F.keys(b,left,[["0–9","Quantity"],["Enter","Set"],["Esc","Cancel"]])
	else:F.footer(b,left)
	if b.rows.is_empty():
		var filtering:bool=b.query!=""
		D.heading(b,r,b.title,"No matches" if filtering else "Nothing here yet")
		var hint:="Try a shorter name or clear the search." if filtering else "Choose another category." if b.tabs.size()>1 else "Return to the field desk."
		D.note(b,r.grow_individual(0,-151.,0,0),hint)
		return
	if b.page=="station" and b.current().id=="cargo" and Cargo.Holds.owns(b.w.net.machines.get(b.subject(),{})):
		Cargo._cells(b,Cards.Bench.controls(b,r,b.current()),{})
	elif b.page in ["district","jurisdiction"]:b.DistrictPanel.draw(b,r,b.current())
	elif b.page=="life":b.LifePanel.draw(b,r,b.current())
	else:b._card(r,b.current())

func _picture(b,id:String)->Array:
	var page:String=b.page
	var w:Node=b.w
	if page=="method_review":
		if id=="auto":return ["mark","plan"]
		var machine:String=w.net.recipes.get(id,{}).get("maker","")
		return ["design",machine] if machine in w.works.cards else ["mark","craft"]
	var path:=id.get_slice("/",0)
	var tail:=id.get_slice("/",1)
	if page=="legacy":
		if path in ["beam","paid"] and tail in w.net.items:return ["item",tail]
		if id=="project":return ["design",["hearth","station","mast"][b.tab]]
		if path=="field":return ["mark","star"]
	if page=="seam":
		if id=="install":return ["design",w.net.extractor_for(b.context.item)]
		if path=="kit":return ["mark",{"portable":"battery","mine":"sun","gallery":"seam","grid":"power"}.get(tail,"packing")]
		return ["mark","scanner" if id=="pulse" else "locator"]
	if page=="haul" and id in w.net.items:return ["item",id]
	if page=="sources":
		if id=="carried":return ["mark","pack"]
		var uid:=int(tail) if path=="making" else int(id)
		if uid in w.caches:return ["mark","inventory"]
		if uid in w.works.sites:return ["design",w.works.sites[uid].kind]
		if uid and uid==w.freight.vehicle:return ["design","kestrel"]
		return ["item",b.context.item]
	if page in ["trace","inputs"] and id in w.net.items:return ["item",id]
	if page=="orders" and b.tab==0:
		for entry in b.rows:
			if entry.id==id and entry.readout in ["OPEN","DONE","OPTIONAL"]:
				return Cards.Programme.ObjectivePlates.icon(w,entry)
	if page=="orders" and b.tab in [2,3] and id.is_valid_int() and int(id)>=0 and int(id)<10:return Cards.Programme.icon(int(id))
	if page=="orders" and b.tab==4 and id in w.works.SUITES:return ["design",w.works.SUITES[id].parts[1]]
	if page=="plan" and b.tab==3:return ["design",id] if id in w.works.cards else ["mark","craft"]
	if page=="vehicle":
		var symbol:String={"board":"vehicles","jacks":"lift","jack_cycle":"lift","keel":"tools",
			"record":"stop" if w.freight.recording else "trace","resume":"play","follow":"pin"}.get(id,"")
		if symbol!="":return ["mark",symbol]
	if page=="dispatch":
		var illustration:=Cards.Freight.picture(b,id)
		if illustration:return illustration
	if page=="port":
		if id.begins_with("service_trial/"):return ["mark",["repeat","pin","crew"][int(id.get_slice("/",1))]]
		if b.context.get("checklist",false):
			for row in b.rows:
				if row.id==id:return ["mark","checkmark" if row.details.go else "warning"]
		if id.begins_with("stock_"):return ["item",id.trim_prefix("stock_")]
		if id.begins_with("replay_"):
			var flight:=int(id.get_slice("_",1))
			return Cards.Programme.icon(7 if flight<3 else 8 if flight==3 else 9)
		return ["mark",{"select":"pin","launch":"port","auto":"repeat","load":"deposit","crew":"crew","facility":"service"}.get(id,"play" if id.begins_with("replay_") else "port")]
	if page=="build" and id in w.works.cards:return ["design",id]
	if page=="rules" and path=="floor":return ["mark","power" if tail=="0" else "sun" if tail=="100" else "battery"]
	if page=="capacity" and path=="grade":
		return ["mark","lock" if (int(tail)-1)*2>w.era() else "speed"]
	if path=="design" and tail in w.works.cards:return ["design",tail]
	if path in ["chain","stack","item","part","scan","need","ore","cost","stock","plan"] and tail in w.net.items:return ["item",tail]
	if (page in ["configure","catalog","craft","first_recipe"] or (page=="plan" and b.tab==2)) and id in w.net.recipes:return ["item",S.product(w,id)]
	if page=="configure" and path=="job":
		var offset:int=w.net.order_index(b.subject(),int(tail))
		if offset>=0:return ["item",S.product(w,w.net.machines[b.subject()].jobs[offset].recipe)]
	if page in ["sites","grid","loads"] and id.is_valid_int() and int(id) in w.works.sites:return ["design",w.works.sites[int(id)].kind]
	if page in ["filter","locator","limits","inventory","plan"] and id in w.net.items:return ["item",id]
	if page=="links" and id in LINK_MARK:return ["mark",id]
	if path in ROW_MARK:return ["mark",ROW_MARK[path]]
	if path in S.Marks.IDS:return ["mark",path]
	if page=="reference":return ["mark","reference"]
	if page=="shift":return ["mark","shift"]
	return []

func card(b,r:Rect2,e:Dictionary)->void:
	if b.page=="legacy":
		b.LegacyBoard.draw(b,Cards.Bench.controls(b,r,e),e)
		return
	if e.details.has("relay"):
		Relay.draw(b,Cards.Bench.controls(b,r,e),e)
		return
	Cards.draw(b,r,e)
