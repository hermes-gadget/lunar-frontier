extends Node3D
## Surface witness to the same 32-second departure. The station's pass
## is evaluated in lunar metres, then projected inside the existing far
## plane. Normal depth testing lets foreground towers eclipse the burn.
const DURATION:=32.
const LIGHT:=18.55
const RADIUS:=1737400.
const HEIGHT:=98000.
const RATE:=1634.
const SPAN:=.151
const OPTIC:="""
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 signal_state;
uniform float minimum_spot;
void fragment() {
	// Angular point spread and a narrow, dispersing jet. The compact
	// head stays subpixel on the ground. Integrate across the pixel
	// footprint to avoid losing it between samples at low resolution.
	vec2 p = (UV - vec2(0.5)) * vec2(151.0, 53.0);
	float pixel = max(0.33, length(fwidth(p)) * 0.41);
	float core = max(minimum_spot, 0.71 * pixel);
	float r = length(p);
	float white = exp(-dot(p,p)/(core*core));
	float halo = exp(-r * 0.236);
	float spike = exp(-abs(p.y)/max(pixel*0.37,0.36) - abs(p.x)*0.113);
	float lit = signal_state.x;
	float burn = signal_state.y;
	float reach = max(0.01, signal_state.z);
	float behind = -p.x/reach;
	float width = 0.57 + max(0.0,behind)*2.12 + pixel*.34;
	float linear = 1.0 - smoothstep(0.0,1.0,behind);
	float plume = exp(-p.y*p.y/(width*width)) * linear * linear;
	plume *= smoothstep(-pixel,0.0,-p.x);
	vec3 frost = vec3(0.71,0.90,1.0);
	vec3 amber = vec3(1.0,0.694,0.33);
	vec3 light = frost*lit*(white*3.8 + halo*0.27);
	light += burn*(white*vec3(8.,7.8,6.8) + amber*(halo*.73 + spike*.85));
	light += mix(frost,amber,linear)*plume*burn*2.3;
	ALBEDO = light * signal_state.w;
	ALPHA = 1.0;
}
"""
var _world:Node
var _site:=Vector3.ZERO
var _eye:=Vector3.ZERO
var _forward:=Vector3.FORWARD
var _tangent:=Vector3.RIGHT
var _point:MeshInstance3D
var _focus:=ShaderMaterial.new()
var _reach:=0.


func begin(w,site:Vector3,quality:int)->void:
	_world=w
	_site=site
	_reach=minf(16700.,w.camera.far*.78)
	_choose_bank(w.lighting.direction)
	_tangent=_forward.cross(Vector3.UP).normalized()
	if not _point:
		_point=MeshInstance3D.new()
		var surface:=QuadMesh.new()
		surface.size=Vector2(SPAN,.053)*_reach
		var optics:=Shader.new()
		optics.code=OPTIC
		_focus.shader=optics
		_point.mesh=surface
		_point.material_override=_focus
		_point.name="TransferLight"
		_point.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_point.ignore_occlusion_culling=true
		add_child(_point)
	_focus.set_shader_parameter("minimum_spot",1.27 if quality<=1 else .87)
	sample(0.)


func _clear(pos:Vector3)->float:
	var floor_y:float=_world.geo.height(pos.x,pos.z)+4.3
	for s:Dictionary in _world.works.sites.values():
		var near:Vector3=s.pos-pos
		if near.x*near.x+near.z*near.z>48.*48.:continue
		var box:AABB=_world.works.box(s)
		if pos.x<box.position.x-2. or pos.x>box.end.x+2.:continue
		if pos.z<box.position.z-2. or pos.z>box.end.z+2.:continue
		floor_y=maxf(floor_y,box.end.y+2.1)
	return floor_y


func _choose_bank(sun:Vector3)->void:
	# Pick a clear observation point looking back across the actual
	# settlement. Prefer low ridges and sunlit buildings over silhouette.
	var best:=INF
	for i in 12:
		var bearing:=Basis(Vector3.UP,TAU*i/12.)*Vector3.FORWARD
		var p:=_site-bearing*54.
		p.y=maxf(_site.y+4.3,_clear(p))
		for j in range(1,12):
			var f:=j/12.
			var q:=p.lerp(_site+Vector3.UP*2.,f)
			var h:float=_world.geo.height(q.x,q.z)
			p.y+=maxf(0.,h+.48-q.y)/(1.-f)
		var cost:=p.y-_site.y+bearing.dot(sun)*4.
		if cost>=best:continue
		best=cost
		_forward=bearing
		_eye=p


func _ray(t:float)->Vector3:
	# The observer and flight track are in the same local tangent frame.
	# Parallel transport along a great circle takes the craft past the
	# site without sliding a sprite in screen coordinates.
	var crossrange:=201000./RADIUS
	var radial:=Vector3.UP*cos(crossrange)+_forward*sin(crossrange)
	var coast:=maxf(0.,t-5.15)
	var powered:=maxf(0.,t-LIGHT)
	var escape:=.7*coast+.25*coast*coast+2.35*powered*powered
	var arc:=(RATE*(t-13.)+escape)/(RADIUS+HEIGHT)
	var direction:=radial*cos(arc)+_tangent*sin(arc)
	var absolute:=_site-Vector3.UP*(RADIUS+_site.y)+direction*(RADIUS+HEIGHT)
	return _site.direction_to(absolute)


func sample(u:float)->void:
	var t:=clampf(u,0.,1.)*DURATION
	var ray:=_ray(t)
	var along:=_tangent.slide(ray).normalized()
	var back:=-ray
	_point.global_transform=Transform3D(Basis(along,back.cross(along),back),_site+ray*_reach)
	var life=_world.orbit.station.life
	var reflected:=.14
	if life.sunlit:
		var angle:=ray.dot(_world.lighting.direction)
		reflected=.65-.29*angle+.29*pow(maxf(0.,cos(t*.91)),10.)
	var age:=maxf(0.,t-LIGHT)
	var burn:=smoothstep(0.,1.262,age)/(1.+.012*age*age)
	var length_mrad:=53.*(1.-exp(-age*.69))
	var fade:=1.-smoothstep(26.2,31.99,t)
	_focus.set_shader_parameter("signal_state",Vector4(reflected,burn,length_mrad,fade))
	_point.visible=fade>0.


func view(u:float)->Dictionary:
	var t:=clampf(u,0.,1.)*DURATION
	var eye:=_eye
	eye.y=maxf(eye.y,_world.geo.height(eye.x,eye.z)+3.7)
	var open:=smoothstep(15.,22.,t)-smoothstep(26.,32.,t)
	var focus:=_forward.slerp(_ray(t),.388+.268*open)
	var lift:=atan2(eye.y-_site.y,54.)
	var down:=rad_to_deg(asin(focus.y)+lift)
	var field:=maxf(54.-9.*open,2.*down+6.)
	return {"pose":Transform3D(Basis.looking_at(focus),eye),"fov":minf(field,110.)}
