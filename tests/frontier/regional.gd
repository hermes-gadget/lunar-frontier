extends "res://tests/frontier/shop_floor.gd"
## Cross-seed geology, recovery costs and both ways of making each supply.
const Provinces:=preload("res://scripts/frontier/geo/provinces.gd")
const Region:=preload("res://scripts/frontier/geo/region.gd")
const Assays:=preload("res://scripts/frontier/industry/concentrates.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")

func geology()->void:
	var first:={}
	var sample:=Vector3.ZERO
	for j in 5:
		var region:=Region.new()
		region.configure(87436+j,j)
		verify(region.spawn==region.survey.landings[j],"Arrival at "+region.SPAWNS[j])
		var seams:={}
		var deep:={}
		for d in region.deposits:
			if d.kind=="sample" and d.id=="sample_0_0_0":
				if j:verify(d.pos!=sample,"Seeded scatter")
				sample=d.pos
			if d.kind!="seam":continue
			seams[d.id]=[d.item,d.pos,d.get("grade",100)]
			if d.item in ["nickel","zircon"]:deep[d.item]=maxi(deep.get(d.item,0),d.get("grade",100))
		if j==0:first=seams
		verify(deep.get("nickel")==155 and deep.get("zircon")==165,"Deep options")
		verify(seams.size()==36 and seams==first,"Stable major geology in "+region.SPAWNS[j])
		var n:=Net.new()
		for i in 6:
			var k:String=region.survey.ITEMS[i]
			var percent:int=Provinces.GRADE[j][i]
			var at:Vector3=region.spawn
			var target:Dictionary=region.nearest(k,at,1,"seam")[0]
			verify(target.get("grade")==percent,"Local "+k+" grade "+region.SPAWNS[j]+" "+str(target))
			var m:=n.extraction(k,100,percent)
			var ordinary:=n.extraction(k)
			verify(m.kw==ordinary.kw and m.batch==ordinary.batch and absf(m.seconds-ordinary.seconds*100./percent)<.501,"Rated rate "+k)
		verify(region.snapshot().graded,"Preserve new geology")
		region.free()
	var old:=Region.new()
	old.configure(18236,0,{"version":1})
	verify(not old.snapshot().graded,"Retain legacy deposits")
	for d in old.deposits:
		if d.kind=="seam":verify(not d.has("grade"),"Legacy rate")
	old.free()

func process_local()->void:
	for ore:String in Assays.ASSAYS:
		var key:="assay_"+ore
		var record:Array=Assays.ASSAYS[ore]
		var n:=line(record[1])
		var r:Dictionary=n.recipes[key]
		var m:Dictionary=n.machines[2]
		verify(key not in n.options(2,8),"Unauthorised "+ore)
		n.learned[key]=true
		verify(key not in n.options(2,r.era-1) and key in n.options(2,r.era),"Calibration and phase "+key)
		verify(n.configure(2,key).is_empty(),"Fit calibration "+key)
		var kg:=0.
		var recovered:=0.
		for k in r.inputs:
			kg+=n.items[k].kg*r.inputs[k]
			verify(n.deposit(2,k,r.inputs[k])==r.inputs[k],"Load "+key+" · "+k)
		for k in r.outputs:recovered+=n.items[k].kg*r.outputs[k]
		verify(recovered<=kg and r.outputs.tailing>0,"Residue mass "+ore)
		n.step(2.)
		verify(m.running and m.batch==r.inputs and m.stock.is_empty(),"Batch begun "+key+" "+m.status)
		n.unwire(102)
		var paid:float=m.progress
		n.step(4.)
		verify(is_equal_approx(m.progress,paid) and not m.powered and m.batch==r.inputs,"Power cut "+key)
		var next:=Net.new()
		verify(next.restore(n.snapshot()),"Interrupted load "+key)
		verify(next.wire(102,"power",1,2).is_empty(),"Restore utility "+key)
		next.step(n.cycle_seconds(m)-2.)
		var after:Dictionary=next.machines[2]
		verify(after.stock==r.outputs and after.batch.is_empty() and key in next.options(2,r.era),"Batch conservation "+key+" · "+str(after.stock))
		verify(next.produced.get(ore,0)==r.outputs[ore],"Replacement production credit "+key)
		var baseline:=n.extraction(ore)
		verify(r.kw*r.seconds/r.outputs[ore]>baseline.kw*baseline.seconds/baseline.batch,"More expensive than a seam "+key)
		var preferred:=n.plan_bundle({ore:1},r.era,{}, {ore:key})
		verify(preferred.runs.has(key),"Opt in to local planning "+key+"  "+str(preferred.runs))

# No distant natural resource can enter this supply graph directly.
# Feed available on the local ground only, plus one physical field
# calibration for each new process. This checks for crafting cycles.
func all_local()->void:
	var n:=Net.new()
	var built:={"field":true}
	var feed:={"ore":1,"basalt":1,"silica":1}
	for era in 9:
		var size:=-1
		while size!=built.size()+feed.size():
			size=built.size()+feed.size()
			for k in n.cards:
				var c:Dictionary=n.cards[k]
				if c.era<=era and feed.has_all(c.cost.keys()):built[k]=true
			for r in n.recipes.values():
				if r.era>era or not built.has(r.maker) or r.maker in ["digger","bore"]:continue
				if r.alternate and not r.has("calibration"):continue
				if feed.has_all(r.inputs.keys()):feed.merge(r.outputs)
		for k in Career.SHIPMENTS[era]:
			verify(feed.has(k),"Central shipment · "+k)
		for key in Assays.ASSAYS:
			if Assays.ASSAYS[key][2]<=era:verify(feed.has(key),"Central supply · "+key+" by phase "+str(era))
		if era==8:
			for key in ["oxygen_liquid","hydrogen_liquid","flight_tank","crawler_hull","service_spine"]:verify(feed.has(key),"Home launch bill · "+key)

func _initialize()->void:
	geology()
	process_local()
	all_local()
	print("Regional supply   ",checks," checks  ",failed," failures")
	quit(1 if failed else 0)
