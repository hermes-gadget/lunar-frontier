extends "res://scripts/frontier/ui/ledger.gd"
## Pages are projections of world state. They hold identifiers only so that a
## dismantled building or a depleted container cannot keep a stale inventory.
const DistrictPanel:=preload("res://scripts/frontier/ui/district_panel.gd")
const LifePanel:=preload("res://scripts/frontier/ui/life_panel.gd")
const MethodReview:=preload("res://scripts/frontier/ui/method_review.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Links:=preload("res://scripts/frontier/ui/inspection_links.gd")
const CrewSupport:=preload("res://scripts/frontier/ui/crew_support.gd")
const FreightGoal:=preload("res://scripts/frontier/ui/freight_goal.gd")
const Objectives:=preload("res://scripts/frontier/ui/objectives.gd")
const Makers:=preload("res://scripts/frontier/ui/plant_pages.gd")
const Projects:=preload("res://scripts/frontier/ui/design_pages.gd")
const Blueprint:=preload("res://scripts/frontier/ui/blueprint.gd")
const SupplyPages:=preload("res://scripts/frontier/ui/stores.gd")
const Packing:=preload("res://scripts/frontier/ui/packing.gd")
const Shifts:=preload("res://scripts/frontier/ui/shift_clock.gd")
const Seam:=preload("res://scripts/frontier/ui/seam_sheet.gd")
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
var haul:=preload("res://scripts/frontier/ui/haul.gd").new()
const Spaceway:=preload("res://scripts/frontier/orbit/desk.gd")
const FieldLog:=preload("res://scripts/frontier/ui/expedition_sheet.gd")
const LegacyBoard:=preload("res://scripts/frontier/legacy/board.gd")
const DESK:={
	# Keep the two columns in navigation order. A tracked list goes first.
	"orders":["Programme","Orders and milestones","See the present bottleneck, outstanding programme stock and the next technologies. Earlier achievements count automatically."],
	"inventory":["Pack","Inventory and equipment","Transfer, split and cache cargo. Check your suit, health, rations and flight pack."],
	"craft":["Craft","Make parts by hand","The portable fabricator works while you walk. It draws from your pack and returns finished parts to you."],
	"locator":["Stock finder","Find stored materials","Search stored cargo by material. Mark a machine, field case, depot or parked vehicle. Collect what you need on site."],
	"orbit":["Shuttle service","Moon to orbit","Manufacture Oriole and Cairn. Launch the core and supply it from powered lunar holds."],
	"expedition":["Expeditions","Survey archive and field equipment","Find the missing teams, prepare a traverse or inspect Wayfarer."],
	"packing":["Packing list","Prepare an expedition","Combine buildings and supplies. Check the weight, plan shared ingredients, then load your pack or a parked rover."],
	"atlas":["Polar atlas","Terrain and scanner results","View recent scanner returns and leave a pin on your visor."],
	"research":["Research","Upgrades and discoveries","Use the field bench inside Hearth and fit a lab to your home to unlock alternate processing methods."],
	"shift":["Shift clock","Wait for the next event","Stop time compression at a forecast hazard or low reserve. When you are inside a powered room, your suit recharges."],
	"reference":["Field manual","Illustrated field notes","Look up a material, a control or a fault. Step through a drawing and jump to the matching instrument."],
	"build":["Construction","Structures and machines","Choose a design and aim at the terrain. Turn the projection, then lock it for precise adjustment. All materials stay local."],
	"earth":["Excavation","Grade, cut and fill","Select a tool here or hold Field kit and choose Excavate. Adjust the width and slope in Tool options. The suit cutter consumes battery charge."],
	"blueprints":["Design library","Save and reuse layouts","Select installed pieces to save an arrangement of machines, structures and internal connections. Place another copy with local supplies."],
	"links":["Networks","Power, belts and pipes","Connect the output terminal first. Add route points over rough terrain. A link carries only what its destination accepts."],
	"catalog":["Process index","Recipes and production rates","Inspect rates, power and the machines required for each process. The planner suggests a bill using local stock."],
	"grid":["Power forecast","Loads and reserves","Review each electrical island, stored energy, the next solar event and predicted generation."],
	"sites":["Settlements","Outposts and relays","Visit a powered mast before using it from home. Remote construction requires research and a stocked local depot."],
	"dispatch":["Freight","Terns, trains and hoppers","Drive a route with Kestrel and record the trail. Assign a Tern service or lay an electrified line between bulk stations."],
	"port":["Spaceport","Tankers and departures","Bring a permanent launch apron online. Replenish the local tanks and dispatch repeated service flights."],
	"legacy":["Continuing works","Town, railway and sky survey","Build an underground town, run regional trains, operate Long Night Array and fulfil orbital tenders."],
}
const Delivery:=preload("res://scripts/frontier/ui/dispatch_review.gd")
const WorkOrder:=preload("res://scripts/frontier/ui/work_order.gd")
const Manual:=preload("res://scripts/frontier/ui/manual/field_manual.gd")
var maker:=Makers.new()
var projects:=Projects.new()
var science:=preload("res://scripts/frontier/ui/science.gd").new()
var stores:=SupplyPages.new()
var power:=preload("res://scripts/frontier/ui/power_chart.gd").new()
const Showroom:=preload("res://scripts/frontier/ui/showroom.gd")
var showroom:Showroom
const ProgrammeView:=preload("res://scripts/frontier/ui/programme_view.gd")
const PressFace:=preload("res://scripts/frontier/ui/press_face.gd")
const LoadControl:=preload("res://scripts/frontier/ui/load_control.gd")
var powerinst=preload("res://scripts/frontier/ui/power_instrument.gd").new()
var _angle:=0.
var _selected_design:=""
var _settled:=0.
var _order_tabs:={}
var detail_focus:=-1

func _process(dt:float)->void:
	super._process(dt)
	if DisplayServer.get_name()=="headless":return
	var design:String=current().get("id","") if page=="build" and visible else ""
	if visible and page=="tools" and tab==0 and current().get("id","")=="paint" and w.work.tool=="place":
		design=w.work.kind
	if not w.works.cards.has(design):design=""
	if design!=_selected_design:
		_selected_design=design
		_settled=0.
		_angle=0.
	if design=="":
		if showroom and showroom.design!="":showroom.present(w,"",0)
		return
	_settled+=dt
	if _settled<.055:return
	if not showroom:
		showroom=Showroom.new()
		add_child(showroom)
	showroom.present(w,design,w.work.paint)

func thumbnail(key:String)->Texture2D:
	if not showroom or showroom.design!=key or not showroom.display:return null
	return showroom.get_texture()

func rotate_model(direction:int)->void:
	if not showroom:return
	_angle+=direction*PI*.25
	showroom.view(_angle)

func projection_plan()->bool:
	return page=="tools" and tab==0 and w.work.tool in ["place","stamp"]

func design_plan()->void:
	var key:String=current().get("id","")
	if page=="build" and key in w.works.cards:child("plan",{"design":key,"n":1})
	elif page=="blueprints" and key.is_valid_int():child("plan",{"template":int(key),"n":1})
	elif projection_plan():
		var kit=w.work
		if kit.tool=="stamp":child("plan",{"template":kit.plan_index,"n":1})
		else:child("plan",{"design":kit.kind,"n":maxi(1,kit._active.size()) if not kit.anchor.is_empty() else 1})

func accept(id:String="",point:=Vector2.ZERO)->void:
	if page=="plan" and id.begins_with("bill_find/"):
		var item:=id.trim_prefix("bill_find/")
		if current().get("id")=="bill":
			var data:Dictionary=current().details
			if item in data.offers:Locator.find(self,item,data.plan.missing[item],"plan")
			elif item in data.pickups:child("sources",{"item":item,"exclude":0})
		return
	if page=="plan" and id.begins_with("bill_era/"):
		var item:=id.trim_prefix("bill_era/")
		var gate:=Locator.survey_gate(w,item)
		if gate>=0 and current().get("id")=="bill" and current().details.plan.missing.get(item,0)>0 and item not in current().details.offers:
			Seam.unlock(self,gate)
		return
	if page=="plan" and id.begins_with("bill_scan/"):
		var item:=id.trim_prefix("bill_scan/")
		if current().get("id")=="bill" and current().details.plan.missing.get(item,0)>0 and not current().details.offers.has(item):
			maker.scan_bill(self,item)
		return
	if page=="outlines" and id.begins_with("cell/"):
		SitePlans.cell(self,id.substr(5).to_int())
		return
	if page=="build" and id=="" and context.has("cost_item"):id="cost/"+str(context.cost_item)
	if page=="handover":
		if id.begins_with("less/") or id.begins_with("more/"):
			Delivery.adjust(self,id.substr(5),-1 if id.begins_with("less/") else 1)
			return
		if id.begins_with("row/"):
			if id.substr(4)==current().id and not id.begins_with("row/units/"):Delivery.run(self,current().id)
			return
	if WorkOrder.active(self) and id.begins_with("diagram/"):
		WorkOrder.invoke(self,"line/"+id.get_slice("/",1))
		return
	if page=="craft" and id.begins_with("ingredient/"):
		stores.ingredient(self,id)
		return
	if page=="orders" and id.begins_with("oc/"):
		if id=="oc/index":
			detail_focus=-1
			context.oc_leaf="index"
			effect()
			return
		if id=="oc/detail":
			context.oc_leaf="detail"
			context.oc_page=0
			effect()
			return
		if id.begins_with("oc/row/"):
			var key:String=id.substr(7)
			for i in rows.size():
				if str(rows[i].id)==key:choose(i);break
			context.oc_leaf="detail"
			context.oc_page=0
			effect()
			return
		if id.begins_with("oc/page/"):
			var d:int=int(id.get_slice("/",2))
			context.oc_page=maxi(0,int(context.get("oc_page",0))+(1 if d>0 else -1))
			effect()
			return
		if id.begins_with("oc/ipage/"):
			if context.get("oc_leaf")=="index":page_button(1 if id=="oc/ipage/1" else -1)
			return
	if page=="grid" and (id=="" or id.begins_with("p/")):
		if id!="":_power_accept(id,point)
		elif powerinst._focus_id!="":_power_accept(powerinst._focus_id,Vector2.ZERO)
		return
	if _compact_orders() and id=="" and context.get("oc_leaf")=="index":
		context.oc_leaf="detail"
		context.oc_page=0
		effect()
		return
	if page=="orders" and tab==2 and (id.begins_with("unlocked/") or (id=="" and detail_focus>=0)):
		_inspect_unlock(id)
		return
	if page=="orders" and id=="" and detail_focus>=0:
		var e0:Dictionary=current()
		if not e0.is_empty():
			var stops:Array=ProgrammeView.next_stops(self,e0)
			if detail_focus<stops.size():
				var sid:String=str(stops[detail_focus])
				if sid=="next/primary":_next_route("primary")
				elif sid=="next/aux":accept("aux")
				elif sid=="next/compare":_next_route("compare")
				elif sid=="next/plate":
					detail_focus=-1
					effect()
				elif sid.begins_with("next/"):_next_route(sid.substr(5))
		return
	# The selected row already has a primary action. Only Right enters
	# the extra controls. Confirm must reach Ledger even on legacy rows.
	if page=="orders" and id.begins_with("compare/"):
		_next_route("compare")
		return
	if _face_page():
		if id=="":
			_face_confirm()
			return
		if id.begins_with("face/zone/"):
			var z:=clampi(int(id.get_slice("/",2)),0,3)
			context.face_zone=z
			context.face_focus=z
			context.face_page=0
			effect()
			return
		if id=="face/page/prev":
			context.face_page=maxi(0,int(context.get("face_page",0))-1)
			effect()
			return
		if id=="face/page/next":
			context.face_page=int(context.get("face_page",0))+1
			effect()
			return
		if id.begins_with("face/act/"):
			_face_action(id.get_slice("/",2))
			return
		if id=="face/recipes":
			child("configure",{"id":subject()})
			return
		if id=="face/pager/tools":
			context.face_focus=9
			effect()
			return
		if id.begins_with("face/tool/"):
			var tname:=id.get_slice("/",2)
			if tname=="pin":invoke("pin",false)
			elif tname=="haul":invoke("haul",false)
			elif tname=="meter" and subject() in w.net.machines:child("industry_panel",{"id":subject()})
			return
	if page=="reference" and id.begins_with("figure/"):
		Manual.jump(self,id)
		return
	if page=="build" and id.begins_with("cost/"):
		var part:=id.trim_prefix("cost/")
		var data:Dictionary=current().get("details",{})
		if not data.get("bill",{}).has(part):return
		if data.get("missing",{}).has(part) and data.get("offers",{}).has(part):
			Locator.find(self,part,data.missing[part],"build")
		else:projects.open_part(self,part)
		return
	if page=="orders" and id.begins_with("figure/lock/"):
		if tab==0 and current().get("id")=="goal/lock":
			Manual.article(self,"lock",clampi(int(id.get_slice("/",2)),0,2))
		return
	if page=="port" and context.get("checklist",false) and id.begins_with("inspection/"):
		for i in rows.size():
			if rows[i].id==id.trim_prefix("inspection/"):
				choose(i)
				_reveal()
				break
		return
	if page=="orders" and id.begins_with("era/") and not w.sandbox:
		var era:=int(id.get_slice("/",1))
		if era>=0 and era<Career.ERAS.size():
			change_tab(2-tab)
			choose(era)
			_reveal()
		return
	if id.begins_with("tool/"):
		if _drawn_id==current().get("id",""):projects.option(self,id)
		else:tip("Choose the control again.")
		return
	if id=="review_path":
		if _drawn_id==current().get("id",""):Links.go(self)
		else:tip("Selection changed. Check the item first.")
		return
	if id=="design_plan":
		design_plan()
		return
	if page=="orders" and id.begins_with("next/"):
		_next_route(id.substr(5))
		return
	if id=="turn_left" or id=="turn_right":
		rotate_model(1 if id=="turn_right" else -1)
		return
	super.accept(id,point)

func _power_accept(id:String,point:Vector2)->void:
	if id=="p/change":
		child("loads",{"id":powerinst._anchor,"table":"grids"})
	elif id=="p/terminals":
		child("loads",{"id":powerinst._anchor,"table":"terminals"})
	elif id=="p/table":
		child("loads",{"id":powerinst._anchor,"table":"timeline"})
	elif id=="p/clock":
		var panel:int=powerinst.clock_array(w,powerinst._record(self).get("bus",{}))
		if not panel:
			tip("No active solar array on this grid")
			return
		child("shift",{"array":panel})
		for i in rows.size():
			if rows[i].id=="sunrise":
				choose(i)
				break
	elif id=="back":
		back()
	elif id=="p/prev":
		powerinst._cursor=maxi(0,powerinst._cursor-1)
	elif id=="p/next":
		powerinst._cursor+=1
	elif id=="p/plot":
		powerinst.set_cursor_at(point-instrument_origin)
	elif id.begins_with("p/sw/"):
		powerinst._switch=clampi(int(id.get_slice("/",2)),0,1)
	elif id.begins_with("p/cluster/"):
		var ckey:String=id.substr(10)
		var bn0:Dictionary=powerinst._record(self).get("bus",{})
		var grp:Dictionary=powerinst._clusters(w,bn0).get(ckey,{}) if not bn0.is_empty() else {}
		powerinst._sel_cluster="" if grp.get("ids",[]).size()==1 else ckey
		powerinst._sel=int(grp.get("ids",[0])[0]) if grp.get("ids",[]).size()==1 else 0
		if not bn0.is_empty():powerinst.activate_key(w,bn0,ckey)
	elif id.begins_with("p/page/"):
		var pt:String=id.get_slice("/",2)
		var pd:int=int(id.get_slice("/",3))
		if powerinst._compact:
			var cbus:Dictionary=powerinst._record(self).get("bus",{})
			if not cbus.is_empty():powerinst.compact_page(w,cbus,pt,1 if pd>0 else -1)
		else:
			powerinst.page_track(pt,1 if pd>0 else -1)
	elif id.begins_with("p/expand/"):
		var key:=id.substr(9)
		var bus_now:Dictionary=powerinst._record(self).get("bus",{})
		powerinst.toggle_expand(w,bus_now,key)
	elif id.begins_with("p/pick/"):
		powerinst._sel=int(id.substr(7))
		powerinst._sel_cluster=""
		var bn1:Dictionary=powerinst._record(self).get("bus",{})
		if not bn1.is_empty():powerinst.activate_uid(w,bn1,powerinst._sel)

func _face_page()->bool:
	return page=="station" and tab==0 and PressFace.applies(w,subject())

func _face_confirm()->void:
	var f:=int(context.get("face_focus",0))
	if f<4:
		context.face_zone=f
		return
	var id:=subject()
	if f==4:child("configure",{"id":id})
	elif f==5:_face_action("feed")
	elif f==6:_face_action("dies")
	elif f==7:_face_action("output")
	elif f==8:_face_action("mains")
	elif f==9:invoke("pin",false)
	elif f==10 and w.net.machines.get(id,{}).get("kind") in ["digger","bore"]:invoke("haul",false)
	elif f>=10 and id in w.net.machines:child("industry_panel",{"id":id})

func _start_lead(id:int,kind:String)->void:
	var local:bool=w.ops.within_reach(id) and w.net.has_port(id,kind,true)
	close()
	w.work.select("link",kind)
	if local:w.work.start=id

func _face_action(kind:String)->void:
	var id:=subject()
	if not w.net.machines.has(id):return
	match kind:
		"feed":
			if w.net.machines[id].kind in ["digger","bore"]:
				if w.era()>=1:_start_lead(id,"belt")
			else:child("trace",{"id":id})
		"dies":
			change_tab(2-tab)
			for i in rows.size():
				if rows[i].id=="pace":
					choose(i)
					_reveal()
					break
		"output":child("transfer",{"id":id})
		"mains":
			if PressFace.Equipment.power_needed(w,w.net.machines[id]):
				_start_lead(id,"power")
			else:LoadControl.forecast(self,id)

func _next_route(route:String)->void:
	var e:Dictionary=current()
	if e.is_empty():return
	if route.begins_with("district/"):
		FreightGoal.visit_crew(self,route)
		return
	if route=="primary":
		detail_focus=-1
		super.accept("apply")
		return
	if route=="aux":
		detail_focus=-1
		secondary()
		return
	if route=="compare":
		invoke("haul",false)
		return
	if route=="requirements":
		var target:Dictionary=ProgrammeView.requirements_target(self,e)
		if not target.is_empty():child(target.page,target.args)
		return
	if route=="craft":
		child("craft")
		var key:String=ProgrammeView.craft_target(w,e)
		if key!="":
			for i in rows.size():
				if rows[i].id==key:
					choose(i)
					return
			change_tab(1)
			for i in rows.size():
				if rows[i].id==key:
					choose(i)
					return
		return
	if route=="build":
		var want:=ProgrammeView.build_target(self,e)
		if want not in w.works.cards:return
		child("build",{"design":want})
		return
	if route=="pack":
		child("inventory")
		return
	if route=="map":
		close()
		w.map.open()

func _card(rect:Rect2,entry:Dictionary)->void:
	if page=="blueprints" and entry.id.is_valid_int():Blueprint.card(self,rect,entry)
	elif page=="grid":power.draw(self,rect,entry)
	else:super._card(rect,entry)


func quantity()->int:return context.get("n",1)
func child(id:String,args:Dictionary={})->void:open(id,args,true)

func _compact_orders()->bool:
	return page=="orders" and tab==0 and compact_instrument()

func back()->void:
	if page=="build" and context.has("cost_item"):
		context.erase("cost_item")
		queue_redraw()
		return
	if page=="grid":
		_grid_drag=false
		var recb:Dictionary=powerinst._record(self)
		var busb:Dictionary=recb.get("bus",{})
		var tracksb:Dictionary=powerinst._tracks(w,busb) if not busb.is_empty() else {}
		if not powerinst._compact or powerinst._switch==0:
			for tt in [powerinst._track_active,"supply","j","load"]:
				for g in tracksb.get(tt,[]):
					if powerinst._expanded.get(str(g.key),false):
						powerinst.toggle_expand(w,busb,str(g.key))
						effect()
						return
	if page=="orders" and detail_focus>=0:
		detail_focus=-1
		effect()
		return
	if _compact_orders() and context.get("oc_leaf")=="detail":
		context.oc_leaf="index"
		effect()
		return
	var atlas:bool=page=="seam" and context.get("atlas",false) and history.is_empty()
	super.back()
	if atlas and not visible:w.map.resume_survey()

func _cancel_analysis()->void:
	if page!="research" or not context.has("analyse"):return
	context.erase("analyse")
	context.erase("sample")
	message=""
	rebuild()

func choose(i:int)->void:
	if page=="build" and selected!=i:context.erase("cost_item")
	detail_focus=-1
	if page=="orders" and selected!=i:
		context.oc_page=0
	if page=="inventory" and selected!=i:context.erase("drop_confirm")
	var recompute:=false
	if page=="craft":
		if selected!=i:
			context.erase("n")
			recompute=true
		if not w.ops.receipt.is_empty():w.ops.receipt={}
	if selected!=i:_cancel_analysis()
	var reset_list:=page=="packing" and selected!=i and (quantity()!=1 or context.has("clear_list"))
	if reset_list:
		context.n=1
		context.erase("clear_list")
	super.choose(i)
	if reset_list or recompute:rebuild()

func change_tab(direction:int)->void:
	context.erase("cost_item")
	_cancel_analysis()
	if page=="craft":context.erase("n")
	if page=="hotbar":
		Shortcuts.turn(self,direction)
		return
	if page in ["reference","orbit"]:query=""
	if page=="packing":
		context.n=1
		context.erase("clear_list")
		query=""
	if page=="orders" and not current().is_empty():
		# Goals such as delivery reuse IDs. Only restore within this era.
		_order_tabs[tab]={"id":current().id,"top":top,"era":w.career.era}
	super.change_tab(direction)
	if page=="orders":
		detail_focus=-1
		context.erase("oc_leaf")
		context.erase("oc_page")
		var want=_order_tabs.get(tab,{})
		var found:=-1
		if want is Dictionary and want.get("era",-1)==w.career.era:
			for i in rows.size():
				if rows[i].id==str(want.get("id","")):
					found=i
					break
			if found>=0:
				selected=found
				top=clampi(int(want.get("top",0)),0,maxi(0,rows.size()-capacity))
				_reveal()
				return
		_orders_entry()
		_reveal()

func open(which:String,args:Dictionary={},nested:=false)->void:
	super.open(which,args,nested)
	if page=="build" and args.has("design") and args.design in w.works.cards:
		var want:String=args.design
		# Explicit destinations outrank the last remembered category,
		# including Utilities and an empty list of favourites.
		var group:=tabs.find(w.works.cards[want].category)
		change_tab(maxi(0,group)-tab)
		for i in rows.size():
			if rows[i].id==want:
				choose(i)
				_reveal()
				break
	if WorkOrder.active(self):WorkOrder.focus_job(self)
	if page=="orders" and visible:
		detail_focus=-1
		if not nested:_order_tabs.clear()
		_orders_entry()
		_reveal()

func _orders_entry()->void:
	# Fresh entry opens the first unfinished piece of work, not a completed row.
	if rows.is_empty():return
	detail_focus=-1
	selected=0
	var pick=context.get("id","")
	if not (pick is String) or pick=="" or pick==page:pick=context.get("pick","")
	if pick is String and pick!="":
		for i in rows.size():
			if rows[i].id==pick:
				selected=i
				return
	if tab==2 and not w.sandbox and Career.EARLY.has(w.career.era):selected=w.career.era+1
	if tab!=0:return
	var any_open:=false
	var had_goal:=false
	for i in rows.size():
		var e:Dictionary=rows[i]
		if e.details.get("tool",false) or e.details.get("group",false):continue
		had_goal=true
		if e.readout in ["","DONE","LOCKED"]:continue
		selected=i
		any_open=true
		break
	# Sandbox rows and a check-less list (tool only) are not proof of an era
	# advancing: only a real all-done programme turns to the next era preview.
	if not any_open and had_goal and not w.sandbox and w.career.era<9:
		# Everything here is done: turn to the next era's programme preview.
		tab=2
		rebuild(false)
		var want:=str(w.career.era+1)
		for i in rows.size():
			if rows[i].id==want:
				selected=i
				break

var _grid_drag:=false
func intercept(event:InputEvent)->bool:
	if _grid_drag and (page!="grid" or not powerinst._plot.has_area() or (event is InputEventMouseMotion and not event.button_mask&MOUSE_BUTTON_MASK_LEFT)):
		_grid_drag=false
	if page=="grid" and not powerinst._plot.size.x<=0.:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			var p:Vector2=event.position/units-instrument_origin
			if event.pressed and powerinst._plot.has_point(p):
				_grid_drag=true
				powerinst.set_cursor_at(p)
				return true
			if not event.pressed and _grid_drag:
				_grid_drag=false
				return true
		elif event is InputEventMouseMotion and _grid_drag:
			powerinst.set_cursor_at(event.position/units-instrument_origin)
			return true
	return super.intercept(event)

func _unlock_buttons()->Array:
	if _drawn_id!=current().get("id",""):return []
	var prefix:="unlocked/%d/"%note_index
	return areas.filter(func(a):return a.id.begins_with(prefix))

func _unlock_focus(dir:Vector2i)->bool:
	if detail_focus<0 and dir.x<=0:return false
	var buttons:=_unlock_buttons()
	if buttons.is_empty():
		detail_focus=-1
		return false
	if detail_focus<0:detail_focus=0
	elif dir.x:
		detail_focus=mini(buttons.size()-1,detail_focus+dir.x)
	else:
		var cols:=0
		for button in buttons:
			if button.rect.position.y!=buttons[0].rect.position.y:break
			cols+=1
		var next:=detail_focus+dir.y*cols
		if next<0:detail_focus=-1
		elif next<buttons.size():detail_focus=next
	effect()
	return true

func _inspect_unlock(id:String)->void:
	var buttons:=_unlock_buttons()
	if id=="" and detail_focus>=0 and detail_focus<buttons.size():id=buttons[detail_focus].id
	var key:=id.get_slice("/",2)
	if buttons.any(func(button):return button.id==id) and key in w.works.cards:
		var era:int=w.works.cards[key].era
		if era<=w.era() and str(era)==current().id:
			child("build",{"design":key})
			return
	tip("Design list changed   ·   Choose again")

func move_focus(dir:Vector2i)->void:
	if page=="orders" and tab==2 and _unlock_focus(dir):return
	if page=="change" and dir.x:
		choose(clampi(selected+dir.x,0,rows.size()-1))
		return
	if page=="outlines" and dir.x and not lettering.active:
		SitePlans.adjust(self,dir.x)
		return
	if page=="build" and dir.x and not searching and not lettering.active and not context.has("assign_slot") and current().get("id") in w.works.cards:
		var keys:Array=w.works.cards[current().id].cost.keys()
		if keys.is_empty():return
		var pos:=keys.find(context.get("cost_item",""))
		var next:=pos+dir.x
		if pos<0 and dir.x<0:next=keys.size()-1
		if next<0 or next>=keys.size():context.erase("cost_item")
		else:context.cost_item=keys[next]
		queue_redraw()
		return
	if page=="handover" and dir.x:
		Delivery.adjust(self,current().id,dir.x)
		return
	if WorkOrder.active(self) and dir.x:
		WorkOrder.step(self,dir.x)
		return
	if page=="grid":
		if dir.y!=0 and not powerinst._stops.is_empty():
			powerinst._focus=clampi(powerinst._focus+dir.y,0,powerinst._stops.size()-1)
			powerinst._focus_id=str(powerinst._stops[powerinst._focus])
			var rec0:Dictionary=powerinst._record(self)
			if not powerinst._compact and not rec0.is_empty():powerinst._reveal_focus(w,rec0.get("bus",{}))
		elif dir.x!=0:
			if powerinst._focus_id=="p/cursor":
				powerinst._cursor=clampi(powerinst._cursor+dir.x,0,maxi(0,powerinst._series.get("generation",[]).size()-1))
			elif powerinst._compact:
				var rec:Dictionary=powerinst._record(self)
				if not rec.is_empty():powerinst.page_visible(w,rec.bus,dir.x)
			elif powerinst._focus_id.begins_with("p/cluster/") and dir.x>0 and powerinst._stops.has("p/expand/"+powerinst._focus_id.substr(10)):
				powerinst._focus_id="p/expand/"+powerinst._focus_id.substr(10)
				powerinst._focus=powerinst._stops.find(powerinst._focus_id)
			elif powerinst._focus_id.begins_with("p/expand/") and dir.x<0:
				powerinst._focus_id="p/cluster/"+powerinst._focus_id.substr(9)
				var hi:int=int(powerinst._stops.find(powerinst._focus_id))
				if hi>=0:powerinst._focus=hi
			else:
				var tr:String=str(powerinst._track_active)
				if powerinst._focus_id.begins_with("p/cluster/") or powerinst._focus_id.begins_with("p/expand/"):
					var ky:String=powerinst._focus_id.substr(powerinst._focus_id.rfind("/")+1)
					for tt in ["supply","j","load"]:
						for g in powerinst._tracks(w,powerinst._record(self).get("bus",{})).get(tt,[]):
							if str(g.key)==ky:tr=str(tt)
				powerinst.page_track(tr,1 if dir.x>0 else -1)
		effect()
		return
	if _face_page() and (dir.y!=0 or dir.x!=0):
		var m:Dictionary=w.net.machines.get(subject(),{})
		var n:=PressFace._action_count(w,m)
		var fcur:=int(context.get("face_focus",0))
		if dir.x!=0 and fcur<4:
			context.face_page=clampi(int(context.get("face_page",0))+(1 if dir.x>0 else -1),0,99)
			effect()
			return
		var step:=dir.y if dir.y!=0 else dir.x
		var f:=clampi(fcur+step,0,n-1)
		var oz:int=int(context.get("face_zone",0))
		context.face_focus=f
		if f<4:context.face_zone=f
		elif f>=5 and f<=8:context.face_zone=f-5
		if int(context.get("face_zone",0))!=oz:context.face_page=0
		effect()
		return
	if page=="orders" and (dir.y!=0 or dir.x!=0) and not rows.is_empty():
		# 26-spec §3: Up/Down stays in the index (Down reaches Haul); Right enters
		# the lane; horizontal motion stays within a route row; Left at a row
		# start, or Back, returns to the selected index row.
		var compact_ui:=_compact_orders()
		if compact_ui and detail_focus<0:
			if str(context.get("oc_leaf","detail"))=="detail" and dir.x<0:
				context.oc_leaf="index"
				effect()
				return
			if str(context.get("oc_leaf","detail"))=="index" and dir.x>0:
				context.oc_leaf="detail"
				context.oc_page=0
				effect()
				return
		var cur:Dictionary=current()
		var stops:Array=ProgrammeView.next_stops(self,cur) if tab==0 and not cur.is_empty() else []
		var route_ids:Array=[]
		for rt in ProgrammeView.next_routes(self,cur):route_ids.append("next/"+str(rt.id))
		if detail_focus>=0:
			if stops.is_empty():
				detail_focus=-1
				effect()
				return
			detail_focus=clampi(detail_focus,0,stops.size()-1)
			var sid:String=str(stops[detail_focus])
			if dir.x<0:
				if sid in route_ids:
					var pos:=route_ids.find(sid)
					var row_starts:Array=cur.details.get("route_row_starts",[])
					if pos>0 and not row_starts.has(detail_focus):
						detail_focus=stops.find(str(route_ids[pos-1]))
					else:detail_focus=-1
				elif sid=="next/aux":
					var pi:=stops.find("next/primary")
					detail_focus=pi if pi>=0 else -1
				elif sid=="next/plate":
					detail_focus=-1
				elif detail_focus==0:
					detail_focus=-1
				else:
					detail_focus-=1
				effect()
				return
			if dir.x>0:
				if sid=="next/primary" and stops.has("next/aux"):
					detail_focus=stops.find("next/aux")
				elif sid=="next/aux" or sid=="next/primary":
					var ri:=stops.find(route_ids[0]) if not route_ids.is_empty() else -1
					if ri>=0:detail_focus=ri
					elif detail_focus+1<stops.size():detail_focus+=1
				elif sid in route_ids:
					var pos2:=route_ids.find(sid)
					if pos2<route_ids.size()-1:detail_focus=stops.find(str(route_ids[pos2+1]))
					elif detail_focus+1<stops.size():detail_focus+=1
				elif detail_focus+1<stops.size():
					detail_focus+=1
				effect()
				return
			var nf:=detail_focus+dir.y
			if nf<0 or nf>=stops.size():detail_focus=-1
			else:detail_focus=nf
			effect()
			return
		if dir.x>0 and not stops.is_empty():
			detail_focus=0
			effect()
			return
		if dir.x!=0:return
		var i:=posmod(selected+dir.y,rows.size())
		for attempt in rows.size():
			if not rows[i].details.get("group",false):
				if i!=selected:choose(i)
				_reveal()
				return
			i=posmod(i+dir.y,rows.size())
		return
	super.move_focus(dir)

func subject()->int:return context.get("id",0)
func finish(message_text:String)->void:
	close()
	w.report("Field kit",message_text)

func review_delivery(site:=0)->void:
	var quote:Dictionary=w.career.shipment(w,site)
	if quote.due.is_empty():
		tip("No shipment due")
	elif quote.near:
		child("handover",{"offer":quote})
	elif quote.id:
		w.pilot.pin=w.works.site_pin(quote.id)
		var target:Dictionary=w.career.handover_target(w,quote.id)
		if WorkOrder.Plate.climbing(w,target,w.actor.position):
			tip("Walk up the ramp · Review within 13 m of Hearth")
		else:
			tip("Marked "+WorkOrder.Plate.desk_label(w,target)+" · Review within 13 m")
	else:tip("Build Hearth or a depot to deliver")

func populate()->void:
	if page=="method_review":
		MethodReview.populate(self)
		return
	if page in ["district","jurisdiction"]:
		DistrictPanel.populate(self)
		return
	if page=="life":
		LifePanel.populate(self)
		return
	if page=="outlines":
		SitePlans.populate(self)
		return
	if page=="change":
		Change.populate(self)
		return
	if page=="handover":
		Delivery.populate(self)
		return
	if WorkOrder.active(self):
		WorkOrder.populate(self)
		return
	if page=="loads" and context.has("table"):
		powerinst.populate_table(self)
		return
	match page:
		"desk":
			heading("Tools","Operations   /   "+w.sector(),[])
			if not w.pilot.checklist.is_empty():
				row("pinned",w.works.target_name(w.pilot.checklist),"Tracked parts list","Recalculate from stock available here. Planning never spends materials.","Open list","Stop tracking","PINNED",OKAY)
			for key in DESK:
				if key=="legacy" and not w.legacy.unlocked():continue
				var unlock:={"expedition":2,"dispatch":2,"orbit":6,"port":6,"sites":1,"grid":1,"blueprints":1,"research":1,"links":1}
				if not w.sandbox and int(unlock.get(key,0))>w.era():continue
				var d:Array=DESK[key]
				row(key,d[0],d[1],d[2],"Open","","›",OKAY)
		"orbit":Spaceway.populate(self)
		"expedition":FieldLog.populate(self)
		"legacy":LegacyBoard.populate(self)
		"reference":Manual.populate(self)
		"orders":_orders()
		"haul":haul.populate(self)
		"seam":Seam.populate(self)
		"packing":Packing.populate(self)
		"research":_research()
		"shift":Shifts.populate(self)
		"port":w.port.populate(self)
		"dispatch":w.freight.transit.populate(self)
		"locator","sources","inputs","trace":Locator.populate(self)
		"build","links","tools","selection","earth","blueprints","template","hotbar","filter","first_recipe":projects.populate(self)
		"inventory","transfer","drain","decant","craft","equipment","vehicle":stores.populate(self)
		_:maker.populate(self)

func _orders()->void:
	var service:bool=not w.sandbox and w.career.era in [7,8]
	heading(w.career.name_for(),"Programme  /  Era %02d"%mini(9,w.career.era+1),["Objectives","Flight" if service else "Shipment","Unlocks","History","Crew"],false)
	if tab==4:
		_crew()
		return
	if w.sandbox:
		row("sandbox","Sandbox","No mandatory orders","All technologies are available. You can build a functioning spaceport and launch from this settlement.","")
		return
	match tab:
		0:
			var index:=0
			for goal in w.career.checks(w):
				if goal.topic=="industrial":
					var plant:Dictionary=w.career.industrial
					var details:="Start chilling gas. Supply all loads on that grid for 60 continuous seconds with at least 75 kW of generation. Battery discharge and other grids do not count."
					var pverb:="Plan plant" if plant.is_empty() else "Power forecast"
					row("industry",goal.title,goal.note,details,pverb,"Grid guide","DONE" if goal.done else "OPEN",OKAY if goal.done else WARN,{"primary":{"verb":pverb},"secondary":{"verb":"Grid guide"}})
					index+=1
					continue
				if goal.topic=="relay":
					row("design/mast",goal.title,goal.note,"Power two survey masts at least 120 m apart on the map. One at the factory and another at the ice works make a useful pair. They may share a grid.","Plan relay","Relay guide","DONE" if goal.done else "OPEN",OKAY if goal.done else WARN,{"primary":{"verb":"Plan relay"},"secondary":{"verb":"Relay guide"}})
					index+=1
					continue
				if goal.topic in ["freight","continuity"]:
					if goal.topic=="freight":FreightGoal.row(self,goal)
					else:FreightGoal.continuity(self,goal)
					index+=1
					continue
				if goal.topic in ["crew","watch"]:
					if goal.has("invitation"):
						DistrictPanel.invitation_row(self,"crew/"+str(index),goal.title,goal.invitation)
						index+=1
						continue
					var advice:="Attach C02 behind Hearth or fit a reachable berth and galley in a living module. Inez needs one sealed life-support kit in Hearth’s rack. Plan it in Crew."
					if goal.topic=="watch":advice="The watch starts when Inez arrives. Maintain power and breathing air at Hearth and in the crew rooms. An interruption resets the clock."
					if w.career.era==4:advice="At Sam’s Hearth, connect Research wing W03 or fit an Analysis bench and Cultivation rack in a Living module or Control room. Include a berth and galley. Keep Inez supplied."
					if w.career.era==5:advice="Connect a Recovery cot, berth and galley to Noor’s Hearth. Power two survey masts at least 120 m apart."
					if w.career.era>5:advice="Supply kits, air and power at each posting. Keep the lab, crops, clinic, berth and galley accessible. An interruption resets the clock."
					var watch:bool=goal.topic=="watch"
					var fault:Dictionary=goal.get("fault",{})
					if fault:advice=goal.note+". The timer restarts when the full watch returns to duty."
					var action:="Open district" if fault.has("home") else "Crew rooms"
					var label:String=goal.note if watch else {3:"Inez   ·   Berth, galley and kit",4:"Sam   ·   Analysis and crops",5:"Noor   ·   Clinic and relays"}.get(w.career.era,goal.note)
					row("crew/"+str(index),goal.title,label,advice,action,"Crew paths","DONE" if goal.done else "OPEN",OKAY if goal.done else WARN,{"watch":watch,"fault":fault,"reading":goal.note,"primary":{"verb":action},"secondary":{"verb":"Crew paths"}})
					index+=1
					continue
				Objectives.row(self,goal)
				index+=1
			haul.link(self)
		1:
			_shipment()
			haul.link(self)
		2:
			for i in Career.ERAS.size():
				var names:PackedStringArray=[]
				for card in w.works.cards.values():
					if card.era==i:names.append(card.name)
				var label:="%d designs"%names.size() if names else "Repeat contracts" if i==9 else "Crew and flight qualification"
				var intro:String=Career.FOCUS[i]
				var verb:="Price era" if i>=w.career.era and i<9 else ""
				var second:=""
				var badge:="OPEN" if i<=w.career.era else "LOCKED"
				var offer:Dictionary=w.career.offer(w,i)
				if offer:
					if offer.ready:
						second=verb
						verb="Build" if offer.active else "Start early"
						badge="ACTIVE" if offer.active else "READY"
						intro=offer.purpose+(" Choose a design to inspect its parts." if offer.active else " Your order stays open. Normal costs apply.")
					else:
						intro="Start early with machine output   ·   "+offer.progress+"\n"+offer.purpose
				row(str(i),Career.ERAS[i],label,intro+"\n\n"+"  ·  ".join(names),verb,second,badge,OKAY if offer and offer.ready else TEXT,{"offer":offer,"intro":intro})
		3:
			for r in w.career.receipts:
				var t:=roundi(r.time)
				row(str(r.era),Career.ERAS[r.era],"%02d:%02d:%02d"%[t/3600,t/60%60,t%60],"Delivered\n"+w.goods(r.delivered),"","","",TEXT,{"delivered":r.delivered})
			for note in w.ops.history:row(note,note,"Field log","Recovered during this expedition.","")

func _programme_action(target:int,aux:bool)->void:
	var shown:Dictionary=current().get("details",{}).get("offer",{})
	if aux or not shown.get("ready",false):
		haul.open(self,"",target)
		return
	var live:Dictionary=w.career.offer(w,target)
	if not live.get("ready",false) or live.active!=shown.active or current().id!=str(target):
		tip("Programme changed   ·   Review Unlocks")
		return
	if live.active:
		child("build",{"design":live.design})
	elif w.career.start_project(w,target):
		tip("Designs open   ·   "+w.career.name_for()+" remains your order")
		rebuild()

func _shipment()->void:
	if w.career.era in [7,8] and w.get("orbit") and w.orbit.get("voyage"):
		var v=w.orbit.voyage
		if w.career.era==7:
			row("orbit_work","Build Cairn","Orbital programme","Commission the station and its assembly gantry before supplying Halcyon.","Programme")
		else:
			row("orbit_work","Supply Halcyon","%d of 5 sections   ·   %d of 3 fuel loads"%[v.sections,v.fills()],
				"Review the orbital racks, reserve materials and check the watches before dispatch.","Shipyard")
		return
	if w.port.needs_watch_after_flight():
		row("flight_receipt","Flight 03 delivered",w.career.advice(w),
			"Halcyon received the tanker. Keep all three specialists supplied for five continuous minutes to enter free play. No further launch is required.",
			"Crew watch","","DELIVERED",OKAY)
		return
	if w.career.era in [7,8]:
		var flight:Dictionary=w.port.flight_status()
		var title:="Flight %02d   /   %s"%[flight.number,flight.title]
		row("flight_review",title,"Ready for review" if flight.ready else flight.hold,
			"Review the pad, manifest and crew watch before authorising flight.","Flight checks","",
			"READY" if flight.ready else "HOLD",OKAY if flight.ready else WARN,{"flight":flight})
		return
	var demand:Dictionary=w.career.demand()
	if demand.is_empty():
		row("none","No cargo due","Infrastructure qualification",Career.FOCUS[w.career.era],"")
		return
	var quote:Dictionary=w.career.handover(w)
	var desk:String=WorkOrder.Plate.desk_label(w,quote)
	if quote.due.is_empty():
		row("done","Shipment complete","Check remaining objectives","All requested goods have been delivered. Check the programme objectives for the other requirements.","Objectives","","SENT",OKAY)
	else:
		var status:="TRAVEL"
		var action:="Pin handover" if quote.id else ""
		var info:String="Bring cargo within 13 m of Hearth or a construction depot.\n\nOutstanding\n"+w.goods(quote.due)
		if quote.near:
			action="Review shipment" if not quote.giving.is_empty() else ""
			info="Ready to hand over\n"+(w.goods(quote.giving) if action!="" else "No requested goods here.")
			if not quote.missing.is_empty():info+="\n\nStill needed\n"+w.goods(quote.missing)
			info+="\n\nUses your pack first, then parked rovers and depots within 22 m of this desk. Partial deliveries count."
			status="READY" if quote.missing.is_empty() else "PARTIAL" if action!="" else "NEEDED"
		elif quote.missing.is_empty():info+="\n\nYour pack holds the complete order."
		row("deliver","Hand over goods",desk,info,action,"",status,OKAY if status=="READY" else WARN,{"quote":quote})
		var scope:="Trace every remaining delivery together, including common parts and by-products."
		if w.career.era==3 and w.career.crew==0:
			scope="Only the shipment is counted here. Inez’s life-support kit uses 1 extra sterile water, beyond the 6 for delivery. Open Crew to plan it separately."
		row("shipment","Plan complete shipment","Combine common ingredients",scope,"Plan parts","","",TEXT,{"quote":quote})
	for key in demand:
		var sent:int=w.career.deliveries.get(key,0)
		var stock:int=quote.available.get(key,0)
		var pack:int=w.pilot.cargo.get(key,0)
		var text:="Carried   %d"%pack
		if quote.near:text+="    /    In nearby storage   %d"%(stock-pack)
		var ready:bool=not quote.missing.has(key)
		var note:="Delivered   %d / %d\nCarried   %d"%[sent,demand[key],pack]
		if quote.near:note+="\nNearby storage   %d"%(stock-pack)
		if sent>=demand[key]:note+="\n\nThis line is complete."
		elif ready:note+="\n\nReady for handover." if quote.near else "\n\nTake these goods to a handover desk."
		else:note+="\n\nShort by %d. Open the planner to trace the inputs."%quote.missing[key]
		row("plan/"+key,w.item(key),text,note,"Plan parts" if sent<demand[key] else "","","%d / %d sent"%[sent,demand[key]],OKAY if ready else TEXT,{"quote":quote})

func _crew()->void:
	var duty=w.career
	var house=duty.housing
	var facility:Dictionary=house.rooms
	var c02:Dictionary=w.works.cards.crew_wing
	var status:="BUILT" if w.works.count("crew_wing")>0 else "AVAILABLE" if w.era()>=c02.era else "ERA 04"
	if not CrewSupport.row(self,"crew_wing",w.works.cards.crew_wing.name,house.note()):
		row("design/crew_wing","Crew quarters C02",house.note(),"Three berths and a galley in a single furnished wing. Snap its end to the rear of Hearth H01 or to a free corridor. Keep air and power on at Hearth. Inez arrives during Water and Air.","Plan parts","",status)
	row("quarters","Furnish your own quarters","Living module  +  Berth  +  Galley table","Aim at Hearth’s rear collar, opposite the ramp. Snap a Living module at the same floor height. Fit both pieces inside and leave a clear aisle to each. Hearth’s bunk is private.","Plan all three")
	if not w.sandbox and duty.era==3 and duty.crew==0:
		row("arrival_kit","Life-support kit for Inez","Precision cell   /   1 sealed kit","Use 1 sterile water, 1 filter and 1 pressure seal. Store the kit in Hearth’s supply rack. The shipment needs its own 6 sterile water.","Plan kit")
	var lab:bool=facility.has("greenhouse") and facility.has("lab")
	var state_lab:="READY" if lab else "OPEN" if w.era()>=4 else "ERA 05"
	if not CrewSupport.row(self,"workshop",w.works.cards.workshop.name,"Sam   /   Prefabricated laboratory"):
		row("design/workshop","Research wing W03","Sam   /   Prefabricated laboratory","Analysis bench and Cultivation rack included. Extend the line from Hearth or C02. Leave room for both collars. Supply the new volume with air and power.","Plan parts","",state_lab,OKAY if lab else TEXT)
	row("biosystems","Furnish a laboratory","Living module  +  Analysis bench  +  Cultivation rack","Sam’s Hearth needs a berth, galley and a clear path to both stations. Inez can live elsewhere. This plan includes a Living module. To reuse a room, price the fittings below.","Plan all three","",state_lab,OKAY if lab else TEXT)
	row("infirmary","Furnish a recovery room","Living module  +  Recovery cot","Noor needs a berth, galley and Recovery cot at one Hearth. Power two survey masts. This plan covers the room and cot. For an existing room, plan the cot alone.","Plan both","","READY" if facility.has("clinic") else "OPEN" if w.era()>=5 else "ERA 06",OKAY if facility.has("clinic") else TEXT)
	for key in ["bunk","mess","greenhouse","lab","clinic"]:
		var ready:bool=key in facility
		var job:String={"bunk":"Inez   /   Engineering","mess":"Inez   /   Engineering","greenhouse":"Sam   /   Biosystems","lab":"Sam   /   Biosystems","clinic":"Noor   /   Flight"}[key]
		if CrewSupport.row(self,key,w.works.cards[key].name,job):continue
		var action:String={"bunk":"Include a separate berth for the first specialist. Crew quarters C02 has one for each arrival.","mess":"Add a Galley table or use the built-in one in C02.","greenhouse":"Fit a Cultivation rack or connect Research wing W03. Maintain light and atmosphere.","lab":"Install an Analysis bench or connect Research wing W03. Sam joins after Inez in Connected Settlements.","clinic":"Add a Recovery cot and power two survey masts. Noor joins in Beneath the Surface."}[key]
		if not ready and key not in house.blocked:action+="\n\nFit loose furniture in a Living module or Control room. Leave an aisle to the collar."
		var state:String=w.works.site_name(facility[key]) if ready else house.blocked.get(key,"Not fitted")
		if not ready and w.hab.owners.get(house.blocked_at.get(key,0),0)>0:
			var room:Dictionary=w.hab.inspect(house.blocked_at[key])
			if room.has("pending_home"):
				state="Pressure test pending"
				action="Finish the pressure test at Hearth’s ramp console. The collars already meet."
			elif room.get("volume",0.)>0. and not w.hab._source(house.blocked_at[key]) and room.leak==null:
				action="Room air and crew pass through collars. Join the room to Hearth’s rear, opposite the ramp. Match floor heights and keep the aisle clear."
			elif room.get("commissioned",false):
				action="This room has air. Check that crew can walk from one Hearth through the collars to each fitting."
		row("design/"+key,w.works.cards[key].name,job,state+"\n\n"+action,"Plan parts","","READY" if ready else state,OKAY if ready else WARN)
	var live:bool=duty.powered_sites>=2
	row("design/mast","Survey masts","Noor   /   Flight","Supply two survey masts at least 120 m apart on the map with continuous power. Both can be on the same grid.","Plan parts","","%d / 2"%duty.powered_sites,OKAY if live else WARN)

	if w.era()>=3 and w.get("districts"):
		for p in w.hab.pieces.values():
			if p.kind=="hearth":DistrictPanel.group_row(self,p.id)

func _research()->void:
	heading("Research","Settlement science",["Technology","Methods","Finds","Records","Surveys"])
	if tab==0:
		var local:Dictionary=w.works.available(w.actor.position)
		for k in Career.TECH:
			var t:Array=Career.TECH[k]
			var terms:Dictionary=w.career.research_terms(w,k,local)
			var fitted:bool=w.career.has(k)
			var station:String=w.works.cards[t[2]].name
			var missing:Dictionary=terms.missing
			var state:="ERA %02d"%(t[0]+1) if not terms.available else "NEED PARTS" if not missing.is_empty() else "STATION" if not terms.here else "READY"
			var info:String=t[4]
			if fitted:
				info+="\n\nInstalled in this settlement."
			else:
				info+="\n\n"+("Available from "+Career.ERAS[t[0]]+"\n" if not terms.available else "")
				if terms.get("hold","")!="":info+=terms.hold
				elif w.sandbox:info+="Sandbox installation"
				elif terms.here:info+=station+" in range"
				elif t[2]=="workbench":info+="Install at a clear Work bench, inside Hearth or in the Research wing."
				else:info+="Install in a powered, breathable room with a "+station+"."
				info+="\n\nRequired    "+w.goods(t[3])
				info+="\n\nMissing here    "+w.goods(missing) if not missing.is_empty() else "\n\nLocal stock complete"
			row("tech/"+k,t[1],Career.ERAS[t[0]]+"  /  "+station,info,"" if fitted else "Install" if terms.ready else "Plan parts","Plan parts" if terms.ready else "","FITTED" if fitted else state,OKAY if fitted or terms.ready else TEXT,
				{"terms":terms,"fitted":fitted,"stock":local})
	elif tab==1:science.methods(self)
	elif tab==2:science.finds(self)
	elif tab==3:science.records(self)
	elif tab==4:science.surveys(self)

func invoke(id:String,aux:bool)->void:
	if page=="method_review":
		MethodReview.invoke(self,id)
		return
	if page in ["district","jurisdiction"] or (page=="orders" and id.begins_with("ward/")):
		DistrictPanel.invoke(self,id,aux)
		return
	if page=="station" and id=="jurisdiction":
		child("jurisdiction",{"id":subject()})
		return
	if page=="life":
		LifePanel.invoke(self,id,aux)
		return
	if id=="life" and page=="station":
		child("life",{"id":subject()})
		return
	if page=="outlines":
		if aux and context.mode=="pattern":SitePlans.Survey.invoke(self,id,true)
		elif not aux:SitePlans.invoke(self,id)
		return
	if page=="change":
		if not aux:Change.invoke(self,id)
		return
	if page=="handover":
		Delivery.run(self,id)
		return
	if WorkOrder.active(self) and not aux and WorkOrder.invoke(self,id):return
	if page=="loads" and context.has("table"):
		powerinst.invoke_table(self,id,aux)
		return
	match page:
		"desk":
			if id=="pinned":
				if aux:
					w.pilot.checklist={}
					tip("Tracking stopped")
				else:child("plan",w.pilot.checklist.duplicate(true))
			elif id=="atlas":
				close()
				w.map.open()
			else:child(id,{"id":0})
		"orbit":Spaceway.invoke(self,id,aux)
		"expedition":FieldLog.invoke(self,id,aux)
		"legacy":LegacyBoard.invoke(self,id,aux)
		"reference":Manual.invoke(self,id,aux)
		"haul":haul.invoke(self,id,aux)
		"seam":Seam.invoke(self,id,aux)
		"packing":Packing.invoke(self,id,aux)
		"orders":
			if id=="haul":haul.open(self)
			elif id=="freight":FreightGoal.visit(self,aux)
			elif id=="continuity":FreightGoal.operate(self,aux)
			elif tab==0 and current().get("details",{}).has("invitation"):DistrictPanel.visit_invitation(self,aux)
			elif tab==0 and current().get("details",{}).has("objective"):Objectives.visit(self,id,aux)
			elif tab==0 and aux and id=="industry":Manual.article(self,"forecast",2)
			elif tab==0 and aux and id=="design/mast":Manual.article(self,"relay")
			elif tab==0 and aux and id.begins_with("crew/"):Manual.article(self,"crew",2)
			elif tab==0 and current().get("details",{}).get("fault",{}).has("home"):
				var fault:Dictionary=current().details.fault
				if w.districts.watch_fault()!=fault:tip("Watch changed   ·   Review postings")
				else:child("district",{"id":fault.home})
			elif id=="industry":
				var plant:Dictionary=w.career.industrial
				if plant.is_empty():
					child("plan",{"design":"cold","n":1})
					return
				child("grid")
				for i in rows.size():
					if w.net.machines.get(int(rows[i].id),{}).get("bus")==plant.grid:
						choose(i)
						_reveal()
						break
			elif tab==2 and id.is_valid_int() and int(id)>=w.career.era and int(id)<9:_programme_action(int(id),aux)
			elif id.begins_with("crew/"):
				change_tab(4-tab)
				var target:="design/crew_wing"
				if w.career.era==4:target="design/workshop"
				elif w.career.era==5:target="infirmary" if not w.career.rooms.has("clinic") else "design/mast"
				for entry in rows:
					if entry.details.has("supply"):
						target=entry.id
						break
				for i in rows.size():
					if rows[i].id==target:
						choose(i)
						_reveal()
						break
			elif id=="arrival_kit":child("plan",{"item":"life_kit","n":1})
			elif id in w.works.SUITES:child("plan",{"quarters":true,"suite":id,"n":1})
			elif tab==4 and current().details.has("supply"):CrewSupport.visit(self,id,aux)
			elif id.begins_with("design/"):child("plan",{"design":id.substr(7),"n":1})
			elif tab==1 and id=="orbit_work":
				child("orbit",{"mode":"programme" if w.career.era==7 else "voyage","id":w.port._pad(w.orbit.origin)})
			elif tab==1 and id=="flight_receipt":Objectives.focus_watch(self)
			elif tab==1 and id=="flight_review" and w.career.era in [7,8]:
				w.port.open_checklist(self,w.port.flight_status().pad)
			elif id=="shipment":child("plan",{"shipment":w.career.era,"n":1})
			elif id=="done":change_tab(-1)
			elif id=="deliver":review_delivery()
			elif id.begins_with("plan/"):
				var k:=id.substr(5)
				if w.career.outstanding().has(k):child("plan",{"item":k,"n":w.career.outstanding()[k]})
		"research":
			if id.begins_with("tech/"):science.select_tech(self,id.substr(5),aux)
			elif id.begins_with("method/"):science.select_method(self,id.substr(7),aux)
			elif tab==2:science.select_find(self,id)
			elif tab>=3:science.select_record(self,id)
		"shift":Shifts.invoke(self,id,aux)
		"port":w.port.invoke(self,id,aux)
		"dispatch":w.freight.transit.invoke(self,id,aux)
		"build","links","tools","selection","earth","blueprints","template","hotbar","filter","first_recipe":projects.invoke(self,id,aux)
		"inventory","transfer","drain","decant","craft","equipment","vehicle":stores.invoke(self,id,aux)
		"locator","sources","inputs","trace":Locator.invoke(self,id,aux)
		_:maker.invoke(self,id,aux)

func has_amount()->bool:
	if page=="orbit":return current().get("details",{}).get("amount",false)
	if page=="configure":return tab==1
	if page=="transfer":
		var entry:=current()
		if entry.get("id","") in ["supply","supply_next","make_room","collect"]:return false
		if entry.get("details",{}).has("batch"):return false
		if entry.get("id","").begins_with("stack/") and entry.get("verb","").begins_with("Move"):
			# Machines recalculate available space while this page is open.
			# Test one unit even while the number editor resets its accumulator.
			return not entry.get("disabled",false) and not manifest.projected(self,entry,1).get("disabled",false)
	if page=="packing":return current().get("id","").get_slice("/",0) in ["design","item"]
	if page=="plan" and (context.has("shipment") or context.has("tech") or context.has("packing") or context.has("trip") or context.has("refit") or context.has("link_tier") or context.has("seam_kit")):return false
	return (page=="craft" and tab!=3) or page in ["transfer","plan","intake"] or (page=="inventory" and tab==0)

func page_button(direction:int)->void:
	if _compact_orders():
		if context.get("oc_leaf")=="index":
			var per:=OrdersCompact.INDEX_ROWS
			var first:=int(maxi(0,selected)/per)*per+signi(direction)*per
			if first>=0 and first<rows.size() and direction!=0:choose(first)
			return
		context.oc_page=clampi(int(context.get("oc_page",0))+direction,0,maxi(0,int(context.get("oc_pages",1))-1))
		effect()
		return
	if page=="reference" and Manual.Examples.change(self,direction):return
	if Shortcuts.editor(self):Shortcuts.turn(self,direction)
	elif page=="build" and inputs.pad:rotate_model(direction)
	else:super.page_button(direction)

func adjust(by:int)->void:
	if has_amount():
		var limit:=100 if page in ["craft","plan"] else 9999
		if page=="packing" and current().id.begins_with("design/"):limit=100
		if page=="intake":limit=w.net.Holds.ceiling(w.net.items,w.net.machines[subject()],context.item)
		var before:=quantity()
		# All follows the selected stack, including after a tab change.
		# Convert it to an actual count before subtracting any units.
		if before==99999 and by<0 and manifest.active(self):
			var row_id:String=current().get("id","")
			if row_id.begins_with("stack/"):
				var source:=subject() if page=="transfer" and tab==0 else 1
				before=w.ops.stock(source).get(row_id.trim_prefix("stack/"),0)
		if before>limit:before=limit if by<0 else 0
		context.n=clampi(before+by,1,limit)
		if context.has("quarters"):
			for key in w.works.suite_order(context).parts:
				if context.has(key):context[key]=mini(context[key],context.n)
		message=""
		rebuild()
	elif page=="reference":Manual.adjust(self,by)
	elif Shortcuts.editor(self):Shortcuts.turn(self,by)
	elif page=="tools":projects.adjust(self,by)
	elif page=="dispatch" and w.freight.transit.has_method("adjust"):w.freight.transit.adjust(self,by)
	else:change_tab(by)

func extra_input(e:InputEvent)->bool:
	if Shortcuts.input(self,e):return true
	if (page in ["configure","dispatch"] or _face_page()) and e.is_pressed() and not e.is_echo():
		if (e is InputEventKey and e.keycode==KEY_P) or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_RIGHT_STICK):
			return Links.go(self)
	if (page in ["build","blueprints"] or projection_plan()) and e.is_pressed() and ((e is InputEventKey and e.keycode==KEY_P) or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_RIGHT_STICK)):
		design_plan()
		return true
	if page=="build" and e is InputEventKey and e.pressed and e.keycode in [KEY_Z,KEY_R]:
		rotate_model(1 if e.keycode==KEY_R else -1)
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_TAB and page=="desk":
			close()
			return true
		if page=="build" and e.keycode>=KEY_0 and e.keycode<=KEY_9 and not current().is_empty():
			set_slot(int(e.keycode)-KEY_0)
			return true
	if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_BACK:
		close()
		return true
	if page in ["inventory","build"] and close_shortcut(e,page,[KEY_Y] if page=="build" else []):
		close()
		return true
	return false
