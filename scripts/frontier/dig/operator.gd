extends RefCounted
## The skid's inspector and the field projection edit the same course.
## Only pressing Apply in the field commits the quoted job.
const Course=preload("res://scripts/frontier/dig/course.gd")
const OPTIONS:={
	"mode":["Profile","Tunnel removes rock above the bed. Grade cuts high ground and fills low ground from your loose spoil. Changing profiles resets the gradient."],
	"count":["Length","Each stroke advances 8 m. The 192 m tether can be redeployed by salvaging the skid and setting up again at the face."],
	"grade":["Gradient","Negative slopes descend away from the skid. Keep a rail approach within ±14%."],
	"lift":["Starting floor","Height relative to the launch skid. Lower it to meet ground. The surveyed path begins 3.5 m ahead of the skid."],
	"width":["Width","Leave extra space for a walkway, services and the turning radius of your rover."],
	"height":["Clearance","Tunnel sets the height of the open bore. Grade sets the maximum depth of a cut or fill above and below the bed."]}


static func station(b,m:Dictionary)->void:
	var j:Dictionary=m.get("drive",{})
	var state:=Course.station_label(m)
	var rating:="Supply 18 kW from behind the skid. Fit a radiator to the same circuit. Power loss or a thermal trip stops the head until the circuit recovers."
	var energy:="%.2f kW    ·    %.0f °C"%[m.kw if m.powered else 0.,m.heat]
	if Course.busy(m):
		var paused:bool=j.phase=="paused"
		var note:String=j.reason if paused else m.status
		var details:="Stroke %d of %d    ·    %.0f%%
%s

%s"%[j.index+1,j.plan.count,j.spent*100./j.need,note,rating]
		b.row("mole/hold","Resume pass" if paused else "Pause pass",note,details,"Resume" if paused else "Pause","","%d m"%int(j.index*Course.TRAVEL),b.WARN if paused or not m.running else b.OKAY)
		b.row("mole/face","Locate cutter",state,"Mark the current cutting face on the visor. Keep clear of the next stroke.","Mark")
		b.row("mole/stop","End this pass","Keep completed work","Stow the cutter. Spent energy and any partial stroke are lost. Finished cuts and the spoil balance remain.","Confirm stop" if b.context.get("stop_mole",false) else "Stop")
	else:
		b.row("mole/survey","Survey a pass",state,"Project a tunnel or grade from the front of the skid. Preview the entire run, then engage the cutter. Completed strokes become permanent terrain.\n\n"+rating,"Project path")
	if not j.is_empty():
		var detail:="Cut     %.1f m³\nFill     %.1f m³\nUsed     %.3f kWh\n\nLoose spoil available in Earthworks    %.1f m³"%[j.cut,j.fill,j.energy/3600.,b.w.ops.spoil]
		b.row("mole/account","Earthworks balance","%+.1f m³ spoil    ·    %.2f kWh"%[j.cut-j.fill,j.energy/3600.],detail,"")
	b.row("forecast","Circuit",energy,rating,"Inspect grid")
	b.row("connect","Route a connection","Power lead","Connect the rear supply to a source or an existing grid. Leave the cutter's travel path clear.","Connect")


static func operate(b,id:int,key:String)->void:
	var w:Node=b.w
	var m:Dictionary=w.net.machines.get(id,{})
	if m.get("kind")!="roadheader":return
	if key!="mole/stop":b.context.erase("stop_mole")
	match key:
		"mole/survey":
			if Course.busy(m):return
			b.close()
			w.work.survey_drive(id)
		"mole/hold":
			if not Course.busy(m):return
			var resume:bool=m.drive.phase=="paused"
			var reason:String=w.ops.mole.resume(id) if resume else w.ops.mole.pause(id)
			b.tip(reason if reason!="" else ("Pass resumed" if resume else "Drive paused"))
		"mole/face":
			if not Course.busy(m):return
			var at:=Course.point(m,m.drive.plan,m.drive.index*Course.TRAVEL)
			w.pilot.pin={"name":"Mole %03d · cutting face"%id,"pos":at,"id":id}
			b.close()
		"mole/stop":
			if not b.context.get("stop_mole",false):
				b.context.stop_mole=true
				b.tip("Confirm to discard the unfinished stroke")
			else:
				b.context.erase("stop_mole")
				w.ops.mole.stop(id)
				b.tip("Cutter stowed")


static func options(b)->void:
	var p:Dictionary=b.w.work.course
	var labels:={"mode":p.mode.capitalize(),"count":"%d m    ·    %d strokes"%[p.count*Course.TRAVEL,p.count],
		"grade":"%+d%%"%p.grade,"lift":"%+.2f m"%(p.lift*.25),"width":"%d m"%p.width,"height":"%d m"%p.height}
	for key in OPTIONS:
		b.row(key,OPTIONS[key][0],labels[key],OPTIONS[key][1]+"\n\nAdjust with left or right.","Next","Previous")
	b.row("defaults","Reset pass","48 m tunnel    ·    −12%","Restore the initial profile.","Reset")
	b.row("view","View path","Return to field","Check spoil, total work and safety clearance before engaging.","Show projection")


static func adjust(b,key:String,by:int)->void:
	var kit=b.w.work
	if key=="view":
		b.close()
		return
	if key=="defaults":kit.course=Course.STANDARD.duplicate()
	elif key in OPTIONS:Course.change(kit.course,key,by)
	kit._timer=0.
	b.rebuild()


static func input(kit,event:InputEvent)->bool:
	var ctl=kit.w.controls
	var key:Key=ctl.shortcut_key(event)
	if ctl.pressed(event,"wheel"):kit.w.book.open("tools")
	elif ctl.pressed(event,"survey"):Course.change(kit.course,"mode",1)
	elif ctl.pressed(event,"left") or ctl.pressed(event,"right"):
		var signum:=1 if ctl.pressed(event,"right") else -1
		Course.change(kit.course,"grade" if ctl.held("slow") else "count",signum)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		Course.change(kit.course,"grade" if ctl.held("slow") else "count",1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
	elif key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
		Course.change(kit.course,"grade" if key in [KEY_UP,KEY_DOWN] else "count",1 if key in [KEY_UP,KEY_RIGHT] else -1)
	elif ctl.tool_pressed(event) or ctl.pressed(event,"use"):kit.apply()
	else:return false
	kit._timer=0.
	return true


static func footer(ctl)->String:
	return "%s  Engage    %s / %s  %s    %s  Profile    %s  Options    %s  Cancel"%[
		ctl.hint("action"),ctl.hint("left"),ctl.hint("right"),"Gradient" if ctl.held("slow") else "Length",
		ctl.hint("survey"),ctl.hint("wheel"),ctl.hint("back")]


static func launch(kit,p:Dictionary)->void:
	var axis:=Vector3.FORWARD.rotated(Vector3.UP,p.yaw*PI*.5)
	var side:=axis.cross(Vector3.UP)
	var mouth:Vector3=p.pos+axis*3.5+Vector3.UP*.45
	var point:=mouth+axis*6.
	kit._paths.append([mouth,point,point-axis*1.7+side,point,point-axis*1.7-side])
	kit._paths.append([mouth-side*3.,mouth+side*3.])
	if kit.tool=="place":kit.title+="   /   Cut "+["north","west","south","east"][p.yaw]


static func project(kit)->void:
	var w:Node=kit.w
	var m:Dictionary=w.net.machines.get(kit.skid,{})
	var p:Dictionary=kit.course
	if m.get("kind")!="roadheader":
		kit.problem="Roadheader removed"
		kit.title=kit.problem
		return
	var signature:={"settings":p,"geo":w.geo.revision,"build":w.works.revision,"spoil":w.ops.spoil}
	if kit._previous!=signature or kit._cooldown<=0.:
		var costs:Dictionary=kit._proposal.get("drive_costs",{})
		kit._proposal=w.ops.mole.quote(kit.skid,p,costs)
		kit._proposal.drive_costs=costs
		kit._previous=signature.duplicate(true)
		kit._cooldown=.55
	var q:Dictionary=kit._proposal
	var cross:Vector3=Course.forward(m).cross(Vector3.UP)*p.width*.5
	var rise:Vector3=Vector3.UP*p.height
	var a:=Course.point(m,p,0.)
	var z:=Course.point(m,p,p.count*Course.TRAVEL)
	kit._paths.append([a,z])
	for signum in [-1.,1.]:
		var side:Vector3=cross*signum
		kit._paths.append([a+side,z+side])
		if p.mode=="tunnel":kit._paths.append([a+side+rise,z+side+rise])
	for i in p.count+1:
		var bed:=Course.point(m,p,i*Course.TRAVEL)
		var left:=bed-cross
		var right:=bed+cross
		if p.mode=="tunnel":kit._paths.append([left,right,right+rise,left+rise,left])
		else:kit._paths.append([left+Vector3.UP*.6,left,right,right+Vector3.UP*.6])
		if i==q.at:
			var flag:=rise if p.mode=="tunnel" else Vector3.UP*2.5
			kit._paths.append([left,right+flag])
			kit._paths.append([right,left+flag])
	kit.title="%s   /   %d × %d m    ·    %d m    ·    %+d%%    ·    %+.2f m"%[p.mode.capitalize(),p.width,p.height,p.count*Course.TRAVEL,p.grade,p.lift*.25]
	kit.problem=q.error
	if kit.problem=="" and m.pos.distance_to(w.actor.position)>18.:kit.problem="Return within 18 m to engage"
	kit.subtitle="Cut %.1f   ·   Fill %.1f   ·   %+.1f m³ to spoil   ·   %.2f kWh   /   %.0f s"%[q.cut,q.fill,q.cut-q.fill,q.time*Course.LOAD/3600.,q.time]
	if kit.problem!="":kit.subtitle=kit.problem
