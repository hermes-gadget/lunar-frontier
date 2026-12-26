extends "res://tests/sim/yard.gd"
## Two ordinary suppliers merge through one deck before a three-level D01.
## The downstream tool is attached separately for reversible workshop runs.
const Feed:=preload("res://scripts/sim/feed.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Work:=preload("res://scripts/sim/work_orders.gd")
const Archive:=preload("res://scripts/storage/archive.gd")
var left:=0
var branch:=0
var table:=0
var hub:=0
var tool:=0
var source:=0
var outlet:=0
var initial:={}


func setup_row() -> void:
	yard.setup(terrain,rocks,true,true)
	var p:=terrain.site("Departure Terrace")
	left=install("depot",p.x-9.,p.z)
	branch=install("depot",p.x,p.z+9.,PI*.5)
	table=install("junction",p.x,p.z)
	hub=install("depot",p.x+9.,p.z)
	tool=install("press",p.x+18.,p.z)
	var store:=install("thermal",p.x+4.,p.z-9.)
	if failures:return
	yard.units[store].energy=4.
	for id:int in [left,branch,table,hub,tool]:check(yard.wire(store,id)>0,"Connect power")
	source=yard.rail(left,table)
	var side:=yard.rail(branch,table)
	outlet=yard.rail(table,hub)
	check(mini(mini(source,side),outlet)>0,"Connect a live merge")
	yard.tick(8.)
	initial=yard.snapshot()


func saves() -> void:
	check(Archive._yard(initial) and not initial.units[hub].has("intake"),"Earlier save has no policy key")
	yard.restore(initial)
	for i in 3:
		if i:check(yard.improve(hub)==i+1,"Expand storage")
		var limits:Dictionary=Feed.intake(yard,hub).limits
		check(limits.reserve==[18,24,36][i],"Scale the reserve per upgrade")
		for key:String in Catalog.SEAMS:
			check(limits.targets[key]==[24,36,48][i],"Automatic buffer for "+key)
	check(Feed.configure(yard,hub,{"ore":0,"basalt":39,"reserve":50}),"Custom limits")
	check(not Feed.configure(yard,tool,{"ore":0}),"Reject edits on production machines")
	var saved:=yard.snapshot()
	check(Archive._yard(saved),"Custom save is valid")
	for invalid in [{"reserve":-1},{"reserve":217},{"seal":8},{"ore":"10"},{"ice":1.25},{"fill":3},[]]:
		var bad:=saved.duplicate(true)
		bad.units[hub].intake=invalid
		check(not Archive._yard(bad),"Reject malformed policy "+str(invalid))
	var wrong:=saved.duplicate(true)
	wrong.lines[source].intake={"reserve":0}
	check(not Archive._yard(wrong),"Only depots own intake policy")
	yard.restore(bytes_to_var(var_to_bytes(saved)))
	var budget:=Feed.intake(yard,hub)
	check(budget.free==166 and budget.left.ore==0 and budget.left.basalt==39,"Persistent explicit limits")
	check(Feed.configure(yard,hub,{}) and not yard.units[hub].has("intake"),"Restore adaptive defaults")
	check(Feed.intake(yard,hub).free==180,"Expanded depot reserves two rover trips plus spares")


func arrivals() -> void:
	yard.restore(initial)
	yard.units[left].stock={"ore":38}
	yard.units[branch].stock={"ice":38}
	yard.tick(310.)
	var h:Dictionary=yard.units[hub]
	check(h.stock=={"ore":24,"ice":24},"Independent raw targets")
	check(yard.lines[source].duty=="target" and "target" in Feed.holding(yard,source),"Explain a target hold at origin")
	check(yard.units[table].deck.is_empty(),"No stranded deck load")
	yard.units[left].stock.frame=24
	yard.tick(70.)
	check(h.stock.frame==6 and Line.room(h,"ice")==18,"General freight respects the physical reserve")
	check(yard.lines[source].duty=="reserve" and "18 slots reserved" in Feed.holding(yard,source),"Explain a reserve hold")
	yard.truck.ilmenite=8
	check(yard.put(hub,"ilmenite",Vector3.ZERO,h.position,true)==8,"Kestrel returns a full ilmenite trip")
	check(Line.room(h,"ice")==10 and yard.truck.is_empty(),"Manual deposits can use the reserve")
	yard.tick(12.)
	check(Line.count(h.stock)==62,"No automatic use of remaining headroom")
	check(Feed.configure(yard,hub,{"fill":true}),"Explicit fill")
	yard.tick(125.)
	check(Line.count(h.stock)==72 and Line.room(h,"ore")==0,"Intentional full use of storage")
	check(stock("ore")==38 and stock("ice")==38 and stock("frame")==24 and stock("ilmenite")==8,"No creation or loss")
	var original:Dictionary=h.stock.duplicate()
	check(Feed.configure(yard,hub,{"reserve":60,"ore":0,"ice":0}),"Lower overfull targets")
	yard.tick(12.)
	check(h.stock==original and yard.caches.is_empty(),"No eviction into loose inventory")
	check(yard.take(hub,"ilmenite",Vector3.ZERO,h.position,true)==8,"Recover a full depot")
	yard.tick(40.)
	check(Line.count(h.stock)==64 and yard.truck.ilmenite==8,"Limits protect the space just cleared")


func merge_reservation() -> void:
	yard.restore(initial)
	yard.units[hub].stock={"frame":53}
	yard.units[left].stock={"ice":9}
	yard.units[branch].stock={"ice":9}
	var committed:=false
	for i in 48:
		yard.tick(.25)
		if not yard.units[table].deck.is_empty():
			committed=true
			break
	check(committed and stock("ice")==18,"One physical load on the turnout")
	check(yard.units[left].stock.ice+yard.units[branch].stock.ice==17,"Both approaches share the final slot")
	check(Feed.configure(yard,hub,{"ice":0,"reserve":72}),"Close arrivals mid-turn")
	var saved:=yard.snapshot()
	yard.restore(saved)
	check(Feed.intake(yard,hub).travelling=={"ice":1},"Restore the committed load once")
	yard.tick(31.)
	check(yard.units[hub].stock.ice==1 and yard.lines[outlet].delivered==1,"Clear an earlier reservation through tighter limits")
	check(yard.units[table].deck.is_empty() and stock("ice")==18,"Do not leave a load on the deck")
	check(Feed.configure(yard,hub,{"reserve":14,"ice":3}),"Raise target")
	yard.tick(55.)
	check(yard.units[hub].stock.ice==3 and stock("ice")==18,"Automatic replenishment resumes")


func workshop() -> void:
	yard.restore(initial)
	var edge:=yard.rail(hub,tool)
	check(edge>0,"Connect shuttles")
	yard.units[left].stock.ore=32
	yard.units[branch].stock.ice=12
	check(Work.start(yard,hub,{"ore":26},"Bulk feed"),"Request more than the standing ore target")
	yard.tick(245.)
	check(yard.jobs[hub].completed and yard.units[hub].stock=={"ore":26},"Active work request supersedes default without admitting unrelated freight")
	yard.restore(initial)
	edge=yard.rail(hub,tool)
	yard.units[left].stock.ore=9
	yard.units[hub].stock.ice=51
	yard.units[tool].stock.frame=2
	check(Feed.configure(yard,hub,{"ore":0}),"Stop raw feed")
	check(Work.start(yard,hub,{"frame":3},"More frames"),"Start alongside passive tool stock")
	var room:=Feed.intake(yard,hub)
	check(room.free==1 and room.returning==2,"Both returning tool loads already use forecast slots")
	yard.tick(.25)
	var state:=yard.snapshot()
	check(Archive._yard(state) and state.lines[edge].cars.size()==1,"Save on the reversing track")
	yard.restore(state)
	check(Feed.intake(yard,hub).returning==2,"No double count between line and platform")
	yard.tick(28.)
	check(yard.units[hub].stock.frame==2 and yard.units[left].stock.ore==9,"Allow returns through closed imports")
	check(yard.jobs[hub].raw.ore==2 and not yard.jobs[hub].completed,"Explicit cap holds requested fresh ore")
	check(Feed.configure(yard,hub,{"reserve":17}),"Make room for the pair")
	yard.tick(70.)
	check(yard.jobs[hub].completed and yard.units[hub].stock.frame==3,"Workshop receives both feeds and returns the panel")
	check(yard.units[left].stock.ore==7 and yard.units[table].deck.is_empty(),"Requested ore only")
	check(yard.units[hub].stock.ice==51 and yard.caches.is_empty(),"Unrelated cargo remains untouched")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	setup_row()
	if not failures:saves()
	if not failures:arrivals()
	if not failures:merge_reservation()
	if not failures:workshop()
	print("Depot intake. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
