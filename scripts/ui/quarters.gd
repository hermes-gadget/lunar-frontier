extends "res://scripts/ui/instrument.gd"
## One status board and one store for the whole watch. A relay can operate
## the light switch or assign a supply depot. Physical cargo stays local.
const Pantry:=preload("res://scripts/sim/provisions.gd")
const Archive:=preload("res://scripts/storage/archive.gd")
const WATCH:=0
const STORES:=1
const JOBS:=["Systems engineer","Biosystems","Flight director"]
const NOTES:=[
	"Inez tests drive controls and watches the reserve. A crewed circuit needs a working relay and powered quarters.",
	"Sam grows food in the field laboratory. Each tray needs one water pallet, one nutrient kit and 156 seconds of light.",
	"Noor verifies flight hardware. Keep all three specialists supplied and the station online during the final countdown."
]
var pantry:Pantry
var station:=0
var source:Control


func open(preferred:=0,page:=WATCH,person:=0) -> void:
	pantry=game.provisions
	station=preferred if pantry.crew_room(preferred) else pantry.wing
	source=game.panel
	heading="Life support"
	tabs=["Watch","Supplies"]
	begin(page)
	if page==WATCH and person<rows.size():choose(person)


func back() -> void:
	if source and source in [game.desk,game.terminal]:
		game.show_panel(source)
		source.show()
		source.refill()
		effect("back")
		source=null
		return
	super.back()


func _reach() -> bool:
	for id in [station,pantry.hub,pantry.wing,pantry.lab]:
		if pantry.crew_room(id) and game.can_reach(id):return true
	return false


func _nearest() -> int:
	if pantry.crew_room(game.camp.cabin):return game.camp.cabin
	var best:=INF
	var id:=0
	for room in [station,pantry.hub,pantry.wing,pantry.lab]:
		if not pantry.crew_room(room):continue
		var d:float=game.actor.position.distance_to(yard.units[room].position)
		if d<best:
			best=d
			id=room
	return id


func shift(by:int) -> void:
	if tab!=STORES:
		change_tab(by)
		return
	count=posmod(count+by,PILE.size())
	effect()


func populate() -> void:
	kicker="HEARTH    /    %d ABOARD"%pantry.aboard
	if not _reach():
		empty="No signal. Approach the occupied wing or restore the relay."
		return
	station=_nearest()
	if tab==WATCH:
		for member in game.crew.team:
			var shift_label:String=member.activity
			if not member.actor.visible and member.entering:shift_label="On approach"
			entry("person:"+str(member.index),member.call_name,shift_label,OKAY,NOTES[member.index])
		entry("stores","Manage provisions","Supplies",COPPER,"Refill from your pack or Kestrel. Assign a nearby depot for automatic replenishment.")
		if pantry.lab and pantry.enrolled>=2:
			entry("lamps","Switch off grow lights" if pantry.lamps else "Switch on grow lights",
				"Save %.2f kW"%pantry.lamp_kw() if pantry.lamps else "Draw %.2f kW"%pantry.lamp_kw(),
				TEXT,"Pause the nursery without switching off the air and water pumps. Saved growth resumes when the lights return.")
		entry("grid","Review circuit","Power",TEXT,"Review the power forecast at the occupied quarters.")
		return
	footer="Quantity"
	if pantry.can_unload(station,game.actor.position,game.pilot.rover.position):
		entry("unload","Stock watch supplies","%.0f kg"%Line.mass(Yard.WATCH_PACK),COPPER,
			"Store two water pallets, oxygen and a nutrient kit. Use your pack first, then Kestrel. Other cargo stays put.")
	for item:String in Pantry.ITEMS:
		var amount:=pantry.available(station,item,game.actor.position,game.pilot.rover.position)
		var desc:="Transfer from your pack first, then from Kestrel parked within 12 m of this room. Stored provisions are reserved for life support."
		if item=="nutrient" and pantry.enrolled<2:continue
		entry("transfer:"+item,"Stock "+Catalog.noun(item).to_lower(),"%d ready"%amount,OKAY if amount else SUB,desc)
	var linked:=false
	for u:Dictionary in yard.units.values():
		if not pantry.in_reach(u.id):continue
		var active:=pantry.stores.has(u.id)
		linked=true
		entry("supply:"+str(u.id),("Unlink " if active else "Link ")+game.fabricator.tag(u.id),
			"Restocking" if active and u.powered else ("No power" if not u.powered else "Available"),OKAY if active else TEXT,
			"Top up from the powered depot to 6 water, 4 oxygen and 2 nutrient kits. Active workshop orders keep their ingredients.")
	if not linked:
		entry("guide","Automatic restocking","Off   /   12 m range",TEXT,"Place a depot within 12 m of any occupied room. Return here to enable restocking.")
	var food_source:="Grow meals in W03" if pantry.enrolled>=2 else "Meals from landing stores"
	entry("food",food_source,pantry.nursery() if pantry.enrolled>=2 else "Sam brings seeds",TEXT,
		"The nursery grows eight meals from one water pallet and one nutrient kit. Emergency rations protect you until the first harvest.")


func activate(id:String) -> void:
	var arg:=id.get_slice(":",1)
	var serial:=arg.to_int()
	if not _reach():
		say("The station is out of range.")
		return
	match id.get_slice(":",0):
		"person":tip(NOTES[serial],6.)
		"stores":jump(STORES)
		"unload":
			if pantry.unload(_nearest(),game.actor.position,game.pilot.rover.position):
				tip("Water, oxygen and nutrients stored." if pantry.lamps else "Watch supplies stored. Switch on grow lights to start a crop.")
			else:say("Check cargo, room capacity and distance.")
		"transfer":
			var n:=pantry.transfer(_nearest(),arg,game.actor.position,game.pilot.rover.position,PILE[count])
			if n>0:tip("Stored "+Catalog.freight(arg,n)+".")
			elif pantry.stock[arg]>=Pantry.LIMIT[arg]:say("This store is full.")
			else:say("Bring supplies in your pack or park Kestrel next to the room.")
		"supply":
			if not pantry.in_reach(serial):
				say("Depot out of range.")
				return
			var linked:=pantry.toggle_store(serial)
			tip("Automatic restocking enabled." if linked else "This depot will keep its cargo.")
		"guide":tip("Build a powered depot within 12 m of H01, C02 or W03.")
		"food":tip("Keep the nursery lamps on to grow food." if pantry.enrolled>=2 else "Deliver The Long Road to start growing food with Sam.")
		"lamps":pantry.set_lights(not pantry.lamps)
		"grid":game.terminal.open(pantry.wing,2)
	effect("submit")


func describe(r:Rect2) -> void:
	var p:=r.position
	var w:=r.size.x
	if not _reach():
		header(p,w,"WATCH","No station link",WARN)
		return
	header(p,w,"CREW    /    %d OF %d"%[pantry.aboard,pantry.enrolled],pantry.status(),OKAY if pantry.operational and pantry.supplied else WARN)
	strip(p+Vector2(0,146.),w,"Crew demand","%.2f kW"%(.49*pantry.enrolled+(pantry.lamp_kw() if pantry.lab and pantry.lamps and pantry.enrolled>=2 else 0.)))
	copy(p+Vector2(0,209),"SHARED STORES     /     TIME LEFT",18,SUB,SMALL)
	var y:=253.
	for key:String in ["water","oxygen","meals"]:
		var value:=pantry.seconds_left(key)
		var resource_name:String="Meals" if key=="meals" else Catalog.noun(key)
		var ink:=WARN if value<Pantry.LOW else OKAY
		var n:int=pantry.stock[key]
		var cap:int=Pantry.LIMIT.get(key,16)
		strip(p+Vector2(0,y),w,"%s   %d / %d"%[resource_name,n,cap],Archive.duration(value),ink)
		bar(p+Vector2(0,y+24.),w,value*pantry.enrolled/(Pantry.PERIOD[key]*cap),ink)
		y+=67.
	if pantry.enrolled>=2:
		strip(p+Vector2(0,y+6.),w,"Nutrient solution",str(pantry.stock.nutrient))
		strip(p+Vector2(0,y+48.),w,"Nursery",pantry.nursery(),OKAY if pantry.growing and pantry.lamps else WARN)
		bar(p+Vector2(0,y+77.),w,pantry.garden/Pantry.CROP)
	if tab==STORES:options(r,quantity())
	elif pantry.note!="":paragraph(p+Vector2(0,y+110.),pantry.note,20,w,WARN,null,1.21)
	elif pantry.enrolled<2:paragraph(p+Vector2(0,y+15.),"The next shipment brings an air loop, nursery tray and six more water pallets.",22,w,TEXT)
