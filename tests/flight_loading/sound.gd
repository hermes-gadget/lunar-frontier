extends SceneTree
const Mix:=preload("res://scripts/audio/mix.gd")
const Flight:=preload("res://scripts/audio/flight_mix.gd")
var checks:=0
var errors:=0


func expect(ok:bool,note:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(note)


func _initialize() -> void:
	call_deferred("trial")


func trial() -> void:
	var mixer:=Mix.new()
	root.add_child(mixer)
	var deck:=Flight.new()
	root.add_child(deck)
	deck.start()
	expect(absf(deck.SCORE.get_length()-106.)<.05,"Score duration")
	expect(not deck.SCORE.loop and AudioServer.get_bus_send(deck.level.index)==&"Music","Music control")
	var previous:=-1.
	var free:=[0.,0.,0.]
	for i in Flight.CUES.size():
		var cue:Array=Flight.CUES[i]
		expect(previous<cue[0],"Feeding order")
		previous=cue[0]
		expect(free[i%3]<=previous,"Unfinished signal interrupted")
		deck.sample(previous-.01,false)
		expect(deck.cue==i,"Early sample")
		deck.sample(previous+.01,true)
		expect(deck.cue==i+1,"Cue missed")
		deck.sample(previous+.014,true)
		expect(deck.cue==i+1,"Double trigger")
		var source:=deck.pickup[i%3]
		expect(source.stream==Flight.SIGNALS[cue[1]],"Media for "+cue[1])
		expect(not source.stream.loop and source.stream.get_length()>.5,"One shot")
		expect(source.bus==(&"Vehicles" if cue[1]=="engine" else &"Machinery"),"Control")
		free[i%3]=previous+source.stream.get_length()/source.pitch_scale
	paused=true
	await process_frame
	expect(deck.music.stream_paused,"Holding at the pause menu")
	paused=false
	await process_frame
	deck.sample(98.,true)
	expect(AudioServer.get_bus_volume_db(deck.level.index)<-7.,"Radio has priority")
	deck.sample(99.,false)
	expect(AudioServer.get_bus_volume_db(deck.level.index)>-3. and deck.music.volume_db==0.,"Return to score on the fixed playback route")
	deck.finish()
	for player:AudioStreamPlayer in deck.get_children():
		expect(not player.playing and player.stream==null,"Clean shutdown")
	mixer.stand_down()
	# The mix thread consumes queued stops on its own clock at fixed FPS.
	var end:=Time.get_ticks_msec()+140
	while Time.get_ticks_msec()<end:await process_frame
	print("Recorder and score. Checks ",checks,"  errors ",errors)
	quit(int(errors>0))
