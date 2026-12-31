extends "res://tests/frontier/rail_blocks.gd"
const Board:=preload("res://scripts/frontier/ui/rail_board.gd")

func yard()->void:
	_new()
	w.transit=d
	for id in 4:
		var x:=180.*id
		_station(id+1,x,0)
		station(10+id,"depot",Vector3(x,0.,14.))
		cable(101+id,10+id)
	station(5,"signal",Vector3(90.,0.,0.))
	station(6,"signal",Vector3(450.,0.,0.))
	_tick(4)

func cable(src:int,to:int)->void:
	expect(w.net.wire(750+to,"power",src,to)=="","General supply")

func stops(quantity:int)->void:
	yard()
	expect(d.proposal(1,2,[2]).has("error") and d.proposal(1,2,[2]).error!="","Reject repeated terminus")
	expect(d.proposal(1,4,[2,3,2]).error!="","Reject reversing route")
	w.net.deposit(10,"ore",quantity)
	w.net.deposit(13,"wire",14)
	var error:=d.create(1,4,"ore",[5,2,3,6])
	if not error.is_empty():
		expect(false,"Through route rejected "+error)
		return
	var line:Dictionary=d.lines.values()[0]
	var car:int=d.fleet.keys()[0]
	if not line.has("calls"):
		expect(false,"Missing stopping pattern")
		return
	expect(d.set_return(line.id,"wire")=="","Return stock")
	expect(line.calls.size()==2 and line.calls[0].at<line.calls[1].at,"Running order")
	expect(d.can_remove(2)!="","An intermediate stop holds up the track")
	var baseline:Dictionary=d.rail_cost(line,"ore")
	d.Calls.adjust(d,line,2,"dwell",false)
	var after:Dictionary=d.rail_cost(line,"ore")
	expect(after.cycle-baseline.cycle>=15.9,"Price both visits")
	for i in 3:d.Calls.adjust(d,line,2,"drop",false)
	d.Calls.adjust(d,line,2,"platform",false)
	expect(line.calls[0].drop==4 and line.calls[0].platform==11,"Explicit assignment")
	line.calls[0].collect=2
	line.calls[1].drop=8
	line.calls[1].collect=4
	w.net.machines[12].stock={"plate":w.net.machines[12].capacity}
	var v:Dictionary=d.fleet[car]
	var passengers:=0
	var opened:=0
	var back:=false
	var energy:=0.
	var old:=-1
	for i in 4000:
		_tick()
		if v.get("doors",0)!=old and v.has("doors"):
			opened+=1
			var sid:int=v.doors
			expect(v.speed==0. and d.platform(car).distance_to(d.stops[sid].pos)<7.,"Stop at platform")
			expect(d.rail.berth(sid)==v.id,"Hold platform authority")
			expect(v.s==line.signals[sid],"No snapping across final stopping distance")
			if opened==1:
				expect(sid==2 and w.net.machines[11].stock.get("ore",0)==mini(4,quantity),"Deliver at intermediate")
				w.train=car
				passengers+=1
				var sign:=Board.reading(w)
				expect(sign.arrived and sign.platform,"Board at intermediate")
				var saved:=d.snapshot()
				expect(d.Returns.valid(saved),"Valid open doors")
				d.restore(saved)
				v=d.fleet[car]
				line=d.lines[v.line]
				var loading:int=v.load
				_tick(4)
				expect(loading==v.load,"No duplicate transfer after save")
				var corrupt:=saved.duplicate(true)
				corrupt.lines[line.id].calls[0].erase("last")
				expect(not d.Returns.valid(corrupt),"Door-open receipt missing")
				saved.fleet[car].dwell=999.
				expect(not d.Returns.valid(saved),"Reject forged stop")
			elif opened==2:
				expect(sid==3 and w.train==car,"Ride through to second call")
				expect(d.platform(car).is_finite() and Board.reading(w).arrived,"Alight at requested platform")
				w.train=0
				expect(not w.net.machines[12].stock.has("ore"),"Preserve full destination")
				w.net.machines[12].stock={}
			elif opened==3:expect(sid==3 and v.mode=="return","Reverse order")
			elif opened==4:expect(sid==2 and v.mode=="return","Last return stop")
		old=v.get("doors",0)
		if v.mode=="return":back=true
		if back and v.mode=="home" and v.load==0:
			energy=v.grid_kj
			break
	print("Stops ",opened," balances ",d.delivered,"   terminal ",w.net.machines[13].stock,"   service ",v.status)
	expect(opened==4 and passengers==1 and energy>0.,"Train completes loop, meters power and takes rider")
	expect(d.delivered.get("ore")==quantity and w.net.machines[13].stock.get("ore",0)==maxi(0,quantity-4),"Every ore parcel delivered exactly once")
	expect(d.delivered.get("wire")==14 and w.net.machines[12].stock.get("wire")==4 and w.net.machines[10].stock.get("wire")==8,"Split return")
	expect(v.get("next_call",-1)==-1 and not v.has("doors") and d.Returns.valid(d.snapshot()),"Clean end of route")

func passengers_only()->void:
	yard()
	var result:=d.create(1,4,"",[2,3])
	if result!="":
		expect(false,result)
		return
	var v:Dictionary=d.fleet.values()[0]
	var visits:=[]
	var last:=0
	for tick in 1800:
		_tick()
		if v.has("doors") and last!=v.doors:visits.append(v.doors)
		last=v.get("doors",0)
		if visits.size()>=4:break
	expect(visits==[2,3,3,2],"Passenger-only timetable runs both ways "+str(visits))
	expect(d.trips==0,"No freight credit for empty passenger service")

func passing()->void:
	yard()
	_station(8,180.,-16.)
	expect(d.Calls.platforms(d,2,[1,2,3])==[8],"Parallel platform assignment")
	var a:=_call(1,2,[5])
	var offer:=d.proposal(2,1,[5],{5:1})
	if offer.error!="":
		expect(false,offer.error)
		return
	var main:Dictionary=d.lines[a.line]
	expect(offer.cost.railstock>main.cost.railstock and offer.cost.cable>=main.cost.cable+2,"Both turnouts priced")
	expect(d.proposal(2,1,[5],{5:3}).error!="","Bad track side")
	expect(d.proposal(2,1,[],{5:1}).error!="","Missing signal")
	expect(d.create(2,1,"",[5],offer)=="","Commission siding")
	var b:Dictionary=d.fleet.values().back()
	var relief:Dictionary=d.lines[b.line]
	expect("called" in d.call_train(b.line,1),"Opposing passenger train")
	var snap:=d.snapshot()
	expect(d.Returns.valid(snap),"Paid branch persists")
	snap.lines[b.line].siding[5]=0
	expect(not d.Returns.valid(snap),"Unknown branch")
	var meet:=false
	var nearest:=INF
	var west:=false
	var east:=false
	for i in 1800:
		_tick()
		if a.mode=="out" and b.mode=="out":
			var point:Vector3=d.Profile.sample(main,a.s)
			var other:Vector3=d.Profile.sample(relief,b.s)
			nearest=minf(nearest,point.distance_to(other))
			if point.x>other.x:meet=true
		if a.mode=="away":east=true
		if b.mode=="away":west=true
		if west and east:break
	print("Passing  ",a.status," / ",b.status,"  nearest ",nearest,"  ",d.rail.zones)
	expect(meet and nearest>=6.8 and nearest<9.5,"Opposing trains meet on separate tracks")
	expect(west and east,"No junction deadlock")

const Career:=preload("res://scripts/frontier/sim/career.gd")
class SupplyYard extends Bridge:
	var career:=Career.new()

func regional_service()->void:
	if is_instance_valid(w):w.free()
	w=SupplyYard.new()
	root.add_child(w)
	w.works.w=w
	d=Dispatch.new()
	w.add_child(d)
	d.setup(w)
	w.transit=d
	feed={}
	w.career.era=4
	w.career.staff_ok=true
	w.career.housing.home=81
	for i in 2:
		_station(i+1,300.*i,0)
		station(i+10,"depot",Vector3(300.*i,0,12))
		cable(101+i,10+i)
	var n:Net=w.net
	n.consumer(81,Vector3(301,0,34),2.8)
	for i in 2:
		n.add(85+i,"fission",Vector3(285.+33.*i,0,34),0.)
		n.add(87+i,"radiator",Vector3(285.+33.*i,0,42),0.)
		cable(85+i,87+i)
		expect(n.wire(850+i,"power",85+i,81)=="","Back up inhabited building")
	_tick(5)
	expect(d.create(1,2,"ore")=="","Commission regional service")
	var delivered:=-1
	var started:=false
	for j in 6000:
		if delivered!=d.trips:
			delivered=d.trips
			if delivered==3:
				var quote:=Career.Proof.report(w)
				expect(Career.Proof.reason(w,quote)=="" and quote.parcels==0 and quote.trips==3,"Three paid rail arrivals at the settlement")
				Career.Proof.toggle(w,quote.home,quote.source)
				started=w.career.service.get("status")=="active"
				if not started:break
			if delivered<4:n.deposit(10,"ore",6)
		_tick()
		if started:
			Career.Proof.step(w)
			var r:Dictionary=w.career.service
			if r.get("status")!="active":break
			if n.grid.withheld!=r.source or n.machines[r.source].generation!=0.:
				if n.clock>r.start+.01:
					expect(false,"Primary reconnected too early")
					break
	print("Town by rail   ",w.career.service,"  ",d.trips," loads   ",n.machines[11].stock)
	expect(started and w.career.service.get("status")=="passed","Prove continuity by rail")
	expect(d.trips==4 and n.machines[11].stock.get("ore")==24 and not n.grid.withheld,"Fourth real load delivered on backup")

func _run():
	regional_service()
	passing()
	stops(28)
	stops(3)
	passengers_only()
	w.free()
	print("Scheduled calls   ",checks," checks   ",faults," failures")
	quit(int(faults>0))
