extends ColorRect
## Optional destination studies. Loaded only after choosing a simulator
## lens. Ray geometry lives in planet radii and never joins the physics world.
const Transit:=preload("res://scripts/world/earth_transit.gd")
const TITLES:=["","Earth orbit","Mars orbit","Red Frontier  /  Sunset","Eclipse  /  Moon"]
const SHADER:=preload("res://shaders/photo_study.gdshader")
const HOME:=preload("res://assets/terrain/home.png")
const EJECTA:=preload("res://assets/terrain/ejecta.png")
const FINES:=preload("res://assets/terrain/fines.png")
var body:=0
var lens:=45.
var ev:=0.
var dust:=1.
var bearing:=0.
var elevation:=0.
var _altitude:=4.45
var _lat:=0.
var _lon:=0.
var _shader:=ShaderMaterial.new()
var framing:=Vector2.ZERO
var clear_sun:=1.


func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shader.shader=SHADER
	_shader.set_shader_parameter("home",HOME)
	_shader.set_shader_parameter("ejecta",EJECTA)
	_shader.set_shader_parameter("fines",FINES)
	material=_shader


func reset(which:int)->void:
	body=which
	lens=48. if body==3 else 45.
	ev=0.
	dust=1.
	_altitude=4.45
	_lat=deg_to_rad(3. if body==3 else 12.)
	_lon=deg_to_rad([0.,22.,-89.,0.,0.][body])
	elevation=4. if body==3 else 16.
	bearing=-6. if body==3 else rad_to_deg(_lon)-59.
	if body==4:
		lens=350.
		framing=Vector2.ZERO
		elevation=.16
		bearing=83.
	_shader.set_shader_parameter("body",body)
	apply()


func apply()->void:
	if body==4:
		var offset:=Transit.offset(bearing,elevation)
		clear_sun=Transit.uncovered(offset.length())
		_shader.set_shader_parameter("transit",Vector4(offset.x,offset.y,Transit.EARTH,Transit.SUN))
		_shader.set_shader_parameter("pointing",framing)
		_shader.set_shader_parameter("uncovered",clear_sun)
	var rise:=deg_to_rad(elevation)
	var angle:=deg_to_rad(bearing)
	var light:=Vector3(sin(angle)*cos(rise),sin(rise),cos(angle)*cos(rise))
	if body==3:light.z=-light.z
	var pose:=Basis(Vector3.UP,_lon)*Basis(Vector3.RIGHT,_lat if body==3 else -_lat)
	if body!=3:pose*=Basis(Vector3.BACK,deg_to_rad(-13.))
	_shader.set_shader_parameter("orbit",pose)
	_shader.set_shader_parameter("sun",light)
	_shader.set_shader_parameter("altitude",_altitude)
	_shader.set_shader_parameter("focal",10.125/lens)
	_shader.set_shader_parameter("gain",pow(2.,ev)*(.65 if body==3 else .96))
	_shader.set_shader_parameter("dust",dust)


func turn(delta:Vector2)->void:
	if delta.is_zero_approx():return
	if body==4:
		framing=(framing+delta*Vector2(1.,-1.)*.52).limit_length(.048)
		apply()
		return
	_lon=wrapf(_lon-delta.x,-PI,PI)
	_lat=clampf(_lat+(-delta.y if body==3 else delta.y),-1.48,1.48)
	apply()


func move(walk:Vector2,lift:float,step:float)->void:
	if walk.is_zero_approx() and is_zero_approx(lift):return
	if body==4:
		framing=(framing+walk*Vector2(1.,-1.)*step*.021).limit_length(.048)
		bearing=clampf(bearing+lift*step*65.,-200.,200.)
		apply()
		return
	_lon=wrapf(_lon+walk.x*step,-PI,PI)
	if body==3:_lat=clampf(_lat-walk.y*step,-1.48,1.48)
	else:_altitude=clampf(_altitude*exp(walk.y*step),.028,14.)
	bearing=wrapf(bearing+lift*step*48.,-180.,180.)
	apply()


func adjust(index:int,step:int)->void:
	if body==4:
		match index:
			0:lens=clampf(lens+step*10.,80.,900.)
			1:ev=clampf(ev+step*.25,-3.,3.)
			2:elevation=clampf(elevation+step*.02,-1.4,1.4)
			3:bearing=clampf(bearing+step,-200.,200.)
		apply()
		return
	match index:
		0:lens=clampf(lens+step*(1. if lens<70. else 5.),10.,180.)
		1:ev=clampf(ev+step*.25,-3.,3.)
		2:elevation=clampf(elevation+step*(.5 if body==3 else 3.),-10. if body==3 else -85.,85.)
		3:
			if body==3:dust=clampf(dust+step*.1,.1,2.5)
			else:bearing=wrapf(bearing+step*4.,-180.,180.)
	apply()
