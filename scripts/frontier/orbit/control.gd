extends Node3D
## Both locations share the colony clock. Only one of them mounts a
## first-person camera and collision world at a time. Route records own
## moving cargo even while neither end of a service is being rendered.
const Service:=preload("res://scripts/frontier/orbit/services.gd")
const M:=Service.M
const Cabin:=preload("res://scripts/frontier/orbit/habitat.gd")
const View:=preload("res://scripts/frontier/orbit/transport.gd")
const HELM:=preload("res://scripts/frontier/orbit/instruments.gd")
const DOCKING:="Dock 01"
var w
var routes:=Service.new()
var station:=preload("res://scripts/frontier/orbit/station.gd").new()
var surface:=preload("res://scripts/frontier/orbit/watch.gd").new()
var voyage:=preload("res://scripts/frontier/orbit/voyage.gd").new()
var trade:=preload("res://scripts/frontier/orbit/trade.gd").new()
var rig:=View.new()
var room:=Cabin.new()
var broadcast:=preload("res://scripts/frontier/orbit/downlink.gd").new()
var intercom:=preload("res://scripts/frontier/orbit/cabin_mix.gd").new()
# Keep the same astronomical map through flight / cabin camera cuts.
# Each stage owns its exposure and orientation, only the map is shared.
var sky:Sky
var origin:=0
var epoch:=0.
var home:=Vector3.ZERO
var bulk:={}
var where:="moon"
var boarding_pad:=0
var trips:=0
var runs:=0
var escape:=0.
var locker:={}
var specimens:={}
var _skip:=false
var _advance:=0.
var _clock:=0.
var _notice:=""
var _detail:=""
var _time:=0.
var _watch:=0
var _surface_camera:=0
var _prev_cull:=0
var _paused:=false

func setup(world:Node)->void:
	name="Spaceway"
	w=world
	routes.o=self
	station.bind(self)
	trade.o=self
	voyage.o=self
	w.net.shuttle_hold=routes.committed
	w.port.freight.reserve=station.refunds
	rig.o=self
	room.o=self
	add_child(intercom)
	voyage.transfer=preload("res://scripts/frontier/orbit/transfer_mix.gd").new()
	voyage.transfer.bind(self)

func snapshot()->Dictionary:
	return {"version":1,"where":where,"origin":origin,"epoch":epoch,"home":home,"runs":runs,
		"ride":boarding_pad,"trips":trips,"escape":escape,"motion":room.snapshot(),"locker":locker.duplicate(),"specimens":specimens.duplicate(),
		"station":station.snapshot() if online() else {},"watch":surface.snapshot(),"trade":trade.snapshot(),"voyage":voyage.snapshot(),
		"bulk":bulk.duplicate(),"fleet":routes.fleet.duplicate(true),"serial":routes.serial,"log":routes.logbook.duplicate(true),
		"last_window":routes._last_window,"fractions":routes.fractions,"turns":routes.turns,
		"deliveries":routes.deliveries,"receipts":routes.receipts.duplicate()}

func restore(s:Dictionary)->void:
	if s.is_empty():return
	where=s.where
	origin=s.origin
	epoch=s.epoch
	home=s.home
	runs=s.runs
	boarding_pad=s.ride
	trips=s.trips
	escape=s.escape
	bulk=s.bulk.duplicate()
	locker=s.locker.duplicate()
	specimens=s.get("specimens",{}).duplicate()
	routes.fleet=s.fleet.duplicate(true)
	routes.serial=s.serial
	routes.logbook=s.log.duplicate(true)
	routes._last_window=s.last_window
	routes.fractions=s.fractions
	routes.turns=s.turns
	routes.deliveries=s.deliveries
	routes.receipts=s.receipts.duplicate()
	voyage.restore(s.get("voyage",{}))
	station.restore(s.get("station",{}))
	surface.restore(s.get("watch",{}))
	var valid:bool=trade.restore(s.get("trade",{}))
	assert(valid)
	room.restore(s.motion)
	for id in routes.fleet:redraw(id)
	if away():
		_prepare()
		if where=="orbit":_enter_station()
		else:rig.begin()

func online()->bool:return origin>0
func dry()->Dictionary:return w.port.freight.stock
# Harrier exchanges sealed cargo only at contact. Goods stay in their
# original stores throughout the burn. Test every stow against the
# current rack and the rack that will exist immediately after exchange.
func free_dry()->Dictionary:
	var collect:Dictionary=w.port._voyage.get("freight",{}).get("collect",{})
	if not collect:return dry()
	var stock:=dry().duplicate()
	if not M.take(stock,collect):return {}
	return stock

func rack_fits(stock:Dictionary)->bool:
	var items:Dictionary=w.net.items
	if not M.Holds.fits(items,stock,cells(),limit()):return false
	var load:Dictionary=w.port._voyage.get("freight",{})
	if not load:return true
	var settled:=stock.duplicate()
	if not M.take(settled,load.collect):return false
	M.add(settled,load.send)
	return M.Holds.fits(items,settled,cells(),limit())

func cells()->int:return w.port.freight.CELLS+(station.count("rack")+int(voyage.yard>0))*32
func limit()->float:return w.port.freight.LIMIT+(station.count("rack")+int(voyage.yard>0))*2400.
func docks()->int:return station.dock_count()
func bulk_capacity()->int:return 384+station.count("rack")*96+160*int(voyage.yard>=2)
func away()->bool:return where!="moon"
func flying()->bool:return where in ["up","back","escape"]
func age()->float:return maxf(0.,w.elapsed-epoch) if online() else 0.
func waiting()->bool:return _watch!=0 or _advance>0.

func docking_time()->float:
	# The surface watch controls the capture arm from mission control.
	if voyage.yard==2:return 4.
	return 6. if w.districts.town.enabled(10) else 10.

func commission(id:int)->void:
	origin=id
	epoch=w.elapsed
	home=w.port.stations[id].pos
	station.commission()
	w.channel.offer("ellis_core")
	w.milestone.emit("orbit")

func boarding()->bool:
	if flying():return true
	for r:Dictionary in routes.fleet.values():
		if r.request:return true
	return false

func fare()->float:return w.pilot.load_kg()

func passage_hold(r:Dictionary)->String:
	if w.pilot.reserved_kg>0.:return "Finish the suit batch before boarding"
	if fare()>Service.CABIN+.001:return "Stow cargo first   ·   %.1f / 45 kg"%fare()
	if r.request=="back":
		if where!="orbit" or not room.at_gate(r.dock):return "Return to Dock %02d"%(r.dock+1)
		return ""
	if where!="moon" or not online() or w.port.in_flight():return "Check passage"
	if w.freight.riding or w.expeditions.restriction() or w.thrust or w.work.mast or w.survival.station:return "Approach the terminal on foot"
	if w.actor.position.distance_to(w.port.stations[r.pad].pos)>38.:return "Board within 38 m of the pad"
	if w.actor.position.distance_to(w.port.stations[r.pad].pos)<6.:return "Stand back from the engines"
	return ""

func report(r:Dictionary,title:String,detail:String)->void:
	if _watch==r.pad:
		_watch=0
		_advance=0.
		w._halt(title)
	if away():
		_notice=title
		_detail=detail
		_time=6.
	elif r.mode!="repeat" or r.request or r.returned==0:w.report(title,detail)

func stow(id:int)->String:
	# Stow all loose freight or none. Never strand a personal
	# instrument in a cargo slot that cannot take it.
	if where=="orbit":return room.stow()
	if not id in w.port.manifests or w.actor.position.distance_to(w.port.stations[id].pos)>38.:return "Approach the pad"
	if not w.pilot.cargo:return "Pack empty"
	var stock:Dictionary=M.stowable(w.net.items,w.pilot.cargo)
	if not stock:return "Personal items stay in your pack   ·   "+w.goods(w.pilot.cargo)
	var pending:={}
	for k in stock:
		if w.net.manual_space(id,k,pending)<stock[k]:return "No room in this hold for "+w.item(k)
		pending[k]=stock[k]
	for k in pending:
		var n:int=w.net.deposit(id,k,pending[k])
		assert(n==pending[k])
		w.pilot.take(k,n)
	if w.pilot.cargo:return "Freight stowed   ·   Kept "+w.goods(w.pilot.cargo)
	return "Pack unloaded to pad %03d"%id

func wait_for(id:int)->String:
	if id not in routes.fleet or not routes.active(id):return "Start a service first"
	if flying():return "Flight in progress"
	var r:Dictionary=routes.fleet[id]
	if r.phase=="stand":
		var q:=routes.quote(r)
		if not q.ready and not q.issue.begins_with("Loading"):return q.issue
	if where=="moon":
		w.book.close()
		w.advance(210)
		if not w.fast:return "Shift unavailable"
	else:
		if not room.safe() or room.rim.active:return "Return to a stationary pressure cabin"
		w.book.close()
		_advance=210.
	_watch=id
	return ""

func _prepare()->void:
	w.audio.mute_field()
	w._halt("Boarding")
	_watch=0
	_advance=0.
	if w.map.visible:w.map.hide()
	if w.book.visible:w.book.close()
	w.set_pointer(false)
	w.actor.seat(true)
	w.hands.hide()
	w.lower.hide()
	w.lamp.visible=false
	w.controls.clear()
	w._held=""
	w.mining_t=0.
	if w.silhouette:w.silhouette.sample(0.,w.Suit.View.OFF,w.lower,w.hands,w.actor.pitch)

func _enter_station()->void:
	if not _paused:
		_prev_cull=w.camera.cull_mask
		w.camera.cull_mask=0
		_paused=true
	# Render the station over one inert sky. No surface draw calls while
	# away. The same simulation nodes and all their accounts remain live.
	room.mount(rig.detach())

func _leave_station()->void:
	if _paused:
		_paused=false
		w.camera.cull_mask=_prev_cull
	rig.limb=room.unmount()

func ride(id:int,up:bool)->void:
	_prepare()
	if not up:_leave_station()
	boarding_pad=id
	where="up" if up else "back"
	_skip=false
	rig.begin()

func evacuate()->String:
	if where!="orbit" or not room.safe():return "Use the shelter first"
	if station.project:return "Finish or cancel assembly first"
	if boarding():return "Cancel the current passage first"
	# The lifeboat is not a freight route. Keep the whole field bag here,
	# even when a fully stocked station would refuse a normal delivery.
	var staged:=locker.duplicate()
	M.add(staged,w.pilot.cargo)
	if not M.locker_ok(w.net.items,staged):return "Make space in the personal locker before leaving"
	locker=staged
	# Serial numbers follow the finds into the locker, including during a cold resume.
	specimens.merge(w.ops.fragments)
	w.ops.fragments.clear()
	for key in w.pilot.cargo.keys():w.pilot.take(key,w.pilot.cargo[key])
	_prepare()
	_leave_station()
	where="escape"
	boarding_pad=0
	escape=0.
	_skip=false
	rig.begin()
	return ""

func target()->Transform3D:
	var pad:int=boarding_pad if boarding_pad else origin
	var piece:Dictionary=w.port.stations.get(pad,{})
	if piece:
		return Transform3D(Basis(Vector3.UP,piece.yaw*PI*.5),piece.pos+Vector3.UP*1.2)
	return Transform3D(Basis.IDENTITY,w._landing)

func arrive(id:int,up:bool)->void:
	if not flying():return
	var capsule:=where=="escape"
	rig.finish()
	intercom.quiet()
	voyage.transfer.stop()
	w.audio.one("latch","Vehicles",-4.,.8)
	where="orbit" if up else "moon"
	advance_stop()
	_skip=false
	escape=0.
	trips+=1
	if up:
		room.entry(routes.fleet.get(id,{}).get("dock",0))
		_enter_station()
		w.channel.offer("tess_first")
		_notice="Cairn   /   Dock %02d"%(routes.fleet.get(id,{}).get("dock",0)+1)
		_detail="Welcome aboard"
		_time=6.
	else:
		# A passenger can return via any operational pad. Use a known
		# accessible patch beside it, never the exhaust trench.
		w.actor.seat(false)
		var p:=landing(id if not capsule else origin)
		w.actor.warp(p)
		w.actor.comfortable=false
		w.geo.follow(p,p)
		w.camera.transform=w.actor.eye_transform()
		w.camera.make_current()
		w.camera.fov=w.fov
		w.actor.reset_physics_interpolation()
		w.camera.reset_physics_interpolation()
		w.set_pointer(false)
		w.report("Lunar surface","Bag stored at Cairn" if capsule else "Arrival at pad %03d"%id)
		redraw(id)
	boarding_pad=0

func landing(id:int)->Vector3:
	if id in w.port.stations:
		var site:Dictionary=w.port.stations[id]
		for radius:float in [17.,19.,23.,27.]:
			for i in 16:
				var p:Vector3=site.pos+Vector3.BACK.rotated(Vector3.UP,i*PI/8.+site.yaw*PI*.5)*radius
				p.y=w.geo.floor_at(p+Vector3.UP*2.5)
				if absf(p.y-site.pos.y)>3.5:continue
				if w.expeditions.tools.clear(p+Vector3.UP*.09,.68,2.05):return p+Vector3.UP*.14
	return w._landing+Vector3.UP*.26

func advance_stop()->void:
	_watch=0
	_advance=0.

func handle(event:InputEvent)->bool:
	if voyage.film:
		if w.controls.pressed(event,"use") or w.controls.pressed(event,"back"):voyage.finish()
		elif w.controls.pressed(event,"camera"):voyage.film.cycle()
		return true
	if broadcast.film:
		if w.controls.pressed(event,"use") or w.controls.pressed(event,"back"):broadcast.finish(w)
		return true
	if not away():return false
	if flying():
		if w.controls.pressed(event,"use"):_skip=true
		if w.controls.pressed(event,"camera"):rig.cycle()
		return true
	if w.book.visible:
		w.book.feed(event)
		return true
	if _advance>0. and (w.controls.pressed(event,"use") or w.controls.pressed(event,"back")):
		advance_stop()
		return true
	room.handle(event)
	return true

func step(dt:float)->void:
	routes.tick(dt)
	if online():
		if where=="orbit":room.breathe(dt)
		station.tick(dt)
		trade.step(dt)
		voyage.step(dt)
		surface.tick(self,dt)
		if _advance and voyage.delay():
			advance_stop()
			station.signal_event("Assembly paused",voyage.delay())
		elif _advance and station.life.shortage():
			advance_stop()
			station.signal_event("Watch interrupted",station.life.shortage())
	if where=="escape":
		escape+=dt
		if escape>=Service.DOWN:arrive(0,false)
	if where=="moon" and not w.fast:_watch=0

func progress()->float:
	if where=="escape":return clampf(escape/Service.DOWN,0.,1.)
	if not boarding_pad in routes.fleet:return 0.
	return clampf(routes.fleet[boarding_pad].elapsed/(Service.UP if where=="up" else Service.DOWN),0.,1.)

func travel(dt:float)->void:
	var ff:=flying() and _skip
	var next:=where
	var budget:=minf(_advance,dt*60.) if _advance>0. else (3.2 if ff else dt)
	_clock+=budget
	while _clock>=.099999 and away() and next==where:
		_clock-=.1
		w._simulate(.1,false)
		if _advance>0.:
			_advance=maxf(0.,_advance-.1)
			if not _advance:advance_stop()
		if ff and not _skip:break
	if next!=where:_clock=0.
	if not away():return
	_time=maxf(0.,_time-dt)
	if flying():rig.camera(clampf(progress()+_clock/(Service.UP if where=="up" else Service.DOWN),0.,1.))
	else:
		if w.free_look and not w.book.visible and not _advance:room.tick(dt)
		else:room.tick(dt,false)
	intercom.sample(self,dt)
	voyage.transfer.yard()
	w.channel.tick(dt,not w.book.visible and not flying())
	w.career.refresh(w)
	w.visor.queue_redraw()

func draw(h)->void:
	HELM.draw(h,self)

func redraw(id:int)->void:
	rig.update_pad(id)

func animate(dt:float)->void:
	rig.animate(dt)

func pickup(k:String,personal:bool,amount:int)->String:
	if where!="orbit" or not room.safe():return "Return to the cabin"
	var stock:Dictionary=locker if personal else dry()
	if not stock.has(k):return "Already collected"
	var count:=mini(stock[k],amount)
	var serials:=[]
	if personal and w.ops.is_rare(k):
		for serial:String in specimens:
			if specimens[serial]==k:serials.append(serial)
		if serials.size()!=stock[k]:return "Check the specimen register"
	var moved:int=w.pilot.retain(k,count)
	if not moved:return "Clear some pack space"
	M.take(stock,{k:moved})
	for i in mini(moved,serials.size()):
		w.ops.fragments[serials[i]]=k
		specimens.erase(serials[i])
	return "%d × %s in pack"%[moved,w.item(k)]

func position_name()->String:
	return "Cairn" if where=="orbit" else "Surface"

func berth(r:Dictionary)->String:
	if r.phase!="berth":return "Wait for the green docking lamp"
	if r.recall or r.request or boarding():return "Seat unavailable"
	if where!="orbit" or not room.at_gate(r.dock):return "Board at Dock %02d"%(r.dock+1)
	if fare()>Service.CABIN+.001:return "Stow excess weight in the station"
	r.request="back"
	r.turnaround=maxf(r.turnaround,r.elapsed+2.)
	return ""

func prime(id:int)->String:
	# Explicit sandbox load, with all normal limits. One spacecraft,
	# one folded core, and enough propellant to deploy and make a visit.
	if not w.unlimited or not w.sandbox or away():return "Sandbox supply unavailable"
	if not id in w.port.manifests or routes.active(id):return "Stop the carrier first"
	var r:Dictionary=routes.order(id)
	var stock:Dictionary=w.net.machines[id].stock
	var ship:Dictionary={}
	if not r.installed and not stock.get(M.SHIP,0):ship[M.SHIP]=1
	if not online() and not stock.get(M.CORE,0):ship[M.CORE]=1
	var staged:Dictionary={}
	for key in ship:
		if w.net.manual_space(id,key,staged)<1:return "Clear pad hold space for "+w.item(key)
		staged[key]=1
	var pending:={}
	var aboard:Dictionary=routes.stocks(id)
	for key in Service.FUEL:
		var n:=maxi(0,48-int(aboard.get(key,0)))
		if not n:continue
		for cell:Dictionary in w.port._sources(id):
			if cell.kind!="tank" or cell.id in pending:continue
			var moved:=mini(n,w.net.available_space(cell.id,key))
			if moved<1:continue
			pending[cell.id]={"key":key,"n":moved}
			n-=moved
			if n==0:break
		if n:return "Connect two powered reservoirs with space for 48 units each"
	for key in staged:
		var moved:int=w.net.deposit(id,key,staged[key])
		assert(moved==staged[key])
	for target:int in pending:
		var cell:Dictionary=pending[target]
		var moved:int=w.net.deposit(target,cell.key,cell.n)
		assert(moved==cell.n)
	return "Pad %03d   /   sandbox supplies staged"%id
