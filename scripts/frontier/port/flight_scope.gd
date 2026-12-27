extends Node3D
## Instrument on the tracking gallery's real left-hand sight display.
## A pair of labels and level strips share the live flight sample. No
## additional camera or viewport is needed inside the cabin.
const Space:=preload("res://scripts/world/rendezvous.gd")
const FACE:=preload("res://assets/identity/apogee.ttf")
const MINT:=Color("84ecc8")
const IRIS:=Color("c8aeff")
const PAPER:=Color("fff4dc")
var _channel:Label3D
var _value:Label3D
var _oxygen:MeshInstance3D
var _hydrogen:MeshInstance3D

func _panel(at:Vector2,size:Vector2,tone:Color,depth:=0.)->MeshInstance3D:
	var body:=MeshInstance3D.new()
	var shape:=QuadMesh.new()
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=tone
	shape.material=ink
	shape.size=size
	body.mesh=shape
	body.position=Vector3(at.x,at.y,depth)
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	return body

func _label(y:float,size:int,tone:Color)->Label3D:
	var label:=Label3D.new()
	label.font=FACE
	label.pixel_size=.00155
	label.font_size=size
	label.outline_size=0
	label.modulate=tone
	label.position=Vector3(0.,y,.006)
	add_child(label)
	return label

func mount(gallery:Node3D)->void:
	# Same skewed mounting plate as art/launchpad/gallery_furnish.py.
	var up:=Vector3(0.,1.,.16).normalized()
	var face:=Basis(Vector3.LEFT,up,Vector3.LEFT.cross(up))
	global_transform=gallery.global_transform*Transform3D(face,Vector3(-1.241,1.799,3.911)+face.z*.062)
	_panel(Vector2.ZERO,Vector2(1.007,.425),Color("091e27"))
	_panel(Vector2(0.,-.15),Vector2(.87,.019),Color("2a424a"),.002)
	_oxygen=_panel(Vector2.ZERO,Vector2.ONE,MINT,.004)
	_hydrogen=_panel(Vector2.ZERO,Vector2.ONE,IRIS,.004)
	_channel=_label(.109,53,MINT)
	_value=_label(-.037,87,PAPER)
	reset_physics_interpolation()

static func _meter(strip:MeshInstance3D,x:float,width:float)->void:
	strip.visible=width>0.
	if not strip.visible:return
	strip.scale=Vector3(width,.019,1.)
	strip.position=Vector3(x+width*.5,-.15,.004)

func sample(flight:Node,t:float)->void:
	var orbit:SubViewport=flight.orbit
	# Two independent measurements once both lines reach the receiver.
	if t>=Space.LOCK and t<Space.RELEASE:
		_channel.text="OXYGEN       HYDROGEN"
		_value.text="%02d            %02d"%[floori(orbit.oxygen),floori(orbit.hydrogen)]
		_meter(_oxygen,-.435,.415*orbit.oxygen/24.)
		_meter(_hydrogen,.02,.415*orbit.hydrogen/24.)
		return
	_hydrogen.hide()
	if t<flight.IGNITION:
		_channel.text="IGNITION"
		_value.text="T  -  %.1f s"%(flight.IGNITION-t)
		_meter(_oxygen,-.435,.87*t/flight.IGNITION)
	elif t<Space.APPROACH:
		_channel.text="ALTITUDE"
		if t<Space.INSERT:_value.text="%d m"%roundi(flight.site.tanker.position.y-flight._before.origin.y)
		else:_value.text="%.1f km"%(orbit.limb.altitude*.001)
		_meter(_oxygen,-.435,.87*(t-flight.IGNITION)/(Space.APPROACH-flight.IGNITION))
	elif t>=Space.HOME:
		_channel.text="MARS"
		_value.text="ON COURSE"
		_meter(_oxygen,-.435,.87)
	elif t>=Space.BURN:
		_channel.text="HALCYON"
		_value.text="BURN"
		_meter(_oxygen,-.435,.87*orbit.drive)
	else:
		_channel.text="PORT  01" if t<Space.RELEASE else "SEPARATION"
		_value.text="%.2f m"%orbit.gap
		_meter(_oxygen,-.435,.87*(1.-smoothstep(0.,12.,orbit.gap)))
