extends SceneTree
const Pilot:=preload("res://scripts/frontier/sim/pilot_record.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Archive:=preload("res://scripts/storage/archive.gd")

func _initialize():
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use tools/check.sh frontier/bootstrap")
		quit(1)
		return
	var pilot=Pilot.new({"ore":{"kg":8.,"fluid":false},"frame":{"kg":12.,"fluid":false},"ration":{"kg":.25,"fluid":false}})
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
	assert(pilot.recover()=={"ore":8,"liner":1,"regulator":1,"cartridge":1,"cell":2,"ration":5} and pilot.cargo.is_empty() and pilot.health==50.)
	var archive:=Archive.new()
	DirAccess.make_dir_recursive_absolute(Archive.FOLDER)
	for slot in ["slot1","slot2"]:
		var f:=FileAccess.open(Archive.path_for(slot),FileAccess.WRITE)
		f.store_32(Archive.MAGIC)
		f.store_32(1 if slot=="slot1" else 77)
		f.store_buffer(PackedByteArray(Array(range(48))))
		f.close()
	var old_bytes:=FileAccess.get_file_as_bytes(Archive.path_for("slot1"))
	# A failed archive must leave the slot intact across ordinary saves
	# and send autosaves to another slot. Retry once the path is clear.
	var obstacle:=Archive.PRE_FRONTIER.trim_suffix("/")
	for path in [obstacle,Archive.path_for("auto1")]:
		var file:=FileAccess.open(path,FileAccess.WRITE)
		file.store_buffer(old_bytes)
		file.close()
	assert(archive.activate_frontier()==0)
	assert(archive.protected_slots.size()==2 and archive.autoslot()=="auto2")
	assert(not archive.save("slot1",{},"Test","Test") and archive.error.contains("archived"))
	assert(FileAccess.get_file_as_bytes(Archive.path_for("slot1"))==old_bytes)
	assert(FileAccess.get_file_as_bytes(Archive.path_for("auto1"))==old_bytes)
	assert(DirAccess.remove_absolute(obstacle)==OK)
	assert(archive.activate_frontier()==2 and archive.protected_slots.is_empty())
	assert(FileAccess.get_file_as_bytes(Archive.PRE_FRONTIER+"auto1.lfc")==old_bytes)
	var first:=Archive.PRE_FRONTIER+"slot1.lfc"
	assert(not FileAccess.file_exists(Archive.path_for("slot1")))
	assert(FileAccess.get_file_as_bytes(first)==old_bytes)
	assert(FileAccess.file_exists(Archive.path_for("slot2")))
	assert(archive.activate_frontier()==0)
	# Restoring old slots between launches has the same effect the second time.
	# A user's separate backup outside the recognised slots stays untouched.
	var backup:=Archive.FOLDER.path_join("spare-copy.lfc")
	for path in [Archive.path_for("slot1"),Archive.path_for("slot1")+".previous",Archive.path_for("slot1")+".part",backup]:
		var old:=FileAccess.open(path,FileAccess.WRITE)
		old.store_32(Archive.MAGIC)
		old.store_32(1)
		old.store_buffer(PackedByteArray(Array(range(48))))
		old.close()
	assert(Archive.new().activate_frontier()==3)
	for suffix in ["",".2",".previous",".part"]:
		assert(FileAccess.get_file_as_bytes(first+suffix)==old_bytes)
	assert(FileAccess.file_exists(backup) and FileAccess.file_exists(Archive.path_for("slot2")))
	assert(archive.activate_frontier()==0)
	var record={"schema":Archive.Expansion.FORMAT,"district":3,"seed":55,"next_id":2,"seconds":1.0,"sandbox":false,"unlimited":false,
		"actor":{"p":Vector3(7800,112,-200),"v":Vector3.ZERO,"yaw":0.0,"pitch":0.0},
		"pilot":pilot.snapshot(),"geography":{},"hab":{},"industry":{},"construction":{},"freight":{},"port":{},"career":{"era":0}}
	var retired:Dictionary=record.duplicate(true)
	assert(Archive.Expansion.valid(record))
	retired.industry.learned=[]
	assert(not Archive.Expansion.valid(retired))
	retired.industry.learned={"assay_ice":true}
	assert(not Archive.Expansion.valid(retired))
	retired=record.duplicate(true)
	retired.schema=2
	assert(not Archive.Expansion.valid(retired))
	assert(archive.save("slot1",record,"Test","Order 1"),archive.error)
	assert(Archive.new().activate_frontier()==0)
	assert(archive.read("slot1").state==record)
	record.seconds=2.
	assert(archive.save("slot1",record,"Test","Order 1"))
	var broken:=FileAccess.open(Archive.path_for("slot1"),FileAccess.WRITE)
	broken.store_32(0)
	broken.close()
	assert(archive.read("slot1").state.seconds==1. and archive.used_backup)
	# Retry an interrupted first save, both with no primary and with a
	# damaged primary still in place. A second failure must be recoverable.
	for slot in ["slot3","slot4"]:
		var path:=Archive.path_for(slot)
		assert(archive.save(slot,record,"Test","Interrupted"),archive.error)
		var original:=FileAccess.get_file_as_bytes(path)
		assert(DirAccess.rename_absolute(path,path+".part")==OK)
		if slot=="slot4":
			var invalid:=FileAccess.open(path,FileAccess.WRITE)
			invalid.store_buffer(PackedByteArray(Array(range(64))))
			invalid.close()
			# A failed promotion must not open the only recovery file
			# for writing. Obstruct the destination in our test profile.
			var occupied:=path+".previous"
			assert(DirAccess.make_dir_absolute(occupied)==OK)
			assert(not archive.save(slot,record,"Test","No promotion"))
			assert(archive.error=="Could not preserve the recovered save.")
			assert(FileAccess.get_file_as_bytes(path+".part")==original)
			assert(DirAccess.remove_absolute(occupied)==OK)
		assert(archive.read(slot).state==record and archive.used_backup)
		var next:Dictionary=record.duplicate(true)
		next.seconds=3.
		assert(archive.save(slot,next,"Test","Retry"),archive.error)
		assert(archive.read(slot).state==next and not archive.used_backup)
		assert(FileAccess.get_file_as_bytes(path+".previous")==original)
		assert(DirAccess.remove_absolute(path)==OK)
		assert(archive.read(slot).state==record and archive.used_backup)
	rotation_layouts(archive,record)
	print("FRONTIER PASS · atomic spending, pilot capacity, rescue, legacy archive, archive fallback")
	quit()


func rotation_layouts(archive,record:Dictionary)->void:
	# Missing, corrupt or valid in each of three positions. Give each valid
	# file a different clock to catch a fallback in the wrong order.
	var path:=Archive.path_for("slot5")
	var paths:=[path,path+".previous",path+".part"]
	var bytes:Array[PackedByteArray]=[]
	var save:=record.duplicate(true)
	for i in 3:
		save.seconds=10.+i
		assert(archive.save("slot5",save,"Test","Rotation"))
		bytes.append(FileAccess.get_file_as_bytes(path))
	save.seconds=20.
	var readable:=0
	for layout in 27:
		var keep:=-1
		var code:=layout
		for i in 3:
			var mode:=code%3
			code=code/3
			if FileAccess.file_exists(paths[i]):assert(DirAccess.remove_absolute(paths[i])==OK)
			if mode==0:continue
			var f:=FileAccess.open(paths[i],FileAccess.WRITE)
			if mode==1:f.store_buffer(bytes[i].slice(0,40))
			else:
				f.store_buffer(bytes[i])
				if keep<0:keep=i
			f.close()
		var chosen:Dictionary=archive.read("slot5")
		if keep<0:assert(chosen.is_empty())
		else:
			assert(chosen.state.seconds==10.+keep)
			readable+=1
		assert(archive.save("slot5",save,"Test","Replacement"),archive.error)
		assert(archive.read("slot5").state==save)
		assert(not FileAccess.file_exists(path+".part"))
		assert(DirAccess.remove_absolute(path)==OK)
		var fallback:Dictionary=archive.read("slot5")
		if keep<0:assert(fallback.is_empty())
		else:
			assert(archive.used_backup and fallback==chosen)
			assert(FileAccess.get_file_as_bytes(path+".previous")==bytes[keep])
	assert(readable==19)
	print("All 27 interrupted layouts · ",readable," readable generations preserved byte for byte")
