class_name SolidPieces
extends RefCounted
## Collision follows walkable surfaces and load-bearing components. Tiny hose
## clips, bolt heads and raised gratings must not snag a boot or a wheel.

static func fixed(parent: Node3D, label: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)
	return body


static func piece(parent: CollisionObject3D, center: Vector3, shape: Shape3D) -> CollisionShape3D:
	var result := CollisionShape3D.new()
	result.position = center
	result.shape = shape
	parent.add_child(result)
	return result


static func box(parent: CollisionObject3D, center: Vector3, size: Vector3, rx := 0.) -> CollisionShape3D:
	var mesh := BoxShape3D.new()
	mesh.size = size
	var result := piece(parent,center,mesh)
	result.rotation.x = rx
	return result


static func column(parent: CollisionObject3D, center: Vector3, radius: float, tall: float) -> CollisionShape3D:
	var mesh := CylinderShape3D.new()
	mesh.radius = radius
	mesh.height = tall
	return piece(parent,center,mesh)


static func strut(parent: CollisionObject3D, a: Vector3, b: Vector3, radius: float) -> CollisionShape3D:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = radius*2 + a.distance_to(b)
	var result := piece(parent,(a+b)*.5,shape)
	result.basis = Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	return result
