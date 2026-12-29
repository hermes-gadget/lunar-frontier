extends SceneTree
## Sample imported keys and the actual anatomy solvers. No world or profile.
const Rig:=preload("res://scripts/crew/crew_art.gd")
const Watch:=preload("res://scripts/frontier/play/specialists.gd")
const Rest:=preload("res://scripts/frontier/crew/rest.gd")
const Sleeves:=preload("res://scripts/frontier/crew/sleeves.gd")
const Portrait:=preload("res://scripts/frontier/crew/portrait.gd")
var checks:=0
var failures:=0

class Deck extends Node:
	var pieces:Dictionary={}
	func breathable(_point:Vector3)->bool:return true

class Stage extends Node:
	var hab:=Deck.new()
	var actor:=Node3D.new()
	var districts=null
	func _init()->void:
		add_child(hab)
		add_child(actor)

func _initialize()->void:
	call_deferred("_run")

func verify(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		if failures<8:push_error(label)
		failures+=1

func _wrist(person:Rig)->void:
	person.player.stop()
	person.set_activity(&"inspect")
	var rig:=person.skeleton
	var fore:=rig.find_bone(&"LeftForearm")
	var tip:=rig.find_bone(&"RightIndex3")
	var raised_lo:=INF
	var raised_hi:=0.
	var lo:=INF
	var hi:=0.
	for tick in 140:
		person.player.seek(float(tick)/30.,true)
		var arm:=rig.get_bone_global_pose(fore)*rig.get_bone_global_rest(fore).affine_inverse()
		var index:=rig.get_bone_global_pose(tip)
		var gap:=(index.origin+index.basis.y*.021).distance_to(arm*Rest.DIAL)
		lo=minf(lo,gap)
		hi=maxf(hi,gap)
		person._reader._process_modification_with_delta(1./30.)
		var after:=person._reader.contact(rig).length()
		raised_lo=minf(raised_lo,after)
		raised_hi=maxf(raised_hi,after)
		verify(absf(after-gap)<.003,"Preserve authored index contacts")
	print("Imported Inspect gap (mm) ",lo*1000.," to ",hi*1000.)
	print("Raised Inspect gap (mm) ",raised_lo*1000.," to ",raised_hi*1000.)
	verify(lo<.012 and hi<.038,"Inspect index / left dial")

func _bench(person:Rig,rest:Rest,station:String)->void:
	var sitting:=station=="crew_wing"
	rest.station=station
	person.player.stop()
	person.set_activity(&"seated" if sitting else &"operate")
	var rig:=person.skeleton
	var lo:=Vector2(INF,INF)
	var hi:=Vector2(-INF,-INF)
	var desk:Vector2=Rest.SURFACES[station]
	var span:=0.
	for k in 41:
		var elapsed:=k*.093
		person.player.seek(fposmod(elapsed,person.player.current_animation_length),true)
		rest.sample(person,{"post":{},"timer":10.,"seat":1.,"elapsed":elapsed},Vector3.INF,null)
		rest._bench(rig)
		for i in 2:
			var pad:=rest.lowest_pad(rig,i)*person._model.scale
			var gap:=pad.y-desk.x
			lo[i]=minf(lo[i],gap)
			hi[i]=maxf(hi[i],gap)
			span=maxf(span,absf(pad.z+desk.y))
			var arm:int=rest._limbs[i][0]
			var hand:int=rest._limbs[i][2]
			var distance:=rig.get_bone_global_pose(arm).origin.distance_to(rig.get_bone_global_pose(hand).origin)
			verify(distance>.12 and distance<.577,"Arm reach %s %s"%[station,distance])
		for id in rig.get_bone_count():
			var pose:=rig.get_bone_pose(id)
			verify(pose.is_finite() and absf(pose.basis.determinant()-1.)<.001,"Rigid posed joint "+rig.get_bone_name(id))
	print(person.specialist," ",station," pads (mm) ",lo*1000.," .. ",hi*1000.," lateral sweep ",span*1000.)
	verify(lo.x>-.002 and lo.y>-.002 and lo.x<.006 and lo.y<.006,"Intermittent pad contact "+station)
	verify(hi.x<.04 and hi.y<.04 and hi.x>.012 and hi.y>.012,"Press and release "+station)
	verify(span<.024,"On target "+station)

func _steps(watch:Watch)->void:
	var person:Rig=watch.models[0]
	var p:={"pos":Vector3.ZERO,"yaw":0.,"post":{},"seat":0.,"elapsed":0.,"timer":0.}
	watch._present(0,p,"idle",0.)
	for velocity:Vector3 in [Vector3.FORWARD*1.08,Vector3.LEFT*.35,Vector3.ZERO,Vector3.UP]:
		p.pos+=velocity*.1
		watch._present(0,p,"walk",.1)
		var expected:=Vector2(velocity.x,velocity.z).length()
		verify(person.position.is_equal_approx(p.pos),"Visual only")
		verify(person.activity==(&"idle" if expected==0. else &"walk"),"Stopped deck and lift")
		if expected>0.:
			verify(absf(person.player.speed_scale*Rig.WALK_MPS-expected)<.0001,"Drive by distance")
			verify((-person.basis.z).dot(velocity.normalized())>.86,"Face actual sidestep")

func _run()->void:
	var stage:=Stage.new()
	root.add_child(stage)
	var watch:=Watch.new()
	stage.add_child(watch)
	watch.w=stage
	for i in 3:
		watch._spawn(i)
		var person:Rig=watch.models[i]
		person.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		person.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		var rest:Rest=watch._rest[i]
		_wrist(person)
		for station in [["workbench","lab","workshop"],["lab"],["observatory","lab","workshop"]][i]:
			_bench(person,rest,station)
		_bench(person,rest,"crew_wing")
	_steps(watch)
	stage.free()
	print("Character checks ",checks," failures ",failures)
	quit(1 if failures else 0)
