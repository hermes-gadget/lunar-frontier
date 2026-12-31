extends RefCounted
## Recommissioning the missing survey network is optional. Every archive
## has its own original recorder, a later account and a physical instrument.
const Parts:=preload("res://scripts/frontier/range/reliefs.gd")
const Cavern:=preload("res://scripts/frontier/geo/cavern.gd")
const Crossing:=preload("res://scripts/frontier/range/crossing.gd")
const WINDOW:=420.
const EXCHANGE:=[
	[{"iron":16,"wire":18},{"railstock":3}],
	[{"plate":8,"cable":3},{"cell":4}],
	[{"tube":12,"circuit":5},{"condenser":2}]]
const HEADS:=[["Heater banks","Open branches"],["Azimuth","Elevation"],["Feed position","Point motor"],["Feed rate","Bypass valves"],["Supply taps","Occupants"]]
const UNITS:=[[" × 2 kW"," × 3 kW"],[" steps"," steps"],["",""],[" × 3 L/s"," × 2 L/s"],[" × 1 L/s"," × 2 L/s"]]
const INSTRUCTIONS:=[
	"Open the two intact returns. Each branch takes 3 kW. Bring heater power up to the thaw point without boiling off the sample.",
	"Centre the older exposure over the new star fix. Each notch moves the pointing error by 3°. Refine both axes until the two images register.",
	"The burned contacts are mirrored around the centre. Route intake 2 to the matching output. A closed route lights the white pilot.",
	"Keep two primary pumps online. Hold 2 L/s through the turbine and return the balance to the cold loop.",
	"Prove two breathing circuits. Each person needs 2 L/s at the mask. Match the supply before you open an extraction window."]
const TARGET:=[Vector2i(3,2),Vector2i(4,3),Vector2i(2,4),Vector2i(2,2),Vector2i(4,2)]
const ROLES:=["Kite · Sable survey","Arun · Morrow traverse"]
const NEXT:=["Read the site plate","Locate the archive underground","Refit the station","Test the instrument","Choose a permanent use","In service"]
var progress:=[]
var posts:Array[Vector3]=[]
var records:Array[Vector3]=[]
var roots:Array[Vector3]=[]
var left:=0.
var attempt:=0
var rescue:="" # empty, window, aboard, home
var home:=0
var last_exchange:=-1
var exchanges:=0
var revision:=0

func _init()->void:
	for i in 5:
		progress.append({"phase":0,"setting":Vector2i(0,0),"result":-1,"trials":0,"staff":false,"log":false})

func setup(geo)->void:
	posts.clear()
	records.clear()
	roots.clear()
	for i in 5:
		var c:Dictionary=geo.caves[Parts.GALLERIES[i]]
		assert(c.name==Parts.TITLES[i])
		var axis:Vector2=c.axis
		var q:=Vector2(c.pos.x,c.pos.z)-axis*16.+axis.orthogonal()*14.
		# Seek a level ledge near the mouth, independently of sample RNG.
		var height:float=geo.bed.base(q.x,q.y)
		var best:=INF
		var site:=Vector3(q.x,height,q.y)
		for turn in 7:
			for step in 5:
				var pos:=q-axis*(step*6.)+axis.orthogonal()*(turn*4.)
				var y:float=geo.bed.base(pos.x,pos.y)
				var tilt:=0.
				for side in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
					var edge:Vector2=pos+side*3.
					tilt=maxf(tilt,absf(y-geo.bed.base(edge.x,edge.y)))
				var rating:=tilt+float(turn+step)*.023
				if rating<best:
					best=rating
					site=Vector3(pos.x,y,pos.y)
		posts.append(site)
		roots.append(c.pos)
		var cut:Dictionary=c.passages[Parts.BRANCHES[i]]
		var xy:=Cavern.axis_point(cut,.69)
		records.append(Vector3(xy.x,geo.bed.column(xy.x,xy.y)[0],xy.y))

func snapshot()->Dictionary:
	return {"progress":progress.duplicate(true),"left":left,"attempt":attempt,"rescue":rescue,"home":home,"trades":exchanges,"last":last_exchange}

func restore(s:Dictionary)->void:
	progress=s.progress.duplicate(true)
	left=s.left
	attempt=s.attempt
	rescue=s.rescue
	home=s.home
	exchanges=s.trades
	last_exchange=s.last
	revision+=1

func done(i:int,side:=-1)->bool:
	return progress[i].phase==5 and (side<0 or progress[i].result==side)

func unlocked(i:int)->bool:
	match i:
		0:return true
		1,2:return progress[0].phase>=2
		3:return progress[1].phase>=2 and progress[2].phase>=2
		4:return done(0) and done(1) and done(2) and done(3)
	return false

func nearest(p:Vector3,reach:float,under:=false)->int:
	var at:=-1
	var sites:=records if under else posts
	for i in sites.size():
		var d:=sites[i].distance_to(p)
		if d<reach:
			at=i
			reach=d
	return at

func destination(i:int)->Dictionary:
	var inside:bool=progress[i].phase==1 or i==4 and rescue=="window"
	var p:Vector3=records[i] if inside and progress[i].staff else roots[i] if inside else posts[i]
	var label:String=Parts.TITLES[i]+"   /   "+("Archive" if progress[i].staff else "Entrance" if inside else Parts.ROLES[i])
	if not inside:label=Parts.TITLES[i]+"   /   "+Parts.ROLES[i]
	return {"pos":p,"name":label}

func _touch(r,i:int,under:bool)->String:
	if i<0 or i>=5 or not unlocked(i) or r.w.era()<2:return "No carrier lock"
	if r.driving or r.w.freight.riding or r.w.work.mast:return "Approach on foot"
	var p:Vector3=records[i] if under else posts[i]
	if not r.reach(p,4.8):return "Approach "+("the underground recorder" if under else Parts.ROLES[i])
	return ""

func read(r,i:int,under:bool)->String:
	var issue:=_touch(r,i,under)
	if issue:return issue
	var row:Dictionary=progress[i]
	if not under:
		if row.phase!=0:return "Plate already filed"
		row.phase=1
		r.w.pilot.pin=destination(i)
		revision+=1
		return "Entrance marked   ·   deploy a seismic staff underground"
	if row.phase!=1:return "Read the surface plate first" if not row.phase else "Log already filed"
	if not row.staff:return "Use a seismic staff near the archive"
	if r.near_gear("survey_lamp",14.,records[i])==0 and not (r.w.pilot.lamp and r.w.pilot.charge>.05):
		return "Light the plate with the suit lamp or a tripod"
	if unstable(i) and not r.braced(i):return "Place a roof prop within 20 m of the recorder"
	row.log=true
	row.phase=2
	r.w.pilot.pin=destination(i)
	revision+=1
	r.reply(i)
	return "Archive copied   ·   return to the surface"

static func unstable(i:int)->bool:return i in [2,3,4]

func scan(r,p:Vector3)->String:
	var i:=nearest(p,42.,true)
	if i<0 or progress[i].phase!=1:return "No open search within 42 m"
	if not r.reach(p,3.9):return "Stand beside the seismic staff"
	if r.w.pilot.charge<.025:return "Charge the instrument from the suit"
	r.w.pilot.charge-=.025
	progress[i].staff=true
	r.w.pilot.pin=destination(i)
	revision+=1
	return "Bearing acquired   ·   "+("unstable roof" if unstable(i) else "roof steady")

func rebuild(r,i:int)->String:
	var why:=_touch(r,i,false)
	if why:return why
	if progress[i].phase!=2:return "Find both accounts first"
	var problem:String=r.pay(posts[i],Parts.REPAIR[i])
	if problem:return problem
	progress[i].phase=3
	revision+=1
	return "Instrument ready   ·   set both controls"

func turn(r,i:int,axis:int,by:int)->String:
	var problem:=_touch(r,i,false)
	if problem:return problem
	if axis not in [0,1] or absi(by)!=1 or progress[i].phase!=3:return "Controls locked"
	var v:Vector2i=progress[i].setting
	v[axis]=clampi(v[axis]+by,0,6)
	progress[i].setting=v
	revision+=1
	return ""

func reading(i:int)->String:
	var v:Vector2i=progress[i].setting
	match i:
		0:return "%d kW input   /   %d kW needed"%[v.x*2,v.y*3]
		1:return "Residual  %+.0f° azimuth   /   %+.0f° elevation"%[(4-v.x)*3.,(3-v.y)*3.]
		2:return "Test cart   /   "+("Contact" if v.x+v.y==6 else "No circuit")
		3:return "%d L/s to turbine   /   %d L/s bypassed"%[v.x*3-v.y*2,v.y*2]
		4:return "%d L/s supply   /   %d L/s masks"%[v.x,v.y*2]
	return ""

func test(r,i:int)->String:
	var issue:=_touch(r,i,false)
	if issue:return issue
	var row:Dictionary=progress[i]
	if row.phase!=3:return "Instrument unavailable"
	if r.w.pilot.charge<.012:return "Test lead requires suit power"
	r.w.pilot.charge-=.012
	row.trials+=1
	if row.setting!=TARGET[i]:
		return ["Check the two outlets and balance the heater", "Bring both axes to zero","Select intake two and check the contact","Keep two pumps online with 2 L/s to the turbine","Two seats   ·   balance both flows"][i]
	row.phase=4
	revision+=1
	return "Circuit proved   ·   choose a permanent use" if i!=4 else "Seal test complete   ·   occupants safe"

func decide(r,i:int,side:int)->String:
	var issue:=_touch(r,i,false)
	if issue:return issue
	if i==4:return start_rescue(r)
	if side not in [0,1] or progress[i].phase!=4:return "Commissioning closed"
	if i==2 and side==0:
		issue=Crossing.issue(r.w)
		if issue:return issue
	issue=r.pay(posts[i],Parts.BILLS[i][side])
	if issue:return issue
	progress[i].result=side
	progress[i].phase=5
	match i:
		0:r.w.net.learned["brine_return" if side==0 else "fines_return"]=true
		2:
			if not side:Crossing.open(r.w.geo)
		3:r.enable_heat(side)
	revision+=1
	r.w.report(Parts.TITLES[i],Parts.LINK[i][side])
	return "Installation commissioned"

func trade(r)->String:
	if not done(2,1):return "No exchange yard"
	var problem:=_touch(r,2,false)
	if problem:return problem
	var stamp:=floori(r.w.elapsed/600.)
	if stamp<=last_exchange:return "Wait until the next ten-minute shift"
	var pair:Array=EXCHANGE[stamp%EXCHANGE.size()]
	for k in pair[1]:
		if r.w.pilot.room(k)<pair[1][k]:return "Clear room in your pack for the return cargo"
	problem=r.pay(posts[2],pair[0],false)
	if problem:return problem
	for k in pair[1]:
		r.w.pilot.retain(k,pair[1][k])
	last_exchange=stamp
	exchanges+=1
	return "Return shipment received"

func readiness(r)->String:
	if rescue!="" or progress[4].phase!=4:return "Rescue unavailable"
	if not r.car or r.car.p.distance_to(posts[4])>60.:return "Park Wayfarer within 60 m of the refuge uplink"
	if "jump_seats" not in r.car.modules:return "Fit rescue seats at the equipment rack"
	if r.car.air<600. or r.car.energy<8.:return "Supply Wayfarer with 600 s of air and 8 kWh"
	if not r.braced(4):return "Restore the roof prop underground"
	if not r.clinic():return "Staff a breathable Hearth with a recovery cot"
	return ""

func start_rescue(r)->String:
	var reason:=readiness(r)
	if reason:return reason
	var issue:String=r.pay(posts[4],Parts.BILLS[4][0])
	if issue:return issue
	rescue="window"
	attempt+=1
	left=WINDOW
	r.w.report("Both alive","Seven minutes   ·   reach the refuge and return")
	r.w.pilot.pin=destination(4)
	revision+=1
	return "Life support transferred   ·   escort the two surveyors"

func escort(r)->String:
	var issue:=_touch(r,4,true)
	if issue:return issue
	if rescue!="window":return "Start the transfer at the uplink first"
	if not r.braced(4):return "Shore the passage"
	if not r.car or r.car.p.distance_to(posts[4])>60. or "jump_seats" not in r.car.modules:return "Restore the rescue pallet"
	if r.car.air<120. or r.car.energy<1.:return "Pressurise Wayfarer"
	# Escort follows the engineer back through the pass. Both patients
	# still use the temporary circuit until the pallet door is closed.
	rescue="escort"
	r.w.channel.offer("kite_step")
	r.convoy.step(0.)
	r.w.pilot.pin={"pos":r.mobile.transform*r.mobile.OUT,"name":"Wayfarer rescue pallet"}
	revision+=1
	return "Move to Wayfarer's rear hatch with both surveyors"

func board(r)->String:
	if rescue!="escort" or not r.at_hatch():return "Bring the surveyors to the rear hatch"
	if not r.together():return "Wait for both surveyors to reach the vehicle"
	if r.car.air<120. or r.car.energy<1.:return "Pressurise Wayfarer"
	r.car.air-=120.
	r.car.energy-=1.
	rescue="aboard"
	r.w.channel.offer("arun_ready")
	left=0.
	var destination_id:int=r.clinic()
	if destination_id:r.w.pilot.pin=r.w.works.site_pin(destination_id)
	revision+=1
	return "Both aboard   ·   return to a staffed Hearth"

func land(r)->String:
	var id:int=r.clinic()
	if rescue!="aboard" or not id or not r.at_hatch():return "Check the recovery cot and approach the rear hatch"
	if r.car.p.distance_to(r.w.works.sites[id].pos)>48.:return "Park within 48 m of the staffed Hearth"
	home=id
	rescue="home"
	r.w.channel.conversation(["kite_quiet","arun_duty"])
	progress[4].result=0
	progress[4].phase=5
	revision+=1
	r.w.report("Two home","Kite and Arun   ·   field service and clinic")
	return "Rescue complete"

func abort(r)->void:
	if rescue not in ["window","escort"]:return
	left=0.
	rescue=""
	revision+=1
	r.w.report("Fallback circuit","Crew safe at the refuge   ·   renew transfer supplies")

func step(r,dt:float)->void:
	if rescue not in ["window","escort"]:return
	var before:=left
	left=maxf(0.,left-dt)
	if before>90. and left<=90.:r.w.report("90 seconds","Return to the rear hatch")
	if not left:abort(r)
