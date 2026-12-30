extends "res://tests/frontier/settler.gd"
## A controlled accommodation fixture. --pilot instead opens an untouched
## copy of the independent pilot's first crew save and uses normal inputs.
const Habitat=preload("res://scripts/frontier/hab/habitat.gd")
const Housing=preload("res://scripts/frontier/sim/housing.gd")
var hab:=Habitat.new()
var berths:=Housing.new()

func room_lists()->void:
	var ledger:=preload("res://scripts/frontier/sim/works.gd").new()
	ledger.cards=w.works.cards
	var former:={"quarters":true,"n":1,"room":1}
	verify(ledger.target_items(former)=={"tiles":1,"plate":3},"Older quarters list preserves a paid room")
	ledger.sites={1:{"kind":"room"},2:{"kind":"lab"},3:{"kind":"greenhouse"},4:{"kind":"clinic"}}
	var trip:={"trip":{"design/room":2,"design/greenhouse":1}}
	ledger.credit_construction(trip,[1,3,4])
	verify(trip.trip=={"design/room":1} and ledger.target_items(trip)==ledger.cards.room.cost,"One-trip receipt removes a room and its listed fitting")
	ledger.credit_construction(trip,[1,2])
	verify(trip.is_empty(),"Finishing the last room clears a trip")
	var list:={"quarters":true,"suite":"biosystems","n":2}
	ledger.credit_construction(list,[1,2,3,4])
	var single:={"frame":4,"plate":4,"seal":4,"tiles":4,"glass":1,"processor":1,"grow_bed":1,"nutrient":1}
	verify(ledger.target_items(list)==single and not list.has("clinic"),"First module and two fittings reduce a two-lab plan exactly")
	ledger.credit_construction(list,[3,2])
	verify(ledger.target_items(list)==ledger.cards.room.cost,"Order of construction independent of component credit")
	ledger.credit_construction(list,[1])
	verify(list.is_empty(),"Last laboratory clears tracking")
	list={"quarters":true,"suite":"infirmary","n":1}
	ledger.credit_construction(list,[1,2,3])
	verify(ledger.target_items(list)=={"medical":1,"cloth":1},"Only the recovery cot outstanding")
	ledger.credit_construction(list,[4])
	verify(list.is_empty(),"Completed recovery room clears tracking")

func fit(id:int,kind:String,pos:Vector3)->void:
	hab.place({"kind":kind,"id":id,"pos":pos,"yaw":0})

func survey_rooms()->void:
	var active:=[]
	for id in hab.pieces:
		if hab.shape(hab.pieces[id])=="module" and hab.inspect(id).commissioned:active.append(id)
	berths.survey(hab,active)

func collar_guidance()->void:
	for yaw in 4:
		var layout:=Habitat.new()
		layout.height_at=func(_v):return 0.
		var home:={"id":1,"kind":"hearth","pos":Vector3.UP,"yaw":yaw}
		layout.place(home)
		var rear:Dictionary=layout.sockets(home)[0]
		var wing:={"kind":"crew_wing","pos":home.pos,"yaw":yaw+1}
		verify("Rotate 90°" in layout.validate(wing),"Crosswise C02 needs a turn")
		wing.yaw=yaw
		verify("opposite the ramp" in layout.validate(wing),"Identify the rear of Hearth")
		var center:Vector3=layout.snap("crew_wing",rear.pos,yaw)
		verify(center.is_equal_approx(rear.pos+rear.dir*5.),"Aiming at the collar fits the wing end")
		wing.pos=center
		verify(layout.validate(wing)=="","The suggested pose is buildable")
		wing.id=2
		layout.place(wing)
		var spare:={"kind":"room","pos":home.pos,"yaw":yaw}
		verify("in use" in layout.validate(spare),"Never send a second room to an occupied collar")

func pressure()->void:
	collar_guidance()
	hab.height_at=func(_v):return 0.
	fit(1,"hearth",Vector3.ZERO)
	hab.tick(10.)
	survey_rooms()
	verify(berths.rooms.is_empty() and berths.note().contains("C02"),"Private cabin")
	var guide:=berths.quarters_hint(1,"bunk","Hearth 001")
	verify("C02" in guide and "furnish" in guide and "Hearth 001" in guide,"The visor offers both housing routes at the selected home")
	# An independent plant can commission a room without a walk from Hearth.
	fit(31,"room",Vector3.RIGHT*24.)
	fit(32,"bunk",Vector3(22.2,0,1.8))
	fit(33,"air_plant",Vector3(26.,0,-2.))
	hab.supply(33,"cartridge",1)
	hab.tick(15.,{33:true})
	survey_rooms()
	verify(hab.inspect(31).commissioned and not berths.rooms.has("bunk") and berths.blocked_at.get("bunk")==32,"Air alone cannot admit a resident")
	for id in [33,32,31]:hab.remove(id)
	hab.tick(0.)
	survey_rooms()
	verify(hab.validate({"kind":"bunk","pos":Vector3.ZERO,"yaw":0}).contains("Living module"),"Fixed fittings explain the alternative")
	fit(2,"room",Vector3.BACK*9.)
	fit(3,"bunk",Vector3(-1.8,0,10.8))
	hab.tick(15.)
	survey_rooms()
	var report:Dictionary=hab.inspect(1)
	verify(absf(report.fill_gap-118.)<1. and absf(report.deficit-200.)<1.,"Room air, lock cycle and 25% reserve measured separately")
	verify(report.reserve==hab.LOCK_VOLUME and hab.inspect(2).status.contains("short"),"A new extension cannot take the final lock cycle")
	verify(report.cartridges==1 and report.with_reserve==1,"One 300-unit cartridge")
	verify(berths.blocked.get("bunk")=="Supply breathing air","Air shortage reported")
	verify(berths.quarters_hint(1,"bunk","Hearth 001")=="Supply breathing air · Hearth 001","Repair an existing room before suggesting another one")
	verify(hab.supply(1,"cartridge",1)==1,"Insert exact shortage")
	hab.tick(10.)
	survey_rooms()
	verify(hab.inspect(1).with_reserve==0 and berths.rooms.get("bunk")==2,"Commissioned room")
	verify(berths.note().contains("Galley"),"Only the table missing")
	verify("Fit Galley table" in berths.quarters_hint(1,"mess","Hearth 001"),"Furnish the existing extension")
	fit(4,"hearth",Vector3.RIGHT*50.)
	fit(5,"room",Vector3(50,0,9))
	fit(6,"mess",Vector3(52,0,10))
	hab.tick(16.)
	hab.supply(4,"cartridge",1)
	hab.tick(12.)
	survey_rooms()
	verify(hab.room_functions(5).has("mess") and not berths.rooms.has("mess"),"No combining services across two unconnected houses")
	verify("Fit Galley table" in berths.quarters_hint(1,"mess","Hearth 001"),"A second kitchen should not change the first home's job")
	fit(7,"mess",Vector3(2,0,10))
	hab.tick(3.)
	survey_rooms()
	verify(berths.home==1 and berths.rooms=={"bunk":2,"mess":2},"Joined services through real collar")
	var restored:=Habitat.new()
	restored.restore(hab.save())
	verify(restored.inspect(2).powered and restored.room_functions(2).has("bunk"),"Immediate power on reload")
	verify(restored.state[1].charge==hab.state[1].charge,"Load never draws power")
	hab.state[1].charge=0.
	hab.tick(3.)
	survey_rooms()
	verify(berths.home==4 and not berths.rooms.has("bunk") and berths.blocked.get("bunk")=="Restore habitat power","Power loss detected")
	restored.restore(hab.save())
	verify(not restored.inspect(2).powered and restored.inspect(5).powered,"Restore independent outages")
	hab.tick(4.,{1:true})
	survey_rooms()
	verify(berths.home==1 and berths.rooms.size()==2,"Automatic recovery")
	# A solid screen of portable fixtures breaks the route across the room.
	for i in 3:fit(10+i,"bunk",Vector3((i-1)*2.26,0,7.))
	hab.tick(1.,{1:true})
	survey_rooms()
	verify(not berths.rooms.has("mess") or not berths.rooms.has("bunk"),"Inaccessible furniture never admits crew")
	for i in 3:hab.remove(10+i)
	hab.tick(1.,{1:true})
	survey_rooms()
	verify(berths.home==1 and berths.rooms.size()==2,"Restored aisle after remodel")
	fit(21,"crew_wing",Vector3.BACK*18.)
	fit(22,"workshop",Vector3.BACK*28.)
	hab.tick(15.,{1:true})
	report=hab.inspect(1)
	verify(report.cartridges==1 and report.with_reserve==2,"Different refill and reserve quantities")
	hab.supply(1,"cartridge",2)
	hab.tick(35.,{1:true})
	survey_rooms()
	verify(berths.rooms.has("greenhouse") and berths.rooms.has("lab"),"Research wing")
	hab.remove(3)
	hab.remove(7)
	hab.tick(2.,{1:true})
	survey_rooms()
	verify(berths.rooms.get("bunk")==21 and berths.rooms.get("mess")==21,"Prefab quarters")

func planner(pilot:bool)->bool:
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	if pilot:
		if not await pick("crew/1"):return false
	else:await tap(KEY_Q)
	if not verify(w.book.tab==4 and w.book.current().id=="design/crew_wing","Crew requirements in Programme"):return false
	await capture("crew")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="plan" and w.works.target_items(w.book.context)=={"frame":4,"tiles":5,"plate":7,"seal":4},"One plan for a complete living module"):return false
	await capture("crew-parts")
	await close_pages()
	return true

func exercise():
	var pilot:bool="--pilot" in OS.get_cmdline_user_args()
	if not pilot:pressure()
	await cold()
	if pilot:
		await tap(KEY_ENTER)
		if await settle():
			w=shell.world
			print("FURNISHED  ",w.career.era,"   ",w.career.crew,"   ",w.career.rooms,"   ",w.career.housing.blocked)
			verify(w.career.crew==1 and w.career.staff_ok and w.crew.staff.size()==1,"Pilot's actual berth and table qualify after reload")
			verify(await planner(true),"Independent programme review")
			await look(w.actor.yaw+PI,0.)
			await wait(30)
			await capture("room")
	else:
		seed(48211)
		if await fresh(1):
			w=shell.world
			room_lists()
			verify(await planner(false),"Review furnishing options")
	finish()
