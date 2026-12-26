extends "res://tests/sim/yard.gd"
const Turn:=preload("res://scripts/sim/turnout.gd")
const Line:=preload("res://scripts/sim/production.gd")
var base:=Vector3.ZERO
var source:=0
var branch:=0
var deck:=0
var receiver:=0
var route:=0
var through:=0
var transfer:=0


func setup_split() -> void:
	yard.setup(terrain,rocks,true,true)
	base=terrain.site("Departure Terrace")
	source=install("depot",base.x-9.,base.z)
	deck=install("junction",base.x,base.z)
	receiver=install("depot",base.x+9.,base.z)
	branch=install("depot",base.x,base.z+9.,-PI*.5)
	var bank:=install("battery",base.x+4.,base.z-9.)
	if failures: return
	yard.units[bank].energy=.9
	for id in [source,deck,receiver,branch]: yard.wire(bank,id)
	route=yard.rail(source,deck)
	check(route>0,"Inlet A "+yard.last_error)
	through=yard.rail(deck,receiver)
	check(through>0,"Through B "+yard.last_error)
	transfer=yard.rail(deck,branch)
	check(transfer>0,"Branch C "+yard.last_error)
	if failures: return
	check(yard.lines[through].outlet=="B" and yard.lines[transfer].outlet=="C","Port assignments")
	check(yard.rail(branch,deck)<0,"No double assignment to port C")
	yard.tick(4.5)


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	setup_split()
	if failures:
		quit(1)
		return
	yard.units[source].stock={"glass":6,"titanium":6}
	yard.lines[transfer].filter="glass"
	var saw:=false
	for i in 400:
		yard.tick(.25)
		var m: Dictionary=yard.units[deck]
		var pose:=Turn.pose(m,.1)
		check(Line.count(m.stock)<=1,"Exclusive deck")
		check(m.stock.is_empty()==m.deck.is_empty(),"One owner")
		if pose.payload!="":
			check(pose.frame.is_finite(),"Loaded pose")
			if pose.angle<-.1 and pose.angle>-1.49 and m.deck.state=="turn":
				check(pose.frame.origin.length()<.001,"Rotation only at centre")
				if not saw:
					saw=true
					var snap:=yard.snapshot()
					yard.toggle(deck)
					yard.tick(5.)
					var stopped:=Turn.pose(m,0.)
					check(stopped.angle==m.angle and m.deck.state=="turn","Power loss preserves position")
					yard.restore(bytes_to_var(var_to_bytes(snap)))
					var reload:=Turn.pose(yard.units[deck],.1)
					check(reload.frame.is_equal_approx(pose.frame),"Restore deck pose")
		check(stock("glass")==6 and stock("titanium")==6,"Conservation across turnout")
	check(saw,"Observe branch rotation")
	check(yard.units[branch].stock=={"glass":6},"Filtered outlet")
	check(yard.units[receiver].stock=={"titanium":6},"Fallback outlet")
	yard.lines[transfer].filter=""
	yard.units[source].stock={"valves":10}
	yard.tick(78.)
	check(yard.units[receiver].stock.get("valves",0)==5 and yard.units[branch].stock.get("valves",0)==5,"Balanced split")
	yard.dismantle(branch)
	branch=install("depot",base.x,base.z+9.,PI*.5)
	yard.wire(deck,branch)
	transfer=yard.rail(branch,deck)
	check(transfer>0,"Merge port")
	if transfer>0:
		yard.tick(3.)
		check(yard.lines[transfer].inlet=="C" and yard.units[deck].merge,"Merge direction")
		yard.units[source].stock={"ilmenite":8}
		yard.units[branch].stock={"silica":8}
		var both:=0
		for i in 500:
			yard.tick(.25)
			var out: Dictionary=yard.units[receiver].stock
			if both==0 and out.has("silica") and out.has("ilmenite"): both=i
			check(stock("silica")==8 and stock("ilmenite")==8,"Merge conservation")
		print("First two distinct merge loads at ",.25*both," s | ",yard.units[receiver].stock)
		check(both>0 and both<84,"No branch starvation")
		check(yard.units[receiver].stock.get("silica",0)==8 and yard.units[receiver].stock.get("ilmenite",0)==8,"Full merge")
	print("Turnout. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
