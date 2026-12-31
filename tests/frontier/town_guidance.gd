extends "res://tests/frontier/town_supply.gd"
## Probe Orders using the actual powered, metered factory in town_supply.
## Exercise near misses on its geometry without awarding a new delivery.
const Guide:=preload("res://scripts/frontier/ui/freight_goal.gd")

class District extends Node:
	var net:=Net.new()
	var career:=Career.new()
	var freight:={"transit":{"lines":{},"stops":{},"trips":0}}
	var works:={"sites":{}}

class Desk extends RefCounted:
	const OKAY:=Color.WHITE
	const WARN:=Color.YELLOW
	var w
	var context:={}
	var rows:=[{"id":"freight"}]
	var selected:=0
	var detail_focus:=1
	var tab:=0
	var page:="orders"
	var note:=""
	func row(id,_title,_note,help,verb,aux,_mark,_colour,data):
		rows.append({"id":id,"description":help,"verb":verb,"aux":aux,"details":data})
		selected=rows.size()-1
	func current()->Dictionary:return rows[selected]
	func choose(index):selected=index
	func _reveal():pass
	func child(where,_context):page=where
	func change_tab(n):tab+=n
	func tip(text):note=text
	func rebuild():pass

func _quote(w)->Dictionary:
	var plain:=Proof.report(w)
	var q:=Proof.report(w,0,true)
	for key in plain:
		verify(plain[key]==q[key],"No difference in "+key+" from opening supply notes")
	return q

func _inspect(panel)->Dictionary:
	Guide.continuity(panel,{"title":"Prove town continuity","note":"Review","done":false})
	return panel.current()

func _plant(w,panel)->void:
	var n=w.net
	var before:Dictionary=n.snapshot()
	var q:=_quote(w)
	verify(q.ready and "003" in q.local and "004" in q.local and "005" in q.local,"Identify the working mine, press and receiver")
	var row:=_inspect(panel)
	verify(row.verb=="Review test" and "Hearth 010" in row.description and "4 min" in row.description,"Name the occupied home and real time limit")
	Guide.operate(panel,false)
	row=_inspect(panel)
	verify(row.verb=="Isolate 001" and not n.grid.withheld and before==n.snapshot(),"Review never isolates a source")
	# Distances are centre to centre, including elevation. Near limits are
	# rounded away from eligibility to avoid claiming a 47.99 m mine fits.
	n.machines[3].pos=Vector3(47.99,0,0)
	n.machines[4].pos=Vector3(26,0,0)
	n.machines[5].pos=Vector3(4,0,0)
	q=_quote(w)
	var text:=Guide._supply(w,{},q)
	verify(not q.ready and not q.meters and "47 m" in text and "48 m" in text and "22 m" in text and "160 m" in text,"Expose every threshold and the closest unmet one")
	row=_inspect(panel)
	verify(row.verb=="Supply plan" and row.aux=="Grid" and "47 m" in row.description,"A lost supplier revokes the confirmation")
	Guide.operate(panel,false)
	verify(panel.current().id=="freight" and panel.detail_focus==-1 and not n.grid.withheld,"Reach delivery guidance without opening power controls")
	n.machines[3].pos=Vector3(48,0,0)
	q=_quote(w)
	verify(q.ready and q.parcels>=12,"Equality qualifies on all three thresholds")
	n.machines[4].pos=Vector3(26.1,0,0)
	q=_quote(w)
	verify(not q.ready and "Mine 003 to factory 004" in q.local,"Mine and press too close")
	n.machines[4].pos=Vector3(25.9,0,0)
	q=_quote(w)
	verify(not q.ready and "Factory 004 to receiver 005" in q.local,"Press and store too close")
	n.machines[4].pos=Vector3(26,0,0)
	n.machines[5].pos=Vector3(160.01,0,0)
	q=_quote(w)
	verify(not q.ready and "161 m" in q.local,"Round an excessive radius up")
	n.machines[5].pos=Vector3(160,0,0)
	verify(_quote(w).ready,"Include the full town service radius")
	n.links[202].enabled=false
	q=_quote(w)
	verify(not q.ready and "202" in q.local and "off" in q.local,"Name the disabled last mile")
	w.career.staff_ok=false
	row=_inspect(panel)
	verify(row.verb=="Crew watch" and row.aux=="Grid","Prioritise a failed watch")
	Guide.operate(panel,false)
	verify(panel.tab==4,"Open the existing Crew tab")
	w.career.staff_ok=true

func _route(w,panel)->void:
	var d:Dictionary=w.freight.transit
	d.trips=3
	d.stops={11:{"pos":Vector3(200,0,0)},12:{"pos":Vector3(380,0,0)}}
	var line:={"id":9,"a":11,"b":12,"arrivals":3,"item":"wire","enabled":true}
	d.lines[9]=line
	var q:=_quote(w)
	verify(q.ready and not q.meters and _inspect(panel).verb=="Supply plan","Three remote deliveries still need a local destination")
	d.stops[11].pos=Vector3(30,0,0)
	q=_quote(w)
	verify("Send cargo back" in Guide._arrival(w,q),"A nearby origin needs a real backhaul")
	line.return_item="ore"
	var info:={"service":"Blocked · free receiving storage"}
	var text:=Guide._supply(w,info,_quote(w))
	verify("return load" in text and "Blocked" in text,"Keep live faults visible after the quota")
	line.erase("return_item")
	line.item=""
	verify("passengers" in Guide._arrival(w,_quote(w)),"Passenger trains need a freight order")
	line.item="wire"
	d.stops[13]={"pos":Vector3(100,0,0)}
	line.calls=[{"id":13,"drop":2,"delivered":2}]
	verify("intermediate stop 013" in Guide._arrival(w,_quote(w)),"Recognise rail service to an intermediate platform")
	d.stops[12].pos=Vector3(120,0,0)
	verify("stop 012" in Guide._arrival(w,_quote(w)),"A terminal cargo stop can support the test")
	line.enabled=false
	verify("paused" in Guide._arrival(w,_quote(w)),"Resume the stopped line")
	_inspect(panel)
	Guide.operate(panel,true)
	verify(panel.page=="grid" and not w.net.grid.withheld,"Power shortcut stays separate and read-only")

func _initialize()->void:
	var w:=District.new()
	var panel:=Desk.new()
	panel.w=w
	install(w)
	if w.career.service.get("status")=="active":
		var row:=_inspect(panel)
		verify(row.verb=="End test" and "240 s" in row.description,"Live test shows the remaining delivery window")
		Guide.operate(panel,false)
		verify(w.career.service.status=="aborted" and not w.net.grid.withheld,"End test restores the source")
		_plant(w,panel)
		_route(w,panel)
	w.free()
	print("Town guidance   ",checks," checks   ",failed," failures")
	quit(int(failed>0))
