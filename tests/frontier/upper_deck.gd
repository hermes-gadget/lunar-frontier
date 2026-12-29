extends "res://tests/frontier/foundations.gd"
var deck_id:=0
var loft_id:=0

func diagnose()->bool:
	var conveyor:=0
	for line in w.net.links.values():
		if line.kind=="belt" and line.a==miner:conveyor=line.id
	if not verify(conveyor!=0,"Working supply chain"):return false
	if not await toggle_line(miner,conveyor):return false
	await wait(2460)
	if not await inspect_station(press_id):return false
	await capture("28-starved")
	var press:Dictionary=w.net.machines[press_id]
	print("DIAGNOSTIC ",press.status,"    ",press.stock)
	if not verify(press.status.contains("Needs") and press.powered,"Input starvation distinguished from power"):return false
	await close_pages()
	if not await cargo(miner,"ore",1):return false
	if not await toggle_line(miner,conveyor):return false
	if not await craft("plate",1):return false
	if not await cargo(press_id,"frame",11):return false
	print("WORK SITE ",w.actor.position," ",w.pilot.cargo)
	return true

func structure()->bool:
	var origin:Vector3=w.works.sites[miner].pos
	if not await walk(surface(origin+Vector3(16,0,6)),.6,false):return false
	if not await walk(surface(origin+Vector3(20,0,10)),.5,false):return false
	var aim:=surface(origin+Vector3(23,0,1))
	if not await place("deck",aim,0,"29-plate"):return false
	deck_id=last_id
	var base:Vector3=w.works.sites[deck_id].pos
	if not await place("wall",base+Vector3.FORWARD*3.91):return false
	var wall:int=last_id
	if not await project("deck",w.works.sites[wall].pos+Vector3.UP*3.91):return false
	if not await commit_projection("deck","30-upstairs"):return false
	loft_id=last_id
	var top:Vector3=w.works.sites[loft_id].pos
	if not verify(top.distance_to(base+Vector3.UP*4.)<.12,"Second storey aligns with original plate"):return false
	if not await walk(surface(base+Vector3.BACK*15),.6,false):return false
	if not await place("stairs",surface(base+Vector3.BACK*8),0,"31-stairs"):return false
	if not await walk(base+Vector3(0,4,3.4),.32,false):return false
	if not verify(w.actor.position.y>top.y-.4,"Climb to second level"):return false
	if not await place("depot",top+Vector3.FORWARD*.4,0,"32-store"):return false
	storehouse=last_id
	await capture("33-installed")
	return true

func commission_store()->bool:
	var top:Vector3=w.works.sites[loft_id].pos
	var vantage:=surface(top+Vector3(-8.,0,7.))
	if not await walk(surface(top+Vector3.BACK*17),.5,false):return false
	if not await walk(surface(top+Vector3(-8,0,17)),.6,false):return false
	if not await walk(vantage,.6,false):return false
	if not await wire("lift",press_id,storehouse,"34-lift"):return false
	if not await wire("power",press_id,storehouse,"35-feeder"):return false
	await tap(KEY_ESCAPE)
	await wait(1440)
	await face(top-Vector3(4,2.,0))
	await capture("36-running")
	var m:Dictionary=w.net.machines[storehouse]
	print("LIFT  ",m.status," ",m.stock," / ",w.career.counts)
	if not verify(m.powered and m.stock.get("frame",0)>0 and w.career.counts.get("stored")==1,"Upstairs delivery counted"):return false
	return true

func deliver_foundations()->bool:
	var vantage:=w.actor.position as Vector3
	if not await harvest("basalt",4):return false
	if not await craft("tiles",4):return false
	if not await walk(vantage,.55):return false
	var top:Vector3=w.works.sites[loft_id].pos
	if not await walk(surface(top+Vector3(-8,0,17)),.6,false):return false
	if not await walk(surface(top+Vector3.BACK*17),.55,false):return false
	if not await walk(top+Vector3.BACK*3.5,.32,false):return false
	if not await inspect_station(storehouse):return false
	await capture("37-depot")
	print("DELIVERY  ",w.net.machines[storehouse].stock," / ",w.career.outstanding())
	if not await pick("hand"):return false
	await wait(120)
	await close_pages()
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await capture("38-heavy")
	if not verify(w.career.era==2,"Heavy Industry unlocked"):return false
	await close_pages()
	if not await reload():return false
	return await inspect_atlas()

func inspect_atlas()->bool:
	await wait(69)
	await tap(KEY_M)
	if not verify(w.map.visible,"Open atlas"):return false
	await tap(KEY_E)
	await tap(KEY_E)
	if not verify(w.map.layer==2 and w.map.rows.size()>=1,"Power map has grid readouts"):return false
	await capture("39-power")
	if not verify(w.map.rows[0].detail.contains("kW"),"Grid generation and storage"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	# An independent oxygen station adds a water pipe to a supplied home.
	# Keep the original dry-home route valid as well.
	var links:Array=w.net.links.values().filter(func(line):return line.kind!="power")
	if not verify(w.map.layer==3 and w.map.rows.size()==links.size(),"All physical freight lines listed"):return false
	for kind in ["belt","lift"]:
		if not verify(links.filter(func(line):return line.kind==kind).size()==1,"One working "+kind):return false
	for link:Dictionary in links:
		var loc:String=link.kind.capitalize()+" %03d    %03d → %03d"%[link.id,link.a,link.b]
		var found:Array=w.map.rows.filter(func(row):return row.name==loc)
		if not verify(found.size()==1 and found[0].pos==w.net.machines[link.b].pos and found[0].detail.begins_with("%.0f/min"%link.rate),"Actual "+link.kind+" endpoints and rate"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.pin.name==w.map.rows[0].name,"Track selected destination with a controller"):return false
	await capture("40-freight")
	await tap(KEY_E)
	if not verify(w.map.rows.size()>0 and w.map.rows[0].detail.contains("m³"),"Air and volume on map"):return false
	await capture("41-pressure")
	await tap(KEY_E)
	for i in 4:await tap(KEY_DOWN)
	if not verify(w.map.cursor==3 and w.map.first==3,"Page through installed sites"):return false
	await tap(KEY_ENTER)
	var target:int=w.pilot.pin.get("site",0)
	if not verify(w.works.sites.has(target) and w.pilot.pin.name==w.works.site_name(target) and w.pilot.pin.pos==w.works.sites[target].pos and w.pilot.pin.pos==w.map.rows[3].pos and w.map.rows[3].name==w.pilot.pin.name+"   %03d"%target,"Track the selected site's name, coordinates and serial by keyboard"):return false
	await capture("42-sites")
	await tap(KEY_ESCAPE)
	return verify(not w.map.visible,"Back in field")

func in_field()->bool:
	var args:=OS.get_cmdline_user_args()
	if "--from-store" in args or "--from-lift" in args:
		miner=w.works.nearest("digger",w.actor.position)
		press_id=w.works.nearest("press",w.actor.position)
		storehouse=w.works.nearest("depot",w.actor.position)
		loft_id=w.works.nearest("deck",w.works.sites[storehouse].pos)
		if not "--from-lift" in args and not await commission_store():return false
		return true if "--through-lift" in args else await deliver_foundations()
	if not "--from-line" in args:
		if not await shift():return false
	miner=w.works.nearest("digger",w.actor.position)
	press_id=w.works.nearest("press",w.actor.position)
	if not verify(miner>0 and press_id>0,"Seam working"):return false
	if not await diagnose():return false
	if "--through-diagnosis" in args:return true
	if not await structure():return false
	if "--through-store" in args:return true
	if not await commission_store():return false
	return await deliver_foundations()

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await in_field())
