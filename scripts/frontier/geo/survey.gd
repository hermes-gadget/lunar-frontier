extends RefCounted
## Fixed industrial geology and per-expedition field discoveries. Stable IDs
## survive a changed point of entry or a different order of streamed chunks.
const Provinces:=preload("res://scripts/frontier/geo/provinces.gd")
var regional:=true
const Bed=preload("res://scripts/frontier/geo/bedrock.gd")
const Probes:=preload("res://scripts/frontier/geo/expedition_find.gd")
const SPAWNS=["Landing Bench","Meridian Ridge","Frost Basin","Tycho Scar","Hollow Highlands"]
const ITEMS=["ore","basalt","silica","ice","ilmenite","sulphur","nickel","zircon"]
const FIELD={"crystal":150,"inclusion":40,"instrument":60,"log":80}
const TITLES={"ore":"Iron breccia","basalt":"Dense basalt","silica":"Silica glass","ice":"Water ice","frost":"Shallow ice",
		"ilmenite":"Ilmenite band","sulphur":"Sulphur nodules","nickel":"Nickel vein","zircon":"Zircon lens",
		"crystal":"Resonant crystal","inclusion":"Refractory inclusion","instrument":"Survey instrument","log":"Field record",
		"morrow_probe":"Morrow probe","sable_probe":"Sable probe"}
var field:Bed
var rng:=RandomNumberGenerator.new()
var deposits:Array[Dictionary]=[]
var catalog:Dictionary[String,Dictionary]={}
var caves:Array[Dictionary]=[]
var landings:Array[Vector3]=[]
var rescue_sites:Array[Vector3]=[]
var taken:Dictionary={}
var _occupied:Array[Vector2]=[]


func _surface(point:Vector2)->Vector3:
	return Vector3(point.x,field.base(point.x,point.y),point.y)


func _gallery(title:String,at:Vector2,angle:float,half_length:float,width:float,drop:float,style:String,major:bool)->void:
	var axis:=Vector2(-sin(angle),-cos(angle))
	var floor_m:=field.base(at.x,at.y)-drop
	var ends:Array[Vector3]=[]
	for signum:float in [-1.,1.]:
		var p:=_surface(at+signum*axis*half_length)
		ends.append(p)
		floor_m=minf(floor_m,p.y-drop*.95)
	var center:=Vector3(at.x,floor_m,at.y)
	var height:=minf(13.,width*.75+1.)
	var climb:=maxf(ends[0].y,ends[1].y)-floor_m+.8
	var op:={"mode":"gallery","pos":center,"size":Vector3(width*2.,height,half_length*2.),
		"yaw":angle,"drop":climb,"bend":sin(at.x+at.y),"profile":style}
	field.add(Bed.prepare(op),true)
	caves.append({"name":title,"pos":ends[0],"exit":ends[1],"center":center,"major":major,
			"style":style,"axis":axis,"length":half_length,"width":width})


func _mark(id:String,kind:String,item:String,pos:Vector3,amount:int,tier:int,label:String)->void:
	var record:={"id":id,"kind":kind,"item":item,"pos":pos,"amount":amount,"tier":tier,
			"name":label,"anchor":pos,"depth":maxf(0.,field.base(pos.x,pos.z)-pos.y)}
	if amount>=0:
		record.amount=maxi(0,amount-int(taken.get(id,0)))
	deposits.append(record)
	catalog[id]=record
	_occupied.append(Vector2(pos.x,pos.z))


func _seam(label:String,index:int,p:Vector2,tier:int)->void:
	var item:String=ITEMS[index]
	_mark("vein_%d_%d"%[int(p.x),int(p.y)],"seam",item,_surface(p),-1,tier,
			label+" · "+TITLES[item])
	if regional:deposits.back().grade=Provinces.GRADE[SPAWNS.find(label)][index]


func _district(i:int,record:Array)->void:
	var home:=Vector2(record[0],record[1])
	landings.append(_surface(home))
	var label:String=SPAWNS[i]
	for m in 3:
		var az:=float(record[3])+m*TAU/3.
		var distance:float=[177.,242.,318.][m]
		if i==3 and m==0:distance=151.
		_seam(label,m,(home+Vector2.RIGHT.rotated(az)*distance).round(),0)
		var item:String=ITEMS[m]
		for k in 4:
			var pos:=home
			for retry in 28:
				var bearing:=az+k*1.16+rng.randf_range(-.44,.44)
				var radius:=rng.randf_range(33.+k*38.,62.+k*38.)
				pos=home+Vector2.RIGHT.rotated(bearing)*radius
				if _clear(pos,7.) and _flat(pos,.28):break
			_mark("sample_%d_%d_%d"%[i,m,k],"sample",item,_surface(pos),rng.randi_range(8,12),
					0,label+" · "+TITLES[item]+" sample")
	_seam(label,3,home+Vector2(record[4],record[5]),1)
	# Major finds remain in the same authored place for every expedition.
	var ilmenite:Array=[Vector2(-2500,180),Vector2(-4384,-1016),Vector2(1516,-2900),
			Vector2(1756,4320),Vector2(-2144,4624)]
	var sulphur:Array=[Vector2(2220,-360),Vector2(-1980,-3440),Vector2(5480,-5212),
			Vector2(4172,1232),Vector2(-4064,1132)]
	_seam(label,4,ilmenite[i],2)
	_seam(label,5,sulphur[i],2)


func _flat(point:Vector2,limit:float)->bool:
	var dx:=field.base(point.x+1.,point.y)-field.base(point.x-1.,point.y)
	var dz:=field.base(point.x,point.y+1.)-field.base(point.x,point.y-1.)
	return dx*dx+dz*dz<4.*limit*limit


func _clear(point:Vector2,radius:float)->bool:
	for pos in _occupied:
		if point.distance_squared_to(pos)<radius*radius:return false
	return true


# Shallow lenses are permanent water intakes, not mineable seams. Existing
# sample positions and gallery shapes must not shift when these are added.
# Search along fixed spokes at each site; no draws from the geology RNG.
func _lens_site(origin:Vector3,angle:float,radius:float,local:bool)->Vector3:
	var centre:=Vector2(origin.x,origin.z)
	for turn in 72:
		var az:=angle+float((turn+1)>>1)*(.174533 if turn%2 else -.174533)
		var offset:=Vector2.RIGHT.rotated(az)*(radius+(6. if turn>=36 else 0.))
		var point:=(centre+offset).round()
		if maxf(absf(point.x),absf(point.y))>7960. or not _clear(point,9.):continue
		if field.sectors.has(Bed.key(point.x,point.y)):continue
		var site:=_surface(point)
		if local and absf(site.y-origin.y)>7.:continue
		var clear:=true
		for n in 8:
			var rim:=point+Vector2.RIGHT.rotated(n*TAU/8.)*1.65
			if absf(field.base(rim.x,rim.y)-site.y)>(.18 if local else .28):
				clear=false
				break
		if not clear:continue
		if local:
			# Keep the approach from the pod safely inside the EVA grade.
			var steps:=ceili(centre.distance_to(point))
			var previous:=origin.y
			for step in range(1,steps+1):
				var p:=centre.lerp(point,float(step)/steps)
				var y:=field.base(p.x,p.y)
				if absf(y-previous)>.52 or field.sectors.has(Bed.key(p.x,p.y)):
					clear=false
					break
				previous=y
		if clear:return site
	return Vector3.INF


func _surface_water(data:Dictionary)->void:
	for i in landings.size():
		var home:=landings[i]
		var angle:=float(data.districts[i][3])
		for n in 2:
			var site:=_lens_site(home,angle-.37+PI*n,[79.,108.][n],true)
			if site.is_finite():
				_mark("frost_%d_%d"%[i,n],"frost","frost",site,-1,0,SPAWNS[i]+" · Shallow ice")
		var cache:=_lens_site(home,angle+1.75,146.,true)
		if not cache.is_finite():cache=_lens_site(home,angle-.7,64.,true)
		rescue_sites.append(cache)
		_occupied.append(Vector2(cache.x,cache.z))
	# Leave low-yield opportunities for field outposts by the main
	# galleries. Nobody has to move a stationary industrial seam.
	for i in caves.size():
		var c:=caves[i]
		if not c.major:continue
		var site:=_lens_site(c.pos,c.axis.angle()+PI,96.,false)
		if site.is_finite():
			_mark("frost_gallery_%d"%i,"frost","frost",site,-1,0,c.name+" · Shallow ice")


func _random_tubes()->void:
	for n in 28:
		for attempt in 200:
			var angle:=rng.randf_range(-PI,PI)
			var p:=Vector2(rng.randf_range(-7620.,7620.),rng.randf_range(-7620.,7620.))
			var dir:=Vector2(-sin(angle),-cos(angle))
			var length:=rng.randf_range(54.,90.)
			if not _clear(p,200.):continue
			var bad:=false
			for c in caves:
				if Vector2(c.center.x,c.center.z).distance_to(p)<c.length+length+28.:bad=true
			for home in landings:
				if p.distance_to(Vector2(home.x,home.z))<340.:bad=true
			var y:=field.base(p.x,p.y)
			for offset:int in range(-6,7):
				var q:=p+dir*(length*offset/6.)
				if absf(field.base(q.x,q.y)-y)>3.0:bad=true
			if bad:continue
			_gallery("Fracture %02d"%(n+1),p,angle,length,8.,length*.15,
					["ice","basalt","skylight","iron"][n%4],false)
			break


func _survey_finds()->void:
	var order:=0
	for item:String in FIELD:
		for j in FIELD[item]:
			var point:=Vector3.ZERO
			var title:String=TITLES[item]
			if j%3!=2:
				var c:Dictionary=caves[order%caves.size()]
				title=c.name+" · "+title
				for attempt in 40:
					var q:Vector2=Vector2(c.center.x,c.center.z)+c.axis*rng.randf_range(-.33,.33)*c.length
					q+=c.axis.orthogonal()*rng.randf_range(-.25,.25)*c.width
					point=Vector3(q.x,c.center.y+1.,q.y)
					if not _clear(q,2.) or field.solid(point+Vector3.UP*1.1):continue
					point.y=field.below(point)
					break
				order+=1
			else:
				for retry in 30:
					var p:=Vector2(rng.randf_range(-7900.,7900.),rng.randf_range(-7900.,7900.))
					if j<15:
						var home:=landings[j%5]
						p=Vector2(home.x,home.z)+Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(200.,1270.)
					if _flat(p,.52) and _clear(p,10.) and not field.sectors.has(Bed.key(p.x,p.y)):
						point=_surface(p)
						break
				if point==Vector3.ZERO:point=_surface(Vector2(1020.+order*4.,100.))
			var grade:=1 if item!="crystal" else (3 if j%9==0 else (2 if j%3==0 else 1))
			_mark("%s_%03d"%[item,j],"rare",item,point,1,grade,title)


func generate(bed:Bed,world_seed:int,removed:Dictionary,graded:=true)->void:
	regional=graded
	field=bed
	taken=removed.duplicate()
	rng.seed=world_seed
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/frontier_geo/survey.json"))
	for i in data.districts.size():_district(i,data.districts[i])
	for c:Array in data.caves:_gallery(c[0],Vector2(c[1],c[2]),c[3],c[4],c[5],c[6],c[7],true)
	for j in range(14,20):
		var c:=caves[j]
		if regional:
			var row:Array=Provinces.DEEP[j-14]
			var commodity:String=row[0]
			var place:Vector3=c.center
			place.y=field.below(place+Vector3.UP*.65)
			_mark("lode_%d"%j,"seam",commodity,place,-1,3,c.name+" · "+TITLES[commodity])
			deposits.back().grade=row[1]
			deposits.back().formation=row[2]
			continue
		# Preserve the paired anchors of existing colonies, including
		# their saved machinery, cut masks and map references.
		for m in 2:
			var direction:Vector2=c.axis*(-4. if m==0 else 4.)
			var pt:Vector3=c.center+Vector3(direction.x,.65,direction.y)
			pt.y=field.below(pt)
			_mark("deep_%d_%d"%[j,m],"seam",ITEMS[m+6],pt,-1,3,c.name+" · "+TITLES[ITEMS[m+6]])
	_random_tubes()
	_survey_finds()
	# Index side passages last to preserve all original RNG draws and IDs.
	Bed.Cavern.build(field,caves,world_seed,deposits)
	_surface_water(data)
	Probes.add_to(self)

# Recover a sample to the floor of its original layer if the player cuts a
# trench beneath it or builds a pad. Use the immutable anchor, so a reload
# and a sequence of edits give the same final position.
func settle()->void:
	for d in deposits:
		var p:Vector3=d.anchor
		if not field.sectors.has(Bed.key(p.x,p.z)):continue
		p.y=field.below(p+Vector3.UP*.15)
		d.pos=p
		d.depth=maxf(0.,field.base(p.x,p.z)-p.y)
