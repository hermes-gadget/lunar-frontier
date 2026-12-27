class_name SuitMix
extends Node
## The exterior is a vacuum. Exterior action is heard over the radio,
## through the boots, or as vibration conducted by the vehicle chassis.
const BUSES := ["Music","Interface","Suit","Vehicles","Machinery","Radio"]
const FACTORY := {"Master":.86,"Music":.6,"Interface":.83,"Suit":.89,
	"Vehicles":.88,"Machinery":.82,"Radio":1.}
const LOOPS := {"cabin":"Machinery","suit":"Suit","motor":"Vehicles","plant":"Machinery"}
const Layer=preload("res://scripts/audio/layer.gd")
const EFFECTS := ["heel_1","heel_2","heel_3","deck_1","deck_2","deck_3",
	"pressure_release","regulator","latch","lock","glove","crane","select","submit","back","scan"]

var music := AudioStreamPlayer.new()
var beds := {}
var stems:Dictionary[String,Layer]={}
var title_bus:Layer
var _fade:Tween
var library := {}
var levels := FACTORY.duplicate()
var _dial := 0
var _step := 0
var _players: Array[AudioStreamPlayer] = []
var _noise := RandomNumberGenerator.new()
var _duck := 1.


func _ready() -> void:
	name = "MissionAudio"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_noise.randomize()
	for channel: String in BUSES:
		if AudioServer.get_bus_index(channel) < 0:
			var i := AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(i,channel)
			AudioServer.set_bus_send(i,"Master")
	if not AudioServer.get_bus_effect_count(0):
		AudioServer.add_bus_effect(0,AudioEffectHardLimiter.new())
	apply_volumes(levels)
	for key: String in EFFECTS:
		library[key] = load("res://assets/audio/effects/"+key+".wav")
	for k in 14:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_players.append(voice)
	add_child(music)
	title_bus=Layer.new(music,"title",&"Music",-3.)
	for key: String in LOOPS:
		var bed := AudioStreamPlayer.new()
		add_child(bed)
		bed.stream = load("res://assets/audio/loops/"+key+".ogg")
		stems[key]=Layer.new(bed,key,LOOPS[key],-72.)
		beds[key] = bed


func apply_volumes(gains: Dictionary) -> void:
	for bus: String in FACTORY:
		var value := clampf(gains.get(bus,FACTORY[bus]),0,1)
		levels[bus] = value
		var i := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(i,linear_to_db(maxf(value,.0002)))
		AudioServer.set_bus_mute(i,value<.001)


func title() -> void:
	if _fade and _fade.is_valid():_fade.kill()
	title_bus.set_gain(-3.)
	if music.playing: return
	music.stream = preload("res://assets/audio/music/highlands.ogg")
	music.play()


func fade_music(seconds: float) -> void:
	if not music.playing: return
	if _fade and _fade.is_valid():_fade.kill()
	_fade=create_tween()
	_fade.tween_method(title_bus.set_gain,title_bus.db,-50.,seconds).set_trans(Tween.TRANS_SINE)
	_fade.tween_callback(music.stop)


func mute_field() -> void:
	for key in beds:
		beds[key].stop()
		stems[key].set_gain(-72.)
	for voice in _players:
		if voice.bus != &"Interface": voice.stop()


func stand_down() -> void:
	# Stop the mixer before destroying the stream resources. The audio
	# driver consumes queued stop requests on a different clock.
	if _fade and _fade.is_valid():_fade.kill()
	for player: AudioStreamPlayer in get_children():
		player.stop()
		player.stream = null
	library.clear()


func one(key: String, bus := "Suit", gain := 0., pitch := 1.) -> void:
	if not library.has(key): return
	var voice := _players[_dial]
	_dial = (_dial+1)%_players.size()
	voice.stop()
	voice.stream = library[key]
	voice.bus = bus
	voice.volume_db = gain
	voice.pitch_scale = pitch
	voice.play()


func pace(on_deck: bool, energy: float) -> void:
	_step = (_step + _noise.randi_range(1,2))%3
	var key := ("deck_" if on_deck else "heel_")+str(_step+1)
	var offset := ([-1.,1.6,3.] if on_deck else [3.6,0.,3.2])[_step] as float
	one(key,"Suit",offset+linear_to_db(maxf(energy,.2)),_noise.randf_range(.91,1.07))


func _blend(key: String, strength: float, dt: float, pitch := 1.) -> void:
	var bed: AudioStreamPlayer = beds[key]
	var target := strength * _duck
	if target > .001 and not bed.playing:
		bed.play()
	if not bed.playing: return
	var stem:Layer=stems[key]
	var level := lerpf(db_to_linear(stem.db),target,1.-exp(-dt*4.))
	stem.set_gain(linear_to_db(maxf(.0001,level)))
	if absf(bed.pitch_scale-pitch)>.0001:
		bed.pitch_scale = lerpf(bed.pitch_scale,pitch,1.-exp(-dt*6.))
	if level<.001 and target<.001: bed.stop()


func surroundings(dt: float, interior: bool, suited: bool, driving: bool,
		speed: float, effort: float, industry: float, duck := false) -> void:
	_duck = .33 if duck else 1.
	_blend("cabin",.67 if interior else (.31 if driving else 0.),dt)
	_blend("suit",.65 if suited else .07,dt,1.+effort*.09)
	var hub := minf(1.,absf(speed)/16.)
	_blend("motor",(.12+.49*sqrt(hub)+.18*absf(effort)) if driving else 0.,
			dt,.59+hub*.86+absf(effort)*.11)
	_blend("plant",clampf(industry,0,1)*.57,dt)
