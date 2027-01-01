extends "res://tests/frontier/mars_ship.gd"
## A sandbox can fly a paid commercial sequence before fitting the keel.
## Its third receipt starts service trials without dispatching a ship.
func _commercial(number:int)->bool:
	var p=w.port
	var m:Dictionary=p.manifests[uid]
	m.automatic=true
	run_clock(25.)
	if not verify(p.loaded(uid) and m.paid==p.PARTS,"Fully paid tanker %02d"%number):return false
	var issue:String=p.launch(uid)
	if not verify(not issue and p.live_voyage(),"Commercial launch %02d   "%number+issue):return false
	if number==3:
		if not verify(p._film.duration()==78. and not p._film.legacy_departure() and p._film.ticket==0,"Flight 03 is a 78 s docking without a Mars ticket"):return false
		run_clock(77.)
		p.step(77.)
		if not verify(p.in_flight() and p.flights==2,"No early receipt at 77 seconds"):return false
		run_clock(1.)
		p.step(1.)
	else:p.skip()
	if not verify(not p.in_flight() and p.flights==number and p.history.back().spent==p.PARTS,"One paid receipt %02d"%number):return false
	await wait(2)
	if not verify("tanker_"+str(number) in reports and "departure" not in reports,"Commercial milestone only"):return false
	return verify(v.sections==0 and not v.job and not v.departed and not v.auto and v.fills()==0,"No assembly or transfer credit")

func _trials()->bool:
	var p=w.port
	if not verify(w.sandbox and not w.unlimited and carrier.online() and not v.sections,"Paid sandbox before assembly"):return false
	if not _stock():return false
	for n in range(1,4):
		if not await _commercial(n):return false
	if not verify(p._title(3)=="Tanker delivery" and p.Trials.earned(p.history).is_empty(),"Third receipt opens trials without awarding one"):return false
	w.book.open("port",{"id":uid})
	w.book.change_tab(2)
	var rows:Array=w.book.rows
	if not verify(w.book.tab==2 and rows.size()==p.Trials.JOBS.size(),"Service trials visible at the pad"):return false
	for e:Dictionary in rows:
		if not verify(e.details.active.get("flight")==3 and not e.details.earned,"Trial starts at flight 03   "+e.id):return false
	w.book.close()
	if not verify(w.net.deposit(installations.depot,"tanker",1)==1,"Supply the next commercial tanker"):return false
	for k:String in ["oxygen_liquid","hydrogen_liquid"]:
		var tank:int=tank_a if k=="oxygen_liquid" else tank_b
		if not verify(w.net.deposit(tank,k,24)==24,"Supply the next flight   "+k):return false
	if not await _commercial(4):return false
	if not verify(p.Trials.earned(p.history)==[0],"Quick turn earned on flight 04 only"):return false
	return account("Pre-assembly service trials")

func exercise()->void:
	await cold()
	configure_quality()
	seed(48211)
	if await fresh(1):
		attach_world()
		if await build_site() and await deploy_core():await _trials()
	finish()
