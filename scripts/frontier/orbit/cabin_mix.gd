extends Node
## Structural pickups feed the cabin intercom. Only attached equipment is
## audible. Resuming a flight restores the active burn at its current offset.
const Signals:=preload("res://scripts/audio/flight_mix.gd").SIGNALS
const RISE:=[
	[0.,"clamp",.95,-10.],[.18,"valve",.9,-11.],[.4,"engine",1.14,-9.],
	[3.6,"dog",.88,-17.],[15.08,"valve",1.26,-18.],[21.57,"hoist",1.43,-14.],
	[24.85,"collar",1.,-8.],[25.57,"dog",.91,-13.]]
const LOWER:=[
	[.02,"valve",1.,-10.],[.18,"dog",.94,-8.],[.71,"collar",1.08,-10.],
	[4.91,"valve",.81,-16.],[11.3,"engine",1.08,-10.],
	[18.54,"hoist",1.72,-18.],[21.52,"clamp",1.12,-9.]]
var _voices:Array[AudioStreamPlayer]=[]
var _slot:=0
var _events:=[]
var _next:=0
var _burn:AudioStreamPlayer
var _pulse:=0.
var _overshoot:=0.
var _foot:=0.
var _heel:=0
var _rail:=false
var _beat:=0.
var _lift:=false
var _near_air:=false

func _ready()->void:
	for i in 5:
		var input:=AudioStreamPlayer.new()
		input.bus=&"Machinery"
		_voices.append(input)
		add_child(input)
	_burn=_voices[4]
	_burn.bus=&"Vehicles"

func cue(row:Array,age:=0.)->void:
	var clip:AudioStream=Signals[row[1]]
	var offset:float=age*row[2]
	if offset>=clip.get_length():return
	var engine:bool=row[1]=="engine"
	var voice:=_burn if engine else _voices[_slot]
	if not engine:_slot=(_slot+1)%4
	voice.stop()
	voice.stream=clip
	voice.pitch_scale=row[2]
	voice.volume_db=row[3]
	voice.play(offset)

func start(up:bool,time:float)->void:
	quiet()
	_events=RISE if up else LOWER
	_next=0
	while _next<_events.size() and time>=_events[_next][0]:
		cue(_events[_next],time-_events[_next][0])
		_next+=1

func sample(o,dt:float)->void:
	var air:bool=not o.flying() and not o.room.eva
	var duck:bool=o.w.channel.current!=""
	if o.flying():
		var time:float=o.progress()*(26. if o.where=="up" else 22.)
		while _next<_events.size() and time>=_events[_next][0]:
			if not o._skip:cue(_events[_next],time-_events[_next][0])
			_next+=1
		if o._skip and _burn.playing:_burn.volume_db=maxf(-60.,_burn.volume_db-165.*dt)
		o.w.audio.surroundings(dt,true,true,false,0.,.44,.11,duck)
	else:
		var cabin=o.room
		var proximity:=1.-clampf(cabin.at.length()/12.,0.,1.)
		var rim=cabin.rim
		var speed:float=rim.v.length() if rim.active else cabin.velocity.length()
		var spin:float=clampf(o.station.life.speed/.201062,0.,1.) if rim.active else 0.
		var underfoot:float=spin*smoothstep(.8,28.,rim.radius)
		var machinery:=.16+proximity*.34+underfoot*.35
		if cabin.hand.lift and air:machinery+=.23
		if air:
			if rim.rail and not _rail:cue([0.,"hoist",1.24,-21.])
			if rim.active and rim.supported and speed>.18 and not rim.rail:
				_foot+=dt*speed
				if _foot>.91:
					_foot-=.91
					_heel=(_heel+1)%3
					o.w.audio.one("deck_%d"%(_heel+1),"Machinery",-14.-(6. if duck else 0.),.91+.025*_heel)
			else:_foot=0.
			if underfoot>.08:
				# Four load changes per revolution, at the primary spokes.
				_beat+=o.station.life.speed*dt
				if _beat>PI*.5:
					_beat-=PI*.5
					if not duck:cue([0.,"hoist",.57,-30.])
			if cabin.hand.lift and not _lift:o.w.audio.one("crane","Machinery",-14.,.79)
			if _lift and not cabin.hand.lift:cue([0.,"dog",.82,-19.])
		elif _near_air:o.w.audio.one("pressure_release","Suit",-10.,1.)
		_near_air=air
		_rail=rim.rail!=0
		_lift=cabin.hand.lift
		o.w.audio.surroundings(dt,air,not air,false,0.,minf(1.,speed*.21),machinery if air else 0.,duck)
		_pulse+=dt
		if _pulse>=31. and air and not duck:
			_pulse=0.
			cue([0.,"valve",.65,-28.])
		if speed>1.:_overshoot=speed
		if _overshoot>1. and speed<.04:
			if air:o.w.audio.one("glove","Machinery",-20.,.66)
			_overshoot=0.

func quiet()->void:
	_foot=0.
	_rail=false
	_lift=false
	_near_air=false
	_beat=0.
	for player:AudioStreamPlayer in _voices:
		player.stop()
		player.stream=null
	_events=[]
	_next=0
