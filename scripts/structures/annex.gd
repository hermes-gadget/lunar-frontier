class_name PressureAnnex
extends Node3D
## The same attachment transforms drive the doors, interior props, light rig
## and crew blocking. Floor datum .90 is continuous across the rear collar.
const Hearth := preload("res://scripts/structures/hearth.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Solid := preload("res://scripts/structures/solid.gd")
const PEOPLE := ["Inez","Sam","Noor"]
var room: Node3D
var stem := ""
var kind := ""
var rig := {}
var pivot := {}
var lamps: Array[OmniLight3D] = []
var powered := true
var crew := -1
var dinner := -1
var rear := 0.
var canopy := true
var growing_lamps:Array[OmniLight3D]=[]


static func vec(triple: Array) -> Vector3:
	return Vector3(triple[0],triple[1],triple[2])


func make(which: String, physical := true) -> void:
	kind=which
	stem="Crew" if which=="crew_wing" else "Workshop"
	name=Catalog.noun(kind)
	room=(load(Catalog.model(kind)) as PackedScene).instantiate()
	add_child(room)
	rig=JSON.parse_string(FileAccess.get_file_as_string("res://assets/settlement/"+which+".json"))
	var films := {}
	for piece: MeshInstance3D in room.find_children("*","MeshInstance3D",true,false):
		piece.layers|=Hearth.LIGHT_MASK
		Hearth.finish_glass(piece,films)
	for n: Node3D in room.find_children("*","Node3D",true,false):
		pivot[String(n.name)]=n
	set_crew(0)
	set_rear(0.)
	if not physical: return
	_collision()
	_fixtures()


func _collision() -> void:
	var walls := Solid.fixed(self,"Pressurised room")
	for drawing: Dictionary in rig.godot_collision_boxes:
		var body := walls
		var p := vec(drawing.centre)
		if drawing.has("follows"):
			var leaf: Node3D=pivot[drawing.follows]
			p-=leaf.position
			body=Solid.fixed(leaf,"Rear seal")
		var part := Solid.box(body,p,vec(drawing.size))
		part.name=drawing.name


func _fixtures() -> void:
	for key: String in rig.study_lights:
		var data: Dictionary=rig.study_lights[key]
		var ceiling: bool=data.watts>80.
		var l := OmniLight3D.new()
		pivot[key].add_child(l)
		l.position.y=-.21 if ceiling else -.047
		l.light_color=Color(data.rgb[0],data.rgb[1],data.rgb[2])
		l.light_size=.19 if ceiling else .09
		l.light_energy=1.17 if ceiling else data.watts*.0165
		l.light_cull_mask=Hearth.LIGHT_MASK
		l.light_specular=.036
		l.omni_range=4.97 if ceiling else 2.55
		l.omni_attenuation=1.45
		l.distance_fade_enabled=true
		l.distance_fade_begin=59. if ceiling else 31.
		l.distance_fade_length=16.
		l.set_meta("rated",l.light_energy)
		l.set_meta("tint",l.light_color)
		lamps.append(l)
		if key in ["WorkshopLightCanopy","WorkshopLightNursery"]:growing_lamps.append(l)


func set_canopy(on:bool) -> void:
	if canopy==on:return
	canopy=on
	for lamp in growing_lamps:lamp.visible=on


func set_power(on: bool) -> void:
	if powered==on: return
	powered=on
	for lamp in lamps:
		lamp.light_energy=lamp.get_meta("rated") if on else (.12 if lamp.omni_range>3. else 0.)
		lamp.light_color=lamp.get_meta("tint") if on else Color("ff7846")


func set_rear(fraction: float) -> void:
	rear=clampf(fraction,0.,1.)
	for side in [-1.,1.]:
		var letter := "L" if side<0. else "R"
		var leaf: Node3D=pivot[stem+"Rear"+letter]
		leaf.position.x=side*(.472+rear)
		var wheel: Node3D=pivot[stem+("RearDialInside" if side<0. else "RearDialOutside")]
		wheel.rotation.z=side*smoothstep(0.,.27,rear)*PI*.63


func set_crew(count: int, eating := 0) -> void:
	if crew==count and dinner==eating: return
	crew=count
	dinner=eating
	if kind!="crew_wing": return
	for i in PEOPLE.size():
		for key: String in rig.arrival_meshes[PEOPLE[i]]:
			pivot[key].visible=count>i and (not key.ends_with("Meal") or (eating&(1<<i))!=0)
	pivot.CrewEngineerMeal.visible=eating!=0


func sample(clock: float) -> void:
	if kind=="workshop":
		pivot.WorkshopRotor.rotation.x=fmod(clock*2.85,TAU)


func zone(feet: Vector3) -> String:
	var f := to_local(feet)
	return kind if f.y>.61 and f.y<3.75 and absf(f.x)<3.79 and absf(f.z)<5.16 else ""


func at(key: String) -> Vector3:
	return pivot[stem+key].global_position


func anchor(key: String) -> Dictionary:
	var details: Dictionary=rig.godot_anchors[stem+key]
	var direction := global_basis*vec(details.facing)
	return {"p":at(key),"facing":direction,"kind":details.kind}
