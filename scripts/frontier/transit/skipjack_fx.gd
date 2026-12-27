extends Node3D
## Vacuum exhaust diverges from the four bells. The two layers fade to
## transparent instead of dragging smoke behind an unpowered vehicle.
const PLUME:="
shader_type spatial;
render_mode unshaded,blend_add,cull_back,depth_draw_never;
varying float axial;
void vertex(){
	axial=.5-VERTEX.y;
}
void fragment(){
	float u=clamp(axial,0.,1.);
	float edge=smoothstep(.10,.87,abs(dot(NORMAL,VIEW)));
	float core=1.-smoothstep(.0,.43,u);
	ALBEDO=mix(vec3(.11,.41,.98),vec3(1.5,1.94,2.3),core);
	ALPHA=edge*(.71+.25*core)*pow(1.-u,2.1);
}"
var plumes:MultiMeshInstance3D
var ports:MultiMeshInstance3D
var manifest:MultiMeshInstance3D
var parcels:=-1
var tags:Array[Label3D]=[]
var side_tags:Array[Label3D]=[]
const FONT=preload("res://assets/identity/transit.ttf")

static func _batch(parent:Node3D,mesh:Mesh,n:int)->MultiMeshInstance3D:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=mesh
	batch.instance_count=n
	var node:=MultiMeshInstance3D.new()
	node.multimesh=batch
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func _lamps(parent:Node3D,n:int)->MultiMeshInstance3D:
	var light:=StandardMaterial3D.new()
	light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	light.vertex_color_use_as_albedo=true
	var box:=BoxMesh.new()
	box.material=light
	return _batch(parent,box,n)

static func deck(parent:Node3D)->MultiMeshInstance3D:
	var ring:=_lamps(parent,24)
	for i in 24:
		var b:=Basis(Vector3.UP,TAU*i/24.)
		var tf:=Transform3D(b.scaled_local(Vector3(.35,.023,.083)),b*Vector3(0,.242,2.71))
		ring.multimesh.set_instance_transform(i,tf)
	ring.visibility_range_end=260.
	return ring

static func signal_deck(lights:MultiMeshInstance3D,time:float,live:bool,holder:int)->void:
	var tick:=-1 if not live else 0
	if holder:tick=1+int(time*10.)%24
	if tick==lights.get_meta("phase",-8):return
	lights.set_meta("phase",tick)
	for i in 24:
		var tint:=Color("34414a") if tick<0 else Color("76dcd4") if not i%3 else Color("284851")
		if holder:tint=Color("ffb560") if posmod(i-tick,6)<2 else Color("a54e30")
		lights.multimesh.set_instance_color(i,tint)

func _hardware()->void:
	# High-contrast lifting eyes, equipment rails, nozzle bands and ID
	# plates provide orientation cues even on an unlit outbound face.
	var items:=[]
	var rings:=[]
	manifest=_lamps(self,16)
	manifest.visibility_range_end=70.
	for side:float in [-1.,1.]:
		var signpost:=Label3D.new()
		signpost.font=FONT
		signpost.font_size=56
		signpost.pixel_size=.0031
		signpost.position=Vector3(0.,1.19,side*1.26)
		signpost.rotation.y=PI if side<0. else 0.
		signpost.visibility_range_end=34.
		signpost.outline_size=5
		signpost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		signpost.double_sided=false
		add_child(signpost)
		tags.append(signpost)
		var number:=signpost.duplicate() as Label3D
		number.position=Vector3(side*1.032,1.34,0.)
		number.rotation.y=side*PI*.5
		number.pixel_size=.0049
		number.outline_size=0
		add_child(number)
		side_tags.append(number)
		items.append([Vector3(side*.993,1.34,0.),Vector3(.067,.302,.79),"15242b"])
		for i in 8:
			var lamp:=Vector3(side*1.021,.879,(i-3.5)*.093)
			manifest.multimesh.set_instance_transform(i+(8 if side<0 else 0),Transform3D(Basis.IDENTITY.scaled(Vector3(.03,.058,.066)),lamp))
		for z:float in [-1.,1.]:
			var centre:=Vector3(side*1.157,0.,z*.764)
			for model in [[.20,.487,.045,"80828a"],[.63,.562,.08,"bd5620"],[1.51,.57,.09,"bc6a3d"],[1.67,.514,.05,"d4d2be"]]:
				rings.append([centre+Vector3.UP*model[0],Vector3(model[1],model[2],model[1]),model[3]])
			items.append([Vector3(side*1.439,1.09,z*.764),Vector3(.023,.76,.058),"cb7443"])
			items.append([Vector3(side*.26,2.071,z*.88),Vector3(.21,.025,.056),"bcb9a5"])
			items.append([Vector3(side*.532,1.20,z*1.245),Vector3(.035,.61,.043),"e48938"])
		for y:float in [.74,1.55]:
			items.append([Vector3(side*.992,y,0.),Vector3(.077,.087,1.23),"343d45"])
		for j in 2:
			items.append([Vector3(side*.997,1.01+j*.1,0.),Vector3(.064,.045,.68),"384652"])
	for group in [rings,items]:
		var tube:bool=group==rings
		var shape:PrimitiveMesh=BoxMesh.new()
		if tube:
			var cylinder:=CylinderMesh.new()
			cylinder.height=1.
			cylinder.radial_segments=18
			cylinder.rings=0
			shape=cylinder
		var finish:=StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo=true
		finish.roughness=.51
		finish.metallic=.41
		finish.emission_enabled=true
		finish.emission=Color("d5d6cb")
		finish.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		finish.emission_energy_multiplier=.18
		shape.material=finish
		var batch:=_batch(self,shape,group.size())
		batch.visibility_range_end=95.
		for i in group.size():
			batch.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(group[i][1]),group[i][0]))
			batch.multimesh.set_instance_color(i,Color(group[i][2]))

func _init()->void:
	name="EngineRack"
	_hardware()
	var shader:=Shader.new()
	shader.code=PLUME
	var material:=ShaderMaterial.new()
	material.shader=shader
	var cone:=CylinderMesh.new()
	cone.top_radius=.119
	cone.bottom_radius=.56
	cone.height=1.
	cone.rings=0
	cone.radial_segments=12
	cone.cap_top=false
	cone.cap_bottom=false
	cone.material=material
	plumes=_batch(self,cone,8)
	plumes.name="Burn"
	plumes.position.y=.19
	plumes.visibility_range_end=680.
	ports=_lamps(self,4)
	for i in 4:
		var x:=-1. if i<2 else 1.
		var z:=-1. if i%2 else 1.
		var bell:=Vector3(x*1.157,-.5,z*.764)
		plumes.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,bell))
		bell.y=-.23
		plumes.multimesh.set_instance_transform(i+4,Transform3D(Basis.IDENTITY.scaled(Vector3(.61,.46,.61)),bell))
		ports.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3(.17,.052,.11)),Vector3(x*.76,2.068,z*.842)))

func refresh(line:Dictionary,v:Dictionary,t:float,time:float)->void:
	for tag in tags:
		if tag.text=="":tag.text="SJ  /  %03d"%v.id
	for tag in side_tags:
		if tag.text=="":tag.text="%03d"%v.id
	if parcels!=v.load:
		parcels=v.load
		for i in 16:
			manifest.multimesh.set_instance_color(i,Color("ffa65a") if i%8<parcels else Color("31414c"))
	var moving:bool=v.mode in ["out","return"]
	var c:Dictionary=line.get("ballistic",{})
	var burn:float=c.get("burn",2.)
	var edge:=minf(t,line.get("duration",0.)-t)
	var lit:=moving and edge<burn
	var countdown:float=v.get("ignition",0.)
	var length:=1.
	if lit:
		var height:=maxf(0.,edge)
		var power:=smoothstep(0.,.18,height)*(1.-smoothstep(burn-.12,burn+.08,edge))
		length=(.14+3.12*power)*(.96+.04*sin(time*43.))
		if countdown>0.:length=.035+.112*(1.-countdown/1.6)
	plumes.visible=lit
	if lit:plumes.scale.y=length
	for i in 4:
		var flash:=moving and posmod(i+int(time*6.),4)<2
		ports.multimesh.set_instance_color(i,Color("ffe198") if flash else Color("ef6435") if moving else Color("70d9db"))
