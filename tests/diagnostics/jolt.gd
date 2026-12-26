extends SceneTree
## Standalone physics timing control. Can run verbatim on an empty Godot 4.8 project.
## Arguments after -- are tick count, active or blank, optional microseconds per tick.

var orb:=RigidBody3D.new()
var ground:=StaticBody3D.new()
var ticks:=0
var earliest:=0
var limit:=6000
var direct:=false
var pace:=0


func _initialize() -> void:
	var params:=OS.get_cmdline_user_args()
	if params.size():limit=int(params[0])
	if params.size()>1:direct=params[1]=="blank"
	if params.size()>2:pace=int(params[2])
	if not direct:
		var c:=CollisionShape3D.new()
		var p:=CollisionShape3D.new()
		c.shape=SphereShape3D.new()
		p.shape=WorldBoundaryShape3D.new()
		orb.position=Vector3.UP*2.
		orb.can_sleep=false
		orb.add_child(c)
		ground.add_child(p)
		root.add_child(orb)
		root.add_child(ground)
	earliest=Time.get_ticks_msec()
	print("CONTROL ",limit," empty=",direct," pace=",pace)


func _physics_process(_dt:float) -> bool:
	ticks+=1
	if pace:OS.delay_usec(pace)
	if ticks%1000==0:print("tick ",ticks,"  ",Time.get_ticks_msec()-earliest," ms")
	if ticks<limit:return false
	var ok:bool=direct or absf(orb.position.y-.5)<.02
	print("Result ",ok,"  y=",orb.position.y,"  ",Time.get_ticks_msec()-earliest," ms")
	orb.free()
	ground.free()
	quit(0 if ok else 1)
	return false
