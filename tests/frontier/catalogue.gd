extends "res://tests/frontier/interface.gd"
## Exercise every production model in both the fixed camera and in-world
## projection paths. Controls alone choose items from the sandbox catalogue.
func exercise():
	await cold()
	if not await fresh(2):
		finish()
		return
	w=shell.world
	await tap(KEY_B)
	await wait(12)
	var count:=0
	var seen:={}
	for i in w.book.rows.size():
		var k:String=w.book.current().id
		if not verify(w.works.cards.has(k),"Unknown card "+k):break
		if not verify(k not in seen,"No repeated row "+k):break
		seen[k]=true
		await wait(6)
		if images:
			if not verify(w.book.thumbnail(k)!=null,"Product image "+k):break
		else:
			var model:Node3D=w.work.Miniature.meshes(w,{"kind":k,"pos":w.geo.spawn,"yaw":0,"color":0})
			if not verify(model!=null and model.get_child_count()>0,"Mesh assembly "+k):break
			model.free()
		if k in ["hearth","crossway","room","press","kestrel","station","hopper","bore","radiator","pad","telemetry","assembly_hall","air_plant","junction","wall","solar","signal","receiver"]:
			await capture("card-"+k)
		count+=1
		await tap(KEY_DOWN)
	verify(count==w.works.cards.size(),"Catalogue complete")
	print("Reviewed ",count," of ",w.works.cards.size()," designs")
	await tap(KEY_ESCAPE)
	finish()
