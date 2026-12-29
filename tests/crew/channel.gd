extends SceneTree
const Channel:=preload("res://scripts/audio/watch_channel.gd")
const Mix:=preload("res://scripts/audio/mix.gd")
var count:=0
var errors:=0
var heard:=[]


func check(value:bool,complaint:String) -> void:
	count+=1
	if value:return
	errors+=1
	push_error(complaint)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var mix:=Mix.new()
	root.add_child(mix)
	var tx:=Channel.new()
	root.add_child(tx)
	tx.started.connect(func(id:String) -> void:heard.append(id))
	for id:String in Channel.LINES:
		var res:=load(Channel.DIRECTORY+id+".ogg") as AudioStreamOggVorbis
		check(res!=null,id+" stream")
		check(not res.loop,id+" one-shot")
		# The recorded two-sentence Hearth handover lasts 7.18 seconds.
		if id=="survey_hearth":
			check(absf(res.get_length()-7.18)<.02,"Full Hearth handover recording")
		else:check(res.get_length()>.94 and res.get_length()<7.,id+" duration")
		check(Channel.TITLES.has(id.get_slice("_",0)),id+" speaker")
	check(tx.bus==&"Radio","Correct channel routing")
	check(AudioServer.get_bus_index("Radio")>0,"Master and voice gains independent")
	tx.conversation(Channel.ARGUMENT)
	check(not tx.offer("sam_basil"),"Don't queue two replies")
	check(not tx.offer("../missing"),"Unknown filename")
	for i in 21:tx.tick(.12,false)
	check(heard.is_empty(),"An open menu defers the first line")
	tx.tick(.01,true)
	check(tx.title().begins_with("Inez"),"Speaker label")
	tx.tick(1.34,true)
	var first:=tx.snapshot()
	check(Channel.valid(first),"Save the paused call")
	tx.tick(2.,false)
	check(tx.stream_paused and tx.snapshot()==first,"Panel pauses time and audio")
	tx.clear_channel()
	tx.restore(first)
	tx.tick(.04,true)
	check(tx.current=="inez_parts" and absf(tx.ago-1.38)<.001,"Resume from word position")
	for i in 145:tx.tick(.1,true)
	check(heard==["inez_parts","inez_parts","sam_basil","inez_keep"],"Ordered handoff after save")
	check(not tx.offer("inez_parts"),"Conversation has played")
	check(tx.current=="" and tx.pending.is_empty(),"Clear the caption between conversations")
	var broken:=first.duplicate(true)
	broken.pending.append("res://other.ogg")
	check(not Channel.valid(broken),"Only local dialogue identifiers")
	broken=first.duplicate(true)
	broken.seconds=INF
	check(not Channel.valid(broken),"Finite time")
	tx.conversation(Channel.ARRIVAL)
	tx.tick(.05,true)
	tx.priority("noor_start")
	check(tx.current=="noor_start" and tx.pending.is_empty(),"Ignition takes priority")
	tx.tick(5.8,true)
	check(tx.current=="noor_start","Caption through ignition")
	tx.tick(.93,true)
	check(tx.current.is_empty(),"Release caption when complete")
	tx.priority("survey_hearth")
	tx.tick(7.05,true)
	var tail:=tx.snapshot()
	check(tx.current=="survey_hearth" and Channel.valid(tail),"Final words and save survive the seven-second mark")
	tx.restore(tail)
	tx.tick(.05,true)
	check(tx.current=="survey_hearth" and tx.title().begins_with("Survey"),"Caption resumes with the last words")
	tx.tick(.12,true)
	check(tx.current.is_empty() and tx.played.has("survey_hearth"),"Hearth caption clears after the recording")
	tx.clear_channel()
	var programme=preload("res://scripts/frontier/sim/career.gd")
	for era in programme.SHIPMENTS.size():
		var call_id:String=programme.SHIPMENT_CALLS.get(era,"")
		check(call_id.is_empty()==programme.SHIPMENTS[era].is_empty(),"One reply per production order "+str(era))
		if call_id=="":continue
		check(tx.offer(call_id) and not tx.offer(call_id),"One queued acknowledgement "+call_id)
		tx.tick(1.,false)
		check(tx.current.is_empty(),"Wait for a readable field view")
		tx.tick(1.,true)
		check(tx.current==call_id and tx.title().begins_with("Survey"),"Survey answers "+call_id)
		var seconds:=tx.stream.get_length()
		tx.tick(seconds*.5,true)
		var mid:=tx.snapshot()
		check(Channel.valid(mid) and mid.current==call_id,"Retain the active subtitle")
		tx.restore(mid)
		tx.tick(seconds*.5+.04,true)
		check(tx.played.has(call_id) and not tx.offer(call_id),"No second reply after restore")
	tx.clear_channel()
	mix.stand_down()
	tx.queue_free()
	# Step the mixer on its real clock, including in unthrottled fixed-FPS
	# test runs. The AudioServer may still own the final playback buffers.
	var finish:=Time.get_ticks_msec()+125
	while Time.get_ticks_msec()<finish:await process_frame
	print("Watch channel. Checks ",count,"  Errors ",errors)
	quit(int(errors>0))
