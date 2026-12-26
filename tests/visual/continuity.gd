extends "res://tests/visual/flight.gd"
## Includes intentional damage to scratch slots. Never use a player profile.
var checks := 0


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: fail(note)


static func background_job(started: Semaphore) -> void:
	started.post()
	OS.delay_msec(180)


func quit_under_load() -> void:
	# Model low-priority work submitted by a last-minute cold render. Keep it
	# running beyond the audio drain and always join our own jobs before exit.
	var started:=Semaphore.new()
	var jobs:Array[int]=[]
	for i in OS.get_processor_count()+2:
		jobs.append(WorkerThreadPool.add_task(background_job.bind(started)))
	await root_app.shutdown(int(failed>0))
	var dispatched:=0
	while started.try_wait():dispatched+=1
	for id in jobs:WorkerThreadPool.wait_for_task_completion(id)
	print("Background jobs dispatched at quit ",dispatched," / ",jobs.size())
	check(dispatched==jobs.size(),"Quit with jobs still queued")


func quickload() -> void:
	tap(KEY_F9)
	tap(KEY_F9)
	await tick(2)
	var end := Time.get_ticks_msec()+60000
	while root_app.loading and Time.get_ticks_msec()<end: await tick(2)
	check(not root_app.loading,"Load timeout")
	game = root_app.world
	await tick(2)


func during_transfer() -> void:
	var old: float = game.arrival.hoist
	tap(KEY_F5)
	await tick(266)
	check(game.arrival.hoist>7.,"First load arrived")
	await quickload()
	check(absf(game.arrival.hoist-old)<.12,"Mid-transfer time restored")
	check(game.frames==0 and not game.arrival.deployed(),"Packed supplies restored")
	await tick(51)
	check(game.arrival.hoist<5. and game.arrival.hoist>3.8,"Hoist resumes during incoming fade")
	capture("interrupted")


func _run() -> void:
	if "lf-replay-" not in OS.get_user_data_dir() or DirAccess.dir_exists_absolute("user://colonies"):
		fail("Use an empty lf-replay- profile for the continuity test")
		quit(1)
		return
	await land_and_unload()
	tap(KEY_SPACE)
	await tick(29)
	var p: Vector3 = game.actor.position
	var v: Vector3 = game.actor.velocity
	check(v.y>.45,"Mid jump")
	tap(KEY_F5)
	await tick(129)
	check(game.actor.is_on_floor(),"Boots on ground")
	await quickload()
	check(game.actor.position.distance_to(p)<.11,"Midair position")
	check(game.actor.velocity.distance_to(v)<.17,"Midair velocity")
	check(game.frames==18,"Restore supplies")
	await tick(143)
	tap(KEY_E)
	await tick(5)
	check(game.frames==18,"No second award")
	capture("resumed")
	var state: Dictionary = game.snapshot()
	var disk = root_app.archive
	check(disk.list_slots(true).size()==6,"Six manual saves")
	check(not disk.save("../bad",state,"",""),"No arbitrary paths")
	var invalid := state.duplicate(true)
	invalid.actor.battery=NAN
	check(not disk.save("slot2",invalid,"",""),"Reject invalid measurements")
	invalid=state.duplicate(true)
	invalid.pilot.spin=null
	check(not disk.save("slot2",invalid,"",""),"Reject invalid spin")
	check(disk.save("slot1",state,"Landing Bench","01"),"New slot")
	state.seconds+=10.
	check(disk.save("slot1",state,"Landing Bench","02"),"Overwrite")
	state.seconds+=10.
	check(disk.save("slot1",state,"Landing Bench","03"),"Second overwrite")
	var path: String = disk.path_for("slot1")
	check(disk.read("slot1").state.seconds==state.seconds,"Current generation")
	var f := FileAccess.open(path,FileAccess.READ_WRITE)
	f.seek_end(-8)
	f.store_64(0)
	f.close()
	var recovered: Dictionary = disk.read("slot1")
	check(disk.used_backup and recovered.info.order=="02","Corruption recovery")
	check(disk.save("slot1",state,"Landing Bench","04"),"Replace corrupt slot")
	check(disk.read("slot1").info.order=="04" and not disk.used_backup,"New primary")
	check(disk.save("slot2",state,"Landing Bench","05"),"Another slot")
	var path2: String = disk.path_for("slot2")
	check(DirAccess.rename_absolute(path2,path2+".part")==OK,"Simulate an interrupted first save")
	var interrupted: Dictionary = disk.read("slot2")
	check(disk.used_backup and interrupted.info.order=="05","Temporary generation recovery")
	var original := FileAccess.get_file_as_bytes(path)
	f = FileAccess.open(path,FileAccess.READ_WRITE)
	f.seek(4)
	f.store_32(319)
	f.close()
	check(disk.read("slot1").is_empty(),"Future version does not roll back automatically")
	check(not disk.save("slot1",state,"Landing Bench","06"),"Preserve newer format")
	check(FileAccess.get_file_as_bytes(path).size()==original.size(),"Newer format untouched")
	check(disk.duration(15487.)=="04:18:07","Play time")
	await quit_under_load()
	print("Interrupted operations, save integrity, versions. Checks ",checks,"  Errors ",failed)
	if failed:quit(1)
