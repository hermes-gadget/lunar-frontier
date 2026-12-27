extends "res://tests/frontier/relay_shift.gd"
## Two views of the same commissioned cameras. Start with rail_parts for
## the locked state, or use the paid lab checkpoint from relay_shift.
func masts()->bool:
	await tap(KEY_TAB)
	if not await pick("sites"):return verify(false,"Settlements in the Field desk")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	var b=w.book
	return verify(b.page=="sites" and b.tab==1 and b.rows.size()==2 and b.current().id=="61","Two live yard and ice masts")

func inspect_relay(shot:String)->Dictionary:
	await wait(5)
	await capture(shot)
	var b=w.book
	var e:Dictionary=b.current()
	var q:Dictionary=e.details.relay
	print("VIEW ",q.id,"   ",e.note,"   ",e.aux,"   depot ",q.depot,"   ",q.gap," m   ",q.stores," powered, ",w.net.total(q.stock)," items")
	if images:
		var bounds:=Rect2(Vector2.ZERO,b.span)
		for a in b.areas:
			verify(bounds.encloses(a.rect),shot+" visible "+a.id)
			if a.id in ["apply","aux"]:verify(a.rect.size.x>=140. and a.rect.size.y>=56.,shot+" full action")
	return q

func locked()->bool:
	var b=w.book
	var pin:Dictionary=w.pilot.pin.duplicate()
	if not await masts():return false
	var q:=await inspect_relay("01-research")
	if not verify(q.issue=="research" and q.online and q.visited and q.depot==52 and q.stock=={"ice":240} and not q.air,"Linked ice store still needs Robotics and a breathable command post"):return false
	await pad(JOY_BUTTON_X)
	if not verify(b.visible and b.page=="research" and b.current().id=="tech/robotics","Inspect the specific technology, no purchase"):return false
	await capture("02-branch")
	await pad(JOY_BUTTON_B)
	if not verify(b.visible and b.page=="sites" and b.tab==1 and b.current().id=="61" and not w.career.has("robotics") and not w.work.mast and w.pilot.pin==pin,"Return to the same blocked endpoint"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	q=await inspect_relay("03-local")
	if not verify(q.id==82 and not q.remote and not q.issue and q.depot==79,"Nearby local camera needs only power"):return false
	await pad(JOY_BUTTON_X)
	await wait(36)
	if not verify(not b.visible and w.work.mast==82 and not w.work.remote and w.pilot.pin==pin,"Local orbit with no remote billing"):return false
	await capture("04-orbit")
	await pad(JOY_BUTTON_Y)
	if not verify(b.visible and b.page=="build","A local camera keeps the normal catalogue"):return false
	await pad(JOY_BUTTON_B)
	if not await masts():return false
	await pad(JOY_BUTTON_A)
	if not verify(not b.visible and w.work.mast==82 and w.pilot.pin.get("site")==61 and w.pilot.pin.pos==w.works.sites[61].pos,"Mark the selected distant mast without changing cameras"):return false
	await tap(KEY_V)
	return verify(not w.work.mast and not w.work.remote,"Back to the operator")

func earned()->bool:
	if not verify(w.actor.comfortable and w.career.has("robotics"),"Load the finished paid lab shift"):return false
	await look(0.,-.2)
	if not await masts():return false
	var q:=await inspect_relay("05-ice")
	if not verify(q.id==61 and q.remote and not q.issue and q.designs==1 and q.depot==52 and q.shortage=={"frame":1,"wire":2},"Eligible with one design but only ice in stock"):return false
	var surface=w.geo._surface
	var at:Vector3=w.works.sites[61].pos+Vector3(9.,0,6.)
	var tile:Vector2i=w.geo.Bed.key(at.x,at.z)
	var home_tile:Vector2i=w.geo.Bed.key(w.actor.position.x,w.actor.position.z)
	if not verify(not surface._colliders.has(tile) and q.metres>1000.,"Far terrain starts unloaded"):return false
	await pad(JOY_BUTTON_X)
	await wait(60)
	var hit:Dictionary=w.cast_ray(at+Vector3.UP*20.,at-Vector3.UP*20.)
	if not verify(w.work.remote==61 and hit and hit.collider==surface._colliders.get(tile) and surface._colliders.has(home_tile),"Stream the distant ice floor while retaining the laboratory"):return false
	await capture("05-ice-orbit")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await wait(25)
	if not verify(not w.work.mast and not surface._colliders.has(tile) and w.actor.comfortable,"Leave on the pad, release the distant terrain"):return false
	await capture("05-lab")
	if not await masts():return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	q=await inspect_relay("06-remote")
	if not verify(q.id==82 and q.remote and not q.issue and not q.shortage and q.stock.get("frame",0)>0 and q.stock.get("wire",0)>=2,"View from the breathable lab, with staged material"):return false
	if not verify(q.depot==79 and q.origins.frame.has(28) and q.origins.wire.has(28) and not q.origins.frame.has(79),"The nearest depot is not the only supplier"):return false
	if images:
		for value in [1.,0.]:
			var input:=InputEventJoypadMotion.new()
			input.axis=JOY_AXIS_RIGHT_Y
			input.axis_value=value
			event(input)
			await wait()
		if not verify(w.book.note_index==1 and w.book.current().id=="82","Page the linked inventory without changing masts"):return false
		await capture("06-stock")
		await tap(KEY_COMMA)
		if not verify(w.book.note_index==0,"Return to the design parts using the keyboard"):return false
	await pad(JOY_BUTTON_X)
	await wait(75)
	if not verify(w.work.mast==82 and w.work.remote==82 and w.actor.comfortable,"Connect to the paid remote camera"):return false
	var readout:Dictionary=w.visor.scope.read(w)
	if not verify(readout.nodes.size()==3 and readout.linked==3 and readout.point==w.work.focus and readout.point.distance_to(w.actor.position)>180.,"The survey reports the remote focus and all three powered depots"):return false
	await capture("07-remote-orbit")
	if "--place" in OS.get_cmdline_user_args():return await build_remote()
	await tap(KEY_V)
	return verify(not w.work.mast and not w.work.remote,"Close the relay")

func build_remote()->bool:
	var stock:Dictionary=w.ops.stock(28).duplicate()
	var bag:Dictionary=w.pilot.cargo.duplicate()
	var count:int=w.works.count("mast")
	await pad(JOY_BUTTON_Y)
	if not verify(w.book.page=="blueprints" and w.book.current().id=="0","Build opens the design library at the remote camera"):return false
	await capture("08-design")
	await pad(JOY_BUTTON_A)
	await wait(15)
	if not verify(w.work.tool=="stamp" and w.work.remote==82,"Project only the saved design from the paid camera"):return false
	key(KEY_A,true)
	await wait(56)
	key(KEY_A,false)
	await wait(34)
	print("WEST  ",w.work.focus,"   ",w.work._point,"  ",w.work.problem)
	var readout:Dictionary=w.visor.scope.read(w)
	print("OUT OF RANGE  ",readout.toward,"   ",readout.shift," m to stock")
	if not verify(readout.target and readout.linked==1 and readout.nearest==161 and readout.toward==28 and readout.shift>0 and not readout.paid,"Guide to the stocked depot outside the first piece's reach"):return false
	if not verify(w.work._proposal.get("supply_label")=="Depot 161" and not w.work.shortage().is_empty(),"The western anchor can only reach the empty rail depot"):return false
	await tap(KEY_E)
	await capture("09-out-of-range")
	if not verify(w.works.count("mast")==count and w.pilot.cargo==bag,"Cannot spend a carried frame through a remote stamp"):return false
	key(KEY_D,true)
	await wait(112)
	key(KEY_D,false)
	key(KEY_W,true)
	await wait(90)
	key(KEY_W,false)
	await wait(34)
	print("EAST  ",w.work.focus,"   ",w.work._point,"  ",w.work.problem,"  ",w.work.subtitle)
	readout=w.visor.scope.read(w)
	if not verify(readout.point==w.work._active[0].pos and not readout.toward and readout.supply==28 and readout.paid.size()==1 and w.work.subtitle.begins_with("Depot 028"),"Show the debit source at the affordable anchor"):return false
	await capture("10-place")
	if not verify(not w.work.problem and w.work._proposal.receipt.paid=={"frame":1,"wire":2},"Anchor within the stocked depot's radius"):return false
	await tap(KEY_E)
	await wait(24)
	await capture("11-mast")
	if not verify(w.works.count("mast")==count+1 and w.pilot.cargo==bag,"One new site, no changes to the commander's pack"):return false
	if not verify(w.ops.stock(28).get("wire",0)==stock.wire-2 and w.ops.stock(28).get("frame",0)==stock.frame-1,"Pay from the on-site depot"):return false
	await tap(KEY_V)
	await wait(25)
	if not verify(w.visor.scope.read(w).is_empty(),"The camera scale is gone on foot"):return false
	if not await reload():return false
	return verify(w.works.count("mast")==count+1 and not w.work.mast and not w.work.remote and w.career.has("robotics"),"Permanent mast, research retained and camera closed")

func outside()->bool:
	if not await walk(w.works.sites[home].pos,.42,false) or not await exit_hearth():return false
	if not await masts():return false
	var q:=await inspect_relay("12-airlock")
	if not verify(q.issue=="air" and q.robotics and q.stores and q.visited,"Only the commander's location blocks access"):return false
	await pad(JOY_BUTTON_X)
	var pin:Dictionary=w.pilot.pin
	if not verify(not w.book.visible and not w.work.mast and pin.get("return",false) and pin.get("id")==home and pin.pos==w.hab.entry(home),"Mark the usable airlock instead of entering survey"):return false
	await capture("13-home")
	return true

func exercise()->void:
	if not await join_campaign():finish();return
	if "--eva" in OS.get_cmdline_user_args():
		await close_leg(await outside(),false)
		return
	await close_leg(await earned() if w.career.has("robotics") else await locked(),false)
