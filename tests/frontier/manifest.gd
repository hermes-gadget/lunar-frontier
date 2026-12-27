extends SceneTree
## A pre-list colony can still be opened without leaking a list from a
## previously loaded slot. Malformed entries must never reach the planner.
const Pilot:=preload("res://scripts/frontier/sim/pilot_record.gd")
var cases:=0
var failed:=0

func check(ok:bool,label:String)->void:
	cases+=1
	if not ok:
		failed+=1
		push_error(label)

func _init()->void:
	var p:=Pilot.new()
	var old:=p.snapshot()
	old.erase("packing")
	check(Pilot.valid(old),"Save from before packing lists")
	p.packing={"design/solar":100,"item/plate":9999}
	p.checklist={"packing":true,"portable":true}
	var record:=p.snapshot()
	check(Pilot.valid(record),"Full building and item counts")
	p.packing.clear()
	check(record.packing.size()==2,"Separate snapshot")
	p.restore(record)
	check(p.packing["design/solar"]==100 and p.checklist.packing,"Pinned packing list survives load")
	p.restore(old)
	check(p.packing.is_empty() and p.checklist.is_empty(),"Loading an old slot clears the list")
	for bad in [null,[],0,{"design/battery":101},{"item/ore":10000},{"item/ice":0},
		{"item/silica":-1},{"item/":1},{"design/wire/2":1},{"item/ore":2.0},{"other/a":4},
		{"item/wire":true},{7:1},{"item/plate":"2"},{"item/plate":NAN}]:
		var wrong:=record.duplicate(true)
		wrong.packing=bad
		check(not Pilot.valid(wrong),"Reject a malformed packing entry")
		wrong.packing={}
		wrong.checklist={"trip":bad}
		check(not Pilot.valid(wrong),"Reject a malformed trip")
	p.packing={"item/cell":3,"item/wire":4,"design/battery":1}
	p.checklist={"trip":p.packing.duplicate()}
	p.cargo={"cell":2}
	check(p.take("cell",1)==1 and p.checklist.trip["item/cell"]==3,"Taking without using cannot complete a line")
	check(p.consume("cell",3)==1 and p.checklist.trip["item/cell"]==2,"Only count consumed stock")
	var saved:=p.snapshot()
	check(Pilot.valid(saved),"Valid partial trip")
	p.credit("design/battery",2)
	p.credit_supplies({"wire":3,"plate":8})
	check(p.checklist.trip=={"item/cell":2,"item/wire":1},"Real loose parts and buildings are separate entries")
	check(p.packing==saved.packing and p.packing["item/cell"]==3,"Retain the packing list")
	p.restore(saved)
	check(p.checklist.trip=={"item/cell":2,"item/wire":4,"design/battery":1},"Restore the partial order")
	p.credit("design/battery",1)
	p.credit_supplies({"wire":4,"cell":2})
	check(p.checklist.is_empty() and p.packing["item/cell"]==3,"Complete one trip without consuming the template")
	check(saved.checklist.trip.size()==3,"A resumed trip leaves the source snapshot alone")
	p.checklist={"item":"hauler","n":2}
	p.credit_supplies({"hauler":1})
	check(p.checklist.n==1,"Partial installation reduces an item pin")
	p.credit_supplies({"hauler":1})
	check(p.checklist.is_empty(),"Complete the same pin")
	p.checklist={"packing":true}
	p.credit_supplies({"cell":8})
	check(p.checklist=={"packing":true},"Live packing bill remains recurring")
	print("Packing archive   %d checks   %d failures"%[cases,failed])
	quit(1 if failed else 0)
