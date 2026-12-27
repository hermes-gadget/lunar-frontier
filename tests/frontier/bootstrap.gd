extends SceneTree
const Pilot:=preload("res://scripts/frontier/sim/pilot_record.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Archive:=preload("res://scripts/storage/archive.gd")

func _initialize():
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use tools/check.sh frontier/bootstrap")
		quit(1)
		return
	var pilot=Pilot.new({"ore":{"kg":8.,"fluid":false},"frame":{"kg":12.,"fluid":false}})
	assert(pilot.retain("ore",99)==16)
	var craft={"maker":"field","inputs":{"ore":2},"outputs":{"frame":1}}
	assert(Supply.craft(pilot,craft,4)=="")
	var rover={"frame":2}
	var stores={"frame":9}
	var sources=[{"id":1,"stock":pilot.cargo},{"id":2,"stock":rover},{"id":3,"stock":stores}]
	var ticket=Supply.preview({"frame":8},sources)
	assert(ticket.lines.size()==3)
	rover.frame=1
	assert(not Supply.commit(ticket,sources))
	assert(pilot.cargo.frame==4 and stores.frame==9)
	assert(Supply.commit(Supply.preview({"frame":8},sources),sources))
	assert(not pilot.cargo.has("frame") and rover.is_empty() and stores.frame==6)
	assert(not Supply.commit(Supply.preview({"frame":7},sources),sources))
	assert(Supply.commit(Supply.preview({"frame":100},sources,true),sources))
	assert(stores.frame==6)
	assert(pilot.recover()=={"ore":8} and pilot.cargo.liner==1)
	var archive:=Archive.new()
	DirAccess.make_dir_recursive_absolute(Archive.FOLDER)
	for slot in ["slot1","slot2"]:
		var f:=FileAccess.open(Archive.path_for(slot),FileAccess.WRITE)
		f.store_32(Archive.MAGIC)
		f.store_32(1 if slot=="slot1" else 77)
		f.store_buffer(PackedByteArray(Array(range(48))))
		f.close()
	assert(archive.activate_frontier()==1)
	assert(FileAccess.file_exists(Archive.path_for("slot2")))
	assert(archive.activate_frontier()==0)
	var record={"schema":2,"district":3,"seed":55,"next_id":2,"seconds":1.0,"sandbox":false,"unlimited":false,
		"actor":{"p":Vector3(7800,112,-200),"v":Vector3.ZERO,"yaw":0.0,"pitch":0.0},
		"pilot":pilot.snapshot(),"geography":{},"hab":{},"industry":{},"construction":{},"freight":{},"port":{},"career":{"era":0}}
	assert(archive.save("slot1",record,"Test","Order 1"),archive.error)
	assert(archive.read("slot1").state==record)
	record.seconds=2.
	assert(archive.save("slot1",record,"Test","Order 1"))
	var broken:=FileAccess.open(Archive.path_for("slot1"),FileAccess.WRITE)
	broken.store_32(0)
	broken.close()
	assert(archive.read("slot1").state.seconds==1. and archive.used_backup)
	print("FRONTIER PASS · atomic spending, pilot capacity, rescue, version reset, archive fallback")
	quit()
