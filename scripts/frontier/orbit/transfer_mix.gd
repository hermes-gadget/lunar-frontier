extends Node
## Halcyon instrumentation. An attached pickup, a remote console or a
## radio receiver. The camera never becomes a microphone in free space.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
const CLIPS:={
	"dog":preload("res://assets/audio/flight/dog.ogg"),
	"valve":preload("res://assets/audio/flight/valve.ogg"),
	"hoist":preload("res://assets/audio/flight/hoist.ogg"),
	"clamp":preload("res://assets/audio/flight/clamp.ogg"),
	"collar":preload("res://assets/audio/flight/collar.ogg"),
	"engine":preload("res://assets/audio/flight/engine.ogg"),
	"latch":preload("res://assets/audio/effects/latch.wav"),
	"crane":preload("res://assets/audio/effects/crane.wav"),
	"line":preload("res://assets/audio/effects/pressure_release.wav"),
	"check":preload("res://assets/audio/effects/scan.wav"),
	"key":preload("res://assets/audio/effects/select.wav")
}
# Time, instrument, playback ratio, gain at source. Opposite shoes
# separate a few frames apart. No shipboard feed on the lunar receiver.
const DEPARTURE:=[
	[.165,"valve",.86,-11.],[.38,"line",1.27,-17.],
	[1.21,"dog",.91,-9.],[1.39,"dog",1.07,-13.],
	[1.69,"hoist",1.46,-10.],[3.27,"latch",.74,-16.],
	[4.89,"clamp",.8,-8.],[5.086,"clamp",.94,-12.],
	[5.15,"valve",1.22,-14.],[5.41,"key",.93,-9.],
	[10.58,"check",1.18,-13.],[17.85,"valve",.78,-15.],
	[18.55,"engine",.95,-7.],[19.03,"key",1.04,-8.],
	[20.08,"check",1.,-12.],[27.44,"key",.89,-10.],
	[29.62,"check",.84,-13.]
]
const DOCK:=[
	[3.56,"key",.91,-11.],[6.2,"clamp",.78,-7.],
	[6.57,"dog",.91,-10.],[6.83,"dog",1.12,-12.],
	[7.82,"collar",1.1,-10.],[8.52,"valve",.96,-9.],
	[8.86,"line",.89,-18.],[12.31,"valve",1.28,-11.],
	[12.68,"collar",.93,-12.],[14.26,"latch",.8,-11.],
	[14.55,"clamp",.73,-8.],[15.22,"check",1.06,-13.]
]
# The 54 s drive reverses at 27 s. The elbow reaches full travel
# near 24 s. Only a powered, extended service berth has this mechanism.
const DRIVE:=[
	[.37,"dog",.74,-19.],[.66,"crane",.93,-12.],
	[12.31,"hoist",.71,-21.],[23.82,"collar",.94,-19.],
	[24.34,"valve",.85,-21.],[29.51,"valve",1.08,-21.],
	[30.07,"dog",.89,-19.],[35.22,"crane",1.14,-14.],
	[41.77,"latch",.88,-21.],[52.76,"clamp",.68,-21.]
]
var _control
var _film
var _timeline:Array
var _free:Array[AudioStreamPlayer]=[]
var _active:Dictionary[int,AudioStreamPlayer]={}
var _last:=-1.
var _duck:=0.


func bind(o)->void:
	if _control:return
	_control=o
	name="TransferPickups"
	o.add_child(self)


func start(film)->void:
	stop()
	_film=film
	match film.scene:
		"departure":_timeline=DEPARTURE
		"dock":_timeline=DOCK
		"build":
			_timeline=[]
			# A current job is a still inspection. Never sound a
			# completed pressure lock on unfinished hardware.
			if film._building>=0.:return
			var n:int=film._sections if film.replay else 1
			var span:float=(9. if film.replay else 5.)/n
			for i in n:
				var at:=i*span
				_timeline.append([at+.07*span,"crane",1.37,-15.])
				_timeline.append([at+.67*span,"clamp",.86+i*.065,-10.])
				_timeline.append([at+.865*span,"dog",1.15-i*.058,-14.])


func _drop(i:int)->void:
	var pickup:=_active[i]
	pickup.stop()
	pickup.stream=null
	_free.append(pickup)
	_active.erase(i)


func stop()->void:
	for i:int in _active.keys():_drop(i)
	_timeline=[]
	_last=-1.
	_film=null
	_duck=0.


func _play(i:int,clip:AudioStream,bus:StringName,rate:float,db:float,at:float)->void:
	if _free.is_empty():
		var player:=AudioStreamPlayer.new()
		add_child(player)
		_free.append(player)
	var input:AudioStreamPlayer=_free.pop_back()
	_active[i]=input
	input.bus=bus
	input.stream=clip
	input.pitch_scale=rate
	input.volume_db=db
	input.play(at)


func _trim(view:String,kind:String,t:float)->float:
	var radio:=kind=="key" or kind=="check"
	if view=="surface":return -9. if radio else -100.
	if view=="yard":return 0.
	if view=="mission":
		if radio:return 0.
		# Remote chamber pressure pickup. Fade with the last tracked
		# image as the optical head breaks lock at the horizon.
		if kind=="engine":
			return -4.-10.*(1.-smoothstep(18.55,19.81,t))-55.*smoothstep(24.,27.35,t)
		return -7.
	return -100. if radio else _attached(t)


func _attached(t:float)->float:
	if _film.scene=="departure":return -80.*smoothstep(5.16,5.78,t)
	if _film.scene=="dock" and (t<6.2 or t>15.32):return -100.
	return 0.


func _render(events:Array,t:float,view:String,gain:float)->void:
	var elapsed:=t-_last
	if elapsed<0. or elapsed>.45:
		for i:int in _active.keys():_drop(i)
	var speaking:bool=_control.w.channel.current!=""
	_duck=-12. if speaking else move_toward(_duck,0.,maxf(elapsed,0.)*18.)
	_last=t
	for i in events.size():
		var row:Array=events[i]
		var key:String=row[1]
		var rate:float=row[2]
		var offset:float=(t-row[0])*rate
		var clip:AudioStream=CLIPS[key]
		var db:float=row[3]+gain+_duck+_trim(view,key,t)
		var radio:=key=="key" or key=="check"
		if offset<0. or offset>=clip.get_length() or db< -64. or (radio and speaking):
			if i in _active:_drop(i)
			continue
		if i in _active:
			_active[i].volume_db=db
			continue
		var bus:=&"Machinery"
		if radio:bus=&"Radio"
		elif key=="engine":bus=&"Vehicles"
		# Reconnect a sustained pickup at the stream offset. Never
		# retrigger missed transients after a seek or change of view.
		if offset<.19 or clip.get_length()>2.:
			_play(i,clip,bus,rate,db,offset)


func sample(seconds:float)->void:
	if not is_instance_valid(_film) or not is_finite(seconds):return
	_render(_timeline,seconds,_film.view,-2. if _film.replay else 0.)


func yard()->void:
	if _film:return
	var o=_control
	var id:int=o.voyage.anchor
	if (o.where!="orbit" or o.room.eva or o._advance>0. or o.voyage.yard<2
			or not o.station.online(id) or not id in o.station.modules):
		if _last>=0.:stop()
		return
	var frame:=P.location(o.station.modules[id])
	var range_m:=frame.origin.distance_to(o.room.at)
	# Attenuation through cabin joints, without a spatial emitter.
	if range_m>46.:
		if _last>=0.:stop()
		return
	_render(DRIVE,fposmod(o.age(),54.),"yard",-25.*smoothstep(11.,46.,range_m))
