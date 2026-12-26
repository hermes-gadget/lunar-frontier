class_name PowerLead
extends MeshInstance3D
## A continuous electrical/data umbilical, shaped to the installation sockets
## and the one-metre relief grid. Only the near ends need a strain-relief boot.
const Region := preload("res://scripts/world/region.gd")
const RADIUS := .047
const ORANGE := Color("e06123")
const RIB := Color("262d34")
const BRASS := Color("eeb275")
const BAND := Color("e5eceb")
const PAD := Color("667078")
const PIN := Color("228bb8")
const NECK := [
	[-.074,.079,PAD],[.008,.079,PAD],[.009,.089,RIB],[.03,.089,RIB],
	[.031,.086,BRASS],[.049,.086,BRASS],[.050,.083,RIB],[.057,.083,RIB],
	[.058,.076,BAND],[.104,.076,BAND],[.105,.079,RIB],[.12,.079,RIB],
	[.121,.07,ORANGE],[.159,.07,ORANGE],[.16,.063,RIB],[.175,.063,RIB],
	[.18,.055,RIB],[.19,.055,RIB],[.195,.061,PAD],[.2,.061,PAD],[.20,.053,RIB],
	[.212,.053,RIB],[.217,.059,PAD],[.222,.059,PAD],[.223,.052,RIB],[.232,.052,RIB],
	[.237,.057,PAD],[.242,.057,PAD],[.243,RADIUS,RIB],[.27,RADIUS,RIB]]
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var tangent := Vector3.RIGHT
var count := 12
var cable_length := 0.
var glow: StandardMaterial3D
var contact_a: Vector3
var contact_b: Vector3
var buried:=PackedInt32Array()
var ground_run:=PackedVector3Array()


static func terminal(machine: Node3D, kind: String, toward: Vector3, trunk:=false) -> Transform3D:
	var point: Vector3
	var up := machine.global_basis.y
	var nose := -machine.global_basis.z
	if trunk and kind=="pylon":
		var right:=machine.to_local(toward).x>=0.
		var tip:Vector3=machine.socket("FeederRight" if right else "FeederLeft")
		return Transform3D(Basis.looking_at(machine.global_basis.x*(1. if right else -1.),up),tip)
	match kind:
		"hearth":
			var side := machine.to_local(toward).x>=0.
			point=machine.find_child("HabServiceStarboard" if side else "HabServicePort",true,false).global_position
			nose=machine.global_basis.x*(1. if side else -1.)
		"crew_wing","workshop":
			var side := machine.to_local(toward).x>=0.
			point=machine.at("ServiceR" if side else "ServiceL")
			nose=machine.global_basis.x*(1. if side else -1.)
		_:
			point=machine.socket("PowerPort")
			if kind in ["digger","press","smelter","assembler","dispatch"]: nose=-nose
			if kind=="junction": nose=machine.global_basis.x
	return Transform3D(Basis.looking_at(nose,up),point)


func make(a: Transform3D, b: Transform3D, region: Region, detail := 2, vehicle:Node3D=null, traffic=null) -> void:
	name="DC trunk"
	var from := a.origin
	var to := b.origin
	count=[8,10,12,16][clampi(detail,0,3)]
	contact_a=from
	contact_b=to
	# Keep vertices near a local origin for stable normals on the far ridge.
	position=from
	tangent=a.basis.x
	var tail := _loop_down(to,-b.basis.z,from,region)
	var head := _service_loop(a,vehicle,tail[-1],region) if vehicle else _loop_down(from,-a.basis.z,to,region)
	var start: Vector3 = head[-1]
	var finish: Vector3 = tail[-1]
	var flat := finish-start
	flat.y=0.
	var length := flat.length()
	var side := flat.cross(Vector3.UP).normalized()
	var phase := fposmod(from.x*.47+from.z*.33,TAU)
	var points := PackedVector3Array(head)
	var n := maxi(3,ceili(length/.45))
	for i in range(1,n):
		var t := float(i)/n
		var slack := .12*sin(t*length*.88)+.06*sin(t*length*2.+phase)
		var p := start.lerp(finish,t)+side*slack*smoothstep(0.,.15,minf(t,1.-t))
		p.y=region.height(p.x,p.z)+RADIUS-.005
		points.append(p)
	if traffic:
		ground_run=points.slice(head.size()-1)
		for j in ground_run.size():
			var p:=ground_run[j]
			var depth:=cover(traffic,p)
			# The protected conduit enters the ground on each shoulder.
			# Keep both the bright sleeve and retaining rings below regolith.
			if depth>0.:
				var idx:=j+head.size()-1
				points[idx].y-=depth
				buried.append(j)
	tail.reverse()
	points.append_array(PackedVector3Array(tail))
	var front := -a.basis.z
	var rear := -b.basis.z
	for ring: Array in NECK: _ring(front*ring[0],front,ring[1],ring[2],true)
	var distance := 0.
	var k := 0
	for i in points.size():
		var p := points[i]
		var last := points[i-1] if i>0 else from+front*.27
		var next := points[i+1] if i<points.size()-1 else to+rear*.27
		var dir := last.direction_to(next)
		if dir.length_squared()<.1: dir = last.direction_to(p)
		if dir.length_squared()<.1: continue
		var d := last.distance_to(p)
		if i>head.size() and i<points.size()-tail.size() and d>.16 and int((distance+d)/3.2)>k:
			k+=1
			_ring(last.lerp(p,.11)-from,dir,.052,RIB)
			_ring(last.lerp(p,.21)-from,dir,.0515,RIB)
			_ring(last.lerp(p,.23)-from,dir,.052,BAND)
			_ring(last.lerp(p,.29)-from,dir,.052,BAND)
			_ring(last.lerp(p,.30)-from,dir,.052,RIB)
			_ring(last.lerp(p,.41)-from,dir,.052,RIB)
		distance+=d
		_ring(p-from,dir,RADIUS,ORANGE)
	for i in range(NECK.size()-1,-1,-1):
		var ring: Array = NECK[i]
		_ring(to-from+rear*ring[0],-rear,ring[1],ring[2],true)
	cable_length=distance+.54
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var armoured := ArrayMesh.new()
	armoured.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.metallic=.17
	material.roughness=.51
	armoured.surface_set_material(0,material)
	mesh=armoured
	vertices.clear()
	normals.clear()
	colors.clear()
	indices.clear()
	visibility_range_end=220.+length*.6
	visibility_range_end_margin=12.


static func cover(traffic,p:Vector3) -> float:
	if traffic.blocks.is_empty():return 0.
	var dot:=Vector2(p.x,p.z)
	if traffic.touch(dot,Vector2.RIGHT,Vector2(.24,.24)):return .26
	if traffic.touch(dot,Vector2.RIGHT,Vector2(.68,.68)):return .13
	return 0.


func requires_trench(traffic) -> bool:
	if traffic.blocks.is_empty():return false
	for p:Vector3 in ground_run:
		if cover(traffic,p)>0.:return true
	return false


func _service_loop(socket:Transform3D,truck:Node3D,finish:Vector3,field:Region) -> Array[Vector3]:
	var goal:=truck.to_local(finish)
	if goal.z>3.8:return _loop_down(socket.origin,-socket.basis.z,finish,field)
	# Pay the reel out behind the tow bar. Curl it around the outer edge
	# of the tyre instead of cutting across the bogie on a frontward run.
	var side:=1. if goal.x>=0. else -1.
	var first:=socket.origin-socket.basis.z*.28
	var loop:=truck.to_global(Vector3(2.62*side,.07,3.18))
	loop.y=field.height(loop.x,loop.z)+RADIUS-.005
	var exit:=loop.direction_to(finish)
	if goal.z<0. and absf(goal.x)<2.3:exit=-truck.global_basis.z
	if exit.dot(-truck.global_basis.z)<-.2:exit=truck.global_basis.x*side
	var control:=first-socket.basis.z*2.17
	var points:Array[Vector3]=[]
	for i in range(1,26):
		var p:=first.bezier_interpolate(control,loop-exit*1.31,loop,float(i)/25.)
		p.y=maxf(p.y,field.height(p.x,p.z)+RADIUS-.005)
		points.append(p)
	if goal.z<0. and absf(goal.x)<2.3:
		var around:=truck.to_global(Vector3(2.63*side,.06,-3.26))
		for i in range(1,26):
			var p:=loop.bezier_interpolate(loop+exit*2.3,around-around.direction_to(finish)*1.1,around,float(i)/25.)
			p.y=field.height(p.x,p.z)+RADIUS-.005
			points.append(p)
	return points


func _loop_down(start: Vector3, axis: Vector3, other: Vector3, field: Region) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var run := other-start
	run.y=0.
	var dir := run.normalized()
	if start.y-field.height(start.x,start.z)>5.:
		# The insulator takes all sideways strain. The cable drops clear
		# of the tower before curving into its armoured ground run.
		var below:=start+axis*1.53
		below.y=field.height(below.x,below.z)+RADIUS-.005
		var jog:=below+dir
		jog.y=field.height(jog.x,jog.z)+RADIUS-.005
		var top:=start+axis*.28
		var down:=below+Vector3.UP*1.02
		for i in range(1,23):
			result.append(top.bezier_interpolate(top+axis*1.63,down+Vector3.UP*2.54,down,float(i)/22.))
		for i in range(1,10):
			result.append(down.bezier_interpolate(below+Vector3.UP*.36,below+dir*.34,jog,float(i)/9.))
		return result
	# Ease into a quarter-turn boot before bending toward the opposite plug.
	var base := start+axis*.79
	base.y=field.height(base.x,base.z)+RADIUS-.005
	var exit := start+axis*.28
	var distance := minf(.7,run.length()*.19)
	var toward := dir
	if axis.dot(dir)<-.42:
		toward=axis.cross(Vector3.UP).normalized()
		if toward.dot(dir)<0.: toward = -toward
	var bend := base+toward*distance
	bend.y=field.height(bend.x,bend.z)+RADIUS-.005
	for i in range(1,15):
		var t := float(i)/14.
		var p := exit.bezier_interpolate(exit+axis*.57,base,bend,t)
		p.y=maxf(p.y,field.height(p.x,p.z)+RADIUS-.005)
		result.append(p)
	return result


func _ring(center: Vector3, axis: Vector3, radius: float, tint: Color, ferrule := false) -> void:
	var v := axis.cross(tangent).normalized()
	if v.length_squared()<.01: v=axis.cross(Vector3.UP).normalized()
	if v.length_squared()<.01: v=axis.cross(Vector3.LEFT).normalized()
	tangent=v.cross(axis).normalized()
	var first := vertices.size()
	for j in count:
		var angle := TAU*j/count
		var normal := tangent*cos(angle)+v*sin(angle)
		vertices.append(center+radius*normal)
		normals.append(normal)
		var color := tint
		if tint==ORANGE and not ferrule:
			if j in [0,1]: color=RIB
			if j==count/2: color=PIN
		colors.append(color)
		if first>0:
			var a := first-count+j
			var b := first-count+(j+1)%count
			indices.append_array(PackedInt32Array([a,a+count,b,b,a+count,b+count]))
