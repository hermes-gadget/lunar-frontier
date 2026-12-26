extends "res://tests/visual/footprints.gd"
## Change only the suit's visibility between the paired shadow captures.
## The mast and its supply are a fixture. Player position is from the walk.
const Body:=preload("res://scripts/crew/field_body.gd")


func articulation() -> void:
	var suit=game.silhouette
	check(suit.legs.size()==22 and suit.arms.size()>=80,"Bind the eleven stance joints and the glove chains")
	var miss:=0.
	for i in range(0,suit.legs.size(),2):
		var p:Vector3=suit.skeleton.get_bone_global_pose(suit.legs[i+1]).origin
		var q:Vector3=game.lower.rig.get_bone_global_pose(suit.legs[i]).origin
		miss=maxf(miss,p.distance_to(q))
	check(miss<.0003,"Shadow follows both ankles and knees within 0.3 mm")
	if game.hands.visible:
		for i in range(0,suit.arms.size(),2):
			check(suit.skeleton.get_bone_pose(suit.arms[i+1]).is_equal_approx(
				game.hands.skeleton.get_bone_pose(suit.arms[i])),"Arm channel "+str(i))


func shadow() -> void:
	var sun:Vector3=game.valley.lighting.direction
	var direction:=Vector3(-sun.x,0.,-sun.z).normalized()
	var suit=game.silhouette
	await face(game.actor.position+direction*3.26)
	await tick(22)
	check(suit.view==Body.View.SHADOW and suit.visible,"Walk in sunlight with shadow")
	if failed:return
	print("Direct light ",sun," shadow ",direction," cut ",game.valley.lighting.sun.shadow_caster_mask)
	for key in Body.EVA:
		var part:MeshInstance3D=suit._layers[key]
		check(part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"No visible double "+str(key))
		check((part.layers&game.lamp.shadow_caster_mask)==0,"Helmet beam can leave shell")
	articulation()
	var taa:=root.use_taa
	root.use_taa=false
	capture("cast")
	suit.hide()
	capture("bare")
	suit.show()
	root.use_taa=taa
	tap(KEY_G)
	await tick(34)
	articulation()
	capture("reader")
	await face(game.actor.position+direction*.19)
	await tick(11)
	articulation()
	check(game.lower.visible,"Inspect the suit and cast from above")
	capture("tread")
	await face(game.actor.position+direction*3.26)
	await tick(6)
	key(KEY_W,true)
	await tick(105)
	articulation()
	capture("step")
	tap(KEY_SPACE)
	await tick(46)
	articulation()
	capture("loft")
	key(KEY_W,false)
	await tick(162)
	check(game.actor.is_on_floor(),"Land after push")
	tap(KEY_F)
	await tick(20)
	check(game.lamp.visible,"Helmet lamp on")
	capture("lamp")
	tap(KEY_F)
	button(MOUSE_BUTTON_LEFT,true)
	await tick(23)
	check(suit.player.is_playing() and not game.hands.visible,"Relax arms while looking through optics")
	check(game.lower.probes==0,"Zoomed shadow follows the collision plane")
	button(MOUSE_BUTTON_LEFT,false)
	await tick(23)
	check(not suit.player.is_playing() and game.hands.visible,"Restore gloves after zoom")
	articulation()


func survey_mast() -> void:
	var feet:Vector3=game.actor.position
	var y=game.yard
	var mast:int=y.construct("mast",Vector3(9.,0.,-11.),0.)
	var store:int=y.construct("battery",Vector3(9.5,0.,-16.),0.)
	if mast<0 or store<0:
		fail(y.last_error)
		return
	check(y.wire(mast,store)>0,"Cable from bank")
	y.units[store].energy=1.3
	for sample in 65:
		await tick(6)
		if y.units[mast].powered:break
	var tool=game.fabricator
	check(tool.use_mast(mast),"Energised mast")
	if failed:return
	tool.pivot=feet
	tool.heading=game.actor.yaw+PI
	tool.height=9.
	tool._tilt=-.50
	await tick(38)
	var suit=game.silhouette
	check(suit.visible and suit.view==Body.View.SURVEY,"Engineer at base of relay")
	check(not game.hands.visible and not game.lower.visible,"No floating gloves in the survey camera")
	check(game.lower.probes>=4 and game.lower.probes<=6,"Survey sees actual boot plants")
	articulation()
	capture("observer")
	tool.heading+=PI*.66
	await tick(46)
	capture("pack")
	for key in Body.EVA:
		check(suit._layers[key].cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"Mast sees "+str(key))
	tool.leave_mast()
	await tick(5)
	check(suit.view==Body.View.SHADOW and game.hands.visible,"Return to helmet view")
	capture("helmet")


func _run() -> void:
	await leave_ship()
	if not failed:await shadow()
	if not failed:await survey_mast()
	print("Projection. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
