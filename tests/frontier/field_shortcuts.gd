extends "res://tests/frontier/roadheader.gd"
## A field shortcut may use a free key. An assigned key belongs to the
## configured action, including while projecting a piece or a Mole pass.
const MOVE:={"north":KEY_UP,"south":KEY_DOWN,"west":KEY_LEFT,"east":KEY_RIGHT}

func _send(e:InputEvent)->void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	controls.observe(e,not w.book.visible and w.wheel.pressed_at<0.)
	w.input(e)

func _press(k:Key,down:=true,repeat_key:=false)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=down
	e.echo=repeat_key
	_send(e)

func _tap(k:Key)->void:
	_press(k)
	_press(k,false)

func _wheel(choice:String)->void:
	_press(KEY_Q)
	var i:=w.wheel.options.find(choice)
	check(i>=0,"Wheel offers "+choice)
	_tap((KEY_1+i) as Key)
	_press(KEY_Q,false)

func _field()->void:
	for pair in [["north",KEY_C],["run",KEY_T],["slow",KEY_DELETE]]:
		controls.rebind(pair[0],pair[1],false)
		_press(pair[1])
		check(controls.held(pair[0]),"Active binding "+pair[0])
		check(not w.book.visible and not w.work.tool,"No extra field action for "+pair[0])
		_press(pair[1],false)
		if w.book.visible:w.book.close()
		if w.work.tool:w.work.cancel()
	for wheel in [true,false]:
		if not wheel:controls.reset()
		for pair in [["craft",KEY_C],["links",KEY_T],["dismantle",KEY_DELETE]]:
			if wheel:_wheel(pair[0])
			else:_tap(pair[1])
			if pair[0]=="dismantle":
				check(w.work.tool=="dismantle","Salvage remains available")
				w.work.cancel()
			else:
				check(w.book.visible and w.book.page==pair[0],"Can open "+pair[0])
				w.book.close()

func _hotbars()->void:
	_tap(KEY_B)
	_tap(KEY_1)
	check(w.pilot.hotbar.get(1)=="hearth","Save a projection to slot one")
	w.book.close()
	for pair in [["north",KEY_1],["west",KEY_H],["east",KEY_PAGEUP],["south",KEY_BRACKETRIGHT]]:
		controls.rebind(pair[0],pair[1],false)
		_press(pair[1])
		check(controls.held(pair[0]) and not w.work.tool and not w.book.visible and w.pilot.bars.active==0,"Movement owns "+controls.key_name(pair[0]))
		_press(pair[1],false)
	controls.reset()
	_tap(KEY_1)
	check(w.work.kind=="hearth","Free number still equips the design")
	w.work.cancel()

func _walk()->void:
	for op in MOVE:controls.rebind(op,MOVE[op],false)
	for op in MOVE:
		var offset:=w.work.nudge
		var course:=w.work.course.duplicate()
		_press(MOVE[op])
		var axis:=controls.walk()
		_press(MOVE[op],true,true)
		check(axis.length()>.95 and controls.held(op),"Walk "+op)
		check(w.work.nudge==offset and w.work.course==course,"Movement never edits "+w.work.tool+" · "+op)
		_press(MOVE[op],false)
	var lit:=w.pilot.lamp
	controls.rebind("light",KEY_UP,false)
	_tap(KEY_UP)
	check(w.pilot.lamp!=lit,"Rebound lamp reaches its own action")
	controls.reset()

func _options(row:String)->void:
	_tap(KEY_Q)
	if not check(w.book.visible and w.book.page=="tools","Tool options"):return
	for i in w.book.rows.size():
		if w.book.rows[i].id==row:
			w.book.choose(i)
			_tap(KEY_RIGHT)
			break
	w.book.close()

func _project()->void:
	w.work.select("place","hearth")
	_tap(KEY_G)
	_walk()
	controls.rebind("east",KEY_RIGHT,false)
	_options("east")
	check(w.work.nudge.is_equal_approx(Vector3.RIGHT*.25),"Menu still moves east with a rebound arrow")
	controls.reset()
	var before:=w.work.nudge
	_tap(KEY_UP)
	check(is_equal_approx(before.distance_to(w.work.nudge),.25),"Free arrow nudges once")
	w.work.cancel()

func _pass()->void:
	w.actor.warp(w.geo.ground(Vector2(22,23)))
	w.career.era=5
	skid=_buy("roadheader",Vector2(16,22))
	if not skid:return
	w.book.open("station",{"id":skid})
	_tap(KEY_ENTER)
	if not check(w.work.tool=="drive","Survey a pass"):return
	_walk()
	controls.rebind("east",KEY_RIGHT,false)
	_options("count")
	check(w.work.course.count==7,"Menu still lengthens the pass")
	controls.reset()
	_tap(KEY_LEFT)
	check(w.work.course.count==6 and "Length" in w.work.footer(),"Free arrow changes length")
	_tap(KEY_UP)
	check(w.work.course.grade==-10,"Free arrow changes gradient")
	_press(KEY_CTRL)
	check("Gradient" in w.work.footer(),"Precision footer names the gradient")
	_tap(KEY_R)
	_press(KEY_CTRL,false)
	check(w.work.course.count==6 and w.work.course.grade==-8 and "Length" in w.work.footer(),"Release Precision restores length hint")
	var e:=InputEventJoypadMotion.new()
	e.axis=JOY_AXIS_TRIGGER_LEFT
	e.axis_value=1.
	_send(e)
	check("Gradient" in w.work.footer() and "D-Left" in w.work.footer(),"Controller precision footer")
	pad(JOY_BUTTON_DPAD_LEFT)
	var release:=InputEventJoypadMotion.new()
	release.axis=JOY_AXIS_TRIGGER_LEFT
	_send(release)
	check(w.work.course.grade==-10 and "Length" in w.work.footer(),"Controller adjusts gradient")
	check(w.geo.revision==0 and not w.net.machines[skid].has("drive"),"Survey did not engage the cutter")

func _run()->void:
	controls.configure()
	root.add_child(mix)
	mix.library.clear()
	_world()
	_field()
	_hotbars()
	_project()
	_pass()
	w.free()
	mix.stand_down()
	mix.queue_free()
	await process_frame
	print("%d field shortcut checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)
