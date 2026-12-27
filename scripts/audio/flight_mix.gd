extends Node
const Layer=preload("res://scripts/audio/layer.gd")
## Instrument feeds from the cargo lift, clamp and thrust frame. These
## signals travel with the camera feeds, not through the vacuum.
const SCORE:=preload("res://assets/audio/music/crossing.ogg")
const SIGNALS:={
	"hoist":preload("res://assets/audio/flight/hoist.ogg"),
	"dog":preload("res://assets/audio/flight/dog.ogg"),
	"clamp":preload("res://assets/audio/flight/clamp.ogg"),
	"valve":preload("res://assets/audio/flight/valve.ogg"),
	"collar":preload("res://assets/audio/flight/collar.ogg"),
	"engine":preload("res://assets/audio/flight/engine.ogg")
}
const CUES:=[
	[.30,"hoist",-8.,1.], [5.02,"clamp",-6.,1.], [6.03,"hoist",-14.,1.28],
	[9.28,"clamp",-10.,.86], [11.67,"dog",-9.,1.03],
	[12.84,"valve",-10.,.96], [13.56,"valve",-13.,1.08],
	[14.24,"collar",-12.,1.03], [15.24,"collar",-14.,.92],
	[21.65,"engine",-5.,1.], [54.03,"clamp",-10.,.78],
	[55.52,"dog",-8.,.82], [56.19,"dog",-12.,1.06],
	[57.06,"collar",-8.,.91], [58.16,"valve",-12.,1.04],
	[69.87,"valve",-11.,.9], [70.37,"collar",-9.,1.07],
	[71.42,"dog",-10.,.86], [82.03,"engine",-10.,.86]
]
var music:=AudioStreamPlayer.new()
var level:Layer
var pickup:Array[AudioStreamPlayer]=[]
var cue:=0
var _duck:=0.
var _clock:=0.
var _audit:=0.


func start(at:=0.) -> void:
	name="FlightRecorder"
	for i in 3:
		var feed:=AudioStreamPlayer.new()
		add_child(feed)
		pickup.append(feed)
	add_child(music)
	level=Layer.new(music,"flight",&"Music",-2.)
	music.stream=SCORE
	music.play(at)
	# On a saved flight only the still-active instruments should reconnect.
	# The stream playhead advances at the recorded pickup's pitch scale.
	while cue<CUES.size() and CUES[cue][0]<=at:
		var row:Array=CUES[cue]
		_play_cue(cue,(at-row[0])*row[3])
		cue+=1


func _play_cue(index:int,offset:=0.) -> void:
	var row:Array=CUES[index]
	if offset>=SIGNALS[row[1]].get_length():return
	var player:=pickup[index%pickup.size()]
	player.stop()
	player.stream=SIGNALS[row[1]]
	player.bus=&"Vehicles" if row[1]=="engine" else &"Machinery"
	player.volume_db=row[2]
	player.pitch_scale=row[3]
	player.play(offset)


func sample(seconds:float,speaking:bool) -> void:
	var dt:=maxf(seconds-_clock,0.)
	_clock=seconds
	_duck=move_toward(_duck,1. if speaking else 0.,dt*(6. if speaking else 1.9))
	level.set_gain(-2.-_duck*6.)
	# Keep the two crescendos on the burns if the renderer falls behind.
	_audit+=dt
	if _audit>.7:
		_audit=0.
		if music.playing and absf(music.get_playback_position()-seconds)>.4:
			music.seek(seconds)
	while cue<CUES.size() and seconds>=CUES[cue][0]:
		if seconds-CUES[cue][0]<=.36:_play_cue(cue)
		cue+=1


func finish() -> void:
	for source:AudioStreamPlayer in get_children():
		source.stop()
		source.stream=null
