extends SceneTree
const Hab := preload("res://scripts/frontier/hab/habitat.gd")
var h=Hab.new()
var n:=0
var failures:=0

func check(p:bool,desc:String)->void:
	n+=1
	if not p:
		failures+=1
		push_error(desc)

func _initialize()->void:
	var home:Vector3=h.snap("hearth",Vector3.ZERO)
	check(absf(home.y-.9)<.25,"home datum")
	var p:={"id":1,"kind":"hearth","pos":home}
	check(h.validate(p)=="","valid Hearth")
	h.place(p)
	h.tick(7)
	check(h.breathable(h.inside(1)),"suit off indoors")
	check(not h.breathable(h.entry(1)),"vacuum outdoors")
	check(h.demand()[1]>1,"power")
	check(h.can_remove(1,[h.inside(1)])!="","interlocked demolition")
	var centre:=home+Vector3.FORWARD*6.8
	check(h.lock_control(1,h.entry(1)).message=="Open outer hatch","label from vacuum")
	var against_outer:=centre+Vector3.FORWARD*2.05
	var closed:Dictionary=h.lock_control(1,against_outer)
	check(closed.enabled and closed.message=="Open outer hatch","Can request entry pressed against a closed hatch")
	for side in [-1.,1.]:
		var rail:Dictionary=h.lock_control(1,against_outer+Vector3.RIGHT*1.6*side)
		check(rail.get("ramp",false) and not rail.enabled,"Guide the approach before offering to open a hatch from behind the rail")
	h.interact(1,h.entry(1))
	h.tick(1)
	check(h.state[1].outer>.95 and not h.breathable(centre),"outer opens")
	var crossing:Dictionary=h.lock_control(1,against_outer)
	check(not crossing.enabled and crossing.message=="Step through the hatch","Walk prompt only through an open hatch")
	check(crossing.crossing.point.is_equal_approx(centre),"Outer threshold points to the airlock, never back to the apron")
	for side in [-1.,1.]:
		var side_view:Dictionary=h.lock_control(1,against_outer+Vector3.RIGHT*1.6*side)
		check(side_view.get("ramp",false) and not side_view.enabled,"From beside the rail, guide the player around to the foot")
	check(not h.lock_control(1,h.entry(1)).enabled,"walk in when door is open")
	h.tick(8,{},[centre])
	check(h.lock_control(1,centre).message=="Pressurise and enter" and h.lock_control(1,centre).enabled,"held door still offers the next action")
	h.interact(1,centre)
	check(not h.lock_control(1,centre).has("crossing"),"No walking direction while the door is closing")
	for i in 40:
		h.tick(.1,{},[centre])
		check(not (h.state[1].inner>0 and h.state[1].outer>0),"no double-open")
	check(h.state[1].inner>.95 and h.breathable(centre),"inner opens")
	check(h.lock_control(1,centre).exit_hint.contains("cabin"),"leave the lock for the breathable room")
	var inside:Dictionary=h.lock_control(1,centre).crossing
	check(inside.point.z>centre.z+1.85 and inside.label=="Walk into the cabin","After cycling, aim beyond the inner hatch")
	var doorway:=centre+Vector3.BACK*1.7
	check(h.lock_control(1,doorway).crossing==inside,"Keep the destination while the boots straddle the threshold")
	h.interact(1,h.inside(1))
	check(h.lock_control(1,doorway).crossing.point.is_equal_approx(centre),"Leaving the cabin, walk to the airlock control")
	check(h.lock_control(1,centre+Vector3.BACK*2.05).message!="Step through the hatch" or h.state[1].inner>=.999,"No false entry on the cabin side")
	h.tick(1)
	h.interact(1,centre)
	for i in 40:h.tick(.1,{},[centre])
	check(h.state[1].outer>.95 and not h.breathable(centre),"exit")
	var exit_path:Dictionary=h.lock_control(1,centre).crossing
	check(exit_path.point.z<centre.z-1.85 and exit_path.label=="Walk onto the ramp","Egress points outside after recovery")
	check(h.lock_control(1,against_outer).crossing==exit_path,"Walking out never points back to the airlock")
	check(is_equal_approx(h.state[1].reserve+h.zones[1].air+h.state[1].chamber,300.),"closed gas cycle")
	var port:Vector3=h.snap("corridor",home+Vector3.BACK*6)
	var pipe:={"id":2,"kind":"corridor","pos":port}
	check(is_equal_approx(port.z,home.z+7),"snap collar")
	check(h.validate(pipe)=="","corridor clear "+h.validate(pipe))
	h.place(pipe)
	h.tick(4)
	check(h.accessible(1,2) and h.breathable(port),"rear links")
	var room:={"id":3,"kind":"room","pos":h.snap("room",port+Vector3.BACK*6)}
	check(h.validate(room)=="","room snap")
	h.place(room)
	h.tick(12)
	check(not h.breathable(room.pos) and h.breathable(home),"limited air")
	check(h.supply(3,"cartridge",1)==1,"supply")
	h.tick(12)
	check(h.breathable(room.pos),"expansion")
	var lamp:={"id":4,"pos":room.pos,"kind":"lab"}
	check(h.validate(lamp)=="","room furniture "+h.validate(lamp))
	h.place(lamp)
	h.tick(1)
	check("lab" in h.room_functions(3),"analysis")
	check(h.can_remove(3)!="","do not orphan furniture")
	var restored=Hab.new()
	restored.restore(h.save())
	check(restored.breathable(room.pos) and restored.state[1].charge==h.state[1].charge,"save")
	h.tick(20000)
	check(not h.breathable(home),"prolonged outage")
	check(h.supply(1,"cell",1)==1,"recharge")
	h.tick(1000)
	check(h.breathable(home),"recovery")
	h.state[1].reserve=0.
	h.state[1].charge=0.
	h.tick(2)
	check("Hand crank" in h.interact(1,h.inside(1)),"manual egress")
	for i in 100:h.tick(.1,{},[h.inside(1)])
	check(h.state[1].inner>.95 and h.state[1].outer==0.,"manual opening from home")
	check(h.blueprint([2,3],port).parts.size()==2,"blueprint")
	check(h.stamp(h.blueprint([2,3],port),Vector3.ZERO,1)[1].pos==Vector3.RIGHT*6,"rotation")
	h=Hab.new()
	_hall()
	print("Habitation ",n," checks, ",failures," failures")
	quit(1 if failures else 0)

func _hall()->void:
	var id:=1
	for x in 8:
		for z in 8:
			h.place({"id":id,"kind":"pressure_floor","pos":Vector3(x*8,0,z*8)})
			id+=1
			h.place({"id":id,"kind":"pressure_roof","pos":Vector3(x*8,12,z*8)})
			id+=1
		for y in 3:
			for offset in [-4,60]:
				h.place({"id":id,"kind":"pressure_wall","pos":Vector3(x*8,y*4,offset)})
				id+=1
				h.place({"id":id,"kind":"pressure_wall","pos":Vector3(offset,y*4,x*8),"yaw":1})
				id+=1
	var wall:=id-1
	var opening:Dictionary=h.pieces[wall].duplicate()
	h.place({"id":id,"kind":"air_plant","pos":Vector3.ZERO})
	var info:Dictionary=h.inspect(id)
	check(info.volume==49152 and info.leak==null,"hall volume and closure")
	check(info.deficit==61440,"reserve 25%")
	h.supply(id,"air",615)
	h.tick(2000,{id:true})
	check(h.breathable(Vector3(3.1,8.7,5.2)),"hall breathable")
	check(is_equal_approx(h.demand()[id],197.108),"hall kW")
	check(h.can_remove(wall,[Vector3.ZERO])!="","occupied interlock")
	h.remove(wall)
	h.tick(2,{id:true})
	check(not h.breathable(Vector3.ZERO) and h.inspect(id).leak!=null,"breach")
	h.place(opening)
	h.tick(1000,{id:true})
	check(h.breathable(Vector3.ZERO),"repaired")
	for x in 8:
		for y in 3:
			h.place({"id":300+x*3+y,"kind":"pressure_wall","pos":Vector3(x*8,y*4,28)})
	h.tick(.1,{id:true})
	var a:int=h.zone_at(Vector3.ZERO)
	var b:int=h.zone_at(Vector3(0,0,35))
	check(a!=b and is_equal_approx(h.zones[a].air+h.zones[b].air,49152.),"partition conserves gas")
	h.remove(300)
	h.tick(.1,{id:true})
	check(h.zone_at(Vector3.ZERO)==h.zone_at(Vector3(0,0,35)) and is_equal_approx(h.inspect(id).air,49152.),"join conserves gas")
	h.remove(17)
	h.place({"id":17,"kind":"bulkhead","pos":Vector3(0,0,-4)})
	var lock:={"id":500,"kind":"airlock","pos":h.snap("airlock",Vector3(0,0,-6))}
	check(h.validate(lock)=="","dock hallway lock "+h.validate(lock))
	h.place(lock)
	h.tick(.5,{id:true})
	check(h.accessible(17,0)==false,"closed docking wall")
	h.interact(500,Vector3(0,0,-3))
	for i in 50:h.tick(.1,{id:true})
	check(h.state[500].inner>.95 and h.accessible(17,0),"inner lock controls bulkhead")
