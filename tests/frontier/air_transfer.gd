extends "res://tests/frontier/research_wing.gd"
## Isolate both legacy chapter controls. Seed only geometry and loose stock
## in a disposable sandbox. Every pump action uses the same control path
## as quarters and the research extension, including the changing row count.

func extension(parent:int,distance:float,label:String)->bool:
	var pos:Vector3=w.works.sites[parent].pos+Vector3.BACK*distance
	room_id=w.next_id
	var error:String=w.works.place([{"kind":"room","pos":pos,"yaw":0,"color":0}])
	if not verify(error.is_empty(),"Attach "+label+" "+error):return false
	if not verify(w.hab.links[parent].values().has(room_id),"Adjacent collar · "+label):return false
	w.hab.tick(20.,{home:true})
	await wait(20)
	var h:Dictionary=w.hab.inspect(room_id)
	if not verify(not h.commissioned and h.with_reserve==1,"One uncharged extension · "+label+" · "+str(h)):return false
	if not await select_air_supply():return false
	var b=w.book
	var rows:Array=b.rows.map(func(row):return row.id)
	print("MANIFOLD   ",label,"   ",rows)
	if not verify("air" in rows and b.current().id=="air","Find the named control · "+label):return false
	await capture(label+"-air")
	if not await transfer_air_cartridge():return false
	await close_pages()
	await wait(540)
	if not verify(w.hab.inspect(room_id).commissioned,"Air in the collar · "+label):return false
	return verify(w.pilot.cargo.get("oxygen_pack")==1,"Suit reserve untouched · "+label)

func exercise():
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		var entry:Dictionary=w.works.snap("hearth",Vector3(-22.,0.,-14.),0,false,0)
		home=w.next_id
		var issue:String=w.works.place([entry])
		if not verify(issue.is_empty(),"Assemble Hearth · "+issue):
			finish()
			return
		w.hab.tick(12.,{home:true})
		w.pilot.cargo={"cartridge":2,"oxygen_pack":1}
		w.actor.warp(w.hab.inside(home),0.,0.)
		await wait(90)
		if verify(w.actor.comfortable,"Standing in the pressurised cabin") and await extension(home,9.,"quarters"):
			var first:=room_id
			if await extension(first,8.,"research"):
				verify(not w.pilot.cargo.has("cartridge"),"Both expansion charges paid")
				if await reload():
					verify(w.hab.inspect(first).commissioned and w.hab.inspect(room_id).commissioned,"Both rooms remain commissioned")
					verify(w.pilot.cargo=={"oxygen_pack":1},"No cartridge refund on reload")
	finish()
