extends RefCounted
## Double-skinned platform roofs. The panel is an existing pressure pane
## turned so its weather face points up. The external truss clears the
## 2.36 m collar and stays inside the nominal envelope between decks.
const Hearth:=preload("res://scripts/structures/hearth.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const ROOMS:=["concourse","portico","skybridge"]
const PALETTE:=[Color("e9e5d7"),Color("464f55"),Color("cd6525"),Color("b18153")]
static var _cache:={}

static func _rail(at:Vector3,to:Vector3,width:float,depth:float)->Transform3D:
	var delta:=to-at
	var side:=delta.normalized()
	var axis:=Vector3.UP if absf(side.y)<.94 else Vector3.BACK
	var back:=side.cross(axis).normalized()
	var frame:=Basis(side*delta.length(),back.cross(side)*width,back*depth)
	return Transform3D(frame,at.lerp(to,.5))

static func _bank(root:Node3D,paint:int,units:Array)->void:
	if not units:return
	if not _cache.has(paint):
		var box:=BoxMesh.new()
		box.size=Vector3.ONE
		var coating:=StandardMaterial3D.new()
		coating.albedo_color=PALETTE[paint]
		coating.metallic=.65 if paint==3 else .27
		coating.roughness=.34 if paint==3 else .55
		box.material=coating
		_cache[paint]=box
	var shapes:=MultiMesh.new()
	shapes.transform_format=MultiMesh.TRANSFORM_3D
	shapes.mesh=_cache[paint]
	shapes.instance_count=units.size()
	for k in units.size():shapes.set_instance_transform(k,units[k])
	var batch:=MultiMeshInstance3D.new()
	batch.name="Frame_"+str(paint)
	batch.multimesh=shapes
	batch.layers|=Hearth.LIGHT_MASK|Hearth.REFLECTION_SOURCE
	batch.visibility_range_end=145. if paint<2 else 60.
	root.add_child(batch)

static func vault(view,top:Node3D,kind:String,size:Vector3)->void:
	var wide:bool=kind=="concourse"
	var spans:=roundi(size.z/4.)
	for j in spans:
		var centre:=Vector3(0.,-.14,4.*j-size.z*.5)
		var panel:MeshInstance3D=view._draw(top,"BayWindow" if wide else "Glass",centre)
		panel.rotation.x=PI*.5
	Solid.box(Solid.fixed(top,"PressureGlass"),Vector3(0,-.13,0),Vector3(size.x,.26,size.z))
	var white:=[]
	var steel:=[]
	var orange:=[]
	var copper:=[]
	var rx:=size.x*.5
	var rz:=size.z*.5
	for sign_x:float in [-1.,1.]:
		var x:=sign_x*(rx-.19)
		white.append(_rail(Vector3(x,-.29,-rz),Vector3(x,-.29,rz),.26,.22))
		steel.append(_rail(Vector3(x,-3.87,-rz),Vector3(x,-3.87,rz),.22,.21))
		orange.append(_rail(Vector3(x-sign_x*.12,-.35,-rz),Vector3(x-sign_x*.12,-.35,rz),.046,.032))
		for link in 2:
			var at:=Vector3(x-sign_x*.17,-.30-link*.088,0.)
			copper.append(_rail(at+Vector3.FORWARD*rz,at+Vector3.BACK*rz,.05,.05))
		for j in spans:
			var z:=-rz+j*4.
			for s:float in [-1.,1.]:
				var end:=Vector3(x,-.29,z+2.+s*1.95)
				var knee:=Vector3(x,-1.3,end.z)
				steel.append(_rail(knee,end,.13,.13))
				white.append(_rail(knee,end-Vector3(0,0,.94*s),.14,.12))
				orange.append(_rail(knee+Vector3.UP*.18,knee+Vector3.UP*.37,.155,.155))
				for clamp in 2:
					var a:=Vector3(x-sign_x*.17,-.51,end.z-s*(.41+clamp*.85))
					steel.append(_rail(a,a+Vector3.UP*.292,.05,.1))
			if not wide:
				white.append(_rail(Vector3(x,-3.79,z+.15),Vector3(x,-.39,z+2.),.115,.13))
				white.append(_rail(Vector3(x,-.39,z+2.),Vector3(x,-3.79,z+3.85),.115,.13))
		var floor_x:=sign_x*(rx-.48)
		orange.append(_rail(Vector3(floor_x,-3.985,-rz),Vector3(floor_x,-3.985,rz),.016,.054))
		for i in int(size.z):
			var point:=Vector3(floor_x,-3.983,i-rz+.06)
			orange.append(_rail(point,point+Vector3.RIGHT*.14*sign_x,.016,.039))
	for k in range(1,spans):
		var z:=-rz+k*4.
		white.append(_rail(Vector3(-rx,-.26,z),Vector3(rx,-.26,z),.25,.19))
		steel.append(_rail(Vector3(-rx,-.41,z),Vector3(rx,-.41,z),.065,.135))
	_bank(top,0,white)
	_bank(top,1,steel)
	_bank(top,2,orange)
	_bank(top,3,copper)
