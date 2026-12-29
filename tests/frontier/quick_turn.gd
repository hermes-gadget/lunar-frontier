extends "res://tests/frontier/turnaround.gd"
## Starting with mars_departure, run turnaround.gd with no arguments to
## order a fourth tanker, then run this chapter and finally --flight on
## the resulting quicksaves. Use only disposable copies of the campaign.
const Prints:=preload("res://scripts/frontier/hab/editions.gd")

func service_record(delivered:bool)->bool:
	var port=w.port
	await tap(KEY_TAB)
	if not await pick("port"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	var b=w.book
	if not verify(b.tab==2 and b.current().id=="service_trial/0","Quick turn in Service trials"):return false
	var data:Dictionary=b.current().details
	print("QUICK TURN ",w.elapsed,"   ",data)
	if not verify(data.earned==delivered and (Prints.FLEET in Prints.available(w))==delivered,"Daybreak requires the fourth paid delivery"):return false
	if delivered:
		var seconds:=snappedf(port.history[3].elapsed-port.history[2].elapsed,.001)
		if not verify(b.current().readout=="Earned" and data.best=={"start":3,"finish":4,"time":seconds} and seconds<=7200.,"Record matches actual docking interval"):return false
		await capture("turn-earned")
		await pad(JOY_BUTTON_A)
		if not verify(b.tab==1 and b.current().id=="replay_4" and b.current().details.spent==port.PARTS,"Best flight opens the paid log entry"):return false
		await capture("turn-log")
	else:
		if not verify(data.best.is_empty() and data.active.get("flight")==3,"Active window starts at the Mars handoff"):return false
	await close_pages()
	return true

# Do not strand the stack's water behind sterile filters for the mill.
func prioritise_melt(id:int)->bool:
	var m:Dictionary=w.net.machines[id]
	var job:Dictionary=m.jobs.back()
	if not verify(job.recipe=="purifier" and job.total>=13,"Identified extra ice for the stack"):return false
	if not await inspect_station(id) or not await pick("config"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(w.book.tab==3 and w.book.page=="configure","Queue controls"):return false
	await pad(JOY_BUTTON_DPAD_UP)
	if not verify(w.book.current().id=="job/"+str(job.id) and "Run next" in w.book.current().aux,"Review the newest water order"):return false
	await pad(JOY_BUTTON_X)
	if not verify(w.book.current().id=="next","Offer Run next"):return false
	await pad(JOY_BUTTON_A)
	print("REORDERED  ",m.jobs,"   run_next ",m.run_next)
	if not verify(m.jobs.front().id==job.id or m.run_next==job.id,"Prioritise water for both lines"):return false
	await close_pages()
	return true

func fill_during_assembly()->bool:
	rig()
	var id:int=w.works.nearest("pad",origin)
	var manifest:Dictionary=w.port.manifests[id]
	if not verify(manifest.automatic and manifest.stock.is_empty(),"Empty pad with automatic loading"):return false
	if not await service_record(false):return false
	# The dry set still needs hydrogen to refine titanium. Chill oxygen
	# first to leave that supply free and empty the older oxygen buffer.
	# The build outlasts one boil-off interval at each powered reservoir.
	# Pay for a spare parcel of each fuel, including its water and gas.
	var wash:int=w.works.nearest("purifier",origin)
	stack_id=w.works.nearest("electrolyser",origin)
	var chiller:int=w.works.nearest("cold",origin)
	cryo_state(chiller)
	if not await order_batch(wash,"purifier",13) or not await prioritise_melt(wash):return false
	if not await pipe_walk(24,-21.5) or not await order_batch(stack_id,"electrolyser",25):return false
	if not await pipe_walk(30,-21) or not await stroll(32,-28) or not await stroll(34,-31):return false
	if not await order_batch(chiller,"oxygen_liquid",25):return false
	if not await order_batch(chiller,"hydrogen_liquid",25):return false
	if not await return_from_chiller():return false
	if not verify(w.actor.comfortable,"Wait inside Hearth"):return false
	for i in 16:
		if w.port.loaded(id):break
		await tap(KEY_TAB)
		if not await pick("port") or not await pick("turnaround"):return false
		print("WATCH ",i,"  ",w.elapsed,"   ",w.book.current().description)
		if not await pick("watch"):return false
		if not verify(w.fast>0 and not w.book.visible,"Start a service watch"):return false
		for t in 194:
			if not w.fast:break
			await wait(10)
		await wait(12)
		if not verify(not w.fast and w.actor.comfortable,"Return to a safe room"):return false
		print("RESUME ",w.elapsed,"   ",w.visor.headline,"   ",w.visor.sub,"   ",manifest.stock)
		machine_report()
		cryo_state(chiller)
		if "No progress" in w.visor.sub:break
	if not verify(w.port.loaded(id) and manifest.reloaded and manifest.stock==w.port.PARTS and manifest.paid==w.port.PARTS,"Automatic debit of flight hardware and both propellants"):
		account("DELAY")
		return false
	return await service_record(false)

func fourth_flight()->bool:
	var first_three:Array=w.port.history.duplicate(true)
	if not await service_record(false) or not await fly(4):return false
	if not verify(w.port.history.slice(0,3)==first_three,"Initial flights unchanged"):return false
	if not await service_record(true):return false
	var logbook:Array=w.port.history.duplicate(true)
	if not await reload():return false
	if not verify(w.port.history==logbook and w.career.era==9,"Preserve the four paid receipts in Free play"):return false
	return await service_record(true)

func exercise()->void:
	if not await join_campaign():finish();return
	if not verify(w.career.era==9 and not w.unlimited and w.port.flights==3 and w.port.history.all(func(e):return e.spent==w.port.PARTS),"Paid Mars departure"):finish();return
	if "--flight" in OS.get_cmdline_user_args():await close_leg(await fourth_flight())
	else:await close_leg(await fill_during_assembly())
