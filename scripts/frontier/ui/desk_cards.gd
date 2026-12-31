extends RefCounted
## Inspectors share one stable lower edge. Their action and amount controls
## remain available even when the operator pages through long diagnostics.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Research:=preload("res://scripts/frontier/ui/research_view.gd")
const Freight:=preload("res://scripts/frontier/ui/freight_view.gd")
const Bench:=preload("res://scripts/frontier/ui/bench.gd")
const Sheet:=preload("res://scripts/frontier/ui/order_sheet.gd")
const Stock:=preload("res://scripts/frontier/ui/stock_view.gd")
const RailSurvey:=preload("res://scripts/frontier/ui/rail_survey.gd")
const LoadControl:=preload("res://scripts/frontier/ui/load_control.gd")
const IndustryPanel:=preload("res://scripts/frontier/ui/industry_panel.gd")
const PressureDesk:=preload("res://scripts/frontier/ui/refit_sheet.gd")
const Detour:=preload("res://scripts/frontier/ui/room_detour.gd")
const Capacity:=preload("res://scripts/frontier/ui/line_capacity.gd")
const Seam:=preload("res://scripts/frontier/ui/seam_sheet.gd")
const Programme:=preload("res://scripts/frontier/ui/programme_view.gd")
const Trip:=preload("res://scripts/frontier/ui/trip_sheet.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")

static func draw(b,outer:Rect2,e:Dictionary)->void:
	var r:=Bench.controls(b,outer,e)
	if b.page=="orbit":
		preload("res://scripts/frontier/orbit/desk.gd").draw(b,r,e)
		return
	if b.page=="expedition":
		preload("res://scripts/frontier/ui/expedition_sheet.gd").draw(b,r,e)
		return
	if b.page=="industry_panel":
		IndustryPanel.draw(b,r,e)
		return
	if b.page=="packing" and e.id in ["price","trip"]:
		Trip.draw(b,r,e)
		return
	if b.page=="packing" and e.id.begins_with("example/"):
		Trip.example(b,r,e)
		return
	if b.page=="shift" and e.id!="alerts":
		b.Shifts.draw(b,r,e)
		return
	if b.page=="line" and e.details.has("bypass"):
		Detour.draw(b,r,e)
		return
	if PressureDesk.draw(b,r,e):return
	if Capacity.draw(b,r,e):return
	if Seam.draw(b,r,e):return
	if LoadControl.draw(b,r,e):return
	if Bench.draw(b,r,e):return
	if b.page=="dispatch" and RailSurvey.junction(b,r,e):return
	if b.page=="dispatch" and b.context.has("survey") and e.id in ["confirm","obstacle"]:
		RailSurvey.draw(b,r,e,D.note)
		return
	if b.page in ["loads","station"] and b.power.equipment(b,r,e,D.note):return
	if Sheet.draw(b,r,e):return
	if Stock.draw(b,r,e):return
	if Programme.draw(b,r,e):return
	if Freight.draw(b,r,e):return
	_plain(b,r,e)

static func _plain(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var group:String=e.note if e.note!="" else b.section
	if b.page=="haul" and b.section!="":group=b.section
	D.heading(b,r,group,e.name,e.readout,S.lamps(b,e,true))
	var area:=r.grow_individual(0,-149.,0,0)
	var picture:Array=b.view._picture(b,e.id)
	if b.page in ["station","vehicle"] and w.works.sites.has(b.subject()):picture=["design",w.works.sites[b.subject()].kind]
	if picture and picture[0] in ["item","design"] and e.description.length()<390:
		var h:=clampf(area.size.y*.46,191.,352.)
		var image:=Rect2(area.position,Vector2(area.size.x,h))
		if picture[0]=="item":Bench.Art.study(b,image,picture[1])
		else:D.Prints.draw(b,picture[1],image)
		area=area.grow_individual(0,-h-26.,0,0)
	D.note(b,area,e.description,24,D.INK)
