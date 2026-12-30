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

# Compare the production mesh to the original, unshifted respirator rim.
# Measuring a cheek while reshaping it can pick vertices inside the face.
func _skin_arrays(face:MeshInstance3D)->Array:
	for j in face.mesh.get_surface_count():
		var mat:=face.mesh.surface_get_material(j) as StandardMaterial3D
		if mat!=null and (mat.resource_name=="LF_Suit_Complexion" or (mat.albedo_texture!=null and mat.albedo_texture.resource_path.ends_with("/unmasked.png"))):
			return face.mesh.surface_get_arrays(j)
	return []

func _lash(face:MeshInstance3D)->Array:
	for j in face.mesh.get_surface_count():
		var mat:=face.mesh.surface_get_material(j) as StandardMaterial3D
		if mat!=null and mat.resource_name=="LF_Suit_Lash":
			return face.mesh.surface_get_arrays(j)
	return []

func _blink_rim(original:MeshInstance3D,portrait:MeshInstance3D)->void:
	# Sam's thin lash cord crosses the upper lid's skinning cutoff. A static
	# point connected to a moving lid forms a visible spike at peak blink.
	var raw:=_lash(original)
	var fitted:=_lash(portrait)
	verify(not raw.is_empty() and not fitted.is_empty(),"Sam has upper lash geometry")
	if raw.is_empty() or fitted.is_empty():return
	var old:PackedFloat32Array=raw[Mesh.ARRAY_WEIGHTS]
	var weights:PackedFloat32Array=fitted[Mesh.ARRAY_WEIGHTS]
	var triangles:PackedInt32Array=raw[Mesh.ARRAY_INDEX]
	verify(weights.size()==old.size() and triangles==fitted[Mesh.ARRAY_INDEX],"Preserve Sam's lash topology")
	if weights.size()!=old.size():return
	var moving:Dictionary[int,bool]={}
	for t in range(0,triangles.size(),3):
		var animate:=false
		for j in 3:
			if old[4*triangles[t+j]+1]>0.:animate=true
		if animate:
			for j in 3:moving[triangles[t+j]]=true
	var pinned:=0
	var detached:=0
	var stationary:=0
	var transferred:=0
	for i in range(0,weights.size(),4):
		var point:=i>>2
		if not moving.has(point):
			if weights[i+1]>0.:detached+=1
			else:stationary+=1
		elif weights[i+1]<=0.:
			pinned+=1
		elif old[i+1]<=0.:
			transferred+=1
	verify(not moving.is_empty() and pinned==0,"Every upper lash triangle follows the blinking lid")
	verify(detached==0,"The stationary edge of Sam's lash stays anchored")
	print("Sam lash points   ",moving.size()," moving   ",stationary," fixed   ",transferred," rebound   ",pinned," pinned in moving triangles")

func _portrait(person:Rig,source:Node)->void:
	var name_in_rig:="Face"+str(Rig.PROFILES[person.specialist][0])
	if person.specialist==&"sam":
		_blink_rim(source.find_child(name_in_rig,true,false),person.skeleton.get_node(name_in_rig))
	var before:=_skin_arrays(source.find_child(name_in_rig,true,false))
	var after:=_skin_arrays(person.skeleton.get_node(name_in_rig))
	verify(not before.is_empty() and not after.is_empty(),name_in_rig+" complexion present")
	if before.is_empty() or after.is_empty():return
	var bind:PackedVector3Array=before[Mesh.ARRAY_VERTEX]
	var fitted:PackedVector3Array=after[Mesh.ARRAY_VERTEX]
	var bones:PackedInt32Array=after[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=after[Mesh.ARRAY_WEIGHTS]
	verify(fitted.size()>bind.size(),name_in_rig+" lower face present")
	verify(bones.slice(0,bind.size()*4)==before[Mesh.ARRAY_BONES],name_in_rig+" imported joint identities")
	var prior:PackedFloat32Array=before[Mesh.ARRAY_WEIGHTS]
	var error:=0.
	for i in prior.size():error=maxf(error,absf(weights[i]-prior[i]))
	verify(error<.00005,name_in_rig+" upper face and lid skin weights")
	var rim:={}
	for i in bind.size():
		var x:=roundi(bind[i].x*100000.)
		if not rim.has(x) or bind[i].y<bind[rim[x]].y:rim[x]=i
	var columns:=rim.keys()
	columns.sort()
	verify(columns.size()>=128,name_in_rig+" cheek resolution")
	var edges:={}
	for j in range(1,columns.size()):
		var p:int=rim[columns[j-1]]
		var q:int=rim[columns[j]]
		edges[Vector2i(mini(p,q),maxi(p,q))]=Vector3i.ZERO
	var triangles:PackedInt32Array=after[Mesh.ARRAY_INDEX]
	for j in range(0,triangles.size(),3):
		for k in 3:
			var p:=triangles[j+k]
			var q:=triangles[j+(k+1)%3]
			var key:=Vector2i(mini(p,q),maxi(p,q))
			if not edges.has(key):continue
			var old:=triangles[j+(k+2)%3]<bind.size()
			edges[key]+=Vector3i(1 if old else 0,0 if old else 1,1 if p<q else -1)
	var open:=0
	for incidence in edges.values():
		if incidence!=Vector3i(1,1,0):open+=1
	verify(open==0,"%s needs one upper and one opposite lower face on each cheek edge (%d faulty)"%[name_in_rig,open])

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
		var raw:=index.origin+index.basis.y*.021-arm*Rig.ReaderPose.EVA
		var gap:=raw.length()
		lo=minf(lo,gap)
		hi=maxf(hi,gap)
		person._reader._process_modification_with_delta(1./30.)
		var after:=person._reader.contact(rig).length()
		raised_lo=minf(raised_lo,after)
		raised_hi=maxf(raised_hi,after)
		var raised:=rig.get_bone_global_pose(fore)*rig.get_bone_global_rest(fore).affine_inverse()
		var normal:=(raised.basis*(Rig.ReaderPose.EVA-Rig.ReaderPose.DECK)).normalized()
		var offset:=raw-person._reader.contact(rig)
		verify(offset.slide(normal).length()<.0003,"Keep the fingertip over the control")
		if gap>=.020:
			verify(offset.length()<.0003,"Preserve full release")
		if tick in [21,49,76,104,132]:
			var depth:=.00612 if person.inside else .00426
			verify(absf(offset.dot(normal)-depth)<.0005,"Reach the glass at key %d"%tick)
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
	var preview:=Rig.new()
	preview.set_activity(&"inspect")
	preview.set_inside(true)
	verify(preview._reader==null,"An unmounted silhouette owns no loose reader modifier")
	preview.free()
	var stage:=Stage.new()
	root.add_child(stage)
	var watch:=Watch.new()
	stage.add_child(watch)
	watch.w=stage
	var original:Node=load(Rig.ASSET).instantiate()
	for i in 3:
		watch._spawn(i)
		var person:Rig=watch.models[i]
		verify(person._reader.get_parent()==person.skeleton,"Reader belongs to the mounted skeleton")
		person.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		person.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		var rest:Rest=watch._rest[i]
		_portrait(person,original)
		person.set_inside(false)
		_wrist(person)
		person.set_inside(true)
		_wrist(person)
		for station in [["workbench","lab","workshop"],["lab"],["observatory","lab","workshop"]][i]:
			_bench(person,rest,station)
		_bench(person,rest,"crew_wing")
	original.free()
	_steps(watch)
	stage.free()
	print("Character checks ",checks," failures ",failures)
	quit(1 if failures else 0)
