extends RefCounted
## Three local calibration fields, azimuth clockwise from north, elevation
## above level. The scene and the recorder use the same pointing transform.
const FIELDS := [
	["Eastern rise",60,28,20],
	["High south",180,74,36],
	["Western arc",300,43,28],
]
# Even the longest move (half a turn at .12 rad/s) leaves settling time.
const SETTLE := 28

static func fresh() -> Dictionary:
	return {"field":-1,"settle":0,"exposure":[0,0,0]}

static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.size()!=3:return false
	if not s.get("field") is int or s.field< -1 or s.field>=FIELDS.size():return false
	if not s.get("settle") is int or s.settle<0 or s.settle>SETTLE:return false
	if not s.get("exposure") is Array or s.exposure.size()!=FIELDS.size():return false
	for i in FIELDS.size():
		var n:Variant=s.exposure[i]
		if not n is int or n<0 or n>FIELDS[i][3]:return false
		if s.field==i and n==FIELDS[i][3]:return false
	return s.field>=0 or s.settle==0

static func solved(s: Dictionary) -> bool:
	if not s:return false
	for i in FIELDS.size():
		if s.exposure[i]!=FIELDS[i][3]:return false
	return true

static func aim(i: int) -> Vector2:
	return Vector2(deg_to_rad(180.-FIELDS[i][1]),deg_to_rad(90.-FIELDS[i][2]))

static func result(i: int, baseline: Vector3) -> String:
	var angles:=aim(i)
	var sight:=Basis(Vector3.UP,angles.x)*Basis(Vector3.RIGHT,angles.y)*Vector3.UP
	var width:=baseline.cross(sight).length()
	var path:=absf(baseline.dot(sight))
	return "Projected span   %.1f m\nPath difference   %.1f m\n\nThe wider the span across the line of sight, the finer the detail this baseline can separate."%[width,path]

static func advance(s: Dictionary, seconds: int, live: bool) -> bool:
	var i:int=s.field
	if i<0:return false
	if not live:
		s.settle=SETTLE
		return false
	var moving:=mini(s.settle,seconds)
	s.settle-=moving
	var goal:int=FIELDS[i][3]
	s.exposure[i]=mini(goal,s.exposure[i]+seconds-moving)
	if s.exposure[i]<goal:return false
	s.field=-1
	return true
