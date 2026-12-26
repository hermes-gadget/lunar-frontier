class_name FieldPlant
extends Node3D
## Presentation of a field installation. Each pivot is sampled from its authored
## rest pose, so a saved or distant plant can be restored at any point in a run.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Handler := preload("res://scripts/structures/handler.gd")
const Solid := preload("res://scripts/structures/solid.gd")
const STATUS_SHADER := preload("res://shaders/pilot_light.gdshader")
const LAMPS := {"off":Color("2d393e"),"idle":Color("6ac1eb"),"live":Color("63f1c8"),
	"full":Color("faca72"),"starved":Color("ff913d"),"fault":Color("fc5045")}
const DIGGER_KITS := ["ice","silica","ilmenite"]
const SHELVES := ["StockFrontLeft","StockRearRight","StockFrontRight","StockRearLeft"]
const RADIATORS:={"LeftFront":-51.7,"RightFront":51.7,"LeftRear":-34.2,"RightRear":34.2}

var kind: String
var model: Node3D
var hinge: Dictionary[String,Node3D] = {}
var rest: Dictionary[String,Vector3] = {}
var body: StaticBody3D
var handler: Handler
var _headroom: CollisionShape3D
var lamp: Material
var circuits: Array[Dictionary] = []
var heat: OmniLight3D
var folded := 0.
var _last_color := ""
var _level := -1
var _level_b := -1
var _fluid:=-1
var _strips:StandardMaterial3D


func make(type: String, mineral := "", physical := true) -> void:
	kind = type
	name = Catalog.CARDS[kind].name
	model = (load(Catalog.model(kind)) as PackedScene).instantiate()
	add_child(model)
	if kind=="digger" and mineral in DIGGER_KITS:
		var attachment := load("res://assets/industry/digger_"+mineral+".glb") as PackedScene
		model.add_child(attachment.instantiate())
	for n: Node3D in model.find_children("*","Node3D",true,false):
		hinge[n.name] = n
		rest[n.name] = n.position
		if kind=="fission" and n is MeshInstance3D and n.name.begins_with("Heat"):
			if not _strips:_strips=n.get_active_material(0).duplicate()
			n.material_override=_strips
		elif n is MeshInstance3D and (n.name==&"StatusLamp" or n.name.ends_with("Status")): _lens(n)
		elif n is MeshInstance3D: _register_lights(n)
	if physical:
		fit_physics()
		if kind in ["press","smelter"]:
			heat = OmniLight3D.new()
			heat.name="Die glow"
			hinge.HeatSource.add_child(heat)
			heat.light_color=Color("ff682b")
			heat.light_energy=0.
			heat.light_specular=.25
			heat.omni_range=2.4
			heat.omni_attenuation=1.77
			heat.distance_fade_enabled=true
			heat.distance_fade_begin=23.
		elif kind=="assembler":
			heat=OmniLight3D.new()
			add_child(heat)
			heat.position=Vector3(0,2.21,-1.57)
			heat.light_color=Color("abdfff")
			heat.light_energy=.87
			heat.omni_range=1.36
			heat.light_specular=.19
			heat.distance_fade_enabled=true
			heat.distance_fade_begin=23.
	set_unfolded(1.)
	sample(0.,0.,false,0.,"off")


func berth(assigned: bool, quality: int) -> void:
	if assigned == (handler!=null):return
	_level=-1
	if assigned:
		hinge.StockFrontRight.hide()
		handler=Handler.make(self,quality) as Handler
		var room:AABB=Handler.occupied_bounds()[1]
		_headroom=Solid.box(body,room.get_center(),room.size)
	else:
		_headroom.disabled=true
		_headroom.queue_free()
		_headroom=null
		handler.hide()
		handler.queue_free()
		handler=null


func park_lift() -> void:
	if handler:handler.set_idle()
	if kind=="dispatch":gantry(Vector3(3.48,4.22,-4.48),0.)


func _lens(part: MeshInstance3D) -> void:
	for i in part.mesh.get_surface_count():
		var mat := part.get_active_material(i) as StandardMaterial3D
		if not mat or mat.resource_name not in ["LF_Field_pilot","LFI_aqua"]: continue
		if mat.resource_name=="LFI_aqua":
			var lens := ShaderMaterial.new()
			lens.shader=STATUS_SHADER
			lens.set_shader_parameter("miner",kind=="digger")
			lamp = lens
		else:
			lamp = mat.duplicate()
			lamp.emission_enabled=true
		part.set_surface_override_material(i,lamp)


func _register_lights(part: MeshInstance3D) -> void:
	for i in part.mesh.get_surface_count():
		var mat := part.get_active_material(i) as StandardMaterial3D
		if not mat or not mat.emission_enabled: continue
		var dark := mat.duplicate() as StandardMaterial3D
		dark.emission_enabled=false
		dark.albedo_color=Color("212c32")
		circuits.append({"part":part,"surface":i,"unlit":dark})


func signal_lamp(key: String) -> void:
	if not lamp or _last_color==key: return
	var hue: Color = LAMPS[key]
	var dark := key in ["off","starved","fault"]
	var power := 0. if key=="off" else 1.82
	if lamp is ShaderMaterial:
		lamp.set_shader_parameter("isolated",dark)
		lamp.set_shader_parameter("strength",power)
		lamp.set_shader_parameter("tint",hue)
	else:
		lamp.albedo_color = hue
		lamp.emission = hue
		lamp.emission_energy_multiplier = power
	for circuit in circuits:
		circuit.part.set_surface_override_material(circuit.surface,circuit.unlit if dark else null)
	_last_color=key


func socket(port: String) -> Vector3:
	var mount: Node3D = hinge.get(port)
	return mount.global_position if mount else global_position+Vector3.UP


func fit_physics() -> void:
	body = Solid.fixed(self,"Field installation")
	var card: Dictionary = Catalog.CARDS[kind]
	var h: float = card.height
	var size: Vector2 = card.size
	match kind:
		"solar":
			Solid.box(body,Vector3(0,.48,0),Vector3(2.1,.97,3.49))
			Solid.box(body,Vector3(0,2.95,.18),Vector3(1.26,3.,1.4))
			Solid.box(body,Vector3(0,3.11,.16),Vector3(5.69,2.58,.36),deg_to_rad(17.))
			for side: float in [-1.,1.]:
				Solid.strut(body,Vector3(0,1.72,0),Vector3(side*2.,.09,.06),.13)
		"mast":
			Solid.column(body,Vector3(0,2.63,0),.36,5.26)
			Solid.box(body,Vector3(0,.75,-.23),Vector3(1.64,1.51,2.1))
			Solid.column(body,Vector3(0,5.26,.16),1.07,1.5)
		"battery":
			Solid.box(body,Vector3(0,1.,0),Vector3(2.74,2.,1.92))
			Solid.box(body,Vector3(0,2.2,.67),Vector3(2.14,.68,.43),deg_to_rad(32.))
		"cold","dispatch":
			var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/freight/"+kind+".json"))
			for part:Dictionary in book.godot_collision_boxes:
				var p:Array=part.centre
				var s:Array=part.size
				Solid.box(body,Vector3(p[0],p[1],p[2]),Vector3(s[0],s[1],s[2])).name=part.name
			if kind=="cold":Solid.box(body,Vector3(0,1.49,0),Vector3(4.85,1.67,1.26))
		"pylon":
			Solid.box(body,Vector3(0,.89,-.14),Vector3(3.6,1.82,3.22))
			Solid.box(body,Vector3(0,3.14,.0),Vector3(2.,3.2,1.77))
			Solid.box(body,Vector3(0,5.72,.0),Vector3(3.72,1.45,.96))
			Solid.column(body,Vector3(0,6.62,0),.26,.8)
		"fission":
			Solid.box(body,Vector3(0,2.26,0),Vector3(5.02,4.42,5.37))
			for x:float in [-1.,1.]:
				for z:float in [-1.,1.]:
					var foot:=Vector3(3.5*x,.22,3.5*z)
					Solid.column(body,foot,.67,.46)
					Solid.strut(body,foot,Vector3(2.18*x,1.98,2.17*z),.38)
					var plate:=Solid.box(body,Vector3(3.84*x,4.16,1.51*z),Vector3(.37,5.,2.68))
					plate.rotation.z=deg_to_rad(-x*(51.7 if z<0. else 34.2))
		_:
			# Sled traffic is kinematic and follows its own centre line. The
			# central gauge never has headroom for an engineer.
			Solid.box(body,Vector3(0,.56,0),Vector3(size.x-.11,1.12,size.y-.16))
			Solid.box(body,Vector3(0,(h+1.)*.5,.02),Vector3(size.x-.46,h-1.,size.y-.30))
			if kind=="digger":
				Solid.column(body,Vector3(.1,1.,-1.99),.52,2.)


func set_unfolded(amount: float) -> void:
	var t := clampf(amount,0.,1.)
	folded = 1.-t
	match kind:
		"fission":
			var stow:=1.-smoothstep(.1,.99,t)
			for leaf:String in RADIATORS:
				hinge["Sail"+leaf].rotation.z=deg_to_rad(RADIATORS[leaf])*stow
		"solar":
			hinge.SolarPitch.rotation.x = deg_to_rad(17.) * smoothstep(.48,1.,t)
			var inner := (1.-smoothstep(0.,.50,t))*PI*.5
			var outer := (1.-smoothstep(.50,1.,t))*PI
			hinge.InnerLeft.rotation.y = -inner
			hinge.InnerRight.rotation.y = inner
			hinge.OuterLeft.rotation.y = -outer
			hinge.OuterRight.rotation.y = outer
		"battery":
			hinge.Radiator.rotation.x = deg_to_rad(32.)*smoothstep(.15,1.,t)
		"mast":
			hinge.MiddleStage.position.y = rest.MiddleStage.y - .947*(1.-smoothstep(0.,.5,t))
			hinge.TopStage.position.y = rest.TopStage.y - .890*(1.-smoothstep(.5,1.,t))
			hinge.Elevation.rotation.x = deg_to_rad(lerpf(77.,24.,smoothstep(.54,1.,t)))
		"depot":
			var slide := .756*(1.-smoothstep(.14,.98,t))
			for k in ["In","Out"]:
				hinge[k+"RearGate"].position.z = rest[k+"RearGate"].z-slide
				hinge[k+"FrontGate"].position.z = rest[k+"FrontGate"].z+slide


func _fill(prefix: String, n: int) -> void:
	for i in 5: hinge[prefix+str(i+1)].visible = n>i


func _indicate(fill: float, other: float) -> void:
	var a := ceili(clampf(fill,0.,1.)*5.)
	var b := ceili(clampf(other,0.,1.)*5.)
	if kind=="cell":
		a=ceili(clampf(fill,0.,1.)*8.)
		b=ceili(clampf(other,0.,1.)*8.)
	if kind=="depot": a=ceili(clampf(fill,0.,1.)*4.)
	if _level==a and _level_b==b: return
	_level=a
	_level_b=b
	match kind:
		"cell":
			for i in 8:
				hinge["Oxygen%02d"%(i+1)].visible=i<a
				hinge["Hydrogen%02d"%(i+1)].visible=i<b
		"depot":
			for i in 4: hinge[SHELVES[i]].visible=i<a and (i!=2 or not handler)
		"battery": _fill("Charge",a)
		"purifier","thermal": _fill("Level",a)
		"electrolyser":
			_fill("O2Level",a)
			_fill("H2Level",b)


func sample(shaft_time: float, cycle: float, running: bool, fill: float, signal_id: String,
		other_fill := 0.,water:=0.,process:="") -> void:
	signal_lamp(signal_id)
	_indicate(fill,other_fill)
	match kind:
		"cold":
			hinge.ColdImpeller.rotation.z=fmod(shaft_time*2.13,TAU)
			hinge.ColdBooster.rotation.z=fmod(-shaft_time*2.87,TAU)
			hinge.ColdPulse.visible=running
			hinge.ColdOxygen.visible=process!="hydrogen_liquid"
			hinge.ColdHydrogen.visible=process=="hydrogen_liquid"
		"dispatch":
			var active:bool=process=="lifting"
			hinge.DispatchGuide.visible=not active and signal_id not in ["off","starved","fault"]
			hinge.DispatchActive.visible=active
		"cell":
			hinge.StackLive.visible=running
			hinge.BusLive.visible=signal_id not in ["off","fault"]
			hinge.StackSwitch.rotation.z=0. if running else deg_to_rad(77.)
			hinge.Circulation.rotation.z=fmod(shaft_time*2.12,TAU)
			var level:=ceili(clampf(water,0.,1.)*8.)
			if _fluid!=level:
				_fluid=level
				for i in 8:hinge["Water%02d"%(i+1)].visible=i<level
		"pylon":
			var live:=signal_id not in ["off","starved","fault"]
			hinge.FeederLive.visible=live
			hinge.HVSwitch.rotation.z=0. if live else deg_to_rad(-67.)
		"fission":
			hinge.FrontLive.visible=running
			hinge.BackLive.visible=running
			for leaf:String in RADIATORS:
				hinge["Heat"+leaf].visible=fill>.001
			if _strips:_strips.emission_energy_multiplier=3.82*clampf(fill*2.5,0.,1.)
		"mast": hinge.Azimuth.rotation.y = sin(shaft_time*.58)*.43+sin(shaft_time*.197)*1.68
		"digger":
			hinge.Auger.rotation.y = fmod(shaft_time*1.85,TAU)
			hinge.CutterWheel.rotation.z = fmod(shaft_time*.89,TAU)
			var pour := smoothstep(.81,.899,cycle)*(1.-smoothstep(.932,1.,cycle))
			hinge.DiggerGateLeft.position.x = rest.DiggerGateLeft.x-pour*.397
			hinge.DiggerGateRight.position.x = rest.DiggerGateRight.x+pour*.397
			hinge.DiggerHopperLoad.visible = fill>.001 or cycle>.37
			hinge.DiggerSpoil.visible = running or fill>.001
		"press":
			var stroke := smoothstep(.28,.435,cycle)*(1.-smoothstep(.65,.77,cycle))
			for k in ["Platen","PistonLeft","PistonRight"]:
				hinge[k].position.y = rest[k].y - .479*stroke
			hinge.PressBlank.visible = cycle>.01 and cycle<.92
			hinge.PressHeat.visible = running
			if heat:
				heat.visible = running
				heat.light_energy = (.55+stroke*1.2)*(.96+.04*sin(shaft_time*37.))
		"purifier":
			hinge.Drum.rotation.x = fmod(shaft_time*1.2,TAU)
			hinge.Bypass.rotation.z = .5*PI*fill
		"electrolyser":
			hinge.PumpCarriage.position.x = .431*sin(shaft_time*1.47)
			hinge.Diverter.rotation.z = .5*PI*fill
			hinge.RearValve.rotation.z = -.5*PI*other_fill
		"thermal":
			var angle := deg_to_rad(59.)*smoothstep(.0,.94,fill)
			hinge.Bypass.rotation.z = .5*PI*fill
			for i in 5:
				hinge["FrontVane"+str(i+1)].rotation.x = -angle
				hinge["RearVane"+str(i+1)].rotation.x = angle
		"smelter":
			var open := smoothstep(.71,.82,cycle)*(1.-smoothstep(.92,.997,cycle))
			hinge.SmelterRotor.rotation.y=fmod(shaft_time*.76,TAU)
			hinge.SmelterBell.position.y=rest.SmelterBell.y+.228*open
			hinge.SmelterHeat.visible=running
			if heat:
				heat.visible=running
				heat.light_energy=(.74+open*.27)*(1.+.07*sin(shaft_time*26.7))
		"assembler":
			var angle:=fmod(shaft_time*3.6,TAU)
			hinge.AssemblerBlank.visible=running or cycle>.001
			hinge.AssemblerBlank.rotation.x=angle
			hinge.AssemblerSpindle.rotation.x=angle
			hinge.AssemblerCarriage.position.x=rest.AssemblerCarriage.x+.474*sin(shaft_time*1.08)
			hinge.AssemblerScanner.position.x=rest.AssemblerScanner.x+1.01*sin(shaft_time*.81)
			hinge.ToolLight.visible=running
			if heat: heat.visible=running
		"junction": set_route(0.,false,"")


func gantry(load_at:Vector3,grip:float) -> void:
	var offset:Vector3=load_at-hinge.TransitBase.position
	hinge.DispatchBridge.position=rest.DispatchBridge+Vector3(0,0,offset.z)
	offset.y=0.
	hinge.DispatchHoist.position=rest.DispatchHoist+offset
	hinge.DispatchLines.position=rest.DispatchLines+offset
	hinge.DispatchLines.scale.y=(5.821-load_at.y-1.295)/.306
	hinge.DispatchSpreader.position=load_at
	hinge.DispatchFront.position=load_at+Vector3.BACK*.005*grip
	hinge.DispatchRear.position=load_at+Vector3.FORWARD*.005*grip


func set_route(angle: float, merge: bool, exit: String) -> void:
	hinge.Turntable.rotation.y=angle
	hinge.BranchIn.visible=merge
	hinge.BranchOut.visible=not merge
	hinge.RouteThrough.visible=exit=="B"
	hinge.RouteBranch.visible=exit=="C"
	hinge.RouteLeft.visible=exit=="A"
