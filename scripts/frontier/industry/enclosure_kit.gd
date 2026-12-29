extends Node3D
## Common cast housings, pipe elbows and stencils for field machinery.
const Kit:=preload("res://scripts/frontier/industry/fittings.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const Lettering:=preload("res://assets/identity/transit.ttf")
const FORWARD:=Vector3.FORWARD
const FACE:=Basis(Vector3.UP,PI)
var _kit:Kit
static var _housings:={}
static var _stencils:={}

# A rounded tool casing made of four cast shoulders and an inset seal.
# Reuse the same mesh across colour variants in the world and Build.
func _case(pos:Vector3,size:Vector3,radius:float,finish:String)->void:
	var key:=[size,radius]
	if not _housings.has(key):
		var path:=PackedVector3Array()
		var normals:=PackedVector3Array()
		var centre:=size*.5-Vector3(radius,radius,0.)
		for q in 4:
			var c:=Vector3(centre.x if q in [0,3] else -centre.x,centre.y if q<2 else -centre.y,0.)
			for i in 7:
				var angle:=(q+float(i)/6.)*PI/2.
				var radial:=Vector3(cos(angle),sin(angle),0.)
				path.append(c+radial*radius)
				normals.append(radial)
		var maker:=SurfaceTool.new()
		maker.begin(Mesh.PRIMITIVE_TRIANGLES)
		var dz:=Vector3.BACK*size.z*.5
		for j in path.size():
			var k:=(j+1)%path.size()
			# Clockwise from the visible side.
			for v in [-dz,path[j]-dz,path[k]-dz]:
				maker.set_normal(FORWARD)
				maker.add_vertex(v)
			for v in [dz,path[k]+dz,path[j]+dz]:
				maker.set_normal(Vector3.BACK)
				maker.add_vertex(v)
			for v in [[j,-1],[j,1],[k,1],[j,-1],[k,1],[k,-1]]:
				maker.set_normal(normals[v[0]])
				maker.add_vertex(path[v[0]]+dz*v[1])
		_housings[key]=maker.commit()
	var shell:=MeshInstance3D.new()
	shell.mesh=_housings[key]
	shell.position=pos
	shell.material_override=_kit._primitive("box",finish).material
	add_child(shell)

func _mark(at:Vector3,word:String,cap_height:float,colour:Color,rotation:=0.,instrument:=false)->void:
	# Mesh stencils stay crisp at arm's length and survive the catalogue's
	# static mesh pass. Each label has a single, outward-facing surface.
	var tag:=[word,cap_height,colour,instrument]
	if not _stencils.has(tag):
		var body:=TextMesh.new()
		body.font=Lettering
		body.font_size=76
		body.pixel_size=cap_height/54.
		body.text=word
		body.depth=.0009
		var material:=StandardMaterial3D.new()
		material.albedo_color=colour
		if instrument:material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		body.material=material
		_stencils[tag]=body
	var label:=MeshInstance3D.new()
	label.mesh=_stencils[tag]
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end=55.
	label.basis=Basis(Vector3.UP,rotation)*FACE
	label.position=at
	add_child(label)

func _tube(at:Vector3,w:float,h:float,surface:String)->void:
	_kit.put("tube",surface,at,Vector3(w,h,w))

func _cap(at:Vector3,w:float,depth:float,surface:String)->void:
	_kit.rod(at+FORWARD*depth*.5,at-FORWARD*depth*.5,w,surface)

func _line(points:Array,width:float,material:String)->void:
	for i in range(1,points.size()):
		_kit.rod(points[i-1],points[i],width,material)
		if i+1<points.size():_kit.put("dome",material,points[i],Vector3.ONE*width*1.012)
