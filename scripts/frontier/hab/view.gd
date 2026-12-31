extends Node3D
## Modular construction presentation. All mesh families come from original
## Blender drawings. Walk surfaces use smooth collision at human-scale edges.
const Atrium:=preload("res://scripts/frontier/hab/atrium.gd")
const Kit := preload("res://assets/frontier_hab/kit.glb")
const Interior := preload("res://assets/control/control.glb")
const Interiors := preload("res://scripts/frontier/hab/interiors.gd")
const Cabin := preload("res://scripts/frontier/hab/cabin.gd")
const Tableware := preload("res://scripts/frontier/hab/tableware.gd")
const Nursery := preload("res://scripts/frontier/hab/nursery.gd")
const Elevator := preload("res://assets/lift/lift.glb")
const Lift := preload("res://scripts/frontier/hab/pressure_lift.gd")
const Digits := preload("res://assets/identity/transit.ttf")
const Watch := preload("res://scripts/frontier/hab/watch.gd")
const Hearth := preload("res://scripts/structures/hearth.gd")
const SealConsole := preload("res://scripts/frontier/hab/seal_console.gd")
const HomeStatus:=preload("res://scripts/frontier/hab/home_status.gd")
const Commission := preload("res://scripts/frontier/sim/commission.gd")
const Wing := preload("res://scripts/structures/annex.gd")
const Solid := preload("res://scripts/structures/solid.gd")
const Catalog := preload("res://scripts/frontier/hab/catalog.gd")
const Flange := preload("res://scripts/frontier/hab/flange.gd")
const LandingPiles:=preload("res://scripts/frontier/hab/landing_piles.gd")
const Approach:=preload("res://scripts/frontier/hab/approach.gd")
var _finishes:=preload("res://scripts/frontier/hab/finishes.gd").new()
var _architecture:=preload("res://scripts/frontier/hab/architecture.gd").new()
var _piles:=LandingPiles.new()
var _feet:={}
var _surface
var _relief:=-1
var _flanges:=Flange.new()
const Furniture := {"bunk":"Cot","chair":"Chair","recreation":"Sofa","lamp":"Lamp","greenhouse":"Nursery","plant":"Planter","sign":"Stand","air_plant":"Machine","air_reservoir":"Tank"}
var hab
var _network
var _sites:Dictionary
var models := {}
var parts := {}
var animate := {}
var coatings := {}
var tread:StandardMaterial3D
var paint := {}
var _revision := -1
var _clock := 0.
var _ink := 0
var _cut := INF
var _lighting := 2
var _quality := 2
var _emergency := {}
var _next_poll := 0.
var _watch_id := 0
var _watch: Watch
var _last_seen := 0.
var _rooms := 0
var _frame_dt := 0.
var _status:HomeStatus
var _next_status:=0.
var _homes:=0

func setup(model, network=null, sites:Dictionary={},surface=null)->void:
	hab=model
	_surface=surface
	_network=network
	_sites=sites
	for scene:PackedScene in [Kit, Interior, Elevator]:
		var kit:=scene.instantiate()
		for piece:MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
			parts[String(piece.name)]=piece.mesh
		kit.free()
	_revision=-1
	sync()

func isolate(top:=INF)->void:
	_cut=top
	for id in models:
		models[id].visible=hab.pieces[id].pos.y<_cut

func set_quality(level:int)->void:
	var changed:=_quality!=level
	_quality=level
	for a in animate.values():
		if a.has("console"):a.console.set_quality(level)
		if a.has("station"):a.station.set_quality(level)
	if changed:
		for id in models:
			_finishes.apply(models[id],level,tread)
			_architecture.apply(models[id],level,animate.get(id,{}))

func set_lighting(level:int)->void:
	if level==_lighting:return
	_lighting=clampi(level,0,3)
	for model:Node3D in models.values():_light_ranges(model,model.get_meta("record").kind=="lamp")

func _light_ranges(model:Node3D,task:bool)->void:
	# Keep every occupied room lit, even at Low. Distant buildings can
	# fall back to their luminous panels and window glass much sooner.
	for lamp:Light3D in model.find_children("*","Light3D",true,false):
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=[14.,26.,42.,66.][_lighting]
		lamp.distance_fade_length=[6.,8.,12.,16.][_lighting]
		if task:
			lamp.shadow_enabled=_lighting>=2
			lamp.distance_fade_shadow=14. if _lighting==3 else 7.
	var room:=model.get_node_or_null("Hearth") as Hearth
	if room:room.set_task_lighting(_lighting)

func _physics_process(dt:float)->void:
	if hab==null:return
	_clock+=dt
	_frame_dt=dt
	sync()
	_frame_dt=0.

func _change_liner(base:Node3D,p:Dictionary)->bool:
	# Plain panels keep the same structure, surface finish and collision
	# after sealing. A docking hatch or feed-through still needs a rebuild.
	var old:Dictionary=base.get_meta("record")
	if Catalog.LINERS.get(old.kind)!=p.kind and Catalog.LINERS.get(p.kind)!=old.kind:return false
	var updated:=old.duplicate()
	updated.kind=p.kind
	if updated!=p:return false
	if hab.catalog[p.kind].rated:
		_flanges.attach(base,hab.catalog[p.kind].size,false,Hearth.LIGHT_MASK)
	else:
		var strip:=base.get_node_or_null("SealFlange")
		if not strip:return false
		base.remove_child(strip)
		strip.queue_free()
	base.name="Hab_%s_%s"%[p.kind,p.id]
	base.set_meta("record",updated)
	return true

func sync()->void:
	if hab==null:return
	var refit:bool=_revision!=hab.revision
	if _revision!=hab.revision:
		_revision=hab.revision
		_next_poll=0.
		_next_status=0.
		for id in models.keys():
			if not hab.pieces.has(id) or hab.pieces[id]!=models[id].get_meta("record"):
				if id in hab.pieces and _change_liner(models[id],hab.pieces[id]):continue
				if id==_watch_id:_release_watch()
				if models[id].get_meta("record").kind=="control":_rooms-=1
				if models[id].get_meta("record").kind=="hearth":
					_homes-=1
					if _status and _status.active_id==id:_drop_status()
				remove_child(models[id])
				models[id].queue_free()
				models.erase(id)
				_feet.erase(id)
				animate.erase(id)
		for id in hab.pieces:
			if not models.has(id):_spawn(hab.pieces[id])
	if _surface and _relief!=_surface.revision:
		_relief=_surface.revision
		refit=true
		for id in hab.state:
			var panel:Dictionary=hab.pieces[id]
			if panel.kind in Approach.FRONT:_lip(models[id],panel)
	if refit:
		for id in _feet:
			_piles.fit(models[id],id,_piles.profile(hab,hab.pieces[id]),Hearth.LIGHT_MASK)
	for id in animate:
		_update(id,animate[id])
	if _rooms>0 and _clock>=_next_poll and is_inside_tree():
		_next_poll=_clock+.25
		_observe()
	if _homes>0 and _clock>=_next_status and is_inside_tree():
		_next_status=_clock+.25
		_observe_status()

func _drop_status()->void:
	if is_instance_valid(_status):_status.free()
	_status=null

func _observe_status()->void:
	if not _network or not _network.has_method("life_reading"):return
	var eye:=get_viewport().get_camera_3d()
	var target:=0
	var distance:=13.*13.
	if eye:
		for p:Dictionary in hab.near(eye.global_position,17.):
			if p.kind!="hearth" or not models[p.id].is_visible_in_tree():continue
			var point:Vector3=models[p.id].to_global(HomeStatus.OFFSET)
			var d:=eye.global_position.distance_squared_to(point)
			if d<distance:
				distance=d
				target=p.id
	if _status and _status.active_id!=target:_drop_status()
	if not target:return
	if not _status:
		_status=HomeStatus.new()
		_status.install(models[target],target)
	var survival=get_parent().get("survival")
	var districts=get_parent().get("districts")
	var info:Dictionary=survival.home_step(target) if survival else _network.life_reading(target)
	var refuge:bool=districts and districts.refuge(target)
	_status.sample(info,hab.working(target),refuge,survival and survival.home==target,
		districts.members(target).size() if refuge else 0,districts.sealed(target) if refuge else 0)

func _release_watch()->void:
	if is_instance_valid(_watch):_watch.free()
	_watch=null
	_watch_id=0

func _observe()->void:
	# No viewport per station. Find the current watch desk through the
	# existing spatial index. Release its shared atlas when we leave.
	var eye:=get_viewport().get_camera_3d()
	var nearest:=0
	var metres:=10.
	if eye:
		for p:Dictionary in hab.near(eye.global_position,9.):
			if p.kind!="control" or not models[p.id].is_visible_in_tree():continue
			var point:Vector3=models[p.id].to_local(eye.global_position)
			if point.y < -.1 or point.y>3.94 or point.z < -2.6 or absf(point.x)>4.1:continue
			var desk:Vector3=models[p.id].to_global(Watch.OFFSET)
			if eye.is_position_behind(desk):continue
			var distance:=desk.distance_to(eye.global_position)
			if distance<metres:
				nearest=p.id
				metres=distance
	if not nearest:
		if _watch and _clock-_last_seen>1.:_release_watch()
		return
	_last_seen=_clock
	if nearest!=_watch_id:
		_release_watch()
		_watch_id=nearest
		_watch=Watch.new()
		models[nearest].add_child(_watch)
		_watch.install()
	_watch.refresh(hab,nearest,_network)

func _spawn(p:Dictionary,preview:=false)->Node3D:
	var base:=Node3D.new()
	base.name="Hab_%s_%s"%[p.kind,p.id]
	base.position=p.pos
	base.rotation.y=p.yaw*PI*.5
	base.visible=p.pos.y<_cut
	base.set_meta("record",p.duplicate())
	if not preview:
		add_child(base)
		models[p.id]=base
		if p.kind in LandingPiles.KINDS:_feet[p.id]=true
	var action:={"doors":{},"lamps":[],"powered":null,"base":base}
	var family:String=hab.shape(p)
	var size:Vector3=hab.catalog[p.kind].size
	_ink=p.color
	if p.kind=="hearth":
		var room:=Hearth.new()
		base.add_child(room)
		room.position.y=-.90
		room.make()
		room.fit_physics()
		action.hearth=room
		if not preview:
			_homes+=1
			action.console=SealConsole.new()
			action.console.mount(base,p.id,_quality)
		# A telescoping lip keeps the entry reachable on uneven terrain.
		_lip(base,p)
	elif p.kind in ["workshop","crew_wing"]:
		var wing:=Wing.new()
		base.add_child(wing)
		wing.position.y=-.90
		wing.make(p.kind)
		action.wing=wing
		_doors(base,action,0,Vector3(0,0,-4.78),0)
	else:
		var body:=Solid.fixed(base,"Deck")
		match family:
			"module","lock":
				_module(base,body,p,size,action)
			"floor","roof":
				_deck(base,body,size)
				if family=="floor":_shoes(base,body,p)
			"wall":
				_wall(base,body,p,size,action)
			"rail":
				_draw(base,"Rail")
				Solid.box(body,Vector3(0,.55,0),size)
			"column":
				_draw(base,"Jack")
				Solid.box(body,Vector3(0,2,0),size)
			"beam":
				_draw(base,"Truss")
				Solid.box(body,Vector3(0,-.25,0),size)
			"slope":
				_slope(base,body,p)
			"lift":
				for s in [-1.,1.]:
					for t in [-1.,1.]:
						var point:=Vector3(s*1.86,0,t*1.86)
						_draw(base,"Jack",point,Vector3(.4,1,.4))
						Solid.box(body,point+Vector3.UP*2,Vector3(.25,4,.25))
				_lift(base,action)
			"furniture":
				_furniture(base,body,p,size,action)
	if hab.catalog[p.kind].rated:
		_flanges.attach(base,size,p.kind in Catalog.DOCKS,Hearth.LIGHT_MASK)
	if preview:return base
	if p.kind=="control":_rooms+=1
	if (family in ["module","lock"] or p.kind in ["lamp","greenhouse"]) and not action.has("hearth") and not action.has("wing"):
		action.strips=_find_strips(base)
	elif action.has("wing"):
		# Only the room strips follow the emergency circuit. Leave the
		# independent berth, hatch and machine indicators under their rigs.
		action.strips=_find_strips(base,true)
	if p.kind in ["room","control","concourse","portico"]:action.cabin=Cabin.new(base)
	if p.kind in ["mess","crew_wing"]:action.table=Tableware.new(base,p.kind=="crew_wing")
	if p.kind=="bunk":action.drawer=preload("res://scripts/frontier/hab/casework.gd").new(base)
	if not action.doors.is_empty() or not action.lamps.is_empty() or action.has("station") or family in ["module","lock","lift"] or p.kind in ["bunk","gate"]:
		animate[p.id]=action
	for obj:CollisionObject3D in base.find_children("*","CollisionObject3D",true,false):obj.set_meta("piece_id",p.id)
	base.set_meta("piece_id",p.id)
	if _quality>=2:_finishes.apply(base,_quality,tread)
	_light_ranges(base,p.kind=="lamp")
	if _quality>=2:_architecture.apply(base,_quality,action)
	return base

func _find_strips(base:Node3D,practical_only:=false)->Array:
	var strips:=[]
	for mesh:MeshInstance3D in base.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var source:=mesh.get_active_material(i) as StandardMaterial3D
			if not source or not source.emission_enabled:continue
			if practical_only and source.resource_name not in ["Hearth_task","Hearth_soft"]:continue
			if not _emergency.has(source):
				var dim:=source.duplicate() as StandardMaterial3D
				dim.albedo_color=Color("602711")
				dim.emission=Color("e66323")
				dim.emission_energy_multiplier=.21 if source.resource_name=="Hearth_soft" else .42
				_emergency[source]=dim
			strips.append([mesh,i,_emergency[source]])
	return strips

func _draw(parent:Node3D,part:String,at:=Vector3.ZERO,size:=Vector3.ONE,yaw:=0.)->MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	mesh.mesh=Nursery.planter(-1 if size==Vector3.ONE else 4) if part=="Planter" else parts[part]
	mesh.position=at
	mesh.rotation.y=yaw
	mesh.scale=size
	if part in ["Canopy","Dais","CabinTag","WatchTag","CabinStores"]:
		mesh.visibility_range_end=60.
	mesh.layers|=Hearth.LIGHT_MASK
	if part in ["Canopy","CabinTag","WatchTag","Dais","CabinStores","BayWindow","Glass","Panel","Hatch","Lite"]:
		mesh.layers|=Hearth.REFLECTION_SOURCE
	Hearth.finish_glass(mesh,coatings)
	if part=="Deck":
		# Matte ceramic grit bonded to the wearing surface. Bare polished
		# metal reflects the black sky, obscuring the joints and step edge.
		for i in mesh.mesh.get_surface_count():
			var metal:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if not metal or metal.resource_name!="Hearth_iron":continue
			if not tread:
				tread=metal.duplicate() as StandardMaterial3D
				tread.albedo_color=Color("929da1")
				tread.metallic=.14
				tread.roughness=.94
			mesh.set_surface_override_material(i,tread)
	if _ink!=0:
		for i in mesh.mesh.get_surface_count():
			var original:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if not original or original.resource_name!="Hearth_orange":continue
			if not paint.has(_ink):
				var mat:=original.duplicate() as StandardMaterial3D
				mat.albedo_color=Color(Catalog.PAINT[_ink])
				paint[_ink]=mat
			mesh.set_surface_override_material(i,paint[_ink])
	parent.add_child(mesh)
	return mesh

func _lamp(base:Node3D,action:Dictionary,pos:Vector3,energy:=1.,hue:=Color("ffe1b5"),radius:=5.)->void:
	var light:=OmniLight3D.new()
	light.position=pos
	light.light_color=hue
	light.light_energy=energy
	light.omni_range=radius
	light.omni_attenuation=1.25
	light.light_size=.12
	light.light_specular=.09
	light.light_cull_mask=Hearth.LIGHT_MASK
	base.add_child(light)
	action.lamps.append([light,energy,hue])

func _deck(base:Node3D,body:CollisionObject3D,size:Vector3,reflect_room:=false)->void:
	var nx:=maxi(1,roundi(size.x/4))
	var nz:=maxi(1,roundi(size.z/4))
	var step:=Vector3(size.x/nx,1,size.z/nz)
	for x in nx:
		for z in nz:
			var tile:=_draw(base,"Deck",Vector3((x+.5)*step.x-size.x*.5,0,(z+.5)*step.z-size.z*.5),step/Vector3(4,1,4))
			if reflect_room:tile.layers|=Hearth.REFLECTION_SOURCE
	Solid.box(body,Vector3(0,-.12,0),Vector3(size.x,.24,size.z))

func _shoes(base:Node3D,body:StaticBody3D,p:Dictionary)->void:
	for point:Vector3 in hab.footings(p):
		var depth:float=point.y-hab.floor_level(point)
		if depth<.27 or depth>3.95:continue
		var at:Vector3=hab.turn(point-p.pos,-p.yaw)
		_draw(base,"Jack",at-Vector3.UP*depth,Vector3(.76,(depth-.18)/4.,.76))
		if depth>.6:Solid.box(body,at-Vector3.UP*(depth*.5),Vector3(.42,depth,.42))

func _lip(base:Node3D,p:Dictionary)->void:
	var toe:=Approach.threshold(p)
	var end:=Approach.end(hab,p)
	var body:=base.get_node_or_null("AccessDeck") as StaticBody3D
	if body and body.get_meta("foot")==end:return
	# Keep the same mesh when the ground moves. The lock's powered
	# strips retain references to its emissive surfaces across cycles.
	if not body:
		body=Solid.fixed(base,"AccessDeck")
		body.set_meta("piece_id",p.id)
		_draw(body,"Deck").name="Tread"
		Solid.box(body,Vector3.ZERO,Vector3.ONE).name="Surface"
	body.set_meta("foot",end)
	body.visible=end.is_finite()
	body.collision_layer=1 if body.visible else 0
	if not body.visible:return
	var axis:=toe-end
	var angle:=-atan2(axis.y,axis.z)
	var centre:=(end+toe)*.5
	var down:=Vector3.DOWN.rotated(Vector3.RIGHT,angle)
	var mesh:=body.get_node("Tread") as MeshInstance3D
	mesh.position=centre
	mesh.scale=Vector3(Approach.LIP_WIDTH*.25,.42,axis.length()*.25)
	mesh.rotation.x=angle
	var surface:=body.get_node("Surface") as CollisionShape3D
	surface.position=centre+down*.06
	surface.rotation.x=angle
	surface.shape.size=Vector3(Approach.LIP_WIDTH,.12,axis.length())

func _slope(base:Node3D,body:StaticBody3D,p:Dictionary)->void:
	var steps:bool=p.kind=="stairs"
	var w:=4. if steps else 8.
	# Keep a four metre rise between decks. At grade the lower stringer
	# telescopes to meet the soil, rather than leaving an impassable kerb.
	var at:Vector3=p.pos+hab.turn(Vector3.BACK*4.,p.yaw)
	var toe:float=hab.floor_level(at+Vector3.UP)-p.pos.y-.1
	if toe< -1.65 or toe>.85:toe=0.
	for q in hab.near(at,12.):
		if hab.shape(q) in ["floor","roof"] and hab.bounds(q).grow(.06).has_point(at):
			toe=0.
			break
	var rise:=4.-toe
	var slope:=atan(rise/8.)
	var centre:=Vector3.UP*(toe+rise*.5)
	var down:=Vector3.DOWN.rotated(Vector3.RIGHT,slope)
	var length:=Vector2(8.,rise).length()
	if steps:
		var count:=ceili(rise/.2)
		for i in count:
			var t:=(i+.5)/count
			_draw(base,"Step",Vector3(0,toe+t*rise,4.-t*8.),Vector3(1,1,.92*20./count))
	else:
		for x in [-2.,2.]:
			for z in [-1.,1.]:
				var deck:=_draw(base,"Deck",Vector3(x,centre.y-rise*z*.25,2*z),Vector3(1,1,length/8))
				deck.rotation.x=slope
	for signum in [-1.,1.]:
		var rail:=_draw(base,"Rail",centre+Vector3.RIGHT*signum*(w*.5-.08),Vector3(length*.25,1,1))
		rail.basis=Basis(Vector3.RIGHT,slope)*Basis(Vector3.UP,PI*.5)*Basis.from_scale(Vector3(length*.25,1,1))
		Solid.box(body,centre+Vector3.RIGHT*signum*(w*.5-.08)-down*.47,Vector3(.12,.99,length),slope)
	Solid.box(body,centre+down*.1,Vector3(w,.2,length),slope)

func _doors(base:Node3D,action:Dictionary,slot:int,at:Vector3,yaw:float)->void:
	var pivot:=Node3D.new()
	pivot.position=at
	pivot.rotation.y=yaw
	base.add_child(pivot)
	var leaves:=[]
	for signum in [-1.,1.]:
		var slider:=AnimatableBody3D.new()
		slider.sync_to_physics=false
		slider.position.x=signum*.47
		pivot.add_child(slider)
		_draw(slider,"Leaf")
		Solid.box(slider,Vector3(0,1.17,0),Vector3(.94,2.34,.18))
		leaves.append(slider)
	action.doors[slot]=leaves

func _opening(parent:Node3D,action:Dictionary,slot:int,at:Vector3,yaw:float,wide:=false)->void:
	var face:=Node3D.new()
	parent.add_child(face)
	face.position=at
	face.rotation.y=yaw
	var body:=Solid.fixed(face,"SealedWalls")
	_draw(face,"Hatch")
	for side in [-1.,1.]:
		Solid.box(body,Vector3(side*1.47,2,0),Vector3(1.07,4,.25))
		if wide:
			_draw(face,"Lite",Vector3(side*3,0,0))
			Solid.box(body,Vector3(side*3,2,0),Vector3(2,4,.25))
	Solid.box(body,Vector3(0,3.18,0),Vector3(1.95,1.64,.25))
	_doors(face,action,slot,Vector3.ZERO,0)

func _wall(base:Node3D,body:StaticBody3D,p:Dictionary,size:Vector3,action:Dictionary)->void:
	if p.kind in Catalog.DOCKS:
		_opening(base,action,0,Vector3.ZERO,0,size.x>4.)
		return
	if p.kind=="gate":
		var shutter:=AnimatableBody3D.new()
		shutter.sync_to_physics=false
		base.add_child(shutter)
		for i in 9:_draw(shutter,"Shutter",Vector3(0,.4*i,0))
		for s in [-1.,1.]:
			_draw(base,"Panel",Vector3(3.5*s,0,0),Vector3(.25,1,1))
			Solid.box(body,Vector3(3.5*s,2,0),Vector3(1,4,.25))
		_draw(base,"Truss",Vector3(0,4,0))
		Solid.box(body,Vector3(0,3.8,0),Vector3(8,.4,.33))
		Solid.box(shutter,Vector3(0,1.8,0),Vector3(6,3.6,.23))
		action.shutter=shutter
		return
	var sheet:="Glass" if p.kind in ["window","pressure_glass"] else "Panel"
	for i in roundi(size.x/4):
		_draw(base,sheet,Vector3(2-size.x*.5+4*i,0,0))
	Solid.box(body,Vector3.UP*2,size)
	if p.kind in Catalog.FEEDS:
		_draw(base,"Transfer")
		_draw(base,"Transfer",Vector3.ZERO,Vector3.ONE,PI)

func _lift(base:Node3D,action:Dictionary)->void:
	var car:=AnimatableBody3D.new()
	car.sync_to_physics=false
	car.name="Deck"
	base.add_child(car)
	_deck(car,car,Vector3(3.78,.24,3.78))
	action.lift=car

func _actuator(parent:Node3D,at:Vector3,yaw:float)->Label3D:
	var plate:=_draw(parent,"LiftPad",at,Vector3.ONE,yaw)
	var label:=Label3D.new()
	label.font=Digits
	label.font_size=38
	label.outline_size=0
	label.pixel_size=.00176
	label.position=Vector3(0,.047,.127)
	label.visibility_range_end=14.
	plate.add_child(label)
	return label

func _shaft(base:Node3D,body:StaticBody3D,action:Dictionary)->void:
	_lift(base,action)
	var car:AnimatableBody3D=action.lift
	var pit:=Node3D.new()
	pit.position.y=-.275
	base.add_child(pit)
	_deck(pit,Solid.fixed(pit,"Deck"),Vector3(4,.24,4))
	_draw(base,"LiftGuide")
	_draw(car,"LiftCar")
	action.cab=[]
	action.halls={}
	action.bindings=-1
	for signum in [-1.,1.]:
		var pad:=Vector3(1.49*signum,1.421,0.)
		action.cab.append(_actuator(car,pad,-PI*.5*signum))
		Solid.box(car,Vector3(1.42*signum,1.4,0.),Vector3(.29,.76,.46))
		Solid.box(car,Vector3(1.51*signum,.56,0.),Vector3(.22,1.11,2.84))
		for level in 2:
			# Extend onto the landing side of the neighbouring module's
			# hatch. The player can target this button even with both leaves
			# closed, without changing which piece owns the neighbouring wall.
			var slot:=(2 if signum>0 else 0)+4*level
			var landing:=Solid.fixed(base,"LiftCall"+str(slot))
			landing.rotation.y=0. if signum>0 else PI
			landing.position=Vector3(0,level*4,signum*2.37)
			var point:=Vector3(1.456,1.53,0.)
			var label:=_actuator(landing,point,0.)
			var mark:=_draw(landing,"LiftMark"+str(level+1),Vector3(0,3.02,-.05))
			Solid.box(landing,point+Vector3.BACK*.056,Vector3(.45,.72,.204))
			var panel:=Solid.box(landing,mark.position,Vector3(1.65,.385,.131))
			action.halls[slot]={"plate":landing,"label":label,"mark":mark,"panel":panel}
			landing.visible=false
			landing.collision_layer=0

func _indicate(label:Label3D,text:String)->void:
	if label.text==text:return
	label.text=text
	label.modulate=Color("ff9054") if text in ["HOLD","NO AIR","OFF","CREW","WAIT","LOCK"] else Color("87f3dd")

func _show_lift(id:int,a:Dictionary,u:Dictionary)->void:
	var online:bool=hab.lift_online(id)
	if a.bindings!=hab.revision:
		a.bindings=hab.revision
		for slot:int in a.halls:
			var wall:StaticBody3D=a.halls[slot].plate
			var room:int=hab.links[id].get(slot,0)
			wall.visible=hab.zones.has(room) and hab.pieces[room].kind!="shaft"
			wall.collision_layer=1 if wall.visible else 0
			if wall.visible:
				var deep:bool=hab.pieces[room].kind in ["hearth","crew_wing","workshop"]
				wall.position.z=(2.555 if deep else 2.37)*signf(wall.position.z)
				# Standard collars carry a seal plaque here. Reuse its bracket.
				# The deeper crew and research wings have a lower ceiling.
				a.halls[slot].mark.position.y=2.751 if deep else 3.02
				a.halls[slot].panel.position.y=a.halls[slot].mark.position.y
	var tag:=""
	if not online:tag="NO AIR" if a.powered else "OFF"
	elif u.blocked:tag="HOLD"
	elif u.driver>0:tag="CREW"
	elif u.driver<0:tag="WAIT"
	var cab:=tag
	if cab=="":cab=("DOWN" if u.open else "UP") if hab.lift_landing(id,not u.open) else "LOCK"
	for label:Label3D in a.cab:_indicate(label,cab)
	for slot:int in a.halls:
		var pad:Dictionary=a.halls[slot]
		if not pad.plate.visible:continue
		var glyph:=tag
		if online and u.hall==int(slot>=4):glyph="WAIT"
		if glyph=="" and not hab.passage(id,slot):glyph="LOCK"
		if glyph=="":glyph="HERE" if Lift.docked(u,slot>=4) else "CALL"
		_indicate(pad.label,glyph)

func _module(base:Node3D,body:StaticBody3D,p:Dictionary,size:Vector3,action:Dictionary)->void:
	var mask:int=hab.catalog[p.kind].ports
	if p.kind=="airlock":mask=5
	var reflect_room:bool=p.kind in ["room","control","concourse","portico"]
	if p.kind=="shaft":_shaft(base,body,action)
	else:_deck(base,body,size,reflect_room)
	_shoes(base,body,p)
	var top:=Node3D.new()
	base.add_child(top)
	top.position.y=size.y
	if p.kind in ["skybridge","concourse"]:Atrium.vault(self,top,p.kind,size)
	else:_deck(top,Solid.fixed(top,"SealedWalls"),size,reflect_room)
	for storey in roundi(size.y*.25):
		for i in 4:
			var dir:Vector3=hab.DIRS[i]
			var w:=size.x if i%2==0 else size.z
			var offset:=dir*(size*.5-Vector3.ONE*.145)+Vector3.UP*storey*4
			var yaw:=-i*PI*.5
			if mask & (1<<i):
				_opening(base,action,i+storey*4,offset,yaw,w>4)
			else:
				var side:=Node3D.new()
				side.position=offset
				side.rotation.y=yaw
				base.add_child(side)
				if p.kind=="control" and i==0 or p.kind in ["concourse","portico"]:
					_draw(side,"BayWindow")
				else:
					var blank:="Glass" if (p.kind in ["control","skybridge"] or i==1) and p.kind!="airlock" else "Panel"
					for t in roundi(w/4):_draw(side,blank,Vector3(2-w*.5+4*t,0,0))
				Solid.box(Solid.fixed(side,"SealedWalls"),Vector3.UP*2,Vector3(w,4,.28))
		if p.kind=="shaft":
			if storey==0:_lamp(action.lift,action,Vector3(0,2.88,0),1.06)
			else:_lamp(base,action,Vector3.UP*7.21,.21)
		elif p.kind=="skybridge":
			for z in [-4.,0.,4.]:_lamp(base,action,Vector3(0,3.16,z),.86)
		else:_lamp(base,action,Vector3(0,3.21+storey*4,0),1.21)
	if size.x>4:
		for x in [-2.,2.]:
			for z in [-2.,2.]:
				_lamp(base,action,Vector3(x,3.25,z),.81)
	if p.kind=="airlock":_lip(base,p)
	if p.kind in ["control","room"]:
		_draw(base,"Canopy")
		_draw(base,"WatchTag" if p.kind=="control" else "CabinTag")
		_draw(base,"CabinStores")
	if p.kind=="control":
		_draw(base,"Dais")
		for x in [-1.15,1.15]:
			Solid.box(body,Vector3(x,.744,-2.58),Vector3(2,.14,1.16))
			Solid.box(body,Vector3(x,.34,-2.78),Vector3(1.96,.68,.71))
			for edge in [-.735,.735]:
				Solid.box(body,Vector3(x+edge,.34,-2.29),Vector3(.48,.67,.47))
			Solid.box(body,Vector3(x,1.11,-2.73),Vector3(1.88,.65,.24))
			Solid.box(body,Vector3(x,.27,-1.6),Vector3(.61,.54,.6))
			Solid.box(body,Vector3(x,.77,-1.34),Vector3(.59,.52,.16))

func _furniture(base:Node3D,body:StaticBody3D,p:Dictionary,size:Vector3,action:Dictionary)->void:
	if Interiors.handles(p.kind):
		action.station=Interiors.new()
		action.station.install(base,body,p,size,_quality)
		return
	var main:String=Furniture[p.kind]
	# The original loose cushions differed from the seated rig's 467 mm
	# datum. Fit the backs and the front edge clear of the crew's shins.
	if p.kind=="chair":_draw(base,main,Vector3.ZERO,Vector3(1.,.467/.613,1.))
	elif p.kind=="recreation":_draw(base,main,Vector3.ZERO,Vector3(1.,.467/.573,.78))
	else:_draw(base,main)
	match p.kind:
		"lamp":_lamp(base,action,Vector3.UP*1.23,.86)
		"greenhouse":
			var plants:=[]
			for x in [-.57,0.,.57]:
				for y in [.15,1.13]:plants.append(_draw(base,"Planter",Vector3(x,y,0),Vector3.ONE*.91))
			if base.is_inside_tree():action.garden=Nursery.new(base,plants)
			_lamp(base,action,Vector3(0,1.75,-.42),.36,Color("b8ebd8"),2.)
		"sign":
			var label:=Label3D.new()
			label.text=p.get("label","FIELD WORKS")
			label.position=Vector3(.12,1.22,-.057)
			label.rotation.y=PI
			label.pixel_size=.004
			label.font_size=mini(39,roundi(485./maxi(1,label.text.length())))
			label.outline_size=0
			base.add_child(label)
	Solid.box(body,Vector3.UP*size.y*.5,size)

func _opening_fraction(id:int,a:Dictionary,slot:int)->float:
	var goal:=1. if hab.accessible(id,slot) else 0.
	var peer:int=hab.links.get(id,{}).get(slot,0)
	if hab.pieces[id].kind!="shaft" and (not peer or hab.pieces[peer].kind!="shaft"):return goal
	# Both the car collar and the module's leaves slide in step. Finish
	# the closing stroke before the drive's mechanical interlock releases.
	if not a.has("slides"):a.slides={}
	var rate:=1./(Lift.SEAL_TIME-.08)
	var value:=move_toward(a.slides.get(slot,goal),goal,_frame_dt*rate) if _frame_dt>0. else goal
	a.slides[slot]=value
	return value

func _update(id:int,a:Dictionary)->void:
	var p:Dictionary=hab.pieces[id]
	var unit:Dictionary=hab.state.get(id,{})
	var powered:bool=hab._circuit(id).get("active",false)
	var crew:int=hab.local_crew(id)
	var changed:bool=a.get("crew",-1)!=crew
	a.crew=crew
	if a.has("table"):a.table.sample(crew,hab.galley.servings.get(id,{}).get("crop",-1))
	if a.has("drawer"):a.drawer.sample(hab.drawers.space(id))
	if a.has("garden"):a.garden.sample(hab.galley,id,hab.working(hab.owners.get(id,0)) and not hab.fittings.blocked.has(id))
	if a.has("station") and (a.powered!=powered or changed):a.station.sample(powered,crew)
	var setting:=0
	if a.has("cabin"):
		a.cabin.sync(_sites.get(id,{}).get("label",""),unit)
		setting=clampi(unit.get("lighting",0),0,Cabin.LIGHTS.size()-1)
	if a.powered!=powered or a.get("lighting",0)!=setting:
		a.powered=powered
		a.lighting=setting
		_architecture.circuit(a.base,powered,setting)
		if a.has("strips"):
			for strip in a.strips:strip[0].set_surface_override_material(strip[1],null if powered else strip[2])
		if id==_watch_id:_next_poll=0.
		if a.has("hearth"):a.hearth.set_power(powered)
		if a.has("wing"):a.wing.set_power(powered)
		for row in a.lamps:
			row[0].light_energy=row[1]*Cabin.ENERGY[setting] if powered else .12
			row[0].light_color=(Cabin.HUES[setting] if setting else row[2]) if powered else Color("ff8849")
	if a.has("hearth"):
		a.hearth.set_doors(unit.inner,unit.outer,_opening_fraction(id,a,2))
		if hab.zones.has(id):
			var z:Dictionary=hab.zones[id]
			var supply:Dictionary=_network.machines.get(id,{}) if _network else {}
			var online:bool=supply.get("powered",false) and supply.get("kw",0.)>0.
			a.console.update_console(hab.seal_stage(id),Commission.progress(unit),z.air/z.volume,unit.charge/3600.,online)
		if changed:a.hearth.set_crew(crew)
	if a.has("wing"):
		a.wing.set_rear(_opening_fraction(id,a,2))
		if changed:a.wing.set_crew(crew,a.wing.dinner)
		if powered:a.wing.sample(_clock)
	if a.has("lift"):
		if p.kind=="shaft":
			# The simulation advances in tenths. Feed the actual moving
			# collision body at the physics rate so boots track the deck.
			var car:AnimatableBody3D=a.lift
			if a.bindings<0 or _frame_dt<=0. or absf(car.position.y-unit.lift)>.35:
				car.position.y=unit.lift
			else:car.position.y=move_toward(car.position.y,unit.lift,Lift.RATE*_frame_dt)
			_show_lift(id,a,unit)
		else:a.lift.position.y=unit.lift
	if a.has("shutter"):a.shutter.position.y=unit.outer*3.66
	for slot in a.doors:
		var fraction:=0.
		if p.kind=="airlock":fraction=unit.outer if slot==0 else unit.inner
		elif p.kind in Catalog.DOCKS:fraction=1. if hab.accessible(id,0) or hab.accessible(id,2) else 0.
		else:fraction=_opening_fraction(id,a,slot)
		a.doors[slot][0].position.x=-.47-fraction
		a.doors[slot][1].position.x=.47+fraction
