extends "res://tests/frontier/settler.gd"
## Continue inside a grid-connected H01. In the pilot's colony two cables
## share this one bushing. It used to extend down through the entire aisle.

func check_feed()->bool:
	var id:int=w.works.nearest("hearth",w.actor.position,7.)
	if not verify(id>0 and w.actor.comfortable,"Inside a pressurised Hearth"):return false
	var view=w.net_view
	if not verify(id in view.insulators,"Grid feed fitted"):return false
	var socket:Vector3=w.net.port(id,"power",true)
	var fixture:Node3D=view.insulators[id]
	var legs:=0
	for line in w.net.links.values():
		if line.kind!="power" or id not in [line.a,line.b]:continue
		legs+=1
		verify(socket.is_equal_approx(line.path[0 if line.a==id else -1]),"Paid span reaches the bushing")
	# The headless display server returns an identity transform for
	# every MultiMesh instance. Check actual mesh bounds on Low and High.
	var base:float=view.tools.mounting_height(w.net.machines[id])
	if images:base=INF
	for part:MultiMeshInstance3D in fixture.get_children() if images else []:
		var mm:=part.multimesh
		for j in mm.instance_count:
			var bounds:AABB=mm.get_instance_transform(j)*mm.mesh.get_aabb()
			base=minf(base,bounds.position.y+fixture.position.y-w.works.sites[id].pos.y)
	print("FEED ",id," · ",legs," live spans · base ",base," m above deck")
	return verify(base>=2.85 and base<3.55 and legs>0,"Foot inside the roof skin, clear of the aisle")

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	await wait(12)
	await capture("01-cabin")
	check_feed()
	if await reload():check_feed()
	finish()
