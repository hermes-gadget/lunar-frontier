extends RefCounted
## Indoor clothing reuses the Traverse armature and motion. Lower the soft
## collar, roll back the gauntlet and retain the articulated fingers and
## wrist instruments. No shared suit mesh or material is edited in place.
const Portrait:=preload("res://scripts/frontier/crew/portrait.gd")
const Finish:=preload("res://scripts/crew/flight_finish.gd")
const Hands:=preload("res://scripts/frontier/crew/hands.gd")
const CLOTH:=[Color("526875"),Color("506e72"),Color("596680")]
const TAPE:=[Color("ad8d6d"),Color("91a39a"),Color("9a8998")]
const JACKET:=[Color("677e89"),Color("628487"),Color("6e7893")]
static var _shared:={}
static var _trim:={}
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
		if not _shared.has(layer):_shared[layer]=_tailor(model,layer==&"InnerGloves")
		var kit:Dictionary=_shared[layer]
		var overrides:=[]
		for i in model.mesh.get_surface_count():overrides.append(model.get_surface_override_material(i))
		model.mesh=kit.mesh
		if layer==&"InnerGloves":
			var palm:=StandardMaterial3D.new()
			palm.albedo_color=Portrait.PIGMENT[slot]
			palm.vertex_color_use_as_albedo=true
			Finish.skin(palm)
			Hands.fit(model,palm)
		for i in model.mesh.get_surface_count():
			if i==kit.skin:
				if not _trim.has(slot):
					var skin:=StandardMaterial3D.new()
					# Share the face atlas and its reserved nape wash.
					skin.albedo_color=Color("f1edec")
					skin.albedo_texture=load("res://assets/crew/unmasked.png")
					skin.uv1_offset=Vector3(0.,float(slot)/3.,0.)
					skin.roughness_texture=skin.albedo_texture
					skin.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
					skin.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					skin.vertex_color_use_as_albedo=true
					skin.roughness=1.
					skin.metallic_specular=.21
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
		cloth.normal_texture=load(Finish.WEAVE)
		cloth.normal_scale=.88 if tape else .74
		cloth.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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

func _tailor(model:MeshInstance3D,hands:bool)->Dictionary:
	var source:=model.mesh
	var result:=ArrayMesh.new()
	var order:=[]
	for j in source.get_surface_count():
		var mat:StandardMaterial3D=source.surface_get_material(j)
		var arrays:=source.surface_get_arrays(j)
		var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var old:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var cloth:=PackedInt32Array()
		var key:=mat.resource_name.trim_prefix("LF_Suit_")
		for n in range(0,old.size(),3):
			var mid:=(v[old[n]]+v[old[n+1]]+v[old[n+2]])/3.
			if hands:
				if mid.y<.877 or key in ["Sage","Grip"]:continue
				if key in ["Tape","Rubber"] and mid.y<.892:continue
			if not hands and mid.y>1.533 and absf(mid.x)<.125:continue
			for k in 3:cloth.append(old[n+k])
		for i in v.size():
			var p:=v[i]
			if not hands and p.y>1.463 and absf(p.x)<.125:
				var f:=smoothstep(1.463,1.542,p.y)
				p.x*=1.-.257*f
				p.z=.011+(p.z-.011)*(1.-.263*f)
				p.y=1.467+(p.y-1.467)*1.11
			v[i]=p
		if not cloth.is_empty():
			arrays[Mesh.ARRAY_VERTEX]=v
			arrays[Mesh.ARRAY_INDEX]=cloth
			if not hands and key in ["Slate","Tape"]:
				arrays[Mesh.ARRAY_COLOR]=_folds(v)
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			result.surface_set_material(order.size(),mat)
			order.append(j)
	if hands:return {"mesh":result,"order":order,"skin":-1}
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_neck(model))
	return {"mesh":result,"order":order,"skin":order.size()}

# Smooth trapezius and two sternomastoid ridges up from the collar to
# behind the ears. Rest-space rings use independent chest/neck/head weights.
func _neck(model:MeshInstance3D)->Array:
	var rig:=model.get_node(model.skeleton) as Skeleton3D
	var slot:Dictionary[StringName,int]={}
	for i in model.skin.get_bind_count():
		var key:=model.skin.get_bind_name(i)
		if key==&"":key=rig.get_bone_name(model.skin.get_bind_bone(i))
		slot[key]=i
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var b:=PackedInt32Array()
	var w:=PackedFloat32Array()
	var c:=PackedColorArray()
	var idx:=PackedInt32Array()
	var uv:=PackedVector2Array()
	const SIDES:=48
	var rings:=[
		[1495.,76.,74.,13.],[1512.,69.,68.,14.],[1528.,60.,60.,14.],
		[1538.,55.,56.,14.],[1549.,52.,54.,13.],[1558.,51.,53.,12.],
		[1567.,51.,53.,11.],[1577.,52.,54.,10.],[1589.,54.,56.,8.],
		[1604.,57.,59.,6.],[1621.,56.,59.,4.],[1643.,49.,50.,3.]]
	for row in rings:
		var h:float=row[0]
		var neck:=smoothstep(1492.,1560.,h)
		var head:=smoothstep(1558.,1630.,h)
		for i in SIDES:
			var phi:=TAU*i/SIDES
			var front:=cos(phi)
			var tendon:=exp(-pow((front-lerpf(.82,-.18,smoothstep(1529.,1627.,h)))/.21,2))
			var throat:=exp(-pow((h-1561.)/8.,2)-pow((front-1.)/.06,2))
			var lift:=2.75*tendon+2.4*throat
			v.append(Vector3(sin(phi)*(row[1]+lift),h,row[3]-front*(row[2]+lift))*.001)
			b.append_array([slot.Chest,slot.Neck,slot.Head,0])
			w.append_array([1.-neck,neck*(1.-head),neck*head,0.])
			# A continuous cylindrical wash avoids a seam up the nape.
			uv.append(Vector2(.5+.45*sin(phi),(1762.-1522.-(h-1495.)*.244)/732.))
			var shade:=.9-.23*smoothstep(1556.,1603.,h)-.26*smoothstep(1547.,1529.,h)
			shade+=.075*tendon+.04*throat-.12*smoothstep(.25,-.65,front)
			c.append(Color(shade,shade*.977,shade*.96))
	for j in rings.size():
		for i in SIDES:
			var here:=j*SIDES+i
			var next:=j*SIDES+(i+1)%SIDES
			var across:=v[next]-v[j*SIDES+posmod(i-1,SIDES)]
			var up:=v[here+(SIDES if j<rings.size()-1 else 0)]-v[here-(SIDES if j else 0)]
			n.append(up.cross(across).normalized())
			if j:idx.append_array([here-SIDES,next-SIDES,here,next-SIDES,next,here])
	var body:=[]
	body.resize(Mesh.ARRAY_MAX)
	body[Mesh.ARRAY_VERTEX]=v
	body[Mesh.ARRAY_NORMAL]=n
	body[Mesh.ARRAY_BONES]=b
	body[Mesh.ARRAY_WEIGHTS]=w
	body[Mesh.ARRAY_COLOR]=c
	body[Mesh.ARRAY_TEX_UV]=uv
	body[Mesh.ARRAY_INDEX]=idx
	return body
