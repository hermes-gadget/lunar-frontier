extends SceneTree
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Line:=preload("res://scripts/frontier/sim/first_line.gd")
var checks:=0
var errors:=0

func check(value:bool,title:String)->void:
	checks+=1
	if value:return
	errors+=1
	push_error(title)

func _init():
	_supply()
	var net:=Network.new()
	for i in 2:
		var a:=1+i*4
		var p:=Vector3(0.,0.,float(i)*50.)
		check(net.add(a,"digger",p,0.,"ore"),"Add iron mine")
		check(net.add(a+1,"press",p+Vector3.RIGHT*12.,0.),"Add press")
		check(net.add(a+2,"depot",p+Vector3.RIGHT*25.,0.),"Add receiving depot")
		check(net.add(a+3,"solar",p+Vector3.BACK*9.,0.),"Add solar")
		check(net.machines[a+1].recipe=="press","First press starts on frames")
	check(Line.trace(net)=={"press":2,"digger":0,"depot":0},"No inferred connections")
	check(Line.material_routes(Line.trace(net)).name=="Connect the line","Teach links before the first route")
	check(net.wire(12,"belt",1,2)=="","Install iron feed")
	var partial:=Line.material_routes(Line.trace(net))
	check(partial.note=="Press OUT to depot IN" and "depot IN" in partial.short,"Show only the missing depot leg at both heights")
	check(net.wire(13,"lift",6,7)=="","Separate lift")
	net.links[12].enabled=false
	partial=Line.material_routes(Line.trace(net))
	check(partial.note=="Miner OUT to press IN" and "press IN" in partial.short,"An existing output needs the iron leg")
	net.links[12].enabled=true
	var separate:=Line.trace(net)
	check(not (separate.digger and separate.depot),"Two separate half-lines never display as complete")
	check(Line.material_routes(separate).verb=="Connect","Split lines still offer to connect")
	check(net.add(9,"junction",Vector3(6.,0.,55.),0.),"Insert a splitter")
	check(net.wire(15,"belt",5,9)=="","Start feeder")
	check(net.wire(16,"belt",9,6)=="","Finish feeder")
	check(Line.trace(net)=={"press":6,"digger":5,"depot":7},"Trace through splitter and lift")
	var complete:=Line.material_routes(Line.trace(net))
	check(complete.name=="Material routes linked" and complete.verb=="Tools","Keep routing tools available once physically linked")
	check("linked" in complete.info and "linked" in complete.short and "Power" in complete.note,"Connected routes do not claim the grid works")
	net.links[16].enabled=false
	check(not Line.trace(net).depot,"Disabled link breaks continuity")
	check(Line.material_routes(Line.trace(net)).verb=="Connect","Reopen guidance for a disconnected line")
	net.links[16].enabled=true
	net.links[16].filter="basalt"
	check(not Line.trace(net).depot,"Incompatible filter breaks continuity")
	net.links[16].filter=""
	net.machines[2].stock={"basalt":1}
	check(net.configure(2,"basalt_tiles")=="","Select basalt process")
	check(net.wire(22,"power",4,2)=="","Power the basalt press")
	for tick in 115:net.step(.1)
	check(net.produced.get("tiles",0)==2 and not net.produced.get("frame",0),"A paid ten-second basalt run yields two tiles and no frame credit")
	check(net.recipes.tiles.inputs.has("ore") and net.recipes.tiles.outputs.tiles==2,"Retain iron tile option")
	check(net.recipes.tiles.name.ends_with("Iron") and net.recipes.basalt_tiles.name.ends_with("Basalt"),"Distinguish tile routes before switching a press")
	print("First line   %d checks   %d failures"%[checks,errors])
	quit(int(errors!=0))

func _supply():
	var net:=Network.new()
	net.add(1,"digger",Vector3.ZERO,0.,"ore")
	net.add(2,"solar",Vector3.RIGHT*12.,0.)
	net.add(3,"press",Vector3.BACK*10.,0.)
	check(Line.outage(net).is_empty(),"No power lesson before a real outage")
	net.step(.5,1.)
	var gap:=Line.outage(net)
	check(gap.get("id")==1 and gap.get("cable",false) and gap.get("info","").contains("separate grid"),"A disconnected mine needs a lead, not another panel")
	check("001" in gap.info and "002" not in gap.info,"Name the load without directing the player to an arbitrary array")
	check(net.wire(4,"power",2,1)=="","Connect the array")
	net.step(.5,1.)
	check(Line.outage(net).get("id")==3,"An unpowered press still needs its own connection")
	net.wire(5,"power",1,3)
	net.step(.5,0.)
	gap=Line.outage(net)
	check(gap.get("reason")=="Ridge shadow" and not gap.get("cable",true),"Ridge shadow on a complete circuit")
	net.step(.5,1.)
	check(Line.outage(net).is_empty(),"Restored service clears the hint")
