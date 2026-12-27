extends MultiMeshInstance3D
## Splitter debris. Vacuum trajectories are analytic between impacts. The
## local ground is resampled at impact, including any newly graded bed.
const GRAVITY:=1.62
const DOWN:=Vector3(0.,-GRAVITY,0.)
var field:Object
var chips:Array[Dictionary]=[]
var elapsed:=0.


func begin(geology,clast:Dictionary,detail:int) -> void:
	launch(geology.field,geology.meshes[9*geology.GROUP],geology.material,clast,detail)


func launch(ground:Object,mesh:Mesh,surface:Material,clast:Dictionary,detail:int) -> void:
	name="Splitter fragments"
	field=ground
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(clast.id)
	var size:float=clast.width
	var count:int=[25,49,91,146][clampi(detail,0,3)]
	# Reuse the split-basalt fragment mesh, local light response and
	# source albedo. A surface cut consumes suit charge, never ore.
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=mesh
	multimesh.instance_count=count
	material_override=surface
	var centre:Vector3=clast.position
	for i in count:
		var radius:=clampf(size*(.012+.115*pow(rng.randf(),5.)),.018,.32)
		var radial:=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		var p:=centre+radial*rng.randf_range(.014,.28)*size
		p.y=maxf(field.height(p.x,p.z)+radius*.38,centre.y+rng.randf_range(.03,.37)*size)
		var lift:=rng.randf_range(.32,2.1)*(1.-radius*.86)
		var v:=radial*rng.randf_range(.21,1.83)+Vector3.UP*lift
		chips.append({"p":p,"v":v,"size":radius,"axis":(radial+Vector3.UP*rng.randf_range(-1.,1.)).normalized(),
			"spin":rng.randf_range(-6.,6.),"settled":false,"rebounds":0})
		multimesh.set_instance_color(i,Color(clast.tint)*rng.randf_range(.71,1.12))
	custom_aabb=AABB(centre-Vector3(14,5,14),Vector3(28,14,28))
	advance(0.)


func advance(dt:float) -> void:
	elapsed+=dt
	if elapsed>=6.:
		queue_free()
		return
	var shrink:=1.-smoothstep(4.4,6.,elapsed)
	for i in chips.size():
		var chip:Dictionary=chips[i]
		if not chip.settled:
			var p:Vector3=chip.p+chip.v*dt+DOWN*(dt*dt*.5)
			var v:Vector3=chip.v+DOWN*dt
			var floor_y:float=field.height(p.x,p.z)
			if p.y<floor_y and v.y<=0.:
				p.y=floor_y
				chip.rebounds+=1
				v=v.bounce(field.up(p.x,p.z,.6))*.28
				if v.y<.12 or chip.rebounds>1:
					chip.settled=true
					chip.spin=0.
			chip.p=p
			chip.v=v
		var rotation_angle:float=chip.get("angle",0.)+chip.spin*dt
		chip.angle=rotation_angle
		var spin:=Basis(chip.axis,rotation_angle)
		multimesh.set_instance_transform(i,Transform3D(spin.scaled(Vector3.ONE*(chip.size*shrink)),chip.p))


func _physics_process(dt:float) -> void:
	advance(dt)
