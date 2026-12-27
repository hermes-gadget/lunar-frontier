extends RefCounted
## Halcyon has left. Later orders meet a supply carrier on the same frame.
## The shared hull, line markings and moving registers remain untouched.
const STENCIL:=preload("res://shaders/frontier_freight.gdshader")
const FREIGHT:=preload("res://assets/tanker/freight.svg")

static func paint(ship:Node3D,link:Node3D)->void:
	var materials:={}
	for part in ["Spine","ThrustFrame","Harbour","Habitat","FlightPlate"]:
		var coupling:bool=part=="FlightPlate"
		var mesh:MeshInstance3D=link.parts[part] if coupling else ship.parts[part]
		for index in mesh.mesh.get_surface_count():
			var base:=mesh.get_active_material(index) as BaseMaterial3D
			if not base:continue
			if base.resource_name=="LF_Field_stencil":
				if not materials.has(base):
					var letters:=ShaderMaterial.new()
					letters.shader=STENCIL
					letters.set_shader_parameter("labels",base.albedo_texture)
					letters.set_shader_parameter("freight",FREIGHT)
					letters.set_shader_parameter("coupling",coupling)
					materials[base]=letters
			elif base.resource_name=="LF_Field_ivory":
				if not materials.has(base):
					var enamel:BaseMaterial3D=base.duplicate()
					enamel.albedo_color=Color("68bcb7")
					materials[base]=enamel
			else:continue
			mesh.set_surface_override_material(index,materials[base])
