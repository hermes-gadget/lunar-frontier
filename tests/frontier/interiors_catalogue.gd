extends "res://tests/frontier/interface.gd"
## Inspect the actual build list, including the projected mesh shown when
## leaving the catalogue with a design selected.
const Fixtures := preload("res://scripts/frontier/hab/interiors.gd")


func exercise():
	await cold()
	if not await fresh(2):
		finish()
		return
	w = shell.world
	await tap(KEY_B)
	await wait(10)
	var checked := {}
	for i in w.book.rows.size():
		var kind:String = w.book.current().id
		if Fixtures.handles(kind):
			await wait(8)
			if images:
				verify(w.book.thumbnail(kind)!=null,"Furnished card "+kind)
				RenderingServer.render_loop_enabled = true
				await RenderingServer.frame_post_draw
				await capture("card-"+kind)
			var kit:Node3D = w.work.Miniature.meshes(w,{"kind":kind,"pos":w.geo.spawn,"yaw":0,"color":0})
			verify(kit.get_child_count()==1 and kit.get_child(0) is MeshInstance3D,"One shared mesh in catalogue "+kind)
			verify(kit.find_children("*","Light3D",true,false).is_empty(),"No real lights in ghost")
			verify(kit.find_children("*","CollisionObject3D",true,false).is_empty(),"No collision proxy in ghost")
			kit.free()
			checked[kind]=true
			if checked.size()==Fixtures.KIT.size():break
		await tap(KEY_DOWN)
	verify(checked.size()==Fixtures.KIT.size(),"Catalogue includes all five pieces")
	await tap(KEY_ENTER)
	# The pilot is initially looking over the horizon. Acquire a nearby
	# surface before requesting the full-size ghost.
	await look(w.actor.yaw,-.46)
	await wait(10)
	verify(not w.book.visible and checked.has(w.work.kind),"Select the projected furnishing")
	verify(w.work._ghost_kind==w.work.kind and w.work._ghost.visible,"Full-scale projected model")
	await capture("placed-preview")
	await tap(KEY_ESCAPE)
	finish()
