extends RefCounted
## The marks on a recovered pack and on a relief case match their chart symbols.
## No colliders above the lid. The lower supply case remains a 28 cm step.
const Fittings:=preload("res://scripts/frontier/industry/fittings.gd")
static var _parts:=Fittings.new()

static func decorate(body:Node3D,cache:Dictionary)->void:
	var relief:bool=cache.get("rescue_cache",false)
	if not relief and not cache.get("rescue",false):return
	var trim:=Node3D.new()
	trim.name="Relief" if relief else "Recovery"
	var top:=.28 if relief else .53
	var tape:="water" if relief else "amber"
	# Double stitched corner straps, two catches and edge reflectors.
	for s in [-1.,1.]:
		var offset:=float(s)*.285
		_parts.put("box","rubber",Vector3(offset,top*.5,0),Vector3(.067,top+.013,.6))
		_parts.put("box",tape,Vector3(offset,top*.5,0),Vector3(.056,top+.018,.605))
		for face in [-1.,1.]:
			var pad:=Vector3(offset,top*.64,.306*face)
			_parts.put("box","alloy",pad,Vector3(.085,.103,.018))
			_parts.put("box","dark",pad+Vector3.BACK*.013*face,Vector3(.061,.075,.011))
			_parts.put("box","glow",pad+Vector3.BACK*.018*face,Vector3(.041,.026,.012))
	# A luminous cross or pack outline, readable from a standing EVA.
	_parts.put("box","rubber",Vector3.UP*(top+.01),Vector3(.449,.02,.439))
	_parts.put("box",tape,Vector3.UP*(top+.024),Vector3(.421,.012,.412))
	var p:=Vector3.UP*(top+.033)
	if relief:
		_parts.put("box","glow",p,Vector3(.282,.005,.097))
		_parts.put("box","glow",p+Vector3.UP*.001,Vector3(.097,.005,.282))
	else:
		_parts.put("box","dark",p,Vector3(.242,.005,.243))
		_parts.put("box","dark",p+Vector3.FORWARD*.128,Vector3(.122,.005,.071))
		_parts.put("box",tape,p+Vector3.FORWARD*.128+Vector3.UP*.002,Vector3(.067,.005,.028))
		_parts.put("box","glow",p+Vector3.BACK*.021+Vector3.UP*.003,Vector3(.161,.005,.036))
	_parts.flush(trim)
	for mesh in trim.get_children():
		mesh.visibility_range_end=125.
		mesh.visibility_range_end_margin=5.
	body.add_child(trim)
