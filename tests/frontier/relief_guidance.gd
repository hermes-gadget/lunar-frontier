extends "res://tests/frontier/shop_floor.gd"
## Real cell orders, mock address book. Navigation may edit the visor pin,
## never the recipe, station assignments, cargo, or the live relief permit.
const DistrictPanel:=preload("res://scripts/frontier/ui/district_panel.gd")
const Orders:=preload("res://scripts/frontier/ui/objectives.gd")
const Mission:=preload("res://scripts/frontier/ui/mission_plate.gd")

class Watch extends RefCounted:
	var zones:={11:1,12:1,13:2}
	var homes:={1:{"chain":0}}
	var sheltered:=true
	func name(id:int)->String:return "South lab" if id==1 else "North lab"
	func owner(site:int)->int:return zones.get(site,0)
	func hearth(id:int)->bool:return id in [1,2]
	func refuge(id:int)->bool:return sheltered and id==1
	func air_stop(id:int)->bool:return not sheltered and id==1
	func members(_id:int)->Array:return [0,1]
	func sealed(_id:int)->int:return 0

class Sites extends RefCounted:
	var sites:={11:{},12:{},13:{}}
	func site_name(site:int)->String:return "Cell %03d"%site
	func site_pin(site:int)->Dictionary:return {"site":site}

class Colony extends Node:
	var districts:=Watch.new()
	var works:=Sites.new()
	var net:=Net.new()
	var pilot:={"cargo":{},"pin":{}}
	var actor:={"position":Vector3.ZERO}
	var sandbox:=false
	func era()->int:return 4
	func item(key:String)->String:return net.items[key].name

class Desk extends RefCounted:
	const OKAY:=Color.WHITE
	const TEXT:=Color.WHITE
	const WARN:=Color.YELLOW
	var w
	var tab:=2
	var rows:=[]
	var context:={}
	var page:="district"
	var selected:=0
	var opened:={}
	var note:=""
	var closed:=false
	func heading(_label,_note,_tabs,_find):pass
	func subject()->int:return 1
	func row(id,_name,summary,detail,verb,aux:="",_tag:="",_col:=Color.WHITE,_data:={}):
		rows.append({"id":id,"note":summary,"description":detail,"verb":verb,"aux":aux})
	func current()->Dictionary:return rows[selected]
	func child(where,request):opened={"page":where,"request":request}
	func close():closed=true
	func tip(text):note=text

func _relief(w,b)->void:
	var n=w.net
	for id in [11,12,13]:
		verify(n.add(id,"assembler",Vector3(id,0,0),0.),"Existing Precision cell")
		var other:String=n.options(id,w.era()).filter(func(k):return k!="life_kit").front()
		verify(n.configure(id,other)=="","Set a non-emergency recipe")
	verify(n.enqueue(11,n.machines[11].recipe,2,w.era())=="","Paid queue waiting on the closer cell")
	n.held={11:true,12:true}
	var before:Dictionary=n.snapshot().duplicate(true)
	var pause:=DistrictPanel.site_pause(w,11)
	verify(pause.home==1 and "South lab" in pause.text and "Relief" in pause.text,"Hold points to the right district")
	verify(not DistrictPanel.site_pause(w,13),"Operating sites do not report shelter")
	DistrictPanel.visit_pause(b,11,1)
	verify(b.opened=={"page":"district","request":{"id":1}},"Inspect the actual watch")
	b.opened={}
	DistrictPanel.populate(b)
	if not verify(b.rows.size()==3 and b.current().id=="retask/12","Free cell before closer queued cell, then dedicated build"):return
	verify("Life-support kit" in b.current().description and "Repeat" in b.current().description,"Name both real controls")
	verify(b.rows[1].id=="retask/11" and "replaces queued" in b.rows[1].description,"Warn before visiting a busy cell")
	verify(b.rows[2].id=="relief_build","Retain a separate build path")
	DistrictPanel.invoke(b,"retask/12",true)
	verify(b.opened.request=={"item":"life_kit","n":2},"Plan for this district's shortage")
	DistrictPanel.invoke(b,"retask/12",false)
	verify(b.closed and w.pilot.pin=={"site":12},"Mark only the chosen cell")
	w.pilot.pin={}
	b.closed=false
	w.districts.zones[12]=2
	DistrictPanel.invoke(b,"retask/12",false)
	verify(not w.pilot.pin and not b.closed and "changed" in b.note,"Stale row cannot mark another district")
	b.opened={}
	DistrictPanel.visit_pause(b,12,1)
	verify(not b.opened,"A changed district cannot be inspected through an old offer")
	w.districts.sheltered=false
	verify("Restore water and power" in DistrictPanel.site_pause(w,11).text,"Oxygen failure has a different recovery path")
	verify(n.snapshot()==before and w.districts.homes[1].chain==0,"No retool, queue cancellation, transfer or permission from navigation")

func _mining(w,b)->void:
	for key:String in ["ice","nickel","zircon"]:
		var machine:String=w.net.extraction(key).name
		var text:=Orders.mining_advice(w,key,machine)
		var guide:=Mission._task(b,"mine/"+key,"")
		var bench:="Work bench" if key=="ice" else "Analysis bench"
		verify(machine in text and "3.5 kg" in text and bench in text and "Research → Finds" in text,"Both paths from "+key)
		verify(bench in guide.advice and (key!="ice" or "Shallow ice" in guide.advice),"Desk distinguishes supply from machine output")
		w.pilot.cargo["core_"+key]=1
		verify("Core packed" in Orders.mining_advice(w,key,machine),"Do not send a carried core back to the seam")
		w.pilot.cargo.clear()
		w.net.learned["assay_"+key]=true
		var recipe:Dictionary=w.net.recipes["assay_"+key]
		text=Orders.mining_advice(w,key,machine)
		guide=Mission._task(b,"mine/"+key,"")
		verify(recipe.name in text and "tailings" in text and guide.kind==recipe.maker,"Show the actual calibrated process")
	verify("core" not in Orders.mining_advice(w,"ore","Surface miner"),"First industrial ore still requires a mine")

func _initialize()->void:
	var w:=Colony.new()
	var desk:=Desk.new()
	desk.w=w
	_relief(w,desk)
	_mining(w,desk)
	w.free()
	print("Relief guidance   ",checks," checks   ",failed," failures")
	quit(int(failed>0))
