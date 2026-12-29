extends "res://tests/frontier/research_wing.gd"
## Isolate the two control paths without loading, starting or advancing a
## chapter. These calls are the actual inherited helpers in both routes.

func _extension(number:int)->bool:
	var p:Vector3=w.works.sites[home].pos+Vector3.FORWARD*(9.+8.*number)
	room_id=w.next_id
	var issue:String=w.works.place([{"kind":"room","pos":p,"yaw":2,"color":0}])
	if not verify(not issue,"Place extension %d · "%number+issue):return false
	var parent:int=home if number==0 else room_id-1
	if not verify(w.hab.links[parent].values().has(room_id),"Connect extension to the same pressure circuit"):return false
	var circuit:Dictionary=w.hab.state[home]
	w.hab.vented+=circuit.reserve
	circuit.reserve=0.
	if not verify(w.hab.supply(home,"air",2)==2,"Keep a partial existing reserve"):return false
	w.hab.tick(1.,{home:true})
	w.pilot.cargo={"oxygen_pack":1}
	w.career.era=3+number
	w.sandbox=false
	w.actor.warp(w.hab.inside(home),0.,0.)
	await wait(20)
	if not verify(w.actor.comfortable,"Reach the console inside Hearth"):return false
	if not await select_air_supply():return false
	var b=w.book
	var row:Dictionary=b.current()
	if not verify(row.verb=="Plan gas" and not row.aux,"A suit pack cannot fill the room"):return false
	var position:int=b.selected
	if not verify(b.rows.any(func(e):return e.id=="life") and b.rows.any(func(e):return e.id=="shift"),"Other Hearth services shift the row"):return false
	await close_pages()
	w.pilot.cargo.cartridge=1
	if not await select_air_supply():return false
	row=b.current()
	if not verify(row.verb!="Pump air" and row.aux=="Use cartridge" and b.selected==position,"One cartridge reaches the correct control without a tank"):return false
	await wait(3)
	if not verify(b.areas.any(func(a):return a.id=="aux" and a.rect.has_area()),"A carried cartridge has a visible mouse action"):return false
	var state:Dictionary=w.hab.inspect(room_id)
	if not verify(state.with_reserve==1 and not state.commissioned,"Owe one cartridge before transfer"):return false
	if not await transfer_air_cartridge():return false
	await close_pages()
	w.hab.tick(24.,{home:true})
	var info:Dictionary=w.hab.inspect(room_id)
	if not verify(info.commissioned and w.pilot.cargo=={"oxygen_pack":1},"Fill extension %d and retain the suit pack"%number):return false
	if not await select_air_supply():return false
	row=b.current()
	if not verify(row.verb!="Pump air" and not row.aux,"Full room offers no unavailable supplies"):return false
	await close_pages()
	w.sandbox=true
	return true

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	home=w.next_id
	var issue:String=w.works.place([{"kind":"hearth","pos":Vector3(0.,1.5,-38.),"yaw":2,"color":0}])
	if not verify(not issue,"Install test Hearth · "+issue):finish();return
	w.hab.tick(20.,{home:true})
	for extension in 2:
		if not await _extension(extension):
			print("CONTROL   ",extension,"  ",w.book.current(),"  ",w.hab.inspect(room_id))
			break
	finish()
