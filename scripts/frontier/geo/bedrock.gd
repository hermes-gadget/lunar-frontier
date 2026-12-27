extends RefCounted
## Positive-up column slices of an editable solid. Each column stores only the
## transitions between rock and air. This allows arbitrary overlapping voids
## without allocating an 8000 x 8000 x depth voxel slab. Density is evaluated
## in local coordinates when the surface is tessellated.

const Cavern = preload("res://scripts/frontier/geo/cavern.gd")
const TILE := 32
const LIMIT := 8000
const EXTENT := 4001
const CUT_TYPES := ["dig", "tunnel", "grade", "fill"]
var _map := PackedFloat32Array()
var _drift := PackedFloat32Array()
const CELLS:=500
const BLOCKS:=125
const BLOCK_START:=CELLS*CELLS
var _skyline:=PackedFloat32Array()
var relief: Texture2D
var detail: Texture2D
var sectors: Dictionary[Vector2i,Array] = {}
var edits: Array[Dictionary] = []
var revision := 0


func load_survey() -> void:
	var heights:=FileAccess.get_file_as_bytes("res://assets/frontier_geo/skyline.lfh")
	_skyline=heights.decompress(4*(BLOCK_START+BLOCKS*BLOCKS),FileAccess.COMPRESSION_DEFLATE).to_float32_array()
	for sector in sectors:_clear_bound(sector)
	for kind: String in ["massif", "drift"]:
		var size := EXTENT if kind=="massif" else 1024
		var data := FileAccess.get_file_as_bytes("res://assets/frontier_geo/"+kind+".lfh")
		var values := data.decompress(2*size*size,FileAccess.COMPRESSION_DEFLATE)
		var src := Image.create_from_data(size,size,false,Image.FORMAT_RH,values)
		var texture := ImageTexture.create_from_image(src)
		src.convert(Image.FORMAT_RF)
		if kind=="massif":
			relief = texture
			_map = src.get_data().to_float32_array()
		else:
			detail = texture
			_drift = src.get_data().to_float32_array()


func base(x:float,z:float) -> float:
	x = clampf(x,-LIMIT,LIMIT-.001)
	z = clampf(z,-LIMIT,LIMIT-.001)
	var u := (x+LIMIT)*.25
	var v := (z+LIMIT)*.25
	var i := int(v)*EXTENT+int(u)
	var f := u-int(u)
	var coarse := lerpf(lerpf(_map[i],_map[i+1],f),
			lerpf(_map[i+EXTENT],_map[i+EXTENT+1],f),v-int(v))
	var a := floori(x)
	var b := floori(z)
	var j := (b & 1023)*1024
	var k := ((b+1) & 1023)*1024
	var left := a & 1023
	var right := (a+1) & 1023
	return coarse+lerpf(lerpf(_drift[j+left],_drift[j+right],x-a),
			lerpf(_drift[k+left],_drift[k+right],x-a),z-b)


static func key(x:float,z:float) -> Vector2i:
	return Vector2i(floori(x/TILE)*TILE,floori(z/TILE)*TILE)


static func prepare(op:Dictionary) -> Dictionary:
	var p:Vector3 = op.get("pos",Vector3.ZERO)
	var s:Vector3 = op.get("size",Vector3.ONE*3.)
	var kind:String = op.get("mode","dig")
	var yaw := float(op.get("yaw",0.))
	var slope := float(op.get("slope",0.))
	var half := s*.5
	var side := Vector2(cos(yaw),-sin(yaw))
	var front := Vector2(side.y,-side.x)
	var xz := side.abs()*half.x+front.abs()*half.z
	var start := p.y-absf(slope)*half.z
	var finish := p.y+s.y+absf(slope)*half.z
	if kind=="grade":start -= s.y
	if kind in ["dig","fill"]:
		xz=Vector2.ONE*half.x
		start=p.y-half.x
		finish=p.y+half.x
	if kind=="gallery":
		xz+=Vector2.ONE*half.x*1.5
		start=p.y-.5
		finish=p.y+s.y+float(op.drop)+1.0
	var shape := AABB(Vector3(p.x-xz.x,start,p.z-xz.y),Vector3(xz.x*2.,finish-start,xz.y*2.))
	return {"mode":kind,"pos":p,"size":s,"yaw":yaw,"slope":slope,"origin":Vector2(p.x,p.z),
			"side":side,"front":front,"bounds":shape,"half":half,"drop":op.get("drop",0.),
			"bend":op.get("bend",1.),"profile":op.get("profile","")}


static func tiles(bounds:AABB) -> Array[Vector2i]:
	var keys:Array[Vector2i]=[]
	var low := key(bounds.position.x-1.5,bounds.position.z-1.5)
	var high := key(bounds.end.x+1.5,bounds.end.z+1.5)
	for x in range(low.x,high.x+TILE,TILE):
		for z in range(low.y,high.y+TILE,TILE):
			keys.append(Vector2i(x,z))
	return keys


func add(brush:Dictionary, natural:=false) -> void:
	for sector in tiles(brush.bounds):
		if not sectors.has(sector):
			sectors[sector]=[]
			_clear_bound(sector)
		sectors[sector].append(brush)
	if not natural:
		edits.append({"pos":brush.pos,"size":brush.size,"mode":brush.mode,"yaw":brush.yaw,"slope":brush.slope})
		revision+=1


# Intersect the vertical ray with one cutting tool. The two components are
# the lower and upper bounds. A grade uses the same bed for cut and backfill.
static func section(q:Vector2, op:Dictionary) -> Vector2:
	var offset:Vector2=q-op.origin
	if op.mode=="passage":return Cavern.passage(offset,op)
	if op.mode=="crest":return Cavern.crest(offset,op)
	var half:Vector3=op.half
	var y:float=op.pos.y
	if op.mode=="dig" or op.mode=="fill":
		var d2:=half.x*half.x-offset.length_squared()
		if d2<=0.:return Vector2.ZERO
		var r:=sqrt(d2)
		return Vector2(y-r,y+r)
	var along:=offset.dot(op.front)
	if absf(along)>half.z:return Vector2.ZERO
	var across:=offset.dot(op.side)
	if op.mode=="gallery":
		var t:=along/half.z
		var u:=absf(t)
		var wave:=sin(t*TAU)
		# Ovoid cooling tube with a wider chamber, open portals and a
		# mineral-specific wall rhythm. Floor stays clear for returning EVA.
		var flare:=smoothstep(.67,1.,u)
		var chamber:=1.-smoothstep(.09,.42,u)
		var width:=half.x*(.48+.52*chamber+.24*flare+.052*sin(t*31.)+.018*sin(t*93.))
		across-=float(op.bend)*half.x*.48*wave*(1.-u)
		var flank:=absf(across)/width
		if flank>=1.:return Vector2.ZERO
		var climb:=maxf(0.,(u-.09)/.91)*float(op.drop)
		var floor_y:=y+climb+flank*flank*.51+.085*sin(along*.84+across*.54)
		var arch:=sqrt(1.-flank*flank)
		var clearance:float=op.size.y*(.53+.47*chamber+.048*sin(t*51.))+.16*sin(across*2.)
		if op.profile=="skylight" and absf(along-half.x*.5)<half.x*.44 and flank<.54:
			clearance+=op.drop
		return Vector2(floor_y,floor_y+arch*clearance)
	if absf(across)>half.x:return Vector2.ZERO
	var bed:float=y+along*op.slope
	if op.mode=="grade":return Vector2(bed-half.y*2.,bed+half.y*2.)
	return Vector2(bed,bed+half.y*2.)


# Sorted 1-D CSG. The solid begins at minus infinity. Even entries are
# floors, odd entries ceilings. Equal edges cancel, avoiding buried slivers.
static func combine(stack:Array[float], lo:float, hi:float, fill:bool) -> void:
	if hi<=lo:return
	var a:=0
	while a<stack.size() and stack[a]<lo:a+=1
	var b:=a
	while b<stack.size() and stack[b]<=hi:b+=1
	if a==b and (a%2==0)==fill:return
	for i in range(b-a):stack.remove_at(a)
	if (b%2==0)!=fill:stack.insert(a,hi)
	if (a%2==0)!=fill:stack.insert(a,lo)


static func apply_slice(stack:Array[float],cut:Vector2,kind:String) -> void:
	if cut.x>=cut.y:return
	if kind=="grade":
		var bed:=(cut.x+cut.y)*.5
		combine(stack,cut.x,bed,true)
		combine(stack,bed,cut.y,false)
	else:
		combine(stack,cut.x,cut.y,kind=="fill" or kind=="crest")


func slice(x:float,z:float,brushes:Array) -> Array[float]:
	var stack:Array[float]=[base(x,z)]
	var point:=Vector2(x,z)
	for brush:Dictionary in brushes:
		apply_slice(stack,section(point,brush),brush.mode)
	return stack


func column(x:float,z:float) -> Array[float]:
	return slice(x,z,sectors.get(key(x,z),[]))


func top(x:float,z:float) -> float:
	if not sectors.has(key(x,z)):return base(x,z)
	return column(x,z).back()


func below(p:Vector3) -> float:
	var stack:=column(p.x,p.z)
	for i in range(1,stack.size(),2):
		if p.y<stack[i]:return stack[i-1]
	return stack.back()


func floor_after(point:Vector3,brush:Dictionary)->float:
	var span:=section(Vector2(point.x,point.z),brush)
	if span.x>=span.y:return below(point)
	# Cut the actual column. A thin roof over a cave is not a solid
	# foundation just because the cutting tool stopped near the surface.
	var stack:Array[float]=column(point.x,point.z)
	apply_slice(stack,span,brush.mode)
	for i in range(1,stack.size(),2):
		if point.y<stack[i]:return stack[i-1]
	return stack.back()


func _clear_bound(sector:Vector2i)->void:
	if _skyline.is_empty():return
	var x:=clampi((sector.x+LIMIT)/TILE,0,CELLS-1)
	var z:=clampi((sector.y+LIMIT)/TILE,0,CELLS-1)
	_skyline[z*CELLS+x]=INF
	# A wide sample covers the centre block and all eight neighbours.
	for row in range(maxi(0,z/4-1),mini(BLOCKS,z/4+2)):
		for col in range(maxi(0,x/4-1),mini(BLOCKS,x/4+2)):
			_skyline[BLOCK_START+row*BLOCKS+col]=INF


func sun_visible(origin:Vector3,direction:Vector3)->bool:
	if direction.y<=0.:return false
	var distance:=.4
	var unit:=direction.length_squared()<=1.0001
	while distance<24000.:
		var p:=origin+direction*distance
		if absf(p.x)>LIMIT or absf(p.z)>LIMIT:return true
		var x:=mini(CELLS-1,floori(p.x/TILE)+250)
		var z:=mini(CELLS-1,floori(p.z/TILE)+250)
		# From 924 m the step is exactly 24 m. The next five samples
		# stay within 120 m horizontally and can only gain altitude.
		if distance>=924. and unit and p.y>_skyline[BLOCK_START+(z/4)*BLOCKS+x/4]:
			distance+=144.
			continue
		var bound:=_skyline[z*CELLS+x]
		if p.y<=bound and solid(p):return false
		distance+=.4 if distance<80. and is_inf(bound) and sectors.has(key(p.x,p.z)) else clampf(distance*.026,1.,24.)
	return true


func solid(p:Vector3) -> bool:
	if not sectors.has(key(p.x,p.z)):return p.y<base(p.x,p.z)
	var stack:=column(p.x,p.z)
	for i in stack.size():
		if p.y<stack[i]:return i%2==0
	return false


# Integrate exactly along Y over the half-metre mesh lattice. For every
# vertical sample, excavation and filling are measured independently. A
# repeated brush, or an overlapping tunnel, cannot yield the same spoil twice.
func preview(op:Dictionary, protect:Array,check_fill:=Callable(),check_cut:=Callable()) -> Dictionary:
	var result:={"ok":false,"cut":0.,"fill":0.,"bounds":AABB(),"reason":"Invalid cutting profile"}
	if not (op.get("mode","") in CUT_TYPES and op.get("pos") is Vector3):return result
	var brush:=prepare(op)
	var p:Vector3=brush.pos
	var size:Vector3=brush.size
	if not p.is_finite() or not size.is_finite() or not is_finite(brush.yaw) or not is_finite(brush.slope):return result
	if size.x<1. or size.y<1. or size.z<1. or size.x>64. or size.y>48. or size.z>128. or absf(brush.slope)>1.:return result
	var box:AABB=brush.bounds
	result.bounds=box
	if maxf(absf(box.position.x),absf(box.end.x))>=LIMIT or maxf(absf(box.position.z),absf(box.end.z))>=LIMIT:
		result.reason="Beyond the survey perimeter"
		return result
	var supported:=false
	var cut_volume:=0.
	var fill_volume:=0.
	for ix in range(floori(2.*box.position.x),ceili(2.*box.end.x)):
		for iz in range(floori(2.*box.position.z),ceili(2.*box.end.z)):
			var x:=ix*.5+.25
			var z:=iz*.5+.25
			var c:=section(Vector2(x,z),brush)
			if c.x>=c.y:continue
			var profile:=column(x,z)
			if brush.mode=="grade":
				var reaches_bed:=false
				for index in range(0,profile.size(),2):
					if profile[index]>=c.x and profile[index]<=c.y:
						reaches_bed=true
						break
				if not reaches_bed:
					result.reason="Grade is out of reach. Try a smaller lift or shallower cut"
					return result
			var low:=c.x
			var mid:=c.y if brush.mode=="fill" else (c.x if brush.mode!="grade" else (c.x+c.y)*.5)
			for i in profile.size()+1:
				var high:=minf(c.y,profile[i]) if i<profile.size() else c.y
				if high<=low:continue
				var removing:=i%2==0
				if removing:supported=true
				var a:=maxf(low,mid) if removing else low
				var b:=high if removing else minf(high,mid)
				if b>a:
					var cell:=AABB(Vector3(x-.25,a,z-.25),Vector3(.5,b-a,.5))
					for exclusion:AABB in protect:
						if exclusion.intersects(cell):
							result.reason="Clear people and equipment from the work area"
							return result
					var guard:=check_cut if removing else check_fill
					if guard.is_valid():
						var blocked:String=guard.call(cell)
						if blocked!="":
							result.reason=blocked
							return result
					if removing:cut_volume+=(b-a)*.25
					else:fill_volume+=(b-a)*.25
				low=high
				if low>=c.y:break
	if brush.mode=="fill" and not supported:
		result.reason="Fill must touch ground"
		return result
	result.cut=cut_volume
	result.fill=fill_volume
	result.ok=cut_volume+fill_volume>.001
	result.reason="" if result.ok else "No terrain change here"
	return result
