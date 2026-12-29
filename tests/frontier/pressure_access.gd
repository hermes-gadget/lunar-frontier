extends "res://tests/frontier/refit.gd"
## Controlled paid fixtures. Charge each bill from the field pack and
## drive the atmosphere in known steps, independent of the renderer.
const Approach:=preload("res://scripts/frontier/hab/approach.gd")
const Review:=preload("res://scripts/frontier/ui/change_review.gd")

func account()->Array:
	w.hab.tick(0.)
	return current()+[w.hab.save().duplicate(true),w.ops.spoil,w.geo.revision,w.pilot.charge]

func mass()->float:
	var total:float=w.hab.vented
	for zone in w.hab.zones.values():total+=zone.air
	for unit in w.hab.state.values():total+=unit.reserve+unit.chamber
	return total

func refuse(ids:Array,why:String)->void:
	var old:=account()
	var refusal:String=works.salvage_plan(ids).error
	if not verify(refusal.contains(why),"Preview explains the interlock   "+refusal):return
	verify(works.salvage(ids)==refusal and account()==old,"Failed removal leaves the ledger and the occupants alone")

func refuse_cut(op:Dictionary,why:String)->void:
	var old:=account()
	var q:Dictionary=w.ops.terrain(op,false)
	if not verify(not q.ok and q.reason.contains(why),"Protect against "+op.mode+" at "+str(op.pos)+"   "+q.reason):return
	var result:Dictionary=w.ops.terrain(op,true)
	verify(not result.ok and result.reason==q.reason and account()==old,"No ground change, lost charge or unearned spoil")

func _placement(kind:String,pos:Vector3,keep:bool,repeat:=false)->bool:
	var kit=w.work
	kit.select("place",kind)
	kit.style="single"
	kit.locked=true
	kit.yaw=0
	kit.fixed=pos
	w.pilot.cargo=works.cards[kind].cost.duplicate()
	kit._aim()
	if not verify(not kit.problem,"Project "+kind+" · "+kit.problem):return false
	if repeat:
		var b=w.book
		b.open("tools")
		var index:int=b.rows.find_custom(func(row):return row.id=="repeat")
		if verify(index>=0,"Repeat placement is available for "+kind):
			b.choose(index)
			b.accept()
			verify(kit.repeat_build,"Opt into a series of "+kind)
		b.close()
	var id:int=w.next_id
	kit.apply()
	if not verify(id in works.sites and not w.pilot.cargo,"One paid "+kind):return false
	verify((kit.tool=="place" and kit.kind==kind) if keep else kit.tool=="",("Keep placement for " if keep else "Return to interaction after ")+kind)
	kit.cancel(false)
	return true

func _placement_series()->bool:
	at(-26.,-30.)
	w.actor.position=foundation+Vector3.RIGHT*15.
	for repeat in [false,true]:
		if not _placement("room",foundation,repeat,repeat):return false
		if not verify(not works.undo(),"Recover the living module"):return false
	var base:int=w.next_id
	if not _placement("deck",foundation,true):return false
	foundation=works.sites[base].pos
	if not _placement("wall",foundation+Vector3.FORWARD*4.,true):return false
	if not verify(not works.undo(),"Recover just the wall"):return false
	for repeat in [false,true]:
		if not _placement("air_plant",foundation,repeat,repeat):return false
		if not verify(not works.undo(),"Recover the air plant"):return false
	return verify(not works.undo(),"Clear the test floor")

func residence()->void:
	at(-26.,-30.)
	foundation.y+=1.
	w.actor.position=foundation+Vector3.RIGHT*15.
	var h=w.hab
	var hearth:=build([piece("hearth")])
	var room:=build([piece("room",Vector3.BACK*13)])
	var tube:=build([piece("corridor",Vector3.BACK*7)])
	if not hearth or not room or not tube:return
	h.tick(0.)
	verify(h.supply(hearth,"cartridge",1)==1,"Charge the extension")
	h.tick(20.,{hearth:true})
	w.actor.position=works.sites[room].pos+Vector3.UP*.1
	verify(h.accessible(room,0) and h.breathable(w.actor.position),"Reach a working living module from H01")
	var air:=mass()
	var old:=account()
	verify(works.undo().contains("airlock") and account()==old,"Undo cannot remove the last corridor")
	refuse([hearth],"airlock")
	refuse([hearth,tube],"airlock")
	var door:=build([piece("airlock",Vector3.BACK*19,2)])
	if not door:return
	h.tick(0.)
	verify(not works.can_remove(door) and not works.can_remove(tube),"Two independent routes")
	refuse([tube,door],"airlock")
	var corridor:Dictionary=works.salvage_plan([tube])
	verify(corridor.get("pressure",{})=={"room":64.} and Review.needs_review(corridor),"Only the removed corridor vents, adjacent collars close")
	verify(not works.dismantle(tube),"Disconnect after adding a real lock")
	h.tick(.1)
	verify(h.breathable(w.actor.position) and not h.working(room) and is_equal_approx(air,mass()),"Unpowered room retains pressure, removed corridor vents once")
	refuse([door],"airlock")
	var spot:Vector3=h.entry(hearth)+Vector3.FORWARD
	refuse_cut({"mode":"fill","pos":spot,"size":Vector3.ONE*3.},"airlock")
	w.actor.position=foundation+Vector3.RIGHT*15.
	verify(h.can_remove(door,[works.sites[room].pos]).contains("airlock"),"A specialist left behind also needs the lock")
	verify(not works.undo() and not works.undo() and not works.undo(),"Vacant base can still be dismantled")
	verify(not works.sites and is_equal_approx(air,mass()),"All gas accounted for after decommissioning")

func panels()->Array:
	var out:=[]
	for s:float in [-1.,1.]:
		var x:=Vector3.RIGHT*2.*s
		out.append_array([piece("pressure_quarter_floor",x),piece("pressure_quarter_roof",x+Vector3.UP*4),
			piece("half_bulkhead",x+Vector3.BACK*2),piece("pressure_half_wall",x+Vector3.FORWARD*2),
			piece("pressure_half_wall",x*2,1)])
	return out

func earthworks(lock:int,west:Vector3)->void:
	var p:Dictionary=works.sites[lock]
	var foot:=Approach.end(w.hab,p)
	var at:Vector3=p.pos+w.hab.turn(foot,p.yaw)
	var mid:Vector3=p.pos+w.hab.turn(Approach.threshold(p).lerp(foot,.5),p.yaw)
	var approach:Vector3=w.hab.entry(lock)+Vector3.BACK*2.
	refuse_cut({"mode":"fill","pos":approach,"size":Vector3.ONE*4.},"airlock")
	refuse_cut({"mode":"dig","pos":at,"size":Vector3.ONE*4.},"airlock")
	refuse_cut({"mode":"dig","pos":west-Vector3.UP*3.,"size":Vector3.ONE*3.},"foundation")
	var outside:Vector3=w.actor.position
	w.actor.position=mid
	refuse([lock],"ramp")
	refuse_cut({"mode":"dig","pos":at,"size":Vector3.ONE*1.2},"ramp")
	w.actor.position=at+Vector3.UP*.15
	verify(not works.can_remove(lock),"The grounded last step is clear for dismantling")
	w.actor.position=outside
	var toe:Vector3=foundation+Vector3(-2.,0.,6.)
	var op:={"mode":"tunnel","pos":west-Vector3.UP*5.,"size":Vector3(1.5,4.,1.5),"yaw":0.}
	verify(w.ops.mole.guard(op,0).contains("foundation"),"A powered stroke cannot bypass the footing")
	op.pos=toe+Vector3.BACK*3.-Vector3.UP*1.5
	verify(w.ops.mole.guard(op,0).contains("airlock"),"Clear the roadheader chassis from the airlock")
	var tower:Dictionary=w.works.snap("mast",w.geo.ground(Vector2(approach.x,approach.z)),0,false,0)
	reject([tower],[],"airlock")
	reject([piece("workbench",Vector3(-2,0,1.25))],[],"airlock")
	# An ordinary cut beyond the edge of the ramp remains available.
	var clear:=Vector3(approach.x-3.,0.,approach.z)
	clear.y=w.geo.floor_at(clear)
	var before:float=w.ops.spoil
	var result:Dictionary=w.ops.terrain({"mode":"dig","pos":clear,"size":Vector3.ONE*2.},true)
	verify(result.ok and w.ops.spoil>before,"Dig at the side of the ramp   "+str(result.get("reason","")))

func factory()->void:
	at(44.,-30.)
	foundation.y+=1.5
	var h=w.hab
	var centre:=Vector3.LEFT*2.
	var left:=build(panels())
	var lock:=build([piece("airlock",centre+Vector3.BACK*4,2)])
	var air:=build([piece("air_plant",centre+Vector3.FORWARD)])
	var wall:=piece("pressure_half_wall",Vector3.ZERO,1)
	var seam:=build([wall])
	if not left or not lock or not air or not seam:return
	h.tick(0.)
	verify(h.supply(air,"cartridge",1)==1,"Supply only the western half")
	h.tick(4.,{air:true})
	var west:=foundation+centre
	var east:=foundation-centre
	w.actor.position=west+Vector3.BACK*.5+Vector3.UP*.1
	verify(h.hull.shared.has(seam) and h.owners[seam]!=h.zone_at(w.actor.position),"Occupant on the opposite side of the shared panel")
	verify(h.breathable(w.actor.position) and not h.breathable(east),"One atmosphere beside vacuum")
	var old:=account()
	verify(works.undo().contains("occupants") and account()==old,"No pressure loss or refund from a denied undo")
	refuse([seam],"occupants")
	refuse([lock],"airlock")
	verify(h.can_remove(seam,[east]).contains("occupants"),"Both faces of the partition are protected")
	verify(h.can_remove(seam,[works.sites[lock].pos]).contains("occupants"),"A chamber in use counts as occupied")
	w.actor.position=foundation+Vector3.RIGHT*13.
	var outside:Dictionary=works.salvage_plan([left+3,left+4])
	verify(outside.get("pressure",{})=={"breach":64.},"Two breaches in the west bay expose its air once")
	verify(not Review.needs_review(works.salvage_plan([seam])),"A sealed merge keeps every unit of air")
	var joined:Dictionary=works.salvage_plan([seam,left+8])
	verify(joined.get("pressure",{})=={"breach":64.},"Opening the dry side and the partition together exposes the charged bay")
	var roof:Dictionary=works.salvage_plan([left+1,left+3])
	verify(roof.get("pressure",{})=={"room":64.},"A removed volume vents immediately and cannot also leak")
	h.interact(lock,works.sites[lock].pos)
	h.tick(2.,{air:true})
	var chamber:Dictionary=works.salvage_plan([lock])
	verify(chamber.get("pressure",{})=={"chamber":18.} and Review.needs_review(chamber),"A charged auxiliary lock vents only its chamber")
	h.interact(lock,works.sites[lock].pos)
	h.tick(4.,{air:true})
	earthworks(lock,west)
	var total:=mass()
	verify(not Recovery.set_hold(h,air,true,w.occupants()),"Recover gas after walking out")
	h.tick(3.,{air:true})
	verify(h.inspect(air).air==0. and h.inspect(air).reserve==300.,"The cartridge returned to the plant")
	verify(not works.undo() and is_equal_approx(total,mass()),"Remove the dry partition")
	h.tick(0.)
	verify(not Recovery.set_hold(h,air,false,[]),"Open the pump on the larger room")
	h.tick(6.,{air:true})
	var half:Dictionary=works.salvage_plan([left+1])
	verify(half.get("pressure",{})=={"room":64.,"breach":64.},"A partial roof loss divides immediate venting from air left to leak")
	w.actor.position=east+Vector3.UP*.1
	verify(h.inspect(air).volume==128. and h.breathable(w.actor.position),"Full pressure in the joined factory")
	w.pilot.cargo=w.works.cards[wall.kind].cost.duplicate()
	old=account()
	verify(works.place([wall]).contains("airlock") and account()==old,"A new partition cannot strand its builder or take payment")
	var new_lock:=piece("airlock",Vector3.RIGHT*2.+Vector3.BACK*4,2)
	var second:=build([wall,new_lock])
	if not second:return
	h.tick(0.)
	verify(h.breathable(w.actor.position) and h.inspect(air).volume==64. and is_equal_approx(total,mass()),"A single stamp can divide the hall and supply the new exit")
	refuse([second+1],"airlock")
	w.actor.position=foundation+Vector3.RIGHT*13.
	verify(not works.undo() and not works.undo() and not works.undo() and not works.undo(),"A vacant factory can be rebuilt")

func dismantle_review()->void:
	at(-26.,-30.)
	foundation.y+=1.
	var parts:=shell_parts()
	for p in parts:p.kind=w.hab.Catalog.LINERS[p.kind]
	var base:=build(parts)
	var plant:=build([piece("air_plant")])
	if not base or not plant:return
	var wall:=base+1
	var group:=[wall,base+2]
	var h=w.hab
	var book=w.book
	verify(not Review.open_remove(w,[wall]) and not Review.open_remove(w,[plant]),"Dry, disconnected equipment and panels still come down in one step")
	w.work.select("selection")
	w.work.selection=group
	book.open("selection")
	book.choose(book.rows.find_custom(func(row):return row.id=="delete"))
	book.accept()
	if not verify(book.page=="change" and book.current().id=="cancel","Dry group defaults to Back before the first gas arrives"):return
	book.accept()
	if not verify(book.page=="selection" and book.current().id=="delete" and wall in works.sites,"A repeated press returns to the intact selection"):return
	book.accept()
	verify(h.supply(plant,"cartridge",1)==1,"Charge the plant while a dry estimate is open")
	h.tick(12.,{plant:true})
	var before:=account()
	var panel:Dictionary=works.salvage_plan([wall])
	var storage:Dictionary=works.salvage_plan([plant])
	var both:Dictionary=works.salvage_plan(group+[plant])
	verify(panel.get("pressure",{})=={"breach":256.} and Review.needs_review(panel),"A single wall requires review of the full charge")
	verify(storage.get("pressure",{})=={"reserve":44.} and Review.needs_review(storage),"An unlinked plant loses its own remaining reserve")
	verify(both.get("pressure",{})=={"breach":256.,"reserve":44.} and both.hearth_vent==0.,"A group distinguishes stored air from the hall at risk")
	if Review.open_remove(w,[plant],true):
		verify(str(book.context.summary).contains("44") and str(book.context.summary).to_lower().contains("reserve"),"Undo itemises the reserve")
		book.back()
	else:verify(false,"Undo of a charged plant requires confirmation")
	book.move_focus(Vector2i.RIGHT)
	verify(book.current().id=="confirm","Right deliberately selects removal on the horizontal strip")
	book.accept()
	verify(book.current().id=="cancel" and str(book.context.summary).contains("256") and before==account(),"A dry selection estimate cannot authorise a new breach")
	verify(book.message==Review.AIR_CHANGED,"Explain why the selection needs a fresh review")
	book.close()
	w.work.select("dismantle")
	w.work.target=wall
	w.work._pick_preview()
	verify(w.work.title.contains("256") and w.work.title.to_lower().contains("breach"),"Field preview names the breach and its charge")
	w.work.cancel(false)
	if wall not in works.sites:return
	if Review.open_remove(w,[plant],true):
		verify(h.supply(plant,"air",1)==1,"Supply another pack while the undo is open")
		before=account()
		book.move_focus(Vector2i.RIGHT)
		book.accept()
		verify(plant in works.sites and before==account(),"A stale undo cannot discard extra stored air")
	book.open("station",{"id":wall})
	book.change_tab(2)
	book.choose(book.rows.find_custom(func(row):return row.id=="remove"))
	verify(book.current().get("readout")=="AIR LOSS" and book.current().description.contains("256"),"Service shows the same breach amount")
	book.accept()
	if not verify(book.page=="change" and book.current().id=="cancel","Service opens the same safe review"):return
	book.move_focus(Vector2i.RIGHT)
	verify(not Recovery.set_hold(h,plant,true,[]),"Start recovering the hall before confirming")
	h.tick(2.,{plant:true})
	before=account()
	book.accept()
	if not verify(wall in works.sites and before==account(),"Service must re-quote when the amount changes"):return
	verify(book.current().id=="cancel" and str(book.context.summary).contains("206") and book.message==Review.AIR_CHANGED,"Service displays the fresh amount and explains when to retry")
	book.close()
	if not verify(Review.open_remove(w,[wall]),"Review a partially charged wall"):return
	verify(str(book.context.summary).contains("206"),"Review shows the remaining air at risk")
	var lost:float=h.vented
	book.move_focus(Vector2i.RIGHT)
	book.accept()
	h.tick(15.,{plant:true})
	verify(wall not in works.sites and is_equal_approx(h.vented-lost,206.),"Only the quoted atmosphere escapes through the new opening")
	if not verify(Review.open_remove(w,[plant]),"Reserve survives a breach until plant removal"):return
	lost=h.vented
	book.move_focus(Vector2i.RIGHT)
	book.accept()
	verify(plant not in works.sites and is_equal_approx(h.vented-lost,194.),"Confirmed plant removal vents only the remaining reserve")

func long_wall()->void:
	at(44.,-30.)
	foundation.y+=1.5
	var parts:=[piece("pressure_floor"),piece("pressure_roof",Vector3.UP*4)]
	for yaw in 4:parts.append(piece("pressure_wall",w.hab.turn(Vector3.FORWARD*4,yaw),yaw))
	parts.append(piece("pressure_wall",Vector3.LEFT,1))
	parts.append(piece("air_plant",Vector3.LEFT*2.5))
	var first:=build(parts)
	if not first:return
	var h=w.hab
	h.tick(0.)
	verify(h.supply(first+7,"cartridge",1)==1,"Feed the short side of the wide wall")
	h.tick(5.,{first+7:true})
	verify(not h.breathable(foundation) and h.breathable(foundation-Vector3.RIGHT*2.),"Only the off-centre bay is live")
	w.actor.position=foundation+Vector3.FORWARD*7.
	var issue:String=Refit.quote(w,first+2,"feed").error
	verify(issue.contains("Live"),"A wall centre in the dry bay cannot bypass the pressure check   "+issue)

func ramp()->void:
	at(-26.,-30.)
	for z in range(-30,-80,-1):
		foundation.z=z
		var a:float=w.geo.height(foundation.x,z)
		var b:float=w.geo.height(foundation.x,z-6.)
		if absf(a-b)>.3:continue
		foundation.y=maxf(a,b)+.18
		break
	w.actor.position=foundation+Vector3.RIGHT*15.
	var high:=Vector3.UP*4.
	var start:=build([piece("airlock",high),piece("quarter_deck",high),piece("foot"),piece("ramp",Vector3.FORWARD*6.,2)])
	if start:
		verify(works.sites[start+3].kind=="ramp","A legitimate ramp ending level with an elevated door remains buildable")
		verify(not works.undo(),"Recover an empty elevated landing")
	var low:=build([piece("airlock"),piece("quarter_deck",Vector3.FORWARD*4)])
	if low:
		var foot:=Approach.end(w.hab,works.sites[low])
		verify(foot.is_finite() and is_equal_approx(foot.z,-3.5),"Short lip with a level landing")
		verify(not works.undo(),"Recover the short landing")

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	w.set_physics_process(false)
	w.pilot.load_limit=990.
	w.ops.spoil=900.
	if not _placement_series():finish();return
	residence()
	ramp()
	factory()
	long_wall()
	dismantle_review()
	finish()
