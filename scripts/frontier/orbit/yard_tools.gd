extends RefCounted
## Presentation only. Positions are world metres in the active orbital
## viewport. The host selects the socket, advances the job and owns stock.
const Assembly := preload("res://scripts/frontier/orbit/structure_module.gd")
const Suit := preload("res://scripts/frontier/orbit/yard_tools_suit.gd")
const Crane := preload("res://scripts/frontier/orbit/yard_tools_crane.gd")


static func make(quality: int) -> Node3D:
	var rig := Assembly.new()
	rig.configure("yard_tools",quality,false)
	var suit := Suit.new()
	suit.unit = rig
	suit.install()
	rig.set_meta(&"suit_view",suit)
	var arm := Crane.new()
	arm.unit = rig
	arm.install()
	rig.set_meta(&"socket_crane",arm)
	rig.sample(0.,true)
	return rig


static func eva(rig: Node3D, camera: Camera3D, anchor: Vector3, velocity: Vector3,
		t: float, firing: bool, active: bool = true) -> void:
	var suit := rig.get_meta(&"suit_view") as Suit
	suit.show_suit(camera,anchor,velocity,t,firing,active)


static func crane(rig: Node3D, socket: Transform3D, progress: float,
		module: Node3D = null) -> Transform3D:
	# Z+ points out of the fixed face. The standard incoming part's Z+
	# faces back toward that seam. To mate a lateral pressure throat,
	# omit module and postmultiply the returned basis by the quarter turn.
	var arm := rig.get_meta(&"socket_crane") as Crane
	var pose := arm.present(socket,progress)
	if module:
		if module.is_inside_tree():module.global_transform = pose
		else:module.transform = pose
	return pose


static func lens(socket: Transform3D, side: float = 1.) -> Transform3D:
	# A free camera can ease into either of these two inspection views.
	# A small upward margin keeps the raised elbow and ferry in shot.
	var eye := Vector3(25.6 if side>=0. else -26.8,11.8,23.1)
	var centre := Vector3(-1.49,3.86,9.61)
	return socket*Transform3D(Basis.looking_at(centre-eye,Vector3.UP),eye)


static func stow(rig: Node3D) -> void:
	var arm := rig.get_meta(&"socket_crane") as Crane
	arm.stow()
