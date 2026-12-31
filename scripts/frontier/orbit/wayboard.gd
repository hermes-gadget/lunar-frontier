extends RefCounted
## Room-local navigation. Use the same opposing faces as hull._name.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
const Chart:=preload("res://scripts/frontier/orbit/deck_chart.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")

static func _here(c)->int:
	var s=c.o.station
	if c.rim.active:return s.first("wheel")
	var cell:=Vector3i((c.at/P.STEP).round())
	var id:=P.id_for(s.modules,cell)
	if id:return id
	if s.count("wheel") and c.at.distance_to(c.rim.centre(s))<6.36:return s.first("wheel")
	return 0

static func _open(a:Dictionary,b:Dictionary,face:int,from_id:int,to_id:int)->bool:
	if a.kind=="wheel":return face==2 and b.kind=="spine" and a.parent==to_id
	if b.kind=="wheel":return face==0 and a.kind=="spine" and b.parent==from_id
	return P.access(a,face) and P.access(b,(face+2)%4)

static func _tree(s,start:int)->Dictionary:
	if not start in s.modules:return {}
	var prev:={}
	prev[start]=0
	var todo:=[start]
	var cursor:=0
	while cursor<todo.size():
		var id:int=todo[cursor]
		cursor+=1
		var a:Dictionary=s.modules[id]
		for face in 4:
			var cell:Vector3i=a.cell+P.DIR[face]
			var n:int=s._occupied.get(cell,0)
			if not n or prev.has(n):continue
			var m:Dictionary=s.modules[n]
			if m.cell!=cell or not _open(a,m,face,id,n):continue
			prev[n]=id
			todo.append(n)
	return prev

static func _path(prev:Dictionary,id:int)->Array:
	var path:=[]
	if not id in prev:return path
	while id:
		path.push_front(id)
		id=prev[id]
	return path

static func _name(s,id:int)->String:
	var dock:int=s._dock_ids.find(id)
	if dock<0:return s.node_name(id)
	return "Dock %02d   /   %s"%[dock+1,"Core" if id==1 else "Arm %02d"%id]

static func populate(b)->void:
	var c=b.w.orbit.room
	var s=c.o.station
	b.heading("Cabin routes","Cairn    /    Pressure deck",[],false)
	var prev:=_tree(s,_here(c)) if c.o.where=="orbit" and not c.eva else {}
	for id:int in s.modules:
		var m:Dictionary=s.modules[id]
		if m.kind not in P.PRESSURE and m.kind!="wheel":continue
		var path:=_path(prev,id)
		var note:="Board Cairn to navigate" if not prev else "No open passage"
		if path:note="This cabin" if path.size()==1 else "Via "+_name(s,path[1])
		var active:bool=c.destination==id
		var verb:="Clear route" if active else ("Guide me" if path else "Back")
		b.row("to/"+str(id),_name(s,id),note,P.NOTE[m.kind],verb,"",
			"Guiding" if active else "",D.MINT if active else Chart.AQUA,{"goal":id})
	if c.destination:
		b.row("clear","Clear route","Visor","Stop cabin guidance.","Clear route","","",Chart.AMBER,{"goal":0})

static func invoke(b,id:String,aux:bool)->void:
	if aux:return
	var e:Dictionary=b.current()
	if not e or e.id!=id:return
	var c=b.w.orbit.room
	var goal:int=e.details.goal
	if not goal or e.verb=="Clear route" and goal==c.destination:
		c.destination=0
		b.rebuild()
	elif e.verb=="Back":b.back()
	elif c.eva or c.o.where!="orbit" or not goal in _tree(c.o.station,_here(c)):
		b.rebuild()
		b.tip("Check the pressure deck")
	else:
		c.destination=goal
		b.close()

static func draw(b,r:Rect2,e:Dictionary)->void:
	if not e:return
	var c=b.w.orbit.room
	var s=c.o.station
	var goal:int=e.details.goal
	var dock:int=s._dock_ids.find(goal)
	var text:String=e.description
	if dock>=0:
		text="Follow the seal markers to the boarding collar. "+s.dock_issue(dock)
	elif goal and s.modules.get(goal,{}).get("kind")=="wheel":
		text="Enter through the north end of the spine. Float to the hub centre and choose a spoke to ride."
	if goal and c.rim.active and goal!=s.first("wheel"):
		text="At a spoke, move to the centre of the passage. Ride to the hub and float south into the spine."
	D.heading(b,r,e.note,e.name,e.readout,D.GREEN)
	var a:=r.grow_individual(0.,-132.,0.,0.)
	var chart:=a.grow_individual(0.,0.,0.,-122.)
	Chart.draw(b,chart,s.modules,goal,c.at,Vector3i.ZERO,"","")
	D.note(b,a.grow_individual(0.,-chart.size.y-13.,0.,0.),text,23,D.INK)

static func _target(c,path:Array)->Dictionary:
	var s=c.o.station
	var here:int=path[0]
	var m:Dictionary=s.modules[here]
	var centre:=Vector3(m.cell)*P.STEP
	if m.kind=="wheel":
		if c.rim.active and c.rim.radius>=2.4:
			if path.size()==1:return {"text":"Wheel deck"}
			if c.rim.rail<0:return {"text":"Riding to the hub"}
			if c.rim.rail>0:return {"text":"Release rail to return"}
			return {"text":"Ride to the hub" if c.rim.prompt() else "Move to a spoke centre"}
		if path.size()==1:
			if c.rim.prompt():return {"text":"Choose a spoke and ride"}
			return {"point":centre,"text":"Move to hub centre"}
	if path.size()==1:
		var dock:int=s._dock_ids.find(here)
		if dock>=0:
			if c.at_gate(dock):return {"text":"At boarding collar"}
			return {"point":s.collar(dock).origin,"text":"Boarding collar"}
		return {"text":"Arrived"}
	var next:Dictionary=s.modules[path[1]]
	var face:int=P.DIR.find(next.cell-m.cell)
	var seal:=P.socket(m,face).origin
	# Lead through the threshold instead of pointing backwards at the seam.
	if c.at.distance_to(seal)<1.45:seal+=Vector3(P.DIR[face])*1.8
	return {"point":seal,"text":P.LABEL[face]+" seal"}

static func visor(h,c)->void:
	var goal:int=c.destination
	if not goal or c.eva or c.hand.active() or not c.eye or c.o.w.book.visible:return
	var s=c.o.station
	var path:=_path(_tree(s,_here(c)),goal)
	if not path:return
	var q:=_target(c,path)
	var mid:Vector2=h.span*.5
	var caption:String=q.text
	if q.has("point"):
		var point:Vector3=c.scene.global_transform*q.point
		var v:Vector3=c.eye.to_local(point)
		var span:Vector2=h.span
		var limit:=Vector2(mid.x-54.,maxf(76.,mid.y-255.))
		var offset:=Vector2(v.x,-v.y)
		if v.z<-.04:
			offset=c.eye.unproject_position(point)*span/c.eye.get_viewport().get_visible_rect().size-mid
		else:
			if offset.length()<.01:offset=Vector2.RIGHT
			offset=offset.normalized()*span.length()
		var scale:=maxf(1.,maxf(absf(offset.x)/limit.x,absf(offset.y)/limit.y))
		var p:=mid+offset/scale
		if scale>1.:
			var tip:=offset.normalized()*17.
			var arrow:=PackedVector2Array([p-tip+tip.orthogonal(),p,p-tip-tip.orthogonal()])
			h.draw_polyline(arrow,D.DARK,8.,true)
			h.draw_polyline(arrow,D.MINT,4.,true)
		else:
			h.draw_arc(p,17.,0.,TAU,32,D.DARK,6.,true)
			h.draw_arc(p,17.,0.,TAU,32,D.MINT,3.,true)
		caption+="   %.1f m"%c.at.distance_to(q.point)
	var label:=_name(s,goal)+"    /    "+caption
	var width:=minf(h.span.x-64.,h.measure(label,22,h.strong)+44.)
	var y:float=h.span.y-211.
	h._plaque(Rect2(mid.x-width*.5,y-21.,width,42.))
	D.fit(h,Vector2(mid.x,y),label,22,width-20.,D.MINT,h.strong,.5)
