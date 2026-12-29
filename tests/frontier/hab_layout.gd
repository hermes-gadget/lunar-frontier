extends SceneTree
const Hab:=preload("res://scripts/frontier/hab/habitat.gd")
var h:=Hab.new()
var checks:=0
var failures:=0
var next:=1

func check(condition:bool,title:String)->void:
	checks+=1
	if not condition:
		failures+=1
		push_error(title)

func install(piece:Dictionary)->void:
	var message:=h.validate(piece)
	check(message=="","%s at %s · %s"%[piece.kind,piece.pos,message])
	piece.id=next
	next+=1
	h.place(piece)

func _initialize()->void:
	h.height_at=func(_p:Vector2):return -51.25
	var start:=h.snap("deck",Vector3(501.36,-51.25,802.7))
	var deck:={"pos":start,"kind":"deck"}
	install(deck)
	check(h.validate(deck)!="","prevent double spend")
	var right:=h.snap("deck",start+Vector3.RIGHT*5)
	check(right==start+Vector3.RIGHT*8,"plate alignment")
	install({"pos":right,"kind":"deck"})
	var wall:=h.snap("wall",start+Vector3.FORWARD*3)
	check(wall==start+Vector3.FORWARD*4,"edge alignment")
	install({"pos":wall,"kind":"wall"})
	check(h.snap("wall",wall+Vector3(0,4,.1))==wall+Vector3.UP*4,"stack with no seal drift")
	var top:=h.snap("deck",wall+Vector3(0,4,1))
	check(top==start+Vector3.UP*4,"upper plane")
	check(h.snap("deck",wall+Vector3.UP*4.)==top,"Centred top edge favours the storey above the existing floor")
	check(h.snap("deck",wall+Vector3(0,4,-.05))==top+Vector3.FORWARD*8.,"An intentional outward offset can still make an overhang")
	install({"pos":top,"kind":"deck"})
	check(not h.can_remove(3).is_empty(),"wall carries second deck")
	check(not h.can_remove(1).is_empty(),"first deck supports wall")
	check(h.can_remove_group({1:true,3:true})!="","cannot leave the upper deck floating")
	check(h.can_remove_group({1:true,3:true,4:true})=="","group includes supported upper deck")
	check(h.can_remove_group({1:true,3:true,4:true},[top])!="","occupied group stays intact")
	var first:={"kind":"deck","pos":Vector3.ZERO}
	var end:=Vector3(-16,0,-8)
	check(h.cell_range(first,end,"rectangle").size()==6,"drag rectangle")
	check(h.cell_range(first,end,"line").size()==3,"drag line")
	var ring:=h.cell_range({"kind":"wall","pos":Vector3.ZERO},Vector3(24,0,16),"perimeter")
	check(ring.size()==10,"perimeter count")
	var seen:={}
	for p in ring:
		check(not seen.has(p.pos),"distinct side centre")
		seen[p.pos]=true
	check(h.blueprint([1,2,3,4],start,Vector3(8,8,8)).has("error"),"blueprint bound")
	var plan:=h.blueprint([1,2,3,4],start)
	var stamp:=h.stamp(plan,start+Vector3.FORWARD*32,1)
	for p in stamp:
		check(not p.has("id") and not p.has("charge"),"no state copied")
		install(p)
	h=Hab.new()
	h.floor_at=func(_p:Vector3):return -12.5
	h.solid=func(p:Vector3):return p.y< -12.5 or p.y>1.
	for i in 4:
		var home:=h.snap("hearth",Vector3(100*i,-12.5,0),i)
		var id:=next
		install({"kind":"hearth","pos":home,"yaw":i})
		var corner:=h.snap("bend",home+h.turn(Vector3.BACK*7,i),i)
		# The elbow receives the rear of H01 on its forward collar.
		install({"kind":"bend","pos":corner,"yaw":i})
		var tight:=corner+h.turn(Vector3.RIGHT*6,i)
		check(h.validate({"kind":"room","pos":tight,"yaw":i})!="","keep clear of Hearth corner")
		var tube:=h.snap("corridor",corner+h.turn(Vector3.RIGHT*4,i),i+1)
		install({"kind":"corridor","pos":tube,"yaw":i+1})
		var room:=h.snap("room",tube+h.turn(Vector3.RIGHT*6,i),i)
		install({"kind":"room","pos":room,"yaw":i})
		h.supply(id,"air",3)
		h.tick(25)
		check(h.breathable(room),"connected through corner")
		check(h.accessible(id,2),"rear collar open")
		check(h.breathable(h.inside(id)),"home safety")
		check(not h.breathable(h.entry(id)),"exterior")
	print("Habitat layout ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
