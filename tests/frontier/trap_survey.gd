extends "res://tests/frontier/render_survey.gd"
## Opt-in benchmark. LF_TRIAL=tests/frontier/trap_survey.gd --route=surface
## Query the real campaign Sun, leaving the live simulation clock alone.
const TrapLight=preload("res://scripts/world/lighting.gd")

func _validate_floor(x:int,z:int,radius:int) -> void:
	var p:=_ground(x,z)
	var stack:Array[float]=w.geo.bed.column(x,z)
	verify(stack.size()==1 and absf(p.y-.08-w.geo.bed.base(x,z))<.01,"Unmodified, open floor %s"%p)
	var water:=INF
	var nearest:=""
	for d:Dictionary in w.geo.deposits:
		if d.item in ["frost","ice"]:
			var gap:=Vector2(x,z).distance_to(Vector2(d.pos.x,d.pos.z))
			if gap<water:
				water=gap
				nearest=d.id
	var rays:Array[Vector3]=[p,p+Vector3.UP*1.67]
	for i in 8:
		var q:=Vector2(x,z)+Vector2.RIGHT.rotated(TAU*i/8.)*radius
		rays.append(_ground(q.x,q.y))
	var lit:=0
	for i in 360:
		var sun:=TrapLight.solar_direction(i/360.)
		for pt:Vector3 in rays:
			if w.geo.sun_visible(pt,sun):lit+=1
	print("TRAP ",p," radius ",radius," visible ",lit," / 3600 nearest ",nearest," at ",water," m")
	verify(lit==0,"Campaign shadows at floor, centre eye and perimeter %s"%p)

func _surface() -> void:
	w.visor.hide()
	_validate_floor(4672,3432,8)
	_validate_floor(4634,2808,24)
	_validate_floor(-744,-408,4)
	await _place(_ground(4675,3435),_ground(4672,3432))
	await _take("bowl")
	w.pilot.lamp=true
	await wait(20)
	verify(w.lamp.visible,"EVA lamp reaches the shadowed floor")
	await _take("bowl-lit")
	w.pilot.lamp=false
	await _place(_ground(4642,2815),_ground(4634,2808)+Vector3.UP*1.2)
	await _take("basin")
	w.pilot.lamp=true
	await _place(_ground(4637,2810),_ground(4634,2808))
	await _take("basin-lit")
