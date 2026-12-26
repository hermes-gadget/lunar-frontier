extends SceneTree
## Route search belongs to the visor. It can never fabricate Tern wheel
## evidence. Exercise both directions and every distant deposit on real data.
const Guide:=preload("res://scripts/routes/recon.gd")
const Survey:=preload("res://scripts/routes/survey.gd")
const Field:=preload("res://scripts/world/region.gd")
const Geology:=preload("res://scripts/world/geology.gd")
const Foundation:=preload("res://scripts/sim/foundation.gd")
var field:=Field.new()
var rocks:=Geology.new()
var guide:=Guide.new()
var survey:=Survey.new()
var checks:=0
var failed:=0


func _initialize() -> void:
	call_deferred("_run")


func check(ok:bool,note:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		if failed<=12:push_error(note)


func trial(origin:Vector2,dest:String,buildings:=[]) -> void:
	var goal:=Vector2(field.SITES[dest])
	var before:=survey.snapshot()
	guide.begin(origin,goal,Foundation.RESERVES+buildings)
	check(guide.pending(),"Route requested")
	guide.advance(0)
	check(guide.pending(),"Nonblocking on first frame")
	var passes:=0
	while guide.pending() and passes<44000:
		guide.advance(1000)
		passes+=1
	print("Plan ",origin," to ",dest,"   ",guide.total()," m   grade ",guide.peak,"  ",guide.examined," nodes")
	check(guide.state==Guide.READY,"Guide available to "+dest)
	if guide.state!=Guide.READY:return
	check(guide.nodes[0]==origin and guide.nodes[-1].distance_to(goal)<=30.,"Advisory endpoints")
	check(guide.total()>=origin.distance_to(goal)-30. and guide.total()<origin.distance_to(goal)*2.3,"Plausible detour")
	check(guide.path.size()==guide.metres.size() and guide.metres[0]==0.,"Mileage samples")
	check(guide.consumption(1008.)>guide.consumption(0.) and guide.consumption(0.)>0.,"Payload changes range")
	check(guide.pace.size()==guide.path.size() and guide.pace[-1]<=2.,"Decelerate on arrival")
	for i in range(1,guide.path.size()):
		var v:=guide.pace[i-1]
		var ahead:=guide.pace[i]
		var braking:=(v*v-ahead*ahead)/(2.*(guide.metres[i]-guide.metres[i-1]))
		check(v>0. and v<=9. and braking<=1.121,"Braking envelope")
		var p:=guide.path[i]
		check(guide.metres[i]>guide.metres[i-1] and p.distance_to(guide.path[i-1])<4.1,"Continuous trail")
		check(absf(p.y-field.height(p.x,p.z))<.002,"Grade follows the actual field")
	check(survey.snapshot()==before,"Planning cannot sign a route")


func dock_trial(at:Vector2) -> void:
	var destination:=Vector2(-6.,-33.)
	var depot:={"position":field.ground(destination),"size":Vector2(5.,4.),"id":22}
	var bystander:={"position":field.ground(Vector2(5.,-33.)),"size":Vector2(5.,4.),"id":27}
	guide.begin(at,destination,Foundation.RESERVES+[depot,bystander],true)
	while guide.pending():guide.advance(1500)
	check(guide.state==Guide.READY,"Reach the workshop from "+str(at))
	if guide.state!=Guide.READY:return
	var end:=guide.nodes[-1]
	check(field.ground(end).distance_to(field.ground(destination))<=11.,"Inside a 12 m transfer with margin")
	check(not guide.clearance.hit(end,guide.nodes[-2].direction_to(end),true),"Room to park at the dock")
	for segment in range(guide.nodes.size()-1):
		var closest:=Geometry2D.get_closest_point_to_segment(Vector2(44.,-54.),guide.nodes[segment],guide.nodes[segment+1])
		check(closest.distance_to(Vector2(44.,-54.))>2.9,"Avoid the crater that tipped the laden Kestrel")
	check(guide.examined<1500,"Avoid exhausting the map at a crowded stop")


func _run() -> void:
	check(field.read(),"Height field")
	check(field.ranges.size()==751*751*6*2,"Six landmark charts")
	root.add_child(rocks)
	rocks.prepare(field,0)
	guide.setup(field,rocks)
	survey.setup(field,rocks)
	for dest:String in ["Cold Cut","Glass Flats","Far Spur","Switchback Pass","Departure Terrace"]:
		trial(Vector2(10,27),dest)
	trial(Vector2(-1164.886,-466.2292),"Far Spur")
	# Returning after the mine is operating used to draw a 99° final
	# turn across the stopping distance of a loaded six-wheel truck.
	var pit:=[{"position":field.ground(Vector2(-1841.,1729.)),"size":Vector2(5.,5.)},
		{"position":field.ground(Vector2(-1840.,1721.)),"size":Vector2(3.,2.)},
		{"position":field.ground(Vector2(-1848.,1716.)),"size":Vector2(6.,4.)}]
	trial(Vector2(-25.57922,41.59387),"Far Spur",pit)
	for i in range(maxi(1,guide.nodes.size()-6),guide.nodes.size()-1):
		var p:=guide.nodes[i]
		var next:=p.direction_to(guide.nodes[i+1])
		if p.distance_to(guide.destination)>16.:continue
		check(absf(guide.nodes[i-1].direction_to(p).angle_to(next))<deg_to_rad(55.),"Gentle stopping arc")
		check(not guide.clearance.hit(p,next),"Clear the pit power gear on approach")
	trial(Vector2(-1856.562,1706.621),"Landing Bench")
	trial(Vector2(45,-28),"Glass Flats")
	trial(Vector2(45.54815,-31.20995),"Glass Flats")
	guide.clearance.buildings(Foundation.RESERVES)
	for detailed in [false,true]:
		check(is_inf(guide._surface(Vector2(54.35,-51.67),Vector2(42.35,-51.67),detailed)),
			"Test both wheel lines, even on a passable centre grade")
	dock_trial(Vector2(1314.347,-1419.668))
	dock_trial(Vector2(1314.,-1419.))
	dock_trial(Vector2(57.44,-34.6))
	guide.begin(Vector2(80,0),Vector2(2980,0),[])
	check(guide.state==Guide.NO_ROUTE and not guide.pending(),"Keep suggested routes inside the rover zone")
	guide.begin(Vector2.ZERO,Vector2(900,900),[{"position":Vector3.ZERO,"size":Vector2(200,200)}])
	while guide.pending():guide.advance()
	check(guide.state==Guide.NO_ROUTE,"No exit from a blocked cell")
	guide.begin(Vector2.ZERO,Vector2(600,600),[])
	guide.cancel()
	guide.advance()
	check(guide.state==Guide.IDLE and guide.path.is_empty(),"Cancellation forgets geometry")
	print("Advisory course. Checks ",checks,"  Errors ",failed)
	quit(int(failed>0))
