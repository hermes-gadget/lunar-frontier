extends "res://tests/frontier/field_run.gd"
## Capture the actual field replay and ordinary paid colony saves.
## Two physics ticks per frame. Seeking only suppresses rendering. All
## movement, loading, gear, camera and launch operations still run at 60 Hz.
const OPENING:={
	"02-descent":["down",341],
	"11-geology":["scan",54],
	"12-ore":["cutter",60],
	"14-hearth-plan":["shell",72],
	"15a-liner":["liner",54],
	"15c-admit":["admit",58],
	"16-ramp":["door",84],
	"17-lock":["inside",72]
}

var _args:=OS.get_cmdline_user_args()
var _take:=""
var _wanted:=PackedStringArray()
var _stride_frames:=1
var _start:=-1
var _length:=0
var _first:=0
var _stop:=0
var _last:=-1
var _writes:=0
var _clip:=""
var _roll:FileAccess
var _captured:={}
var _sections:Array[Vector2i]=[]
var _trim:={}
var _section:=-1
var _exposures:={}
var _start_ms:=0

func choose(arg:String,otherwise:String)->String:
	for token in _args:
		if token.begins_with(arg+"="):return token.get_slice("=",1)
	return otherwise

func arm(label:String,count:int)->void:
	if _wanted.size() and not label in _wanted:return
	if _captured.has(label):return
	if _length and not _writes:verify(false,"Empty take "+_clip)
	_clip=label
	_captured[label]=true
	_start=Engine.get_physics_frames()
	_length=count
	_last=-1
	_section=-1
	_writes=0
	print("ARM ",_clip,"   ",_start,"   ",count)

func capture(label:String)->void:
	if _take=="opening" and OPENING.has(label):
		if label=="02-descent":
			w=shell.world
			if _wanted.size() and "down" not in _wanted:return
			arm("down",OPENING[label][1])
			await wait(mini(int(w.descent*60.)-3,OPENING[label][1]*2))
		else:
			arm(OPENING[label][0],OPENING[label][1])
			if label=="11-geology":await wait(24)
			if label=="14-hearth-plan":await wait(29)

func photograph()->void:
	if not _length:return
	var tick:=Engine.get_physics_frames()
	var relative:=tick-_start
	if relative<0 or relative%2!=0:return
	var n:=relative/2
	if n>=_length:
		_length=0
		return
	if n<_first or n>_stop or (n-_first)%_stride_frames:return
	if _trim.has(_clip) and (n<_trim[_clip].x or n>_trim[_clip].y):return
	if _sections:
		var section:=-1
		for i in _sections.size():
			if n>=_sections[i].x and n<=_sections[i].y:
				section=i
				break
		if section<0:return
		if section!=_section:
			_section=section
			_last=-1
	if _last>=0 and not verify(tick-_last==_stride_frames*2,"Unexpected frame gap in "+_clip):return
	_last=tick
	if not _clip or not w:return
	if _writes==0:
		for i in 300:
			w.geo._surface._drain()
			if w.geo._surface._tasks.is_empty():break
			OS.delay_msec(5)
		w._refresh_yard()
	w.visor.queue_redraw()
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	if not _writes or _stride_frames>1:
		for i in (3 if root.use_taa else 1):
			RenderingServer.force_draw(true,1./60.)
	RenderingServer.force_draw(true,1./30.)
	var image:=root.get_texture().get_image()
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	var path:=frames.path_join("%s_%04d.png"%[_clip,n])
	verify(image.save_png(path)==OK,"Write "+path)
	_roll.store_csv_line(PackedStringArray([_clip,str(n),str(tick),str(w.port._voyage.get('seconds',w.elapsed)),str(w.camera.global_position.x),str(w.camera.global_position.y),str(w.camera.global_position.z),str(w.camera.fov)]))
	_writes+=1
	_exposures[_clip]=_writes
	if _writes<=2 or _writes%10==0 or _stride_frames>1:
		print("EXPOSE ",_clip," ",n,"   tick ",tick,"   ",w.camera.global_position,"   ",w.port._voyage.get("seconds",w.elapsed),"   wall ",.001*(Time.get_ticks_msec()-_start_ms))

func paid_flight()->bool:
	var id:int=w.works.nearest("pad",w.actor.position)
	if not verify(id>0 and w.port.flights==2 and w.port.loaded(id) and not w.unlimited,"Use the paid third-flight save"):return false
	await tap(KEY_TAB)
	if not await pick("port") or not await pick("launch"):return false
	if not verify(w.port.in_flight(),"Launch through the programme's spaceport"):return false
	arm("flight",3390)
	while w.port.in_flight() and _length>0 and Engine.get_physics_frames()-_start<2*_stop+6:
		await wait(2)
	_length=0
	if w.port.in_flight():await tap(KEY_E)
	await wait(60)
	return verify(w.port.flights==3 and w.career.era==9,"Reached free play after the paid flight")

func exercise()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-") or not frames or not images:
		printerr("Use a disposable LF_PROFILE and a directory for LF_FRAMES.")
		quit(2)
		return
	_take=choose("--take","opening")
	_wanted=choose("--only","").split(",",false)
	_stride_frames=maxi(1,int(choose("--step","1")))
	_first=maxi(0,int(choose("--first","0")))
	_stop=maxi(_first,int(choose("--last","4000")))
	for item in choose("--trim","").split(",",false):
		var key:=item.get_slice(":",0)
		var window:=item.get_slice(":",1)
		if not key or not window or window.count("-")!=1:
			printerr("Use --trim=scan:1-11,cutter:8-26")
			quit(2)
			return
		_trim[key]=Vector2i(int(window.get_slice("-",0)),int(window.get_slice("-",1)))
	for spec in choose("--sections","").split(",",false):
		var section:=Vector2i(int(spec.get_slice("-",0)),int(spec.get_slice("-",1)))
		if spec.count("-")!=1 or not spec.get_slice("-",0).is_valid_int() or not spec.get_slice("-",1).is_valid_int() or section.x<0 or section.y<section.x or (_sections and _sections.back().y>=section.x):
			printerr("Expected ordered non-overlapping inclusive ranges, for example --sections=50-79,140-169")
			quit(2)
			return
		_sections.append(section)
	if _sections:_stop=mini(_stop,_sections.back().y)
	_start_ms=Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(frames)
	var ledger:=frames.path_join("clock.csv")
	if FileAccess.file_exists(ledger):
		printerr("Choose an empty directory for this take.")
		quit(2)
		return
	_roll=FileAccess.open(ledger,FileAccess.WRITE)
	if not _roll:
		printerr("Cannot write capture clock")
		quit(2)
		return
	_roll.store_line("take,frame,tick,time,x,y,z,fov")
	RenderingServer.render_loop_enabled=false
	process_frame.connect(photograph)
	await cold()
	if _take=="opening":
		seed(48211)
		if not verify(shell.menu.latest=="","Use an empty profile") or not await fresh():finish();return
		w=shell.world
		if _wanted.size()!=1 or _wanted[0]!="down":verify(await first_breath(),"Hearth pressurised by pilot inputs")
	else:
		if not verify(shell.menu.latest!="","Use an ordinary saved colony"):finish();return
		await tap(KEY_ENTER)
		if not await settle():finish();return
		w=shell.world
		if _take=="flight":
			verify(await paid_flight(),"Flight and departure")
		else:
			verify(await field(),"Field action "+_take)
	process_frame.disconnect(photograph)
	_roll.close()
	verify(not _captured.is_empty(),"At least one requested take")
	for label in _wanted:verify(label in _captured,"Missing take "+label)
	for label in _captured:verify(label in _exposures,"Missing frames for "+label)
	if _stride_frames==1:
		if _sections:
			var total:=0
			for section in _sections:total+=section.y-section.x+1
			verify(_exposures.size()==1 and _exposures.get(_clip,0)==total,"Complete selected intervals for "+_clip)
		for label in _trim:
			var wanted:int=_trim[label].y-_trim[label].x+1
			verify(_exposures.get(label,0)==wanted,"Incomplete range "+label)
	print("ROLLS  ",_exposures)
	finish()

func field()->bool:
	var amount:=int(choose("--count","90"))
	await wait(35)
	if _take=="train":
		if not verify(w.freight.train in w.freight.transit.fleet,"Use the occupied Switchback checkpoint"):return false
		var car:Dictionary=w.freight.transit.fleet[w.freight.train]
		var distance:float=car.s
		var cargo:int=car.load
		arm(_take,amount)
		await wait(amount*2+2)
		return verify(car.s>distance and car.load==cargo and cargo>0,"The train carried a load on camera")
	if _take=="line":
		key(KEY_A,true)
		arm(_take,amount)
		await wait(amount*2+2)
		key(KEY_A,false)
		return true
	if _take=="cave":
		var yaw:float=w.actor.yaw
		var pitch:float=w.actor.pitch
		if not w.lamp.visible:await tap(KEY_F)
		await look(yaw-.33,pitch+.07)
		arm(_take,amount)
		for n in amount:
			var t:=float(n)/amount
			await look(yaw-.33+.66*t,pitch+.07-.14*t)
		await wait(2)
		return true
	if _take in ["road","drive"]:
		if not verify(w.freight.driving,"Already in a rolling Kestrel"):return false
		if w.freight.chase!=(_take=="road"):await tap(KEY_V)
		key(KEY_W,true)
		await wait(115)
		arm(_take,amount)
		await wait(amount*2+2)
		key(KEY_W,false)
		return w.freight.driving
	return false
