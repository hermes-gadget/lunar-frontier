extends SceneTree
## The selected partition, fill estimate and every opening come from the
## real solver. No world, graphics driver or player profile is needed.
const Hab:=preload("res://scripts/frontier/hab/habitat.gd")
const Refit:=preload("res://scripts/frontier/hab/retrofit.gd")
const Sheet:=preload("res://scripts/frontier/ui/refit_sheet.gd")
const Section:=Sheet.Section
const Hall:=preload("res://scripts/frontier/sim/hall_plans.gd")
var count:=0
var failures:=0
var base:=Vector3(-233.25,17.5,846.75)

class HabitatWorld extends Node:
	var hab:=Hab.new()
	var net:={"links":{},"revision":0}
	var next_id:=100

func check(ok:bool,label:String)->void:
	count+=1
	if not ok:
		failures+=1
		push_error(label)

func panel(kind:String,offset:=Vector3.ZERO,yaw:=0)->Dictionary:
	return {"kind":kind,"pos":base+offset,"yaw":yaw,"color":0}

func shell(rated:bool)->Array:
	var parts:=[]
	for x in [-4,4]:
		for z in [-4,4]:
			parts.append(panel("pressure_floor" if rated else "deck",Vector3(x,0,z)))
			parts.append(panel("pressure_roof" if rated else "roof",Vector3(x,8,z)))
	for y in [0,4]:
		for side in [-8,8]:
			for x in [-4,4]:
				parts.append(panel("pressure_wall" if rated else "wall",Vector3(x,y,side)))
				parts.append(panel("pressure_wall" if rated else "wall",Vector3(side,y,x),1))
	return parts

func _build(h,parts:Array)->void:
	for i in parts.size():
		parts[i].id=i+1
		h.place(parts[i])
	h.tick(0.)

func _live()->void:
	var w:=HabitatWorld.new()
	var h:=w.hab
	var parts:=shell(true)
	parts[9].kind="pressure_port"
	parts[12].kind="bulkhead"
	parts.append(panel("air_plant",Vector3(-2.,0.,3.)))
	_build(h,parts)
	var b:={"w":w,"context":{}}
	var info:=h.inspect(25)
	var g:=Section.section(b,"live",25)
	check(info.volume==2048. and info.leak==null,"16 × 16 × 8 m room sealed")
	check(g.walls.size()==16 and g.floors.size()==4 and g.roofs.size()==4,"Draw two stacked storeys")
	check(g.bounds.size==Vector3(16.,8.,16.),"Cut uses the actual pressure dimensions")
	check(g.hatches.size()==1 and g.hatches[0].id==13,"Ground-floor dock")
	check(g.ports==[parts[9].pos+Vector3.UP*2.] and g.plants[0]==h.bounds(parts[24]),"Cable and plant locations")
	check(info.fill_gap==2048. and info.deficit==2560. and is_equal_approx(info.kw,15.086),"Fill and reserve are distinct")
	h.supply(25,"air",26)
	h.tick(82.,{25:true})
	info=h.inspect(25)
	check(info.commissioned and is_equal_approx(info.kw,8.692) and info.reserve==552.,"Operating demand excludes the idle pump")
	check(is_same(g,Section.section(b,"live",25)),"Do not rebuild geometry at each pressure change")
	check(Section._state(h,25,info)=="Breathable","Live state after filling")
	h.remove(24)
	h.remove(9)
	h.tick(.1,{25:true})
	info=h.inspect(25)
	var open:=Section.section(b,"live",25)
	check(not is_same(open,g) and open.gaps.size()==2 and open.spans.size()==2,"Rebuild both openings")
	check(open.focus in open.gaps and open.side in ["East","North"],"Ring the run containing the solver pin")
	check(Section._state(h,25,info)=="Venting","An opening overrides residual pressure")
	for i in [8,23]:
		var center:Vector3=parts[i].pos+Vector3.UP*2.
		var size:=Vector3(8.,4.,0.) if i==8 else Vector3(0.,4.,8.)
		check(center in open.gaps and AABB(center-size*.5,size) in open.spans,"Exact missing face at "+str(center))
	var plot:=Section.Cut.new()
	var rect:=Rect2(23.,31.,442.,268.)
	plot.fit(rect,open)
	for i in 8:check(rect.grow(.1).has_point(plot.point(open.bounds.get_endpoint(i))),"Projection fits the available plot")
	h.place(parts[23])
	h.place(parts[8])
	h.tick(2.,{25:true})
	check(not Section.section(b,"live",25).gaps,"No stale marks after resealing")
	check(Section.Recovery.set_hold(h,25,true,[])=="","Start recovery")
	check(Section._state(h,25,h.inspect(25))=="Recovering","Recovery stays distinct from filling")
	h.tick(84.,{25:true})
	check(Section._state(h,25,h.inspect(25))=="Vacuum hold","Dry maintenance remains isolated")
	var lock:=panel("airlock",Vector3(-4.,0.,10.),2)
	lock.id=26
	h.place(lock)
	h.tick(0.)
	var attached:=Section.section(b,"live",26)
	check(h.owners[26]==h.owners[25] and attached.hatches.size()==2,"Show one inner hatch at the docking wall")
	check(attached.bounds.size.z==20. and Section._size(attached)=="16 × 16 × 8 m","Exclude the attached chamber from hall dimensions")
	w.free()

func _partition()->void:
	var h:=Hab.new()
	var parts:=[panel("pressure_floor"),panel("pressure_roof",Vector3.UP*4.)]
	for i in 4:parts.append(panel("pressure_wall",h.turn(Vector3.FORWARD*4.,i),i))
	parts.append(panel("pressure_wall",Vector3.RIGHT,1))
	parts.append(panel("air_plant",Vector3.LEFT*2.))
	parts.append(panel("air_plant",Vector3.RIGHT*2.5))
	_build(h,parts)
	for id in [8,9]:
		var g:=Section.Geometry.new()
		g.live(h,id)
		var width:=5. if id==8 else 3.
		check(g.bounds.size==Vector3(width,4.,8.) and g.walls.size()==4,"Clip to one side of the partition")
		check(g.floors.size()==1 and g.floors[0].size.x==width and g.roofs[0].size.x==width,"Clip the shared deck and canopy too")
		check(g.plants.size()==1 and g.plants[0]==h.bounds(parts[id-1]),"Exclude the neighbouring plant")
	h.remove(3)
	h.tick(0.)
	var left:=Section.Geometry.new()
	left.live(h,8)
	check(left.spans==[AABB(base+Vector3(-4.,0.,-4.),Vector3(5.,4.,0.))],"Odd-width opening stops at the partition")
	h.remove(2)
	h.tick(0.)
	var orphan:=Section.Geometry.new()
	orphan.live(h,1)
	check(orphan.floors.size()==1 and not orphan.roofs and not orphan.walls,"No invented roof or walls after removing the canopy")

func _plans()->void:
	var w:=HabitatWorld.new()
	var parts:=shell(false)
	parts.remove_at(23)
	parts.remove_at(8)
	var before:=w.hab.save()
	var q:=Hall.inspect(w,parts)
	var g:=Section.Geometry.new()
	g.planned(w,{"parts":parts,"report":q})
	check(g.gaps==q.openings and g.spans.size()==2,"Project both proposed wall openings")
	check(w.hab.save()==before,"No atmosphere edits or ghost pressure")
	parts=shell(false)
	parts.remove_at(1)
	q=Hall.inspect(w,parts)
	g=Section.Geometry.new()
	g.planned(w,{"parts":parts,"report":q})
	check(g.floors.size()==4 and g.roofs.size()==3 and g.gaps.has(base+Vector3(-4.,8.,-4.)),"Missing canopy at the adjoining roof height")
	parts=shell(false)
	_build(w.hab,parts)
	var scan:=Refit.survey(w,13)
	before=w.hab.save()
	g=Section.Geometry.new()
	g.refit(w,scan)
	check(g.hatches.size()==1 and g.hatches[0].id==scan.dock and g.hatches[0].pos==parts[12].pos,"Refit shows the actual proposed dock")
	check(w.hab.save()==before and not w.hab.zones,"Drawing a conversion leaves cladding in vacuum")
	w.free()

func _cabin()->void:
	var h:=Hab.new()
	_build(h,[panel("hearth",Vector3.ZERO,1)])
	h.tick(7.)
	var g:=Section.Geometry.new()
	g.live(h,1)
	check(g.hatches.size()==3 and g.hatches[0].pos==base+Vector3.RIGHT*5.,"Rotated collar and two airlock hatches")
	check(g.bounds.size.is_equal_approx(Vector3(13.6,3.,6.)),"Exclude the ramp from the pressurised envelope")
	h.interact(1,h.entry(1))
	h.tick(1.)
	check(Section.Cut.aperture(h,g.hatches[1])>.95 and Section.Cut.aperture(h,g.hatches[2])==0.,"Live hatch interlock on unchanged geometry")
	h.state[1].charge=0.
	h.tick(.1)
	check(h.inspect(1).safe and Section._state(h,1,h.inspect(1))=="No power","Distinguish a supply outage from vacuum")

func _supply_paths()->void:
	var hall:=Hab.new()
	_build(hall,shell(true))
	var shell_view:=Section.Geometry.new()
	shell_view.live(hall,1)
	var sealed:=hall.inspect(1)
	check(sealed.volume>0. and sealed.leak==null and "Air plant" in sealed.status,"A sealed hall requires its own plant")
	check("Air plant" in Section._advice(hall,shell_view,1,sealed),"Keep industrial guidance separate from module collars")
	for yaw in 4:
		var h:=Hab.new()
		h.height_at=func(_point):return base.y
		var axis:Vector3=h.turn(Vector3.BACK,yaw)
		var rear:=base+axis*5.
		_build(h,[panel("hearth",Vector3.ZERO,yaw)])
		for pair in [["room",9.,yaw],["crew_wing",10.,yaw],["control",9.,(yaw+2)%4]]:
			var centre:Vector3=h.snap(pair[0],rear,pair[2])
			check(centre==base+axis*float(pair[1]),"Facing collar snaps at Hearth floor height for "+pair[0])
			check(h.validate(panel(pair[0],centre-base,pair[2]))=="","The joint supports "+pair[0])
		check(h.snap("room",rear,yaw,true)==rear,"Precision bypasses the collar snap")
		var spaced:=panel("room",axis*13.,yaw)
		spaced.id=2
		h.place(spaced)
		h.tick(.1)
		var g:=Section.Geometry.new()
		g.live(h,2)
		var dry:=h.inspect(2)
		var hint:=Section._advice(h,g,2,dry)
		check("collar" in dry.status and "floor height" in hint and "Air plant" not in hint,"An isolated module points to collars before industrial pressure technology")
		var bridge:=panel("corridor",h.snap("corridor",rear,yaw)-base,yaw)
		bridge.id=3
		check(bridge.pos==base+axis*7. and h.validate(bridge)=="","A four metre gap accepts a straight pressure corridor")
		bridge.pos.y+=.25
		check(h.validate(bridge)=="","A valid placement can still miss both collars")
		h.place(bridge)
		h.tick(.1)
		check(not h._source(2),"An offset floor breaks the air path")
		h.remove(3)
		bridge.pos.y-=.25
		h.place(bridge)
		h.set_stage(1,3)
		h.tick(.1)
		var pending:=h.inspect(2)
		check(pending.get("pending_home")==1 and "ramp console" in Section._advice(h,g,2,pending),"A physical joint across a corridor still needs the ramp test")
		h.set_stage(1,4)
		h.state[1].charge=0.
		h.tick(.5)
		check(h._source(2)==1 and "Restore power" in Section._advice(h,g,2,h.inspect(2)),"A joined room identifies a power outage")

func _initialize()->void:
	_supply_paths()
	_live()
	_partition()
	_plans()
	_cabin()
	print("Habitat section   ",count," checks   ",failures," failures")
	quit(1 if failures else 0)
