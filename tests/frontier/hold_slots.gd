extends "res://tests/frontier/settler.gd"
## A running surface miner is a useful edge case for the stock ledger.
## Once its first parcel has been collected, no stack is available but the
## next cycle has already reserved the same slot. Use a real seam and belt.
const Slip:=preload("res://scripts/frontier/ui/cargo_sheet.gd")
var miner:int
var depot:int
var seam:Vector3

func _station(kind:String,angle:float)->int:
	for i in 16:
		var pos:=surface(seam+Vector3.FORWARD.rotated(Vector3.UP,angle+i*TAU/16.)*10.)
		var site:Dictionary=w.works.snap(kind,pos,0,false,0)
		var id:int=w.next_id
		if w.works.place([site])=="":return id
	return 0

func _line(kind:String,a:int,b:int)->bool:
	var error:String=w.works.connect_line({"kind":kind,"a":a,"b":b,"filter":"","via":[],"tier":1})
	return verify(error=="","Build "+kind+"   "+error)

func _miner()->bool:
	var strike:=await survey("ore",true)
	if not verify(strike.get("kind")=="seam","A real iron seam"):return false
	seam=strike.pos
	w.actor.warp(surface(seam+Vector3.BACK*5.)+Vector3.UP*.09,0.,-.12)
	await wait(34)
	miner=w.next_id
	var error:String=w.works.place([w.works.snap("digger",seam,0,false,0)])
	if not verify(error=="","Fit an extractor   "+error):return false
	# The ridge is in shadow at landing. Run the whole chain on a cooled grid.
	var supply:=_station("fission",0.)
	if not verify(supply>0,"Place a generator") or not _line("power",supply,miner):return false
	var field:=_station("radiator",PI*.5)
	if not verify(field>0,"Place the radiator field") or not _line("power",supply,field):return false
	var m:Dictionary=w.net.machines[miner]
	for i in 92:
		w._simulate(.5)
		if m.stock and m.progress>.03:break
	if not verify(m.powered and m.running and m.stock=={"ore":1},"Produce ore and begin another run   "+m.status):return false
	if not await inspect_station(miner) or not await pick("cargo"):return false
	if not verify(w.book.current().get("id")=="stack/ore","First output appears in Take"):return false
	var ledger:Dictionary=w.net.manual_buffer(miner)
	verify(ledger.stored==1 and ledger.processing==1 and ledger.free==14,"One stored, one promised")
	verify(Slip.pending(w,miner).contains("1 slot"),"Explain the one-slot hold")
	await capture("31-first-ore")
	var before:int=w.pilot.cargo.get("ore",0)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.cargo.get("ore")==before+1 and m.stock.is_empty() and w.book.current().is_empty(),"Collect only the loose ore"):return false
	ledger=w.net.manual_buffer(miner)
	verify(ledger.stored==0 and ledger.processing==1 and ledger.free==15,"The next run keeps its slot")
	await capture("32-empty-extractor")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(w.book.manifest.projected(w.book,w.book.current()).get("blocked")=="Output only","The Store tab explains an output-only machine")
	verify(w.ops.transfer(1,miner,"ore",1).contains("Output only") and w.pilot.cargo.ore==before+1,"No reverse transfer into a running extractor")
	w.book.close()
	m.enabled=false
	w._simulate(.5)
	verify(not m.running and m.reserved==1 and Slip.pending(w,miner).contains("1 slot"),"Isolation holds a paid batch")
	m.enabled=true
	return true

func _delivery()->bool:
	depot=_station("depot",-PI*.5)
	if not verify(depot>0,"Place a goods depot") or not _line("belt",miner,depot):return false
	if not _line("power",miner,depot):return false
	for i in 80:
		w._simulate(.5)
		if w.net.incoming(depot).size():break
	var ledger:Dictionary=w.net.manual_buffer(depot)
	if not verify(ledger.stored==0 and ledger.incoming==1 and ledger.free==ledger.capacity-1,"An arriving parcel takes one slot"):return false
	verify(Slip.pending(w,depot).contains("Incoming") and Slip.pending(w,depot).contains(w.item("ore")),"Identify travelling goods")
	w.actor.warp(surface(seam.lerp(w.works.sites[depot].pos,.6)+Vector3.BACK*3.)+Vector3.UP*.09,0.,0.)
	w.inspect(depot)
	if not await pick("cargo"):return false
	await capture("33-in-transit")
	w.book.close()
	for i in 20:
		w._simulate(.5)
		if w.ops.stock(depot).has("ore"):break
	ledger=w.net.manual_buffer(depot)
	verify(ledger.stored==1 and ledger.free==ledger.capacity-ledger.incoming-1,"Receipt releases its reservation")
	return true

func _press()->bool:
	var pos:=surface(w.works.sites[depot].pos+Vector3.RIGHT*10.)
	var id:int=w.next_id
	var issue:String=w.works.place([w.works.snap("press",pos,0,false,0)])
	if not verify(issue=="" and w.net.configure(id,"press")=="","Install a sintering press   "+issue):return false
	if not _line("power",depot,id):return false
	var feed:int=w.next_id
	if not _line("belt",depot,id):return false
	w.actor.warp(surface(pos+Vector3.BACK*4.)+Vector3.UP*.09,0.,0.)
	await wait(30)
	var m:Dictionary=w.net.machines[id]
	for i in 118:
		w._simulate(.5)
		if m.running and w.net.incoming(id):break
	var ledger:Dictionary=w.net.manual_buffer(id)
	if not verify(ledger.processing==2 and ledger.incoming==1 and ledger.stored==0,"One charged batch, one parcel in transit   "+str(ledger)+"  "+m.status):return false
	verify(m.reserved==1 and ledger.free==ledger.capacity-3,"Two input slots already cover one output")
	verify(Slip.pending(w,id).contains("2 slots") and Slip.pending(w,id).contains("Incoming"),"Explain the batch and the belt together")
	w.inspect(id)
	if not await pick("cargo"):return false
	await capture("34-charged-batch")
	w.book.close()
	m.enabled=false
	w.net.links[feed].enabled=false
	w._simulate(.5)
	ledger=w.net.manual_buffer(id)
	verify(ledger.processing==2 and ledger.incoming==0 and w.net.links[feed].packets.size()==1,"A held belt stops promising space without losing its parcel")
	if not await reload():return false
	m=w.net.machines[id]
	verify(m.batch=={"ore":2} and m.reserved==1 and w.net.manual_buffer(id)==ledger,"Restore the interrupted batch exactly once")
	w.net.links[feed].enabled=true
	verify(w.net.manual_buffer(id).incoming==1,"Reconnected parcels reserve space again")
	m.enabled=true
	for i in 48:
		w._simulate(.5)
		if m.stock.has("frame"):break
	if m.stock.get("frame")!=1:
		for device in w.net.machines.values():
			print(device.kind,"  ",device.status,"   ",device.heat," C    ",device.progress,"   ",device.stock,"   ",device.made)
	return verify(m.made.get("frame")==1 and m.stock.get("frame")==1,"The resumed run delivers one finished frame")

func exercise():
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		if not await _miner() or not await _delivery() or not await _press():
			verify(false,"Complete the reserved-slot exercise")
			print("STOP   ",w.actor.position,"   ",w.book.page,"   ",w.book.current(),"  ",w.prompt)
			await capture("failure")
	finish()
