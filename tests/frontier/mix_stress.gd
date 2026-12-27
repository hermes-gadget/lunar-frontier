extends SceneTree
## Saturate the continuous sound envelopes at accelerated replay speeds.
## The audio thread keeps its own clock even under --fixed-fps.
const Mix=preload("res://scripts/audio/mix.gd")
var checks:=0
var errors:=0

func expect(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(note)

func _initialize()->void:
	call_deferred("trial")

func trial()->void:
	var mix:=Mix.new()
	root.add_child(mix)
	mix.title()
	mix.fade_music(2.)
	await process_frame
	mix.title()
	mix.fade_music(.3)
	var motor:int=mix.stems.motor.index
	var peak:=-200.
	var started:=Time.get_ticks_msec()
	var passes:=0
	# Leave enough time for the dummy driver to actually mix the streams.
	while passes<1000 or Time.get_ticks_msec()-started<350:
		var wheel:=passes%8
		for step in 100:
			var effort:=sin((passes*100+step)*.03)
			mix.surroundings(1./60.,wheel==0,wheel!=0,wheel>=2,
				effort*18.,effort,absf(effort),wheel==4)
		if wheel==1:mix.pace(false,.8)
		peak=maxf(peak,AudioServer.get_bus_peak_volume_left_db(motor,0))
		passes+=1
		await process_frame
	expect(peak > -70.,"Driver never mixed Kestrel")
	expect(not mix.music.playing and mix.music.volume_db==0.,"Title fade after interrupt")
	for key:String in Mix.LOOPS:
		var idx:int=mix.stems[key].index
		var player:AudioStreamPlayer=mix.beds[key]
		expect(player.volume_db==0. and AudioServer.get_bus_index(player.bus)==idx,
			"Playback routing and gain stay fixed for "+key)
		expect(AudioServer.get_bus_send(idx)==StringName(Mix.LOOPS[key]),"Output "+key)
		expect(is_equal_approx(AudioServer.get_bus_volume_db(idx),mix.stems[key].db),"Gain "+key)
	mix.apply_volumes({"Vehicles":0.})
	expect(AudioServer.is_bus_mute(AudioServer.get_bus_index("Vehicles")),"Vehicle mute")
	expect(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Suit")),"Independent suit")
	mix.apply_volumes(Mix.FACTORY)
	for i in 180:mix.surroundings(1./60.,false,false,true,15.,1.,0.)
	var normal:=AudioServer.get_bus_volume_db(motor)
	for i in 180:mix.surroundings(1./60.,false,false,true,15.,1.,0.,true)
	expect(AudioServer.get_bus_volume_db(motor)<normal-8.,"Radio lowers engine")
	mix.mute_field()
	for key:String in Mix.LOOPS:
		expect(not mix.beds[key].playing and mix.stems[key].db==-72.,"Mute "+key)
	mix.stand_down()
	var finish:=Time.get_ticks_msec()+140
	while Time.get_ticks_msec()<finish:await process_frame
	print("Cabin mixer   ",passes*100," samples   ",snappedf(peak,.1)," dB peak   ",
		checks," checks   ",errors," failures")
	quit(int(errors>0))
