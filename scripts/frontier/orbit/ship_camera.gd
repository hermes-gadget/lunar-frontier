extends Node3D
## Detached, single-window shipyard film. Coordinates in the director
## are relative to the actual gantry, including its construction yaw.
const Rig:=preload("res://scripts/frontier/orbit/odyssey.gd")
const Ground:=preload("res://scripts/frontier/orbit/departure_sky.gd")
const Dome:=preload("res://scripts/frontier/orbit/ride_sky.gd")
const Hull:=preload("res://scripts/frontier/orbit/hull.gd")
const HUD:=preload("res://scripts/frontier/orbit/instruments.gd")
const MASK:=1<<12
const LENGTH:={"build":12.,"dock":18.,"departure":32.}
const ANGLES:=["station","mission","surface"]
var scene:=""
var view:=""
var replay:=false
var shot:=""
var seconds:=0.
var eye:Camera3D
var _previous:Camera3D
var _stage:Node3D
var _bay:Node3D
var _dome:Dome
var _craft:Rig
var _ground:Ground
var _control
var _quality:=0
var _building:=-1.
var _sections:=0
var _fills:=0
var _index:=0
var _extras:=false


## Reuse RideSky's persistent sky and immutable chart textures. Solar
## direction belongs to the colony clock. The camera's own Environment
## rotates that shared sky into the frame of this particular shot.
class FilmSky extends Dome:
	static func charts(other:Dome)->Orbit:
		if not is_instance_valid(other):return null
		var old:=other.limb
		if not is_instance_valid(old) or not old._loaded:return null
		var twin:=Orbit.new()
		twin._material=old._material.duplicate() as ShaderMaterial
		twin._body.material_override=twin._material
		twin._body.mesh=old._body.mesh
		twin.detail=old.detail
		twin._loaded=true
		return twin


func begin(o,kind:String,angle:String,recorded:bool)->bool:
	if _stage or not is_inside_tree() or kind not in LENGTH or angle not in ANGLES:return false
	if not o or not o.w or not is_instance_valid(o.w.camera):return false
	_sections=clampi(o.voyage.sections,0,5)
	if kind=="build" and o.voyage.job and _sections<5:
		_building=clampf(o.voyage.job.elapsed/preload("res://scripts/frontier/orbit/voyage_parts.gd").SECTIONS[_sections].seconds,0.,1.)
		_sections+=1
	_fills=clampi(o.voyage.fills(),0,3)
	if _sections<1 or (kind!="build" and _sections<5):return false
	if kind=="dock" and _fills==0:return false
	_control=o
	_quality=o.w.quality
	scene=kind
	view="mission" if angle=="surface" and scene!="departure" else angle
	replay=recorded
	_previous=get_viewport().get_camera_3d()
	_stage=Node3D.new()
	_stage.name="TransferFilm"
	_stage.top_level=true
	_stage.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_stage)
	_stage.global_transform=Transform3D.IDENTITY
	eye=Camera3D.new()
	eye.name="TrackingHead"
	_stage.add_child(eye)
	sample(0.)
	eye.make_current()
	return true


func duration()->float:
	return LENGTH.get(scene,0.)


func cycle()->void:
	if not _stage:return
	view=ANGLES[(ANGLES.find(view)+1)%(3 if scene=="departure" else 2)]
	shot=""
	sample(seconds)


func _station(o)->void:
	var s=o.station
	var id:int=s.first("gantry")
	if "anchor" in o.voyage and o.voyage.anchor in s.modules:id=o.voyage.anchor
	if not id:
		# Recovered archive after dismantling the yard.
		_bay.add_child(Hull.build("gantry",_quality,false))
		return
	_craft.transform=Hull.P.location(s.modules[id])
	if s.modules.size()<=16:
		var shell:=Hull.external(o.room,_quality,0,false)
		# Undo the Dock 01 alignment used by the shuttle flight.
		shell.transform=s.collar(0)*Transform3D(Basis.IDENTITY,Vector3.FORWARD*6.)
		_bay.add_child(shell)
		return
	# Bound set dressing even for a large mature network.
	for key:int in s.modules:
		var m:Dictionary=s.modules[key]
		var frame:=Hull.P.location(m)
		if frame.origin.distance_squared_to(_craft.position)>36.*36.:continue
		var part:=Hull.build(m.kind,_quality,false)
		_bay.add_child(part)
		part.transform=frame
		if m.kind=="wheel":
			part.rotation.z=s.life.phase
			Hull._gasket(_bay,s,m,false)
		else:Hull.Architecture.animate(part,m.kind,o.age(),s.online(key))


func _mount(o)->void:
	_bay=Node3D.new()
	_bay.position=Vector3.UP*1024.
	_stage.add_child(_bay)
	_dome=FilmSky.new()
	_bay.add_child(_dome)
	_dome.mount(o.w,_quality,o.home,FilmSky.charts(o.room.dome))
	_craft=Rig.new()
	_bay.add_child(_craft)
	_craft.make(_quality)
	_station(o)
	_dome.isolate(_bay,MASK)


func _surface(o,u:float)->Dictionary:
	if _bay:_bay.hide()
	if not _ground:
		_ground=Ground.new()
		_stage.add_child(_ground)
		_ground.begin(o.w,o.home,_quality)
	_ground.show()
	_ground.sample(u)
	var field:Camera3D=o.w.camera
	var mask:=field.cull_mask
	if not mask:mask=o._prev_cull
	eye.cull_mask=(mask if mask else 1)&~(MASK|Dome.LAYER|(1<<13)|(1<<18)|(1<<19))
	eye.environment=field.environment if field.environment else o.w.lighting.env
	eye.near=.05
	eye.far=field.far
	shot="surface"
	return _ground.view(u)


func _tracking(aspect:float)->Dictionary:
	# Remote fixed optical head with a long zoom. Follow the joint
	# centroid during delivery, then the stern under acceleration.
	var origin:=Vector3(117.,42.,-36.)
	var point:=_craft._motion.position
	var height:=38.
	if scene=="dock":
		var gap:=Rig.Visit.gap(seconds)
		point.y-=10.+.42*gap
		height+=gap*.39
	elif scene=="departure":
		var thrust:=smoothstep(Rig.LIGHT,Rig.LIGHT+2.,seconds)
		point.z+=19.*thrust
		height+=13.*thrust
	var radius:=height*maxf(1.,1.58/aspect)
	var angle:=rad_to_deg(2.*atan(radius/origin.distance_to(point)))
	shot="tracking"
	return {"pose":Transform3D(Basis.looking_at(point-origin),origin),
		"fov":angle,"near":.32,"far":1850.}


func _orbital(u:float)->Dictionary:
	if _ground:_ground.hide()
	if not _bay:_mount(_control)
	_bay.show()
	_dome.stage(Dome.ALTITUDE,Dome.RANGE+Dome.RATE*seconds)
	eye.environment=_dome.environment
	eye.cull_mask=MASK
	var frame:=get_viewport().get_visible_rect().size
	var aspect:=clampf(frame.x/maxf(1.,frame.y),.75,4.)
	var departure:=u if scene=="departure" else 0.
	var docking:=u if scene=="dock" else -1.
	var install:=1.
	var key:=scene
	var progress:=u
	_index=_sections
	if scene=="build":
		# Live follows the new section. Replay reconstructs the earned
		# sequence, then lets the completed silhouette fill the lens.
		var limit:=9. if replay else 5.
		var beat:=seconds/limit*(_sections if replay else 1)
		if replay and _building<0.:_index=clampi(floori(beat)+1,1,_sections)
		progress=clampf(beat-(_index-1 if replay else 0),0.,1.)
		install=smoothstep(.062,.883 if replay else .662,progress)
		if _building>=0.:
			install=_building
			progress=clampf(seconds/limit,0.,1.)
		if seconds>=limit:
			key="wide"
			progress=(seconds-limit)/(duration()-limit)
	_craft.sample(_index,0 if scene=="build" else _fills,seconds,departure,docking,install)
	if not _extras and (_craft.visitor or _craft._burn):
		# Lazy plume and coupler lights also need their visibility layer.
		_dome.isolate(_craft,MASK)
		_extras=true
	var lens:Dictionary
	if view=="mission" and (scene!="departure" or seconds<27.35):
		lens=_tracking(aspect)
	else:
		lens=_craft.shot(key,progress,aspect)
		shot=_craft.cut
	eye.near=lens.near
	eye.far=lens.far
	lens.pose=_craft.global_transform*lens.pose
	return lens


func sample(time:float)->void:
	if not _stage or not is_finite(time):return
	var old:=shot
	var jump:=time<seconds or time-seconds>.5
	seconds=clampf(time,0.,duration())
	var u:=seconds/duration()
	var lens:=_surface(_control,u) if view=="surface" else _orbital(u)
	eye.global_transform=lens.pose
	eye.fov=lens.fov
	if old!=shot or jump:eye.reset_physics_interpolation()


func _reading()->String:
	match scene:
		"build":return "Section    %02d / 05"%_index
		"dock":
			var gap:=Rig.Visit.gap(seconds)
			if gap>.01:return "Separation    %.1f m"%gap
			var flow:=Rig.Visit.received(seconds)
			return "Transfer    %d%%"%roundi(50.*(flow.x+flow.y))
	return "Travel    %.1f m"%Rig.travel(seconds/duration())


func draw(h)->void:
	if not _stage:return
	if not replay:HUD.captions(h)
	var keys=_control.w.controls
	var bar:float=h.span.y-83.
	if not h.minimal or seconds<4.:
		var next:String="Mission control" if view=="station" else "Lunar settlement" if scene=="departure" and view=="mission" else "Cairn"
		HUD._plate(h,32.,bar,434.,keys.hint("camera")+"    View   /   "+next,HUD.LABEL,21)
		HUD._plate(h,h.span.x-343.,bar,311.,keys.hint("use")+("    End replay" if replay else "    Skip departure"),HUD.NEEDLE,21,.5)
	if view!="mission":return
	var size:Vector2=h.span
	var edge:=Vector2(40.,104.)
	var title:="ARCHIVE" if replay else "DOWNLINK"
	HUD._plate(h,32.,27.,369.,"HALCYON    /    "+title,HUD.LABEL,21)
	HUD._plate(h,size.x-340.,27.,308.,_reading(),HUD.NEEDLE,21,.5)
	# Short registration ticks leave the field centre and the player's
	# own lower control strip entirely clear.
	for axis:Vector2 in [Vector2.ONE,Vector2(-1,1),-Vector2.ONE,Vector2(1,-1)]:
		var p:=size*.5-axis*(size*.5-edge)
		h.draw_line(p,p+Vector2(axis.x*36.,0.),HUD.LABEL,2.)
		h.draw_line(p,p+Vector2(0.,axis.y*36.),HUD.LABEL,2.)
	var width:=minf(820.,size.x-260.)
	var center:=size.x*.5
	var y:=size.y-144.
	var left:=center-width*.5
	h._plaque(Rect2(left-16.,y-19.,width+32.,38.))
	h.draw_rect(Rect2(left,y-2.,width,4.),HUD.TRACK)
	var x:=left+width*seconds/duration()
	h.draw_rect(Rect2(left,y-2.,x-left,4.),HUD.NEEDLE)
	var marks:=[Rig.PUSH,Rig.LIGHT,27.35]
	if scene=="dock":marks=[Rig.Visit.CONTACT,8.5,12.31,Rig.Visit.RELEASE]
	elif scene=="build":
		marks=[]
		if replay:
			for i in _sections:marks.append(9.*(i+1)/_sections)
		else:marks.append(5.)
	for t:float in marks:
		h.draw_rect(Rect2(left+width*t/duration()-1.,y-6.,2.,12.),HUD.LABEL)
	h.draw_rect(Rect2(x-2.,y-10.,4.,20.),HUD.LABEL)


func finish()->void:
	if not _stage:return
	_stage.hide()
	if eye.current:
		var back:=_previous
		if not is_instance_valid(back) or not back.is_inside_tree():
			back=_control.room.eye
			if not is_instance_valid(back) or not back.is_inside_tree():back=_control.w.camera
		if is_instance_valid(back) and back.is_inside_tree():
			back.make_current()
			back.reset_physics_interpolation()
		else:eye.clear_current(false)
	eye.environment=null
	_stage.free()
	_stage=null
	_previous=null
	eye=null
	_dome=null
	_craft=null
	_bay=null
	_ground=null
	_control=null
	_extras=false
	shot=""
	seconds=0.
