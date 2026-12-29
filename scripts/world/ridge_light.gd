extends RefCounted
## A diffuse approximation of the illuminated terrain above the local horizon.
## No extra camera, shadow map, saved state or query of the solar power cache.
## The angular weights depend on the landscape, never on the pilot's gaze.
const SECTORS := 12
const RANGES := [28.,58.,104.,165.,260.,345.,490.,690.,990.,1400.,2140.]
const SECTOR_ARC := TAU/SECTORS
const MAX_GAIN := .102
const UPWARD := .159
var _rays := PackedVector3Array()
var _faces := PackedVector3Array()
var _profile := PackedFloat32Array()
var _sheltered := false
var _anchor := Vector2.INF
var _phase := Vector3.ZERO
var _goal := Vector3.ZERO
var _current := Vector3.ZERO
var _light: DirectionalLight3D
var _visibility:=1.
var enabled := true


func configure(on: bool) -> void:
	enabled = on
	if is_instance_valid(_light):
		_light.visible = enabled
		if not enabled:_light.light_energy=0.
	if not enabled:
		_anchor=Vector2.INF
		if is_instance_valid(_light):
			_light.get_parent().set_horizon(PackedFloat32Array())


func _sample(bed: RefCounted, anchor: Vector2) -> void:
	# Each new high point exposes another sliver of hillside to the
	# observer. The radial slope estimates its normal. Store the
	# projected solid angle with the normal, then re-light without
	# another height query as the Sun moves across the same landscape.
	_anchor=anchor
	_rays.clear()
	_faces.clear()
	_profile.resize(SECTORS)
	var anchor_y:float=bed.base(anchor.x,anchor.y)+.24
	for sector in SECTORS:
		var radial:=Vector2.UP.rotated(sector*SECTOR_ARC)
		var last_r:=0.
		var last_y:=anchor_y
		var high:=0.
		for radius:float in RANGES:
			var pos:=anchor+radial*radius
			if absf(pos.x)>8000. or absf(pos.y)>8000.:break
			var y:float=bed.base(pos.x,pos.y)
			var slope:=(y-last_y)/(radius-last_r)
			last_y=y
			last_r=radius
			var rise:=minf(.72,(y-anchor_y)/radius)
			if rise<=high:continue
			var normal:=Vector3(-radial.x*slope,1.,-radial.y*slope).normalized()
			var direction:=Vector3(radial.x,(rise+high)*.5,radial.y).normalized()
			_faces.append(normal*((rise-high)*SECTOR_ARC))
			_rays.append(direction)
			high=rise
		# Slopes, not angles. Reuse this scan for specular reflections.
		_profile[sector]=high


func _return_from(sun: Vector3) -> Vector3:
	var energy:=0.
	var moment:=Vector3.ZERO
	for i in _faces.size():
		var strength:=maxf(0.,_faces[i].dot(sun))
		energy+=strength
		moment+=_rays[i]*strength
	if energy<.0001:return Vector3.ZERO
	# Fold the width of the visible slopes into a broad, upward lobe.
	# Limit its energy even at the foot of a very steep sun-facing wall.
	moment.y+=energy*UPWARD
	return moment.normalized()*(MAX_GAIN*(1.-exp(-14.*energy)))


func tick(world: Node, dt: float, cover: float) -> void:
	if not enabled:return
	var sky:Node3D=world.lighting
	if not is_instance_valid(_light):
		_light=DirectionalLight3D.new()
		_light.name="RidgeReturn"
		_light.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		_light.light_cull_mask=sky.rim.DIRECT | sky.rim.INDIRECT
		_light.light_bake_mode=Light3D.BAKE_DISABLED
		_light.light_indirect_energy=0.
		_light.light_specular=0.
		_light.light_color=Color(.924,.958,1.)
		_light.shadow_enabled=false
		_light.shadow_contact_shadows_allow=false
		sky.add_child(_light)
	var feet:Vector3=world.actor.position
	var here:=Vector2(feet.x,feet.z)
	var shifted:=_anchor.distance_squared_to(here)
	var moved:=shifted>144.
	if moved:_sample(world.geo.bed,here)
	# A stationary pilot can turn without invalidating the radiance map.
	# Hold a dark hemisphere through a tunnel, with hysteresis at portals.
	var sheltered:=cover>(.31 if _sheltered else .91)
	if moved or sheltered!=_sheltered:
		_sheltered=sheltered
		sky.set_horizon(_profile,_sheltered)
	if moved or not _phase.is_equal_approx(sky.direction):
		_phase=sky.direction
		_goal=_return_from(_phase)
	# Ease the distribution between nearby survey patches. A distant cut
	# has no spatial connection to the previous lighting environment.
	if shifted>10000.:
		_current=_goal
		_visibility=1.-cover
	elif not _current.is_equal_approx(_goal):
		_current=_current.lerp(_goal,1.-exp(-4.5*dt))
		if _current.distance_squared_to(_goal)<.000000001:_current=_goal
	var scale:=_current.length()
	if scale>.00001:
		var up:=Vector3.UP if absf(_current.y)<scale*.99 else Vector3.FORWARD
		var basis:=Basis.looking_at(-_current/scale,up)
		if not _light.basis.is_equal_approx(basis):_light.basis=basis
	_visibility=move_toward(_visibility,1.-cover,dt*4.)
	var level:float=sky.sun.light_energy*scale*_visibility
	if not is_equal_approx(_light.light_energy,level):_light.light_energy=level
