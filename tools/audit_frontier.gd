extends SceneTree
## Audit a contiguous campaign recorded with tools/frontier.py. Decode each
## unmodified checkpoint using the current game reader in a fresh process.
## The audit never mounts a level, advances the clock or writes a colony.
const Archive:=preload("res://scripts/storage/archive.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
const Port:=preload("res://scripts/frontier/port/spaceport.gd")
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
var checks:=0
var failed:=0
var chapter:=""
var archive:=Archive.new()

func _check(valid:bool,detail:String)->bool:
	checks+=1
	if not valid:
		failed+=1
		printerr("FAIL ",chapter,"   ",detail)
	return valid

func _read(folder:String,leg:Dictionary)->Dictionary:
	var path:=folder.path_join(chapter)
	var save:=path.path_join("quick.lfc")
	if not _check(FileAccess.file_exists(save),"Missing checkpoint"):return {}
	if not _check(FileAccess.get_sha256(save)==leg.output,"Checkpoint differs from run manifest"):return {}
	var record:Dictionary=archive._decode(save)
	if not _check(record.has("state"),"Current reader rejected the save   "+archive.error):return {}
	var log_file:=path.path_join("session.log")
	if not _check(FileAccess.file_exists(log_file),"No log"):return {}
	var log:=FileAccess.get_file_as_string(log_file)
	var clean:=true
	var passed:=false
	var warnings:=[]
	for line in log.split("\n",false):
		if line.begins_with("WARNING:"):warnings.append(line)
		if line.begins_with("Frontier integration"):
			var summary:=line.split(" ",false)
			passed=summary.size()==6 and int(summary[2])==leg.checks and summary[3]=="checks" and summary[4]=="0" and summary[5]=="failures"
		if line.begins_with("ERROR:") or line.begins_with("FAIL ") or line.begins_with("SCRIPT ERROR:") or "Leaked instance" in line:
			clean=false
	_check(passed and clean,"Log disagrees with the reported result")
	_check(warnings==leg.warnings,"Warnings differ from the original log")
	var images:=0
	for file in DirAccess.get_files_at(path):
		if file.get_extension()=="png":
			images+=1
			var frame:=FileAccess.open(path.path_join(file),FileAccess.READ)
			_check(frame!=null and frame.get_length()>32 and frame.get_buffer(8)==PackedByteArray([137,80,78,71,13,10,26,10]),"Missing PNG header in "+file)
	_check(images==leg.images,"Frame count differs")
	return record.state

func _check_progress(s:Dictionary,previous:Dictionary)->void:
	var c:Dictionary=s.career
	var f:Dictionary=s.freight.transit
	var history:Array=s.port.history
	_check(not s.sandbox and not s.unlimited,"Campaign must pay for materials")
	_check(s.crew.size()==c.crew and c.crew>=0 and c.crew<=3,"Specialist roster")
	_check(c.era==c.receipts.size(),"One signed receipt per completed era")
	_check(s.port.flights==history.size(),"Each tanker has a separate docking receipt")
	if previous:
		_check(s.seed==previous.seed and s.district==previous.district,"Landing site changed")
		_check(s.seconds>=previous.seconds and s.pilot.travel>=previous.pilot.travel,"Clock or distance decreased")
		_check(c.crew>=previous.career.crew and c.contract>=previous.career.contract,"Lost crew or a fulfilled contract")
		_check(c.counts.get("drive",0)>=previous.career.counts.get("drive",0),"Rover mileage decreased")
		_check(f.trips>=previous.freight.transit.trips and f.tonnes>=previous.freight.transit.tonnes,"Freight totals decreased")
		_check(c.receipts.slice(0,previous.career.receipts.size())==previous.career.receipts,"An earlier programme receipt changed")
		_check(history.slice(0,previous.port.history.size())==previous.port.history,"An earlier flight was replayed or rewritten")
	var t:=0.
	for i in c.receipts.size():
		var receipt:Dictionary=c.receipts[i]
		_check(receipt.era==i and receipt.time>=t and receipt.time<=s.seconds,"Receipt sequence")
		_check(receipt.delivered==Career.SHIPMENTS[i],"Delivered quantities for "+Career.ERAS[i])
		t=receipt.time
	t=0.
	for i in history.size():
		var trip:Dictionary=history[i]
		_check(trip.flight==i+1 and trip.elapsed>t and trip.elapsed<=s.seconds,"Flight sequence")
		_check(trip.spent==Port.PARTS,"Paid flight set %d"%(i+1))
		t=trip.elapsed

func _entry(s:Dictionary,leg:Dictionary)->Dictionary:
	var f:Dictionary=s.freight.transit
	var c:Dictionary=s.career
	return {"chapter":chapter,"seconds":s.seconds,"era":c.era,"crew":c.crew,"hand_samples":c.counts.get("samples",0),
		"travel_m":s.pilot.travel,"driven_m":c.counts.get("drive",0),"sites":s.construction.sites.size(),
		"links":s.industry.links.size(),"loads":f.trips,"tonnes":f.tonnes,"flights":s.port.flights,"contracts":c.contract,
		"checks":leg.checks,"frames":leg.images,"wall_seconds":leg.wall_seconds,"output":leg.output}

func _run(path:String)->void:
	if not _check(FileAccess.file_exists(path),"Missing report"):return
	var run=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not _check(run is Dictionary and run.has("legs") and not run.legs.is_empty(),"Missing legs"):return
	var state:Dictionary={}
	var trail:=[]
	var previous:String=run.get("resume",{}).get("digest","")
	var tally:=0
	var frames:=0
	var wall:=0.
	var warnings:={}
	var seen:={}
	for leg:Dictionary in run.legs:
		chapter=leg.chapter
		if not _check(chapter.is_valid_identifier() and not seen.has(chapter),"Invalid or repeated chapter"):return
		seen[chapter]=true
		if not _check((leg.input==null and previous.is_empty()) or leg.input==previous,"Input differs from the preceding output"):return
		var next:=_read(path.get_base_dir(),leg)
		if next.is_empty():return
		_check(next.seed==run.seed,"Run manifest lists a different seed")
		if run.standard:_check(next.industry.learned.is_empty(),"A recovered recipe entered a standard run")
		_check_progress(next,state)
		trail.append(_entry(next,leg))
		previous=leg.output
		state=next
		tally+=int(leg.checks)
		frames+=int(leg.images)
		wall+=leg.wall_seconds
		for warning in leg.warnings:warnings[warning]=warnings.get(warning,0)+1
	var c:Dictionary=state.career
	if "--complete" in OS.get_cmdline_user_args():
		_check(run.legs[0].input==null and not run.has("resume"),"Full run must begin from an empty profile")
		_check(trail[0].chapter=="hearth" and trail[0].era==1,"First Breath checkpoint")
		_check(c.era==9 and state.port.flights>=3 and c.crew==3,"Mars transfer and free play")
		_check(c.contract>=2,"Both post-departure handovers")
		_check(not run.dirty,"Complete run needs an identifiable source revision")
	if failed:return
	var result:={"source":run.commit,"dirty":run.dirty,"quality":run.quality,"standard":run.standard,
		"seed":state.seed,"district":Manifest.DISTRICTS[state.district],"chapters":trail.size(),
		"replay_checks":tally,"frames":frames,"wall_seconds":wall,"warnings":warnings,
		"receipts":c.receipts,"flights":state.port.history,"contracts":c.contract,"delivered":state.freight.transit.delivered,
		"freight":state.freight.transit.by_mode,"rescues":state.pilot.rescued,"final":trail.back()}
	print("JOURNEY ",JSON.stringify(result))
	for entry in trail:print("BOUNDARY ",JSON.stringify(entry))

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if not args.size():
		printerr("Pass the absolute path to report.json and optionally --complete")
		quit(2)
		return
	archive.frontier=true
	_run(args[0])
	print("Campaign archive   ",checks," checks   ",failed," failures")
	quit(int(failed!=0))
