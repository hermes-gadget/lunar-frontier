extends "res://tests/frontier/geo.gd"
## Four tile joins close to the map corners. Cross them, leave the stream
## entirely, then return in reverse order after decoding the save.

func _seam(r:Region,p:Vector3)->void:
	r.follow(p+Vector3.UP*1.5)
	for i in 2:await physics_frame
	for x in [-.125,-.0005,0.,.0005,.125]:
		for z in [-.125,-.0005,0.,.0005,.125]:
			var eye:=p+Vector3(x,2.,z)
			for direction in [Vector3.UP,Vector3.DOWN]:
				var ray:=PhysicsRayQueryParameters3D.create(eye,eye+direction*6.,1)
				var hit:=r.get_world_3d().direct_space_state.intersect_ray(ray)
				var y:=p.y+(4. if direction==Vector3.UP else 0.)
				expect(hit and absf(hit.position.y-y)<.06,"rock contact at %s to %s m · %s"%[eye,y,hit])
			expect(not r.solid(eye) and r.solid(eye-Vector3.UP*2.1) and r.solid(eye+Vector3.UP*2.1),"matching column at "+str(eye))

func _run()->void:
	var region:=Region.new()
	region.configure(115810)
	var points:Array[Vector3]=[]
	var turn:=0
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			var at:=region.ground(Vector2(sx,sz)*7968.)-Vector3.UP*18.
			var op:={"mode":"tunnel","pos":at,"size":Vector3(6,4,16),"yaw":turn*PI*.5}
			var verdict:=region.edit(op)
			expect(verdict.ok and absf(verdict.cut-384.)<.01 and verdict.fill==0.,"entire stroke in solid rock at "+str(at))
			var again:=region.edit(op)
			expect(not again.ok and again.cut==0. and again.fill==0.,"no spoil twice at "+str(at))
			points.append(at)
			turn+=1
			var edge:=region.ground(Vector2(sx,sz)*7996.)-Vector3.UP*8.
			op={"mode":"dig","pos":edge,"size":Vector3.ONE*6.}
			expect(region.edit(op).ok,"inside the perimeter")
			var revision:=region.revision
			for axis:Vector3 in [Vector3.RIGHT*sx,Vector3.BACK*sz]:
				op.pos=edge+axis*1.05
				var rejected:=region.edit(op)
				expect(not rejected.ok and rejected.reason.contains("perimeter") and region.revision==revision,"reject overlap at "+str(op.pos))
	region.set_quality(0)
	root.add_child(region)
	for point in points:await _seam(region,point)
	var save:Dictionary=bytes_to_var(var_to_bytes(region.snapshot()))
	expect(save.edits.size()==8,"only successful edits saved")
	region.free()
	await process_frame
	region=Region.new()
	region.configure(17,1,save)
	region.set_quality(0)
	root.add_child(region)
	points.reverse()
	for point in points:await _seam(region,point)
	region.free()
	await process_frame
	print("%d perimeter and streamed bore checks · %d failures"%[checks,errors])
	quit(1 if errors else 0)
