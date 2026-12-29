extends "res://tests/frontier/roadheader.gd"
## A field shortcut may use a free key. An assigned key belongs to the
## configured action, including while projecting a piece or a Mole pass.
const MOVE:={"north":KEY_UP,"south":KEY_DOWN,"west":KEY_LEFT,"east":KEY_RIGHT}
const Figure:=preload("res://scripts/frontier/ui/manual/figures.gd")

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

func _scanner_event(controller:bool,code:int,down:=true)->void:
	if controller:
		var e:=InputEventJoypadButton.new()
		e.button_index=code as JoyButton
		e.pressed=down
		_send(e)
	elif code<0:
		var e:=InputEventMouseButton.new()
		e.button_index=(-code) as MouseButton
		e.pressed=down
		_send(e)
	else:_press(code as Key,down)

func _survey_pair(controller:bool,trigger:int,cancel:int,seams:int,stock:int)->void:
	controls.reset()
	controls.rebind("survey",trigger,controller)
	controls.rebind("back",cancel,controller)
	var seam_label:String=controls.PAD_LABELS[seams] if controller else OS.get_keycode_string(seams as Key)
	var stock_label:String=controls.PAD_LABELS[stock] if controller else OS.get_keycode_string(stock as Key)
	var pair:=seam_label+" / "+stock_label
	w.wheel.seam=false
	w.pulse=0.
	for code in [cancel,seams,stock]:
		_scanner_event(controller,trigger)
		w.elapsed+=.25
		w.wheel._process(0.)
		check(w.wheel.visible and w.wheel.materials,"Survey held "+pair)
		check(Figure.binding(w.book,"seams")==seam_label and Figure.binding(w.book,"stock")==stock_label,"Manual controls "+pair)
		_scanner_event(controller,code)
		if code==seams and not controller:_press(code,true,true)
		_scanner_event(controller,code,false)
		if code==seams:check(w.wheel.visible and w.wheel.seam,"Seams toggled once "+pair)
		_scanner_event(controller,trigger,false)
		check(w.wheel.pressed_at<0. and not w.wheel.visible,"Wheel released "+pair)
		if code==cancel:check(not w.wheel.seam and not w.book.visible and w.pulse==0.,"Cancel without scanning "+pair)
		if code==seams:check(w.pulse>0.,"Release commits scan "+pair)
		if code==stock:
			check(w.book.visible and w.book.page=="sources" and w.book.context.item=="zircon" and w.pulse==0.,"Find stock without scanning "+pair)
			w.book.close()
		w.pulse=0.
	w.wheel.seam=false
	_scanner_event(controller,trigger)
	_scanner_event(controller,trigger,false)
	check(("Hold "+controls.hint("survey")+" + "+stock_label+" ") in w.visor.sub,"Stock prompt "+pair)

func _scanner()->void:
	w.career.era=4
	w.pilot.preferred="zircon"
	var id:=w.next_id
	w.make_cache({"zircon":1},w.actor.position+Vector3.RIGHT*2.)
	_survey_pair(false,KEY_G,-MOUSE_BUTTON_RIGHT,KEY_TAB,KEY_F)
	_survey_pair(false,KEY_F,KEY_TAB,KEY_R,KEY_G)
	_survey_pair(false,KEY_TAB,KEY_F,KEY_G,KEY_R)
	_survey_pair(false,KEY_TAB,KEY_G,KEY_R,KEY_F)
	_survey_pair(true,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_Y)
	_survey_pair(true,JOY_BUTTON_Y,JOY_BUTTON_X,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER)
	_survey_pair(true,JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_LEFT_SHOULDER)
	_survey_pair(true,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_Y,JOY_BUTTON_X,JOY_BUTTON_RIGHT_SHOULDER)
	w.remove_cache(id)
	controls.reset()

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
	if w.book.current().get("id")=="oxy_station":_tap(KEY_DOWN)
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
	_scanner()
	_pass()
	w.free()
	mix.stand_down()
	mix.queue_free()
	await process_frame
	print("%d field shortcut checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)
