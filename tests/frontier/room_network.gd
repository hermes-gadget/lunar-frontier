extends "res://tests/frontier/room_services.gd"
## The Hearth and a furnished room share a reserve, not a pressure reading.
const Desk:=preload("res://scripts/frontier/ui/room_desk.gd")
const Support:=preload("res://scripts/frontier/ui/crew_support.gd")

class World extends Node:
	var hab
	var works:=preload("res://scripts/frontier/sim/works.gd").new()
	var career:={"housing":Housing.new()}
	var net:={"machines":{}}
	var commission:={"pending":{}}
	var freight:={"riding":false}
	var work:={"tool":""}
	var pilot:={"cargo":{}}
	var _target:=1

class Book:
	const OKAY:=Color.GREEN
	const WARN:=Color.RED
	var w:=World.new()
	var entry:={}
	func row(_id,_label,_note,body,verb,_aux,_readout,tint,data):
		entry={"body":body,"verb":verb,"tint":tint,"data":data}

func _initialize()->void:
	var b:=Book.new()
	b.w.hab=h
	install(1,"hearth",home)
	h.tick(8.,power)
	install(2,"room",room)
	install(3,"bunk",room+Vector3(-2.25,0.,3.25))
	install(4,"hearth",home+Vector3.RIGHT*48.)
	h.tick(24.,power)
	b.w.works.sites=h.pieces.duplicate(true)
	b.w.works.sites[1].label="BASE"
	b.w.works.sites[2].label="LOW TIDE"
	h.residents=[1,2,4]
	b.w.career.housing.survey(h,[1])
	check(h.working(1) and not h.working(2),"Pressurised Hearth with underfilled room")
	var snapshot:Dictionary=h.save()
	Desk.network(b,h.pieces[3])
	check(b.entry.tint==b.WARN and "LOW TIDE 002" in b.entry.body,"Warn on the berth’s own deck")
	check(b.entry.data.supply==1 and b.entry.verb=="Mark supply" and "2 crew" in b.entry.body,"Keep the supply mark and local roster")
	check("%d air units"%ceili(h.inspect(2).fill_gap-.001) in b.entry.body,"Quote only the full-pressure shortfall")
	Desk._layout(b,2,h.inspect(2))
	check("Network" in b.entry.body and "Air reserve" in b.entry.body,"Direct the operator to the supply")
	var fault:=Support.condition(b.w,"bunk")
	check("LOW TIDE 002" in fault.text and "BASE 001" in fault.text,"Crew order identifies room and source")
	check(h.save()==snapshot,"Reading the fault spends nothing")
	h.supply(1,"cartridge",1)
	Desk.network(b,h.pieces[2])
	check("Filling" in b.entry.body and not "Top up" in b.entry.body,"Never repeat the purchase during fill")
	h.tick(20.,power)
	Desk.network(b,h.pieces[3])
	check(b.entry.tint==b.OKAY and "Breathable" in b.entry.body,"Clear warning on recovery")
	h.state[1].charge=0.
	h.tick(1.)
	Desk.network(b,h.pieces[2])
	check(b.entry.tint==b.WARN and "Power offline" in b.entry.body,"Check power before requesting gas")
	b.w.free()
	print("Room network   ",n," checks   ",failures," failures")
	quit(int(failures>0))
