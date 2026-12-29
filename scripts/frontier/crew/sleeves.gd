extends RefCounted
## Indoor clothing reuses the Traverse armature and motion. Lower the soft
## collar, roll back the gauntlet and retain the articulated fingers and
## wrist instruments. No shared suit mesh or material is edited in place.
const Portrait:=preload("res://scripts/frontier/crew/portrait.gd")
const Hands:=preload("res://scripts/frontier/crew/hands.gd")
const CLOTH:=[Color("526875"),Color("506e72"),Color("596680")]
const TAPE:=[Color("ad8d6d"),Color("91a39a"),Color("9a8998")]
const JACKET:=[Color("677e89"),Color("628487"),Color("6e7893")]
static var _shared:={}
static var _trim:={}
var _v:=PackedVector3Array()
var _n:=PackedVector3Array()
var _b:=PackedInt32Array()
var _w:=PackedFloat32Array()
var _i:=PackedInt32Array()

func fit(art,slot:int)->void:
	# The outer jacket carries the harness, name plate and personal kit.
	# Keep the imported skin, role dyes and all instrument finishes intact.
	var jacket_key:=StringName(art.PROFILES[art.specialist][0]+"Station")
	var jacket:MeshInstance3D=art._layers[jacket_key]
	for i in jacket.mesh.get_surface_count():
		var source:=jacket.mesh.surface_get_material(i) as StandardMaterial3D
		if source and source.resource_name=="LF_Suit_Slate":
			jacket.set_surface_override_material(i,_fabric(source,slot,true))
	for layer in [&"Coveralls",&"InnerGloves"]:
		var model:MeshInstance3D=art._layers[layer]
		if not _shared.has(layer):_shared[layer]=_tailor(model.mesh,layer==&"InnerGloves",art.skeleton)
		var kit:Dictionary=_shared[layer]
		var overrides:=[]
		for i in model.mesh.get_surface_count():overrides.append(model.get_surface_override_material(i))
		model.mesh=kit.mesh
		for i in model.mesh.get_surface_count():
			if i==kit.skin:
				if not _trim.has(slot):
					var skin:=StandardMaterial3D.new()
					skin.albedo_color=Portrait.PIGMENT[slot].darkened(.082)
					skin.vertex_color_use_as_albedo=true
					skin.roughness=.67
					skin.metallic_specular=.23
					_trim[slot]=skin
				model.set_surface_override_material(i,_trim[slot])
				continue
			var mat:StandardMaterial3D=overrides[kit.order[i]]
			if layer==&"Coveralls":
				var source:StandardMaterial3D=model.mesh.surface_get_material(i)
				if source.resource_name in ["LF_Suit_Slate","LF_Suit_Tape"]:
					mat=_fabric(source,slot,false)
			model.set_surface_override_material(i,mat)

func _fabric(source:StandardMaterial3D,slot:int,jacket:bool)->StandardMaterial3D:
	# Keep the original mipmapped twill, packed roughness and weave normals.
	var key:=("Jacket" if jacket else source.resource_name)+str(slot)
	if not _trim.has(key):
		var tape:=source.resource_name=="LF_Suit_Tape"
		var cloth:=source.duplicate() as StandardMaterial3D
		cloth.albedo_color=JACKET[slot] if jacket else (TAPE[slot] if tape else CLOTH[slot])
		cloth.vertex_color_use_as_albedo=not jacket
		cloth.metallic_specular=.32 if tape else .21
		cloth.normal_scale*=.86 if tape else .72
		_trim[key]=cloth
	return _trim[key]

func _folds(vertices:PackedVector3Array)->PackedColorArray:
	# Bake contact in the rest frame so it follows the fabric through elbow
	# flexion. Linear factors on the existing seams, no additional surfaces.
	var colors:=PackedColorArray()
	colors.resize(vertices.size())
	for i in vertices.size():
		var p:=vertices[i]
		var x:=absf(p.x)
		var shade:=1.
		if p.y>.9 and x>.226:
			# Wrist binding and double-turned edges of the upper arm band.
			shade-=.27*smoothstep(.963,.929,p.y)
			shade-=.19*smoothstep(.017,.002,absf(p.y-1.344))
			shade-=.15*smoothstep(.024,.003,absf(p.y-1.074))
		elif p.y>1.46 and x<.125:
			shade-=.32*smoothstep(1.47,1.516,p.y)
		elif p.y<1.12:
			# Belt undercut, inner leg and the tucked trouser hem.
			shade-=.21*smoothstep(.06,.014,absf(p.y-.995))
			shade-=.22*smoothstep(.062,.012,x)*smoothstep(.44,.76,p.y)
			shade-=.23*smoothstep(.23,.154,p.y)
		colors[i]=Color(shade,shade,shade)
	return colors

func _tailor(source:Mesh,hands:bool,rig:Skeleton3D)->Dictionary:
	var result:=ArrayMesh.new()
	var order:=[]
	for j in source.get_surface_count():
		var mat:StandardMaterial3D=source.surface_get_material(j)
		var arrays:=source.surface_get_arrays(j)
		var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var old:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var cloth:=PackedInt32Array()
		var skin:=PackedInt32Array()
		var key:=mat.resource_name.trim_prefix("LF_Suit_")
		for n in range(0,old.size(),3):
			var mid:=(v[old[n]]+v[old[n+1]]+v[old[n+2]])/3.
			var bare:=false
			if hands:
				if mid.y<.877 or key in ["Sage","Grip"]:continue
				if key in ["Tape","Rubber"] and mid.y<.892:continue
			if not hands and mid.y>1.533 and absf(mid.x)<.125:
				if key!="Charcoal":continue
				bare=true
			var dest:=skin if bare else cloth
			for k in 3:dest.append(old[n+k])
		for i in v.size():
			var p:=v[i]
			if not hands and p.y>1.463 and absf(p.x)<.125:
				var f:=smoothstep(1.463,1.542,p.y)
				p.x*=1.-.317*f
				p.z=.011+(p.z-.011)*(1.-.322*f)
				p.y=1.467+(p.y-1.467)*.814 if p.y<=1.533 else 1.5207+(p.y-1.533)*1.19
			v[i]=p
		if not skin.is_empty():
			var start:=_v.size()
			_v.append_array(v)
			_n.append_array(arrays[Mesh.ARRAY_NORMAL])
			_b.append_array(arrays[Mesh.ARRAY_BONES])
			_w.append_array(arrays[Mesh.ARRAY_WEIGHTS])
			for index in skin:_i.append(start+index)
		if not cloth.is_empty():
			arrays[Mesh.ARRAY_VERTEX]=v
			arrays[Mesh.ARRAY_INDEX]=cloth
			if not hands and key in ["Slate","Tape"]:
				arrays[Mesh.ARRAY_COLOR]=_folds(v)
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			result.surface_set_material(order.size(),mat)
			order.append(j)
	var body:=[]
	body.resize(Mesh.ARRAY_MAX)
	body[Mesh.ARRAY_VERTEX]=_v
	body[Mesh.ARRAY_NORMAL]=_n
	body[Mesh.ARRAY_BONES]=_b
	body[Mesh.ARRAY_WEIGHTS]=_w
	body[Mesh.ARRAY_INDEX]=_i
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,Hands.new().skin(rig) if hands else body)
	_v=PackedVector3Array()
	_n=PackedVector3Array()
	_b=PackedInt32Array()
	_w=PackedFloat32Array()
	_i=PackedInt32Array()
	return {"mesh":result,"order":order,"skin":order.size()}
