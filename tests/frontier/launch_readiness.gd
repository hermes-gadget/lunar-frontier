extends "res://tests/frontier/flight_checklist.gd"
## Keep the flight desk, loading sheet and selected checklist on one quote.
const View:=preload("res://scripts/frontier/ui/service_view.gd")

const Objectives:=preload("res://scripts/frontier/ui/objectives.gd")
const Plates:=preload("res://scripts/frontier/ui/objective_plates.gd")
const Programme:=preload("res://scripts/frontier/ui/programme_view.gd")

class ReceiptBook extends Book:
	var compact:=false
	func compact_instrument()->bool:return compact

func interrupted_watch()->void:
	var w:=Base.new()
	root.add_child(w)
	var b:=ReceiptBook.new()
	b.w=w
	b.page="orders"
	var p:=w.port
	for site in p.stations:w.sites[site]=p.stations[site].duplicate()
	w.career.merge({"era":8,"stable":0.,"staff_ok":false},true)
	p.flights=3
	for i in 3:p.history.append({"pad":1,"spent":Port.PARTS.duplicate()})
	var before:=p.snapshot()
	check(p.needs_watch_after_flight(),"The third receipt survives the crew outage")
	b.row("watch","Sustain crew","Restore service","","Inspect","","OPEN",b.WARN,{"watch":true})
	Objectives.row(b,{"title":"Supply the transfer","topic":"flight/mars","done":true,"note":"Complete"})
	for small in [false,true]:
		b.compact=small
		b.choose(1)
		var e:Dictionary=b.current()
		check(e.note=="Flight 03 delivered" and e.readout=="DONE" and e.verb=="Crew watch","Paid receipt points to recovery")
		check(Programme.next_stops(b,e)==["next/primary","next/aux","next/plate"],"Keep the recovery and flight log controls reachable on both layouts")
		Objectives.visit(b,e.id,false)
		check(b.current().id=="watch" and p.snapshot()==before,"Return to crew without ordering a fourth flight")
	w.career.era=9
	check(not p.needs_watch_after_flight(),"Reopen tanker contracts after completing the watch")
	b.free()
	w.queue_free()

func separated_pads()->void:
	var w:=Base.new()
	root.add_child(w)
	var b:=Book.new()
	b.w=w
	var p:=w.port
	# Port consumers use a generic network kind. The placement service
	# stores the concrete design in its site record.
	for site in p.stations:w.sites[site]=p.stations[site].duplicate()
	p.manifests[1].loading=true
	p.step(24.)
	b.open("port")
	check(b.pick("select") and b.subject()==7,"Keep the empty pad selected")
	w.net.machines[7].powered=false
	check(p.ready_site() and p.loaded() and p.loaded(1) and not p.loaded(7),"Another pad has commissioned and paid for a complete load")
	var before:=p.snapshot()
	for topic in ["flight/field","flight/load"]:
		b.rows.clear()
		b.selected=0
		Objectives.row(b,{"title":"Test","topic":topic,"done":true,"note":"Complete"})
		var e:Dictionary=b.current()
		check(e.id==topic and e.readout=="DONE" and e.details.subject=="7","Keep the credited goal's controls at pad 007")
		print("CREDIT ",topic," ",e.note," | ",e.description," | ",e.verb)
		check("001" in e.note and "007" in e.description,"Name both the earning and selected pads on "+topic)
		check("001" in Plates.flight_status(p,7,e),"Name the earning pad on the status strip")
		for action in [e.details.primary,e.details.secondary]:
			check(action.args.get("id")==7,"Do not transfer launch authority with a colony credit")
		var local:=p.flight_status()
		check(local.pad==7 and not local.ready and "007" in local.hold and local.stock.tanker==0,"Keep local power and manifest holds on 007")
		Objectives.visit(b,topic,false)
		check(b.page=="port" and b.subject()==7 and not p.in_flight(),"Review selected site without launching the loaded pad")
	check(p.snapshot()==before and p.manifests[1].paid==Port.PARTS,"Review did not change either pad")
	w.net.machines[7].powered=true
	p.manifests[7].loading=true
	p.step(24.)
	for topic in ["flight/field","flight/load"]:
		b.rows.clear()
		b.selected=0
		Objectives.row(b,{"title":"Test","topic":topic,"done":true,"note":"Complete"})
		check("007" in b.current().note and "001" not in b.current().note,"Prefer the selected site once both qualify")
	b.free()
	w.queue_free()

func run()->void:
	separated_pads()
	interrupted_watch()
	var w:=Base.new()
	root.add_child(w)
	var b:=Book.new()
	b.w=w
	var p:=w.port
	var m:Dictionary=p.manifests[7]
	m.loading=true
	w.net.machines[6].stock.hydrogen_liquid=7
	p.step(24.)
	var paid:Dictionary=m.paid.duplicate()
	b.open("port",{"id":7,"turnaround":true})
	var sample:Dictionary=b.current().details
	check(sample.goal=="fuel" and sample.pad==7 and sample.number==1,"Read selected flight")
	check("Oxygen 0" in View._fill(sample.board) and "Hydrogen 17" in View._fill(sample.board),"Independent remaining fills")
	check("Liquid hydrogen" in b.current().description,"Identify only the short liquid")
	w.net.deposit(6,"hydrogen_liquid",17)
	b.rebuild()
	check(b.current().details.board.hydrogen_liquid.missing==0 and "Hydrogen 17" in View._fill(b.current().details.board),"Local stock still needs transfer")
	w.net.machines[6].enabled=false
	w.net.machines[6].powered=false
	b.rebuild()
	check("Breaker open" in b.current().details.board.hydrogen_liquid.advice,"Name the local supply fault")
	p.open_checklist(b,7)
	check(b.current().details.site==6 and "Breaker open" in b.current().note,"Focus the failed tank")
	check(b.pick("stock_hydrogen_liquid",true) and w.pilot.pin.site==6,"Mark the stranded stock")
	check(paid==m.paid and not p.in_flight(),"Review preserves payment")
	w.net.machines[6].enabled=true
	w.net.machines[6].powered=true
	p.step(17.)
	p.flights=2
	w.career.merge({"era":8,"stable":0.,"staff_ok":false,"safe_home":1,"rooms":{"bunk":2,"mess":2}},true)
	b.open("port",{"id":7,"turnaround":true})
	check(b.current().details.goal=="support" and "Cultivation rack" in b.current().description,"Direct crew to missing service")
	w.career.staff_ok=true
	w.career.rooms.greenhouse=3
	w.career.stable=259.8
	b.rebuild()
	check(b.current().details.goal=="crew" and "41 more" in b.current().description,"Round remaining watch up")
	w.career.stable=300.
	b.rebuild()
	check("Mars departure" in b.current().description and "Replays" in b.current().description,"Distinguish earned delivery and replay")
	check(b.pick("watch") and b.current().id=="launch" and b.subject()==7 and not p.in_flight(),"Explicit authorisation on the quoted pad")
	check(m.paid==p.PARTS and p.manifests[1].stock.is_empty(),"Preserve both manifests")
	b.free()
	w.queue_free()
	await process_frame
	print("Launch readiness   %d checks   %d failures"%[checks,failed])
	quit(int(failed>0 or checks<12))
