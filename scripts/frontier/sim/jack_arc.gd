extends RefCounted
## Reversible jack cycle. The survey, live body and archive reader share
## one path with fixed X/Z. A pilot can stop or reverse at any point.
const LIFT:=.47
const TAKE_UP:=.06
const SECONDS:=3.8
const RAISE:=.22
const TIP_UP:=.70
const MIN_LANDING_UP:=.82
var start:=Transform3D.IDENTITY
var landing:=Transform3D.IDENTITY
var phase:=0.
var axle:=0
var held:=false
var returning:=false
var obstacle:=""
var active:bool:
	get:return axle!=0

static func pose(a:Transform3D,b:Transform3D,t:float,pivot:=true)->Transform3D:
	var turn:=smoothstep(RAISE,1.,t)
	var now:=a.interpolate_with(b,turn)
	now.origin=a.origin
	var raised:=a.origin.y+(TAKE_UP if pivot else LIFT)*smoothstep(0.,RAISE,t)
	# A ledge pivot keeps the low side loaded. Take up the banked
	# springs, roll through the diagonal pair and seat the lower axle
	# only when it is almost square to the ground. An inverted cabin
	# on a clear deck needs the full stroke to clear its roof instead.
	var lower:=.4*smoothstep(0.,.5,turn)+.6*smoothstep(.8,1.,turn) if pivot else maxf(0.,2.*turn-1.)
	now.origin.y=lerpf(raised,b.origin.y,lower)
	return now

func begin(origin:Transform3D,plan:Dictionary)->void:
	start=origin
	landing=plan.pose
	phase=0.
	axle=plan.axle
	held=false
	returning=false
	obstacle=""

func snapshot()->Dictionary:
	return {"start":start,"landing":landing,"phase":phase,"axle":axle,"held":held,"returning":returning}

func restore(data:Dictionary)->void:
	for key in snapshot():set(key,data[key])
	obstacle=""

static func valid(data:Dictionary,actual:Transform3D)->bool:
	for key in ["start","landing"]:
		if not data.get(key) is Transform3D or not data[key].is_finite():return false
		var basis:Basis=data[key].basis
		if absf(basis.determinant()-1.)>.002 or not basis.is_equal_approx(basis.orthonormalized()):return false
	if not data.get("phase") is float or not is_finite(data.phase) or data.phase<0. or data.phase>1.:return false
	if not data.get("axle") is int or data.axle not in [-1,1]:return false
	if not data.get("held") is bool or not data.get("returning") is bool:return false
	if data.start.basis.y.y>=TIP_UP or data.landing.basis.y.y<MIN_LANDING_UP:return false
	var shift:Vector3=data.landing.origin-data.start.origin
	if absf(shift.x)>.002 or absf(shift.z)>.002 or shift.y< -3.6 or shift.y>LIFT+.002:return false
	var expected:=pose(data.start,data.landing,data.phase)
	return expected.origin.distance_to(actual.origin)<.005 and expected.basis.is_equal_approx(actual.basis)
