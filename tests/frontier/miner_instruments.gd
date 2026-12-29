extends "res://tests/frontier/console_matrix.gd"
## Inspect the first industrial order and the corresponding live machine.
## Supplies a local bill and survey, then operates through the visible controls.
## Use tools/replay.sh for physical captures. The default test also works headless.
func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	w.career.era=1
	w.career.deliveries.clear()
	var b=w.book
	var strike:Dictionary=w.geo.nearest("ore",w.actor.position,1,"seam")[0]
	w.actor.warp(surface(strike.pos+Vector3.BACK*5.)+Vector3.UP*.09,0.,-.12)
	await wait(34)
	var site:Dictionary=w.works.snap("digger",strike.pos,0,false,0)
	w.pilot.cargo=w.works.proposal([site]).cost.duplicate()
	var id:int=w.next_id
	var error:String=w.works.place([site])
	if not verify(error=="" and w.net.machines.has(id),"Place the first mine: "+error):finish();return
	await wait(45)
	w.set_physics_process(false)
	for scale in scales:
		_size(scale)
		b.open("orders")
		for i in b.rows.size():
			if b.rows[i].id=="mine/ore":b.choose(i);break
		await _plate("01-foundations","orders")
		b.close()
		b.open("station",{"id":id})
		await _plate("02-breaker","station")
		verify(b.context.get("face_focus")==8 and b.context.get("face_zone")==3,"Isolated mine leads to its own breaker")
		if scale==1.:await tap(KEY_ENTER)
		else:b.accept("face/act/mains")
		await wait(4)
		verify(not b.visible and w.work.tool=="link" and w.work.kind=="power" and w.work.start==id,"Connect power begins at the inspected machine")
		w.work.cancel()
		b.open("station",{"id":id})
		for i in 3:
			b.accept("face/zone/"+str(i))
			await _plate(["03-hopper","04-drive","05-outlet"][i],"station")
		b.accept("face/zone/0")
		b.accept("face/act/feed")
		await wait(4)
		verify(not b.visible and w.work.tool=="link" and w.work.kind=="belt" and w.work.start==id,"Start belt uses this mine as the source")
		w.work.cancel()
		b.open("station",{"id":id})
		b.accept("face/recipes")
		await wait(5)
		verify(b.page=="configure","Keep recipes within reach")
		b.close()
	verify(examined==10,"Ten views of one order and its machine")
	finish()
