extends "res://tests/visual/first_light.gd"
## Toggle EVA art in a real field session and keep both tools usable.
func _run() -> void:
	await land_and_unload()
	if game:
		if "--penumbra" in OS.get_cmdline_user_args():
			var sun:DirectionalLight3D=game.valley.lighting.sun
			var initial:=sun.shadow_contact_shadows_blur
			for blur:float in [.15,1.,2.85]:
				sun.shadow_contact_shadows_blur=blur
				check(is_equal_approx(sun.shadow_contact_shadows_blur,blur),"Contact blur "+str(blur))
				capture("blur%d"%roundi(blur*100.))
			sun.shadow_contact_shadows_blur=initial
		if "--contact-study" in OS.get_cmdline_user_args():
			capture("contact_enabled")
			await contact_toggle()
			capture("contact_disabled")
			await contact_toggle()
		await face(game.field.ground(Vector2(39.,-16.))+Vector3.UP*1.3)
		check(game.hands.visible,"First person rig")
		tap(KEY_G)
		await tick(32)
		check(game.hands.activity==&"Survey","Reader opens")
		capture("survey_open")
		if "--penumbra" in OS.get_cmdline_user_args():
			var light:DirectionalLight3D=game.valley.lighting.sun
			light.shadow_contact_shadows_allow=false
			capture("distance_only")
			var earthwork:Dictionary=game.valley.terrain._chunks
			var mode:={}
			for part:MeshInstance3D in earthwork.values():
				mode[part]=part.cast_shadow
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			capture("terrain_masked")
			for part:MeshInstance3D in mode:part.cast_shadow=mode[part]
			light.shadow_contact_shadows_allow=true
		await tick(67)
		await aim_ground(17.,-8.)
		await tool(KEY_1)
		await tick(49)
		check(game.hands.activity==&"Build" and game.fabricator.valid,"Glove frames a valid site")
		capture("build_reader")
		click()
		await tick(21)
		check(game.hands.activity==&"Place" and game.frames==14,"Confirm through hand gesture")
		capture("anchor")
		await tick(250)
		pad(JOY_BUTTON_START)
		await tick(4)
		for i in 3:pad(JOY_BUTTON_DPAD_DOWN)
		pad(JOY_BUTTON_A)
		await tick(5)
		check(root_app.settings.visible,"Open preferences from pause")
		for i in 2:pad(JOY_BUTTON_LEFT_SHOULDER)
		pad(JOY_BUTTON_DPAD_UP)
		pad(JOY_BUTTON_DPAD_LEFT)
		await tick(6)
		check(not root_app.options.data.view_hands,"Hide in Access")
		capture("hands_access")
		pad(JOY_BUTTON_X)
		await tick(7)
		pad(JOY_BUTTON_START)
		await tick(8)
		check(not paused and game.free_look and not game.show_hands and not game.hands.visible,"Preference applied")
		tap(KEY_G)
		await tick(32)
		check(not game.hands.visible and game.overlay.scan>0.,"Survey remains available")
		capture("survey_clear")
	print("Wrist reader and access. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))


func contact_toggle() -> void:
	var previous:bool=game.valley.lighting.sun.shadow_contact_shadows_allow
	pad(JOY_BUTTON_START)
	await tick(4)
	for i in 3:pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	await tick(5)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	for i in root_app.options.QUALITY_KEYS.find("contact"):pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_DPAD_RIGHT)
	await tick(4)
	pad(JOY_BUTTON_X)
	await tick(7)
	pad(JOY_BUTTON_START)
	await tick(9)
	check(game.valley.lighting.sun.shadow_contact_shadows_allow!=previous,"Apply contact setting")
