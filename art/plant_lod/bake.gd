extends SceneTree
## Rebuild the plant distance meshes from the imported, project-owned rigs.
## Run tools/lf --headless -s art/plant_lod/bake.gd after importing the game.
const Plant=preload("res://scripts/structures/plant.gd")
const Catalog=preload("res://scripts/frontier/industry/catalog.gd")
const DEST:="res://assets/plant_lod/assemblies.res"
var _samples:={}
var _sources:=0
var _combined:=0
var _before:=0
var _after:=0

func _initialize()->void:
	var output:=Resource.new()
	var parts:={}
	for card in Catalog.new().cards.values():
		var key:String=card.art
		if key in parts or key in ["receiver","iris"] or not key in Catalog.Old.CARDS:continue
		var rig:=Plant.new()
		rig.make(key,"",false)
		parts[key]=_batches(rig,key)
		rig.free()
	output.set_meta("parts",parts)
	var saved:=ResourceSaver.save(output,DEST,ResourceSaver.FLAG_COMPRESS)
	print("PLANT LOD   %d rigs   surfaces %d -> %d   triangles %d -> %d   %s"%[
		parts.size(),_sources,_combined,_before,_after,error_string(saved)])
	quit(int(saved!=OK))

func _batches(rig:Node3D,key:String)->Array:
	# Discover the hinges and level indicators from the actual machine
	# poses. Only rigidly related components may share a surface.
	var base:Node3D=rig.model
	var nodes:=base.find_children("*","Node3D",true,false)
	var rest:={}
	var movable:={}
	for n in nodes:rest[n]=[n.transform,n.visible]
	for i in 5:
		var fill:=float(i)/4.
		rig.sample(.6+fill,fill,i%2==1,fill,"live",fill,fill,"hydrogen_liquid" if i==3 else "oxygen_liquid")
		if key=="junction":rig.set_route(fill,i%2==0,["A","B","C"][i%3])
		for n in nodes:
			if n.transform!=rest[n][0] or n.visible!=rest[n][1] or n.name==&"SolarPitch":movable[n]=true
	var batches:={}
	for node in nodes:
		if not node is MeshInstance3D or node.material_override:continue
		# Keep the emissive status lens and reactor heat strips on their
		# own live materials, at every viewing distance.
		if node.name==&"StatusLamp" or node.name.ends_with("Status"):continue
		var pivot:Node3D=node
		while pivot!=base and not pivot in movable:pivot=pivot.get_parent()
		if pivot not in batches:batches[pivot]=[]
		batches[pivot].append(node)
	var pieces:=[]
	for pivot in batches:
		var piece:=_piece(base,pivot,batches[pivot])
		if piece.is_empty():continue
		piece.mesh.resource_scene_unique_id=key+str(pieces.size())
		pieces.append(piece)
	return pieces

func _piece(base:Node3D,pivot:Node3D,nodes:Array)->Dictionary:
	var paths:=[]
	var bins:={}
	var count:=0
	for node:MeshInstance3D in nodes:
		var frame:=Transform3D.IDENTITY
		var n:Node3D=node
		while n!=pivot:
			frame=n.transform*frame
			n=n.get_parent()
		var path:=base.get_path_to(node)
		paths.append(path)
		var source:Array=node.mesh.get("_surfaces")
		for i in source.size():
			var mat:=node.mesh.surface_get_material(i) as StandardMaterial3D
			if not mat:return {}
			# Decals and lamps keep their source UVs and material. Live
			# circuit overrides are linked at run time by path and slot.
			var group:=mat.resource_name if mat.emission_enabled or mat.transparency!=0 else ""
			if group not in bins:bins[group]=[]
			bins[group].append([node.mesh,i,mat,frame,path,source[i]])
			count+=1
	if count<=bins.size():return {}
	_sources+=count
	_combined+=bins.size()
	var mesh:=ArrayMesh.new()
	var keep:=[]
	for name in bins:
		var items:Array=bins[name]
		if name!="":keep.append([mesh.get_surface_count(),items[0][4],items[0][1]])
		_surface(mesh,items,name=="")
	return {"mesh":mesh,"pivot":base.get_path_to(pivot),"parts":paths,"materials":keep}

func _sample(tex:Texture2D)->Color:
	if not tex:return Color.WHITE
	if tex in _samples:return _samples[tex]
	var image:=tex.get_image()
	if image.is_compressed():image.decompress()
	image.resize(32,32,Image.INTERPOLATE_BILINEAR)
	image.resize(1,1,Image.INTERPOLATE_LANCZOS)
	var result:=image.get_pixel(0,0)
	_samples[tex]=result
	return result

func _indices(source:Dictionary,vertices:Array,limit:float,goal:float)->PackedInt32Array:
	# Use the editor's own silhouette-preserving index reductions. Retain
	# the exact imported normals and seam vertices on each articulated part.
	var steps:Array=source.get("lods",[])
	var last:PackedByteArray=source.index_data
	var stride:int=last.size()/source.index_count
	for i in range(0,steps.size(),2):
		if steps[i]>limit or last.size()<=stride*source.index_count*goal:break
		last=steps[i+1]
	if last.size()==source.index_data.size():return vertices[Mesh.ARRAY_INDEX]
	if stride==4:return last.to_int32_array()
	var indices:=PackedInt32Array()
	indices.resize(last.size()/2)
	for i in indices.size():indices[i]=last.decode_u16(i*2)
	return indices

func _surface(mesh:ArrayMesh,items:Array,paint:bool)->void:
	var positions:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var uvs:=PackedVector2Array()
	var indices:=[PackedInt32Array(),PackedInt32Array()]
	for item in items:
		var arrays:Array=item[0].surface_get_arrays(item[1])
		var mat:StandardMaterial3D=item[2]
		var transform:Transform3D=item[3]
		var basis:=transform.basis.inverse().transposed()
		var color:=mat.albedo_color*_sample(mat.albedo_texture) if paint else Color.WHITE
		var metal:float=mat.metallic*_sample(mat.metallic_texture)[mat.metallic_texture_channel]
		var rough:float=mat.roughness*_sample(mat.roughness_texture)[mat.roughness_texture_channel]
		var uv:=Vector2(metal,rough)
		var source:Dictionary=item[5]
		var ids:={}
		_before+=source.index_count/3
		for level in 2:
			var order:=_indices(source,arrays,.48 if not level else 1.05,.27 if not level else .095)
			for index in order:
				if index not in ids:
					ids[index]=positions.size()
					positions.append(transform*arrays[Mesh.ARRAY_VERTEX][index])
					normals.append((basis*arrays[Mesh.ARRAY_NORMAL][index]).normalized())
					if paint:colors.append(color)
					if not paint and arrays[Mesh.ARRAY_TEX_UV]!=null:uv=arrays[Mesh.ARRAY_TEX_UV][index]
					uvs.append(uv)
				indices[level].append(ids[index])
	var values:=[]
	values.resize(Mesh.ARRAY_MAX)
	values[Mesh.ARRAY_VERTEX]=positions
	values[Mesh.ARRAY_NORMAL]=normals
	values[Mesh.ARRAY_TEX_UV]=uvs
	values[Mesh.ARRAY_INDEX]=indices[0]
	if paint:values[Mesh.ARRAY_COLOR]=colors
	var lods:={}
	if indices[1].size()<indices[0].size():lods[.3]=indices[1]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,values,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	_after+=indices[0].size()/3
