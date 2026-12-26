extends SceneTree
const Survey := preload("res://scripts/routes/survey.gd")
const Region := preload("res://scripts/world/region.gd")
var checks := 0
var errors := 0


func expect(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	errors+=1
	push_error(label)


func _init() -> void:
	var world := Region.new()
	if not world.read():
		quit(1)
		return
	var survey := Survey.new()
	survey.setup(world,null)
	var a := world.site("Departure Terrace")+Vector3(-31,0,0)
	var b := a+Vector3.RIGHT*62
	for i in 15: survey.record(a+Vector3.RIGHT*i*2)
	survey.break_trace()
	for i in range(15,32): survey.record(a+Vector3.RIGHT*i*2)
	expect(survey.trace(a,b).is_empty(),"No invented trip through a teleport")
	var split := survey.snapshot()
	survey.restore(split)
	expect(survey.trace(a,b).is_empty(),"Keep gap after save")
	for i in range(31,-1,-1): survey.record(a+Vector3.RIGHT*i*2)
	var reverse := survey.trace(a,b)
	expect(reverse.size()>=2,"Reversible crossing")
	var rated := survey.validate(reverse,[])
	expect(rated.ok,"Measured road valid")
	var accepted := survey.pack_route(rated)
	var pins:=PackedVector3Array([a,a.lerp(b,.5)+Vector3.FORWARD*2.,b])
	expect(survey.save_draft(1,3,pins,rated.evidence),"Draft before signing")
	var middle:=pins[1]
	pins[1]+=Vector3.FORWARD*12.
	var draft_save:Dictionary=bytes_to_var(var_to_bytes(survey.snapshot()))
	expect(Survey.valid_notes(draft_save.drafts),"Valid drafts")
	expect(survey.draft(1,7).is_empty(),"Pins only at chosen stops")
	survey.restore(draft_save)
	var saved:=survey.draft(1,3)
	expect(saved.evidence==rated.evidence and Survey._xz(saved.waypoints[1])==Survey._xz(middle),"Original drive and pins persist independently")
	var bad_notes:Dictionary=draft_save.drafts.duplicate(true)
	bad_notes[1].drive[0]=Vector2.INF
	expect(not Survey.valid_notes(bad_notes),"Nonfinite draft")
	bad_notes=draft_save.drafts.duplicate(true)
	bad_notes[1].handles[0]+=Vector2.LEFT*87.
	expect(not Survey.valid_notes(bad_notes),"Discard detached anchor")
	expect(not survey.save_draft(3,3,pins,rated.evidence),"Different loading stops")
	expect(not survey.save_draft(1,4,pins,PackedVector2Array()),"Never save a draft without a drive")
	survey.select_start(a)
	expect(survey.trace(a,b).is_empty(),"Start only at the selected stop")
	for i in 32: survey.record(a+Vector3.RIGHT*i*2)
	expect(survey.trace(a,b).size()>=2,"Forward sequence after arming")
	survey.clear_start()
	survey.break_trace()
	for i in range(Survey.Tracks.KEEP+Survey.Tracks.PRUNE+82):
		survey.record(Vector3(2*(i%750)-840,0,510))
	expect(survey.snapshot().xz.size()>=Survey.Tracks.KEEP*2,"Rolling evidence retained")
	expect(survey.trace(a,b).is_empty(),"Expired trip retired")
	expect(survey.draft(1,3).evidence==rated.evidence,"Stored drive survives rolling history")
	survey.erase_drafts_at(3)
	expect(survey.draft_stop(1)==0,"Far stop removed")
	var reloaded := Survey.new()
	reloaded.setup(world,null)
	var restored := reloaded.restore_route(bytes_to_var(var_to_bytes(accepted)),[])
	expect(restored.ok,"Saved route proof survives rolling history")
	if restored.ok:
		expect(absf(restored.seconds-rated.seconds)<.001,"Deterministic timetable")
		var bad := reverse.duplicate()
		bad.insert(1,a.lerp(b,.5)+Vector3.FORWARD*47.)
		expect(not reloaded.validate(bad,[],restored).ok,"Edited pin outside survey")
		var collision := [{"id":17,"position":a.lerp(b,.5),"size":Vector2(8,8),"yaw":.67}]
		expect(not reloaded.restore_route(accepted,collision).ok,"Saved route rechecks new hardware")
	print("Route history checks ",checks,", errors ",errors)
	quit(int(errors>0))
