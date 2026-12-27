extends "res://tests/frontier/hab_model.gd"
## Check live support lengths, individual collision contacts, bearing on
## a placed deck, changes to grade and removal with no orphan geometry.
var revision:=0
var offset:=0.

func terrain(p:Vector3)->float:
	return offset+.029*fposmod(p.x+10.,32.)+.047*p.z

func rows(id:int)->Array:
	var points:Node=display.models[id].get_node_or_null("Piles")
	return points.get_meta("supports") if points else []

func check_piece(id:int)->void:
	var p:Dictionary=h.pieces[id]
	var supports:=rows(id)
	var rig:Node=display.models[id]
	var body:=rig.get_node_or_null("Piles") as StaticBody3D
	check(supports.size()==(10 if p.kind=="hearth" else 6),"Every "+p.kind+" shoe on grade")
	if not body:return
	check(body.get_meta("piece_id")==id,"Leg targets parent")
	var parts:=body.find_children("*","MeshInstance3D",false,false)
	check(parts.size()==1 and parts[0].mesh.get_surface_count()==1,"A single support surface")
	var space:=body.get_world_3d().direct_space_state
	for part in supports:
		var top:Vector3=rig.to_global(part.seat)
		var tip:Vector3=top-Vector3.UP*part.gap
		check(absf(tip.y-terrain(tip))<.002,"Floor reading in world coordinates")
		var ray:=PhysicsRayQueryParameters3D.create(tip-Vector3.UP*.35,top)
		var hit:=space.intersect_ray(ray)
		check(hit.get("collider")==body and absf(hit.position.y-tip.y)<.16,"Contact reaches the pad")

func _start()->void:
	root.add_child(display)
	h.floor_at=terrain
	var id:=0
	for kind in ["hearth","crew_wing","workshop"]:
		for yaw in 4:
			id+=1
			h.place({"id":id,"pos":Vector3(id*32.,3.3,0.),"yaw":yaw,"kind":kind})
	display.setup(h,null,{},self)
	await physics_frame
	await physics_frame
	for key in h.pieces:check_piece(key)
	var original:Node=display.models[1].get_node("Piles")
	revision+=1
	display.sync()
	check(display.models[1].get_node("Piles")==original,"Remote cutting leaves these piles intact")
	var before:=rows(1)
	offset-=.37
	revision+=1
	display.sync()
	check(absf(rows(1)[0].gap-before[0].gap-.37)<.0002,"Follow local dig depth")
	var pos:Vector3=h.pieces[1].pos
	h.place({"id":150,"kind":"deck","pos":Vector3(pos.x,1.8,pos.z),"yaw":0})
	display.sync()
	var shortened:=0
	for part in rows(1):
		if absf(part.gap-.6)<.001:shortened+=1
	check(shortened==6,"The deck supports six pads without blocking the outer lock")
	h.remove(150)
	display.sync()
	check(absf(rows(1)[0].gap-before[0].gap-.37)<.0002,"Removing the deck restores local depth")
	h.remove(1)
	display.sync()
	check(1 not in display.models and 1 not in display._feet,"No orphan feet after salvage")
	print("Landing gear   ",n," checks   ",failures," failures")
	quit(1 if failures else 0)
