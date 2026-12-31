extends SceneTree
## Staged contact and cue regressions, independent of station simulation.
const People := preload("res://scripts/frontier/orbit/wheel_people.gd")
const Frame := preload("res://scripts/frontier/orbit/wheel_frame.gd")
const Rest := preload("res://scripts/frontier/crew/rest.gd")
const Nod := preload("res://scripts/frontier/crew/acknowledge.gd")
const Livery := preload("res://scripts/frontier/crew/livery.gd")
var failures := 0
var checks := 0


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(title)


func _init() -> void:
	for variant in 3:_greeting(variant)
	var shift := People.new()
	for sector in 4:
		_desk(shift,sector)
		_walk(shift,sector)
	shift.free()
	var size: Vector2 = Livery.CAIRN.get_size()
	check(size.x*968. == size.y*1152.,"Two patches per badge")
	print("Watch animation   /   %d checks   %d failures"%[checks,failures])
	quit(int(failures > 0))


func _greeting(variant: int) -> void:
	var nod := Nod.new()
	nod.variant = variant
	check(Nod.in_front(Vector3(.6,1.63,-2.)),"Nearby visitor")
	check(not Nod.in_front(Vector3(0,1.67,1.)),"Behind resident")
	check(not Nod.in_front(Vector3(3.,1.67,-1.)),"Across the corridor")
	var low := 0.
	for i in 450:
		var angle := nod.offset(.02,true,true)
		low = minf(low,angle)
		if i%80 == 0:check(angle == 0.,"No looping response")
	check(low < -.11 and low > -.16,"Short dip")
	for _i in 180:nod.offset(.02,false,true)
	low = 0.
	for _i in 57:low = minf(low,nod.offset(.02,true,true))
	check(low < -.11,"Second visit")
	check(nod.offset(.02,true,false) == 0.,"Resume work")
	nod.free()


func _desk(shift: People, sector: int) -> void:
	var post := shift._post(sector*3,5.,true)
	var desk := Frame.pose(sector*24+6)
	var contact: Vector2 = Rest.SURFACES.workbench
	var pad: Vector3 = desk.affine_inverse()*post.pose*Vector3(0,contact.x,-contact.y)
	check(absf(pad.z+2.418) < .00001,"Operator centred on the first row")
	check(absf(pad.y-.927) < .00001,"Lowest pad at the key plane")
	check(shift._post(sector*3,5.,false).mode == &"idle","Idle when the drive is off")


func _walk(shift: People, sector: int) -> void:
	var first := sector*24+14
	for t: float in [13.,31.]:
		var pose: Transform3D = shift._walker(first,t).pose
		check((-pose.basis.z).dot(Vector3.BACK) > .99,"Rest facing aisle")
	for t: float in [2.,4.,6.,8.,20.,22.,24.,26.]:
		var here: Transform3D = shift._walker(first,t).pose
		var later: Transform3D = shift._walker(first,t+.02).pose
		var step := later.origin-here.origin
		check(absf(step.length()/.02-1.139) < .002,"Foot speed matches the clip")
		check(step.normalized().dot(-here.basis.z) > .998,"Moving forward")
