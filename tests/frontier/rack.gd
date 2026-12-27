extends "res://tests/frontier/transactions.gd"
## Controlled stock changes via transfers and local building receipts.
## The optional cargo_deck replay also tests the actual vehicle UI.

func weigh(key:String,kg:float,bars:int,combined:=false)->bool:
	# Allow one full 10 Hz freight tick after each transaction.
	await wait(8)
	var car=w.freight.rover
	var art=car.art
	var g=art.gauge
	if not verify(is_equal_approx(w.pilot.mass(w.freight.cargo),kg) and is_equal_approx(car.load_kg,kg),"Deck inventory and suspension · "+key):return false
	if not verify(g.product==key and g.mixed==combined and g.bars==bars and g.rated_kg==w.freight.capacity(),"Load and rating · "+key):return false
	for label in g.mass_labels:
		if not verify(is_equal_approx(label.text.to_float(),kg),"Scale reads "+str(kg)):return false
	return verify(art.current_cargo==key and (not is_instance_valid(art.stowed) if not key else art.stowed.get_meta("product")==key),"Pallet · "+key)

func handle()->bool:
	at(42,15)
	w.pilot.cargo=works.cards.kestrel.cost.duplicate()
	var issue:String=works.place([piece("kestrel")])
	if not verify(issue=="","Vehicle bay · "+issue):return false
	var id:int=w.freight.vehicle
	await wait(160)
	w.actor.position=foundation+Vector3.BACK*6.
	if not await weigh("",0.,0):return false
	w.pilot.cargo={"ice":101}
	if not verify(w.ops.transfer(1,id,"ice",101).contains("100"),"Only the rated 1,100 kg fits"):return false
	if not await weigh("ice",1100.,12):return false
	w.freight.upgrade=true
	if not await weigh("ice",1100.,8):return false
	w.pilot.cargo={"wire":510}
	w.ops.transfer(1,id,"wire",510)
	if not await weigh("ice",1600.,12,true):return false
	if not verify(w.pilot.cargo=={"wire":10},"Reject the excess"):return false
	w.pilot.cargo.clear()
	if not verify(works.spend(foundation,{"ice":100,"wire":500}),"Parked deck supplies a site"):return false
	if not await weigh("",0.,0):return false
	for key in ["nickel","cell","tube","hauler","controller","oxygen_pack","seal"]:
		w.pilot.cargo={key:1}
		w.ops.transfer(1,id,key,1)
		if not await weigh(key,w.net.items[key].kg,1):return false
		if not verify(works.spend(foundation,{key:1}),"Withdraw "+key):return false
	return await weigh("",0.,0)

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	verify(await handle(),"Cargo rack")
	finish()
