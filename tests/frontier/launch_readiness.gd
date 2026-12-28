extends "res://tests/frontier/flight_checklist.gd"
## Keep the flight desk, loading sheet and selected checklist on one quote.
const View:=preload("res://scripts/frontier/ui/service_view.gd")

func run()->void:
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
