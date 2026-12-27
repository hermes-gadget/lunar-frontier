extends RefCounted
## A continuous loop keeps its playback routing and gain fixed. Automate
## the dedicated bus instead. In an accelerated replay the game can issue
## several envelopes between consecutive audio-driver mix callbacks.
var index:int
var db:float

func _init(player:AudioStreamPlayer,key:String,send:StringName,initial:float)->void:
	var channel:=StringName("Frontier "+key)
	index=AudioServer.get_bus_index(channel)
	if index<0:
		index=AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index,channel)
		AudioServer.set_bus_send(index,send)
	player.bus=channel
	db=initial
	AudioServer.set_bus_volume_db(index,db)

func set_gain(value:float)->void:
	if absf(value-db)<.001:return
	db=value
	AudioServer.set_bus_volume_db(index,db)
