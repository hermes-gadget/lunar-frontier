extends "res://tests/frontier/transactions.gd"
## The projected work uses the live terrain, circuit logic and receipts.
## Only seed, operating position and test inventory are controlled.
const Hall:=preload("res://scripts/frontier/sim/hall_plans.gd")
const Pad:=preload("res://scripts/frontier/sim/pad_survey.gd")

func _survey_state()->Array:
	# Settle pending zone changes from the previous layout before sampling
	# the global vent counter, which is part of current().
	var atmosphere:Dictionary=w.hab.save()
	return current()+[w.geo.revision,w.ops.spoil,w.pilot.charge,atmosphere]

func _shell(rated:bool)->Array:
	var parts:=[]
	for x in [-4,4]:
		for z in [-4,4]:
			parts.append(piece("pressure_floor" if rated else "deck",Vector3(x,0,z)))
			parts.append(piece("pressure_roof" if rated else "roof",Vector3(x,8,z)))
	var wall:="pressure_wall" if rated else "wall"
	for y in [0,4]:
		for side in [-8,8]:
			for x in [-4,4]:
				parts.append(piece(wall,Vector3(x,y,side)))
				parts.append(piece(wall,Vector3(side,y,x),1))
	return parts

func _hall()->void:
	at(-26.,-30.)
	foundation.y=snappedf(foundation.y+1.25,.25)
	w.actor.position=foundation+Vector3.BACK*20.
	var shell_parts:=_shell(false)
	var before:=_survey_state()
	var q:=Hall.inspect(w,shell_parts)
	print("HALL dry ",q.advice,"   Air ",q.air,"   Running ",q.load," kW   Peak ",q.peak," kW")
	verify(q.sealed and not q.rated and q.unserved==1 and q.advice.contains("Vacuum"),"Dry shell remains in vacuum")
	verify(q.volume==2048. and q.air==2048. and q.reserve==512. and q.gap==2560.,"16 × 16 × 8 metres, plus 25%")
	verify(is_equal_approx(q.load,8.692) and is_equal_approx(q.peak,15.086),"Circulation and pump match the live plant")
	verify(_survey_state()==before,"Preview leaves atmosphere, inventory and world untouched")
	var broken:=shell_parts.duplicate(true)
	var first:Dictionary=broken.pop_at(23)
	var second:Dictionary=broken.pop_at(8)
	q=Hall.inspect(w,broken)
	print("HALL gaps ",q.openings)
	verify(not q.sealed and q.openings.size()==2,"Both gaps in a single room")
	for wall in [first,second]:verify(q.openings.has(wall.pos+Vector3.UP*2.),"Opening lies on actual wall")
	broken=shell_parts.duplicate(true)
	broken.remove_at(1)
	q=Hall.inspect(w,broken)
	verify(not q.sealed and q.unmatched.has(shell_parts[0].pos),"Missing roof highlights the affected bay")
	verify(q.openings.has(shell_parts[1].pos),"Use the adjacent roof height for a missing plate")
	broken=shell_parts.duplicate(true)
	broken[8].kind="gate"
	q=Hall.inspect(w,broken)
	verify(q.shutter and not q.sealed and q.openings.has(broken[8].pos+Vector3.UP*2.),"Shutter does not seal")
	var with_power:=shell_parts.duplicate(true)
	with_power.append(piece("air_plant"))
	with_power.append(piece("battery",Vector3.RIGHT*14.))
	var line:={"kind":"power","a":25,"b":24,"via":[],"filter":"","tier":1}
	q=Hall.inspect(w,with_power,[line])
	verify(q.ports>=1 and not q.sealed,"Planned cable needs a rated feed-through")
	var rated:=_shell(true)
	rated[8].kind="bulkhead"
	rated.append(piece("air_plant"))
	q=Hall.inspect(w,rated)
	verify(q.sealed and q.rated and q.docks==1 and q.plants==1 and is_equal_approx(q.seconds,81.92),"One plant, door and full envelope")
	w.unlimited=true
	var id:int=w.next_id
	var err:String=works.place(rated)
	w.unlimited=false
	if not verify(err=="","Real rated hall · "+err):return
	var plant:=id+rated.size()-1
	var plant_state:Dictionary=w.hab.inspect(plant)
	verify(plant_state.volume==q.volume and is_equal_approx(plant_state.kw,q.peak),"Forecast matches live plant demand")
	verify(w.hab.supply(plant,"air",26)==26,"Test stored air")
	w.hab.tick(20.,{plant:true})
	plant_state=w.hab.inspect(plant)
	before=_survey_state()
	q=Hall.inspect(w,rated)
	verify(q.plants==1 and q.rooms.size()==1 and q.volume==2048.,"Deduplicate completed plan slots")
	verify(plant_state.air>0. and is_equal_approx(q.air,q.volume-plant_state.air) and q.gap==0.,"Credit current gas and pressurisation")
	verify(_survey_state()==before,"No actual tank or circuit mutation")
	verify(works.undo()=="","Remove test shell")

func _reject_grade(q:Dictionary,why:String)->void:
	var before:=_survey_state()
	var error:=Pad.apply_grade(w,q)
	verify(error!="" and before==_survey_state(),"No cut or debit · "+why+" · "+error)

func _support()->void:
	at(42.,15.)
	foundation.y=w.hab.floor_level(foundation)+4.1
	var panels:=[piece("deck")]
	w.pilot.cargo={}
	var before:=_survey_state()
	var q:=Pad.supports(w,panels)
	print("JACK ",q.advice,"   ",q.cost,"   Total ",q.total)
	if not verify(q.problem=="" and q.supports.size()==1 and q.unsupported==[foundation],"Precise unsupported location · "+q.problem):return
	verify(q.cost=={"frame":1} and q.total=={"frame":5} and q.missing==q.total,"Extra and whole cost")
	verify(Pad.build_supported(w,q)!="" and _survey_state()==before,"Preview and failed payment leave site intact")
	var staged:Dictionary=works.stage(q.parts)
	verify(staged.error=="" and staged.missing==q.total,"Unsupplied outlined foundation")
	verify(works.discard_plan(staged.id)=="","No debit on discard")
	w.pilot.cargo=q.total.duplicate()
	q=Pad.supports(w,panels)
	w.pilot.cargo.frame=4
	before=_survey_state()
	verify(Pad.build_supported(w,q)!="" and _survey_state()==before,"Same layout, stock changed")
	w.pilot.cargo.frame=5
	var tampered:=q.duplicate(true)
	tampered.supports.clear()
	verify(Pad.build_supported(w,tampered)!="" and w.pilot.cargo.frame==5,"Recheck supports before spending")
	var first:int=w.next_id
	var err:=Pad.build_supported(w,q)
	if not verify(err=="","Place one paid footing · "+err):return
	verify(w.hab.supports(works.sites[first+1],works.sites[first]) and w.hab.rooted(works.sites[first+1]),"Jack actually bears the floor")
	verify(not w.pilot.cargo and works.sites.size()==2 and Pad.build_supported(w,q)!="","Never charge twice")
	verify(works.undo()=="" and w.pilot.cargo.frame==5,"Undo both paid parts")
	q=Pad.supports(w,[piece("deck",Vector3.UP*4.)])
	verify(q.supports.size()==2 and q.cost=={"frame":2},"Tall foundation uses a supported stack")
	q=Pad.supports(w,[piece("deck",Vector3.DOWN*4.)])
	verify(q.supports.is_empty() and q.problem!="","No arbitrary supports at grade")
	var row:=[piece("quarter_deck"),piece("quarter_deck",Vector3.RIGHT*4.)]
	var level:=maxf(w.hab.floor_level(row[0].pos),w.hab.floor_level(row[1].pos))+4.
	for panel in row:panel.pos.y=level
	q=Pad.supports(w,row)
	if not verify(q.supports.size()==2 and q.total=={"frame":4},"Price both elevated bays · "+q.advice):return
	verify(Pad.build_supported(w,q)=="" and works.sites.size()==4 and w.pilot.cargo.frame==1,"Place a supported row with one receipt")
	verify(works.undo()=="","Remove row and jacks together")

func _remote()->void:
	at(22.,-25.)
	var mast:int=w.next_id
	w.unlimited=true
	var err:String=works.place([piece("mast"),piece("depot",Vector3.RIGHT*9.)])
	w.unlimited=false
	if not verify(err=="","Mast and local parts store"):return
	var store:Dictionary=w.net.machines[mast+1]
	w.net.machines[mast].powered=true
	store.powered=true
	w.actor.comfortable=true
	w.pilot.visited[mast]=true
	w.actor.position=foundation+Vector3.LEFT*180.
	var tile:=piece("deck",Vector3.RIGHT*17.)
	tile.pos.y=w.hab.floor_level(tile.pos)+4.1
	w.pilot.cargo={"frame":5}
	var q:=Pad.supports(w,[tile],[],mast)
	verify(q.missing=={"frame":5},"Remote footing ignores carried stock · "+q.advice)
	store.stock={"frame":5}
	q=Pad.supports(w,[tile],[],mast)
	store.powered=false
	var before:=_survey_state()
	verify(Pad.build_supported(w,q)!="" and _survey_state()==before,"Offline depot rejects the entire section")
	store.powered=true
	verify(Pad.build_supported(w,q)=="" and not store.stock and w.pilot.cargo.frame==5,"Mast consumes linked stock only · "+q.error)
	verify(works.undo()=="" and works.undo()=="","Remove supported test relay")

func _earth()->void:
	at(42.,15.)
	foundation.y=w.hab.floor_level(foundation)+1.25
	var panes:=[piece("deck"),piece("deck",Vector3.RIGHT*8.)]
	w.ops.spoil=0.
	w.pilot.charge=1.
	var q:=Pad.grade(w,panes)
	print("GRADE ",q.advice,"  Cut ",q.cut,"   Fill ",q.fill,"   Charge ",q.charge)
	verify(q.need>0. and q.error!="","Measure even with insufficient spoil")
	_reject_grade(q,"Insufficient spoil")
	verify(Pad.grade(w,panes,77).error!="","Cutter cannot operate remotely")
	verify(Pad.grade(w,[panes[0],piece("deck",Vector3.RIGHT*16.)]).error!="","Do not grade an unselected gap")
	w.ops.spoil=500.
	var before:=_survey_state()
	q=Pad.grade(w,panes)
	if not verify(q.error=="" and q.fill>0. and q.charge>0.,"Real grade preview · "+q.error):return
	verify(_survey_state()==before and q.bounds.size.x==16. and q.bounds.size.z==8.,"Exact marked area, no edits during preview")
	w.pilot.charge=.00001
	_reject_grade(q,"Insufficient cutter charge")
	w.pilot.charge=1.
	w.ops.spoil=499.
	_reject_grade(q,"Spoil changed")
	w.ops.spoil=500.
	var forged:=q.duplicate(true)
	forged.op.pos.x+=.5
	_reject_grade(forged,"Moved boundary")
	w.actor.position=foundation-Vector3.UP*1.25
	_reject_grade(q,"Operator in the fill")
	w.actor.position=foundation+Vector3.BACK*13.
	var rev:int=w.geo.revision
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	var err:=Pad.apply_grade(w,q)
	if not verify(err=="","Confirm only the grade · "+err):return
	verify(w.geo.revision==rev+1 and works.sites.is_empty() and w.pilot.cargo==cargo,"One real terrain change, no floor or materials spent")
	verify(is_equal_approx(w.ops.spoil,500.+q.cut-q.fill) and is_equal_approx(1.-q.charge,w.pilot.charge),"Exact volume and energy conservation")
	verify(is_equal_approx(w.geo.floor_at(foundation),q.op.pos.y) and works.proposal(panes).error=="","Graded surface supports a real floor")
	_reject_grade(q,"Already applied")
	var lower:=[piece("deck",Vector3.DOWN*.5)]
	q=Pad.grade(w,lower)
	var stock:float=w.ops.spoil
	verify(q.cut>0. and q.fill<.001 and Pad.apply_grade(w,q)=="","Cut back a half-metre terrace")
	verify(is_equal_approx(w.ops.spoil,stock+q.cut-q.fill),"Recover cut spoil exactly")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	w.pilot.load_limit=1500.
	_hall()
	_support()
	_earth()
	_remote()
	finish()
