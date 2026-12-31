extends Node3D
## Fluted cryo-safe canisters, a lifting bed and side-mounted belt locks.
## The demountable centre box travels with the load, independent of the bed.
const Holds:=preload("res://scripts/frontier/industry/holds.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
var shell:=Node3D.new()
var lamps:=MultiMeshInstance3D.new()
var gates:=[]
var items:Dictionary
var body:CollisionShape3D

func build(tools,m:Dictionary,catalogue:Dictionary,preview:bool)->void:
	items=catalogue
	var size:Vector3=m.size
	var crate:bool=m.kind=="field_crate"
	var lift:bool=m.kind=="cargo_bay"
	var cradle:bool=m.kind=="cradle"
	var shelf:bool=m.kind=="warehouse"
	var x:=size.x*.5
	var z:=size.z*.5
	var h:=size.y
	var floor_y:=.14 if crate else .46
	var base:=Solid.fixed(self,"Cargo bed")
	Solid.box(base,Vector3.UP*floor_y*.5,Vector3(size.x-.06,floor_y,size.z-.06))
	var container:=Solid.fixed(shell,"Stack frame")
	Solid.box(container,Vector3.UP*(h+floor_y)*.5,Vector3(size.x-.16,h-floor_y,size.z-.16))
	body=container.get_child(0)
	add_child(shell)
	tools.put("box","dark",Vector3.UP*floor_y*.67,Vector3(size.x,floor_y*.66,size.z))
	for s:float in [-1.,1.]:
		for end:float in [-1.,1.]:
			var foot:=Vector3(s*(x-.16),floor_y*.25,end*(z-.16))
			tools.put("tube","rubber",foot,Vector3(.26,floor_y*.5,.26))
			if not crate:tools.put("tube","alloy",foot+Vector3.UP*.086,Vector3(.22,.12,.22))
		if not crate:
			tools.put("box","copper",Vector3(0,.24,s*(z-.015)),Vector3(size.x-.42,.055,.048))
			# Fork guides remain with a vacant stand.
			for u:float in [-.23,.23]:
				tools.put("box","rubber",Vector3(size.x*u,.32,s*z),Vector3(.39,.16,.006))
				tools.put("box","amber",Vector3(size.x*u,.411,s*z),Vector3(.42,.024,.016))
			tools.rod(Vector3(s*(x-.24),.46,-z+.14),Vector3(s*(x-.24),.46,z-.14),.115,"alloy")
		if cradle or lift:
			tools.put("box","cold",Vector3(s*(x-.1),.54,0),Vector3(.18,.28,size.z))
			for v:float in [-.38,.38]:tools.put("box","amber",Vector3(s*(x-.105),.65,size.z*v),Vector3(.21,.34,.24))
	tools.flush(self,not preview)
	var finish:="water" if cradle else "amber" if lift else "cold"
	var bar:=.067 if crate else .13
	var clear:=h-floor_y
	var mid:=floor_y+clear*.5
	var cover:=size-Vector3(.28,floor_y+.12,.29)
	tools.put("box","alloy" if shelf else "shell",Vector3.UP*mid,cover)
	for sign_z:float in [-1.,1.]:
		var front:=sign_z*(z-.116)
		# Pressed channels with an interrupted central double door.
		for sign_x:float in [-1.,1.]:
			var n:=3 if crate else ceili(x/.29)
			for i in n:
				var pos:=Vector3(sign_x*(.265+(x-.53)*i/n),mid,front)
				tools.put("box","frost" if shelf else "shell",pos,Vector3((x-.38)*.73/n,clear-.28,.079))
			var corner:=Vector3(sign_x*(x-.116),mid,sign_z*(z-.116))
			tools.put("box","dark",corner,Vector3(bar,clear,bar))
			for tier:float in [floor_y+.077,h-.077]:
				var point:=Vector3(corner.x,tier,corner.z)
				tools.put("box",finish,point,Vector3(bar*1.48,.15,bar*1.48))
				tools.rod(point+Vector3.UP*.073,point+Vector3.UP*.079,bar*.72,"rubber")
			var lock:=Vector3(sign_x*.108,mid,sign_z*(z-.072))
			tools.rod(lock-Vector3.UP*(clear*.41),lock+Vector3.UP*(clear*.41),.043,"dark")
			for span:float in [-.33,.33]:
				tools.put("box","alloy",lock+Vector3.UP*clear*span,Vector3(.09,bar,.079))
			tools.put("box","amber",lock+Vector3(sign_x*.071,-.085,sign_z*.027),Vector3(.19,.066,.049))
		for tier:float in [floor_y+bar*.5,h-bar*.5]:
			tools.put("box",finish,Vector3(0,tier,front),Vector3(size.x-.22,bar,.117))
		if shelf:
			tools.put("box","dark",Vector3(0,mid,front),Vector3(size.x-.21,.205,.18))
			for i in 8:
				tools.put("box","copper",Vector3((i-3.5)*.85,mid,sign_z*(z-.02)),Vector3(.48,.067,.035))
		if lift:
			for s:float in [-1.,1.]:
				var a:=Vector3(s*.36,mid,sign_z*(z-.05))
				for dh:float in [-1.,1.]:
					tools.rod(a,Vector3(s*(x-.3),mid+dh*clear*.41,a.z),.102,"alloy")
	# Roof rails and a striped pickup collar distinguish the launch hold from above.
	for side:float in [-1.,1.]:
		tools.put("box","alloy",Vector3(0,h-.055,side*(z-.26)),Vector3(size.x-.35,.091,.098))
		if lift or cradle:
			tools.put("box","dark",Vector3(x*side*.59,h-.039,0),Vector3(.24,.078,size.z-.61))
			for i in 6:
				tools.put("box","amber",Vector3(x*side*.59,h+.003,(i-2.5)*(size.z-.63)/6.),Vector3(.24,.015,.14),Basis(Vector3.UP,.29))
		if crate:
			var grip:=Vector3(side*(x-.061),mid,0)
			tools.put("box","cold",grip,Vector3(.12,.22,.57))
			tools.rod(grip+Vector3(side*.06,.048,-.19),grip+Vector3(side*.06,.048,.19),.047,"copper")
			continue
		var mouth:=Vector3(side*(x-.08),1.05,0)
		tools.put("box","dark",mouth,Vector3(.156,1.03,1.28))
		tools.put("box","rubber",mouth+Vector3.RIGHT*side*.081,Vector3(.008,.78,.94))
		for edge:float in [-1.,1.]:
			tools.put("box","alloy",mouth+Vector3.FORWARD*edge*.53,Vector3(.17,.83,.091))
			tools.put("box","amber" if side>0. else "water",mouth+Vector3.UP*edge*.45,Vector3(.17,.055,1.1))
			# Inlet arrows converge, outlet arrows diverge.
			for i in 2:
				var tip:=mouth+Vector3(side*.09,.693+.207*i,0)
				tools.rod(tip,tip+Vector3(0,-side*.129,.25*edge),.06,finish if side>0. else "water")
		var gate:=MeshInstance3D.new()
		gate.mesh=tools._primitive("box","locator")
		gate.scale=Vector3(.022,.066,.94)
		gate.position=mouth+Vector3.RIGHT*side*.093
		gates.append(gate)
		shell.add_child(gate)
	tools.flush(shell,not preview)
	var base_pos:=Vector3(-x*.55,minf(mid+.28,1.65),z-.048)
	var width:=minf(.82,x*.515)
	tools.put("box","index",base_pos,Vector3(width,.205,.086))
	tools.flush(shell)
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=tools._primitive("box","glow")
	mm.instance_count=8
	for i in 8:
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3(width*.078,.095,.009)),base_pos+Vector3(width*(i-3.5)*.116,0,.046)))
	mm.visible_instance_count=0
	lamps.multimesh=mm
	shell.add_child(lamps)
	if not preview:sample(m)

func sample(m:Dictionary)->void:
	var present:=Holds.has_box(m)
	if shell.visible!=present:
		shell.visible=present
		body.set_deferred("disabled",not present)
	if not present:return
	var count:=Holds.used(items,m.stock)
	lamps.multimesh.visible_instance_count=ceili(8.*count/Holds.SLOTS[m.kind])
	for i in gates.size():gates[i].visible=not (m.powered and m.get("feed" if i==0 else "release",true))
