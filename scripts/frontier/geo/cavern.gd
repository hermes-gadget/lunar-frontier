extends RefCounted
## The catalogue is a fixed geological survey. Retain the original portal
## bearings, floor datum and soil in the shipping lane through every site.
## Side passages branch before the main chamber and rejoin on the far ramp.
##
## Name of formation, section, limits along the tube, side and distance
## beyond the main wall, lift, second passage, skyline on the primary lip.
const FEATURES={
	"Lacuna Gallery":["Moon bridge","window",-.41,.39,11.,.45,false,[7.,4.]],
	"The Crucible":["Slag weir","rafters",-.32,.56,-10.,-1.,false,[3.,5.,7.]],
	"Diver's Bell":["The cupola","vault",-.45,.24,12.,.72,true,[9.]],
	"Frost Columns":["The colonnade","flutes",-.56,.53,-13.,.35,true,[5.,9.,5.]],
	"The Keel":["The slip","rafters",-.46,.37,9.,.14,false,[4.,7.]],
	"Hollow Steps":["High ledge","window",-.38,.6,13.,1.8,false,[3.,6.,9.]],
	"Knife Edge":["Split seam","cleft",-.62,.32,-10.,.53,false,[10.,4.]],
	"Silver Lung":["The bellows","vault",-.37,.42,-14.,.96,true,[7.,7.]],
	"The Organ":["Pipes","flutes",-.45,.56,14.,-.88,false,[5.,8.,11.]],
	"Cold Harbour":["Dry dock","vault",-.36,.6,16.,-.72,true,[4.,8.,4.]],
	"Rain of Glass":["Broken roof","cleft",-.5,.4,-12.,.24,false,[8.,3.,5.]],
	"Cairn Hollow":["The plinth","rafters",-.53,.48,-10.,.74,false,[6.]],
	"Twin Needles":["Twin eyes","window",-.41,.48,13.,1.12,true,[11.,11.]],
	"Ember Vein":["The kiln","cleft",-.53,.37,10.,-.98,false,[4.,8.]],
	"The Orrery":["Transit arc","window",-.56,.45,-18.,1.24,true,[5.,10.,8.]],
	"Far Meridian":["Plumb line","rafters",-.42,.58,12.,1.6,false,[12.]],
	"Northglass":["The prism","flutes",-.51,.52,11.,.34,false,[8.,6.,4.]],
	"Tranquil Vault":["Resonance","vault",-.6,.41,-16.,.54,true,[7.,9.]],
	"The Long Night":["Rime chasm","flutes",-.61,.49,-15.,-1.25,true,[11.,6.,3.]],
	"Relay Eight":["Baffle","rafters",-.34,.58,12.,.98,true,[6.,10.]]
}
const SECTION=["vault","window","flutes","rafters","cleft"]


static func _profile(c:Dictionary,seed_value:int)->Array:
	if c.major:return FEATURES[c.name]
	# Local randomness must never consume the resources RNG or move deposits.
	var r:=RandomNumberGenerator.new()
	r.seed=seed_value^c.name.hash()
	return ["Side fracture",SECTION[r.randi_range(0,4)],r.randf_range(-.56,-.32),
			r.randf_range(.34,.58),r.randf_range(6.,9.)*(1. if r.randi()%2 else -1.),
			r.randf_range(-.38,.87),false,[]]


static func build(field,sites:Array,seed_value:int,finds:Array)->void:
	for c:Dictionary in sites:
		var feature:=_profile(c,seed_value)
		c.formation=feature[0]
		c.passages=[]
		c.crests=[]
		var left:Vector2=c.axis.orthogonal()
		var center:=Vector2(c.center.x,c.center.z)
		var offset:=Vector2(0.,0.)
		for hand in (2 if feature[6] else 1):
			var span:Vector2=Vector2(feature[2],feature[3]) if hand==0 else Vector2(-feature[3],-feature[2])
			var gap:float=feature[4] if hand==0 else -feature[4]*.72
			var sign_side:=signf(gap)
			var side:float=sign_side*(c.width+absf(gap))
			var rise:float=feature[5] if hand==0 else -.33*feature[5]
			var depth:float=maxf(c.pos.y,c.exit.y)-c.center.y+.8
			var branch:={"mode":"passage","profile":feature[1],"span":span,"origin":center,
				"pos":c.center,"front":c.axis,"side":-left,"length":c.length,"width":c.width,
				"bend":sin(center.x+center.y),"drop":depth,"reach":side,"lift":rise,"major":c.major}
			# Limit candidate chunks to the actual bend, including its lips.
			var first:Vector2=center+c.axis*c.length*span.x
			var last:Vector2=center+c.axis*c.length*span.y
			offset=-left*side*1.13
			var rect:=Rect2(first,Vector2.ZERO).expand(last).expand(first+offset).expand(last+offset)
			rect=rect.grow(8.+c.width*.42)
			branch.bounds=AABB(Vector3(rect.position.x,c.center.y-3.,rect.position.y),
					Vector3(rect.size.x,depth*2.+15.,rect.size.y))
			c.passages.append(branch)
			field.add(branch,true)
		if not c.major:continue
		for i in feature[7].size():
			var sign_side:=signf(feature[4])*(-1. if i%2 else 1.)
			var cross:float=c.width*.83+5.4
			var p:Vector2=center-c.axis*(c.length*.91-8.0*floori(i*.5))-left*cross*sign_side
			_crest(field,c,p,feature[7][i],i,finds)
		# A lower, single sentinel recognises the return outlet from a distance.
		var p:Vector2=center+c.axis*c.length*.91+left*(c.width*.83+5.4)
		_crest(field,c,p,4.3,4,finds)


static func _crest(field,c:Dictionary,p:Vector2,height:float,i:int,finds:Array)->void:
	for d in finds:
		if p.distance_squared_to(Vector2(d.pos.x,d.pos.z))<121.:return
	var y:float=field.base(p.x,p.y)
	var phase:=sin(p.x*.045+p.y*.081)
	var side:Vector2=-c.axis.orthogonal()
	var width:=2.35+absf(phase)*1.15
	var length:=4.8 if i==4 else 5.7
	var op:={"mode":"crest","origin":p,"pos":Vector3(p.x,y,p.y),"front":c.axis,
			"side":side,"half":Vector3(width,height,length),"phase":phase}
	op.bounds=AABB(Vector3(p.x-7.,y-4.,p.y-7.),Vector3(14.,height+5.,14.))
	field.add(op,true)
	c.crests.append(op)


# The headwall rises in tilted brittle plates with a thin scree apron.
static func crest(offset:Vector2,op:Dictionary)->Vector2:
	var u:float=offset.dot(op.front)/op.half.z
	if absf(u)>=1.:return Vector2.ZERO
	var v:float=offset.dot(op.side)/op.half.x
	var w:=v*(1.+.11*sin(u*21.))-.18*u
	var r:=u*u+w*w
	if r>=1.:return Vector2.ZERO
	var step:=.79+.17*sin(w*8.4+u*3.+op.phase)+.035*cos(u*32.+v*15.)
	var y:float=op.pos.y+op.half.y*step*pow(1.-r,.78)
	return Vector2(op.pos.y-4.,y)


# Returns the side passage centre relative to the original front and side.
# The arch ribs and wall deposits sample the same curve as the cut.
static func lateral(op:Dictionary,t:float)->float:
	var s:=inverse_lerp(op.span.x,op.span.y,t)
	var bulge:=sin(s*PI)
	return op.reach*bulge*bulge*(1.+.11*sin(2.*TAU*s))


static func axis_point(op:Dictionary,s:float)->Vector2:
	var t:=lerpf(op.span.x,op.span.y,s)
	var drift:float=op.bend*op.width*.48*sin(t*TAU)*(1.-absf(t))
	return op.origin+op.front*t*op.length+op.side*(drift+lateral(op,t))


# Stable survey geometry for the atlas. Keep the primary curve and the
# branch centrelines in world metres. Edits appear separately on the map.
static func chart(c:Dictionary)->Dictionary:
	if c.has("chart"):return c.chart
	var op:Dictionary=c.passages.front()
	var main:=PackedVector3Array()
	var branches:=[]
	for i in 49:
		var t:float=i/24.-1.
		var drift:float=op.bend*op.width*.48*sin(t*TAU)*(1.-absf(t))
		var p:Vector2=op.origin+op.front*t*op.length+op.side*drift
		main.append(Vector3(p.x,c.center.y,p.y))
	for branch in c.passages:
		var route:=PackedVector3Array()
		for i in 33:
			var p:=axis_point(branch,i/32.)
			route.append(Vector3(p.x,c.center.y,p.y))
		branches.append(route)
	c.chart={"main":main,"branches":branches}
	return c.chart


static func station(c:Dictionary,bed)->Vector3:
	var op:Dictionary=c.passages.front()
	var point:Vector2=axis_point(op,.5)
	if c.major:point+=op.side*signf(op.reach)*1.88
	return Vector3(point.x,bed.column(point.x,point.y)[0],point.y)


static func passage(offset:Vector2,op:Dictionary)->Vector2:
	var along:=offset.dot(op.front)
	var t:float=along/op.length
	if t<op.span.x or t>op.span.y:return Vector2.ZERO
	var u:=absf(t)
	var across:float=offset.dot(op.side)-op.bend*op.width*.48*sin(t*TAU)*(1.-u)
	var shift:=lateral(op,t)
	var delta:=across-shift
	if absf(delta)>7.:return Vector2.ZERO
	var s:=inverse_lerp(op.span.x,op.span.y,t)
	var swell:=smoothstep(.18,.45,s)*(1.-smoothstep(.57,.84,s))
	var rhythm:=sin(along*1.31)
	var radius:=3.21+swell*(1.94 if op.major else .66)+sin(along*.64)*.27
	var rise:=4.32+.24*rhythm
	match op.profile:
		"vault":
			radius+=swell*1.27
			rise+=swell*5.
		"flutes":
			radius-=.44+.53*rhythm
			rise+=swell*(3.5+1.25*cos(along*.96))
		"rafters":
			rise+=1.8*absf(sin(along*.65))+.31*rhythm
		"cleft":
			radius-=.61
			rise+=swell*(5.+1.29*sin(along*.83))
		"window":
			rise+=1.54*swell
			if absf(s-.5)<.059 and absf(delta)<2.65:rise+=op.drop+6.
	var flank:=absf(delta)/radius
	if flank>=1.:return Vector2.ZERO
	var chamber:=1.-smoothstep(.09,.42,u)
	var width:float=op.width*(.48+.52*chamber+.052*sin(t*31.)+.018*sin(t*93.))
	var edge:=absf(across)/width
	# Match the unmodified gallery floor exactly at both junctions. A new
	# shoulder must not disturb player foundations or the permanent seams.
	var bed:float=op.pos.y+maxf(0.,(u-.09)/.91)*op.drop
	var original:=minf(edge*edge,1.)*.51+.085*sin(along*.84+across*.54)
	var bench:float=op.lift+.18*flank*flank+.064*sin(along*.73)
	var floor_m:=bed+lerpf(original,bench,smoothstep(1.,1.95,edge))
	return Vector2(floor_m,floor_m+sqrt(1.-flank*flank)*rise)
