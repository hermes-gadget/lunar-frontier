extends RefCounted
## Landing kit. Derive a fresh bill from the hand recipes so that the
## drawing stays correct if a yield or the cost of the shell changes.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const Programme:=preload("res://scripts/frontier/ui/programme_view.gd")

static func bill(w)->Dictionary:
	var result:={"runs":{},"raw":{},"kit":{}}
	for part in w.works.cards.hearth.cost:
		var need:int=w.works.cards.hearth.cost[part]
		if part in ["liner","regulator","cartridge"]:
			result.kit[part]=need
			continue
		var recipe:Dictionary=w.net.recipes["field_"+part]
		var runs:=ceili(float(need)/recipe.outputs[part])
		result.runs[part]=runs
		for key in recipe.inputs:
			result.raw[key]=result.raw.get(key,0)+runs*recipe.inputs[key]
	return result

static func _goods(b,r:Rect2,title:String,contents:Dictionary)->void:
	var p:=r.position
	b.copy(p+Vector2.DOWN*18.,title,31,D.INK,D.TITLE)
	var step:=(r.size.y-48.)/contents.size()
	p.y+=48.
	for key in contents:
		D.rule(b,p,r.size.x)
		A.part_line(b,Rect2(p,Vector2(r.size.x,step)),key,contents[key])
		p.y+=step

static func _recipe_sheet(b,r:Rect2,order:Dictionary)->void:
	for entry in [[.13,"Per run"],[.42,"Runs"],[.71,"Finished parts"]]:
		A.caption(b,A.at(r,entry[0],.045),entry[1],r.size.x*.28,D.NOTE)
	var h:=r.size.y*.875/order.size()
	var y:=r.position.y+r.size.y*.125
	for part in order:
		D.rule(b,Vector2(r.position.x,y),r.size.x)
		var runs:int=order[part]
		var recipe:Dictionary=b.w.net.recipes["field_"+part]
		var slot:=Rect2(r.position.x,y,r.size.x,h)
		var x:=.13 if recipe.inputs.size()==1 else .064
		var side:=minf(h*.97,r.size.x*.11)
		for input in recipe.inputs:
			var p:=A.at(slot,x,.5)
			A.item(b,input,p-Vector2.RIGHT*14.,side)
			b.copy(p+Vector2.RIGHT*(side*.5-16.),"×%d"%recipe.inputs[input],24,D.INK,D.TITLE)
			x+=.147
		A.arrow(b,A.at(slot,.29,.5),A.at(slot,.365,.5),D.NOTE)
		A.caption(b,A.at(slot,.42,.5),str(runs),r.size.x*.085,D.RED,38)
		A.arrow(b,A.at(slot,.475,.5),A.at(slot,.57,.5),D.NOTE)
		var yield_count:int=recipe.outputs[part]*runs
		A.part_line(b,slot.grow_individual(-r.size.x*.6,0,0,0),part,yield_count)
		y+=h

static func _gather(b,r:Rect2)->void:
	var surface:=r.position.y+r.size.y*.72
	var size:=r.size.y*.59
	A.Ground.shale(b,r,surface,surface-20.,Vector2(r.get_center().x,r.end.x))
	var p:=Vector2(A.at(r,.24,0).x,surface)
	A.Ground.suit_figure(b,p,size,true)
	var rock:=Vector2(A.at(r,.74,0).x,surface-size*.09-10.)
	b.draw_dashed_line(p+Vector2(.425,-.47)*size,rock,D.RED,2.6,12.,true,true)
	for v in [Vector2(-.13,0),Vector2(.04,-.06),Vector2(.13,.03),Vector2(-.02,.05)]:
		A.item(b,"ore",rock+v*size,size*.33)
	A.elbow(b,rock,A.at(r,.62,.34),A.at(r,.96,0).x)
	A.caption(b,A.at(r,.79,.34)-Vector2.DOWN*24.,"Hand sample",r.size.x*.39,D.RED)

static func _breath(b,r:Rect2,step:int)->void:
	if b.w.Job.opening(b.w) and b.w.Job.project(b.w)=="oxy_station":
		var order:Dictionary=b.w.Job.station_plan(b.w)
		if step==0:
			_gather(b,r.grow_individual(0,0,-r.size.x*.53,0))
			_goods(b,r.grow_individual(-r.size.x*.52,0,0,0),"Gather for a station",order.missing)
		elif step==1:
			var runs:={}
			for key in order.runs:
				var part:String=b.w.net.recipes[key].outputs.keys()[0]
				runs[part]=order.runs[key]
			_recipe_sheet(b,r,runs)
		else:A.sequence(b,r,[["piece","oxy_station","Station"],["mark","pipe","Water hose"],["piece","hearth","Hearth"]])
		return
	var quote:=bill(b.w)
	if step==1:
		_recipe_sheet(b,r,quote.runs)
		return
	var left:=r.grow_individual(0,0,-r.size.x*.53,0)
	var right:=r.grow_individual(-r.size.x*.52,0,0,0)
	if step==0:
		_gather(b,left)
		_goods(b,right,"Gather for one shell",quote.raw)
	else:
		A.machine(b,"hearth",A.at(left,.5,.44),minf(left.size.x,left.size.y*.95))
		A.caption(b,A.at(left,.5,.932),b.w.works.cards.hearth.name,left.size.x)
		_goods(b,right,"From the landing kit",quote.kit)

static func _mineral(b)->String:
	return b.context.get("settings",{}).get("scan",b.w.pilot.preferred)

static func industrial(b)->bool:
	return _mineral(b)=="frost" or not b.w.net.hand_mineable(_mineral(b))

static func scanner_note(b,step:int,copy:String)->String:
	if step==0:
		var select:="right stick or D-pad" if b.inputs.pad else "mouse or arrow keys"
		return "Put away tools (%s). Hold Survey (%s), choose with %s and release. Tap to repeat. Suit crafting keeps running."%[A.binding(b,"back"),A.binding(b,"survey"),select]
	if not industrial(b):return copy
	var key:=_mineral(b)
	if key=="frost":
		return "Follow the bearing to shallow ice. Place the oxygen station over the patch. Use its valve to refill and run a water hose to Hearth."
	var machine:String=b.w.works.cards[b.w.net.extractor_for(key)].name
	if step==1:return "Look for the seam symbol. You cannot gather this material by hand. A %s can extract it."%machine.to_lower()
	if b.w.net.extractor_for(key)=="bore":
		return "Mark the seam on the atlas and check its depth. Look for a cave entrance or cut a tunnel wide enough to install the borer."
	return "Follow the bearing to the seam. Aim the miner at the exposed deposit. Leave space to run power and a belt to its output."

static func _industrial_seam(b,r:Rect2,material:String)->void:
	var machine:String=b.w.net.extractor_for(material)
	var left:=r.grow_individual(0.,0.,-r.size.x*.58,-r.size.y*.245)
	var surface:=A.at(left,0,.414).y
	A.Ground.shale(b,left,surface,surface)
	for i in 9:
		var p:=A.at(left,.12+.094*i,.666+sin(i*3.7)*.082)
		A.item(b,material,p,left.size.y*.315)
	A.symbol(b,"seam",A.at(left,.5,.215),left.size.y*.321,D.RED)
	A.caption(b,A.at(r,.21,.879),"Industrial seam",left.size.x)
	A.arrow(b,A.at(r,.449,.416),A.at(r,.572,.416),D.GREEN,4.)
	A.machine(b,machine,A.at(r,.784,.408),minf(r.size.x*.397,r.size.y*.764))
	A.caption(b,A.at(r,.784,.879),b.w.works.cards[machine].name,r.size.x*.437)

static func _scan(b,r:Rect2,step:int)->void:
	var wheel:=A.at(r,.255,.5)
	var radius:=minf(r.size.y*.465,r.size.x*.231)
	var demo:Dictionary=b.current().details.example
	var material:String=demo.get("value",_mineral(b))
	if step==0:
		var entries:Array=demo.values
		b.draw_circle(wheel,radius,D.DARK,true,-1.,true)
		var span:=TAU/entries.size()
		for i in entries.size():
			var d:=Vector2.UP.rotated(i*span)
			b.line(wheel,wheel+d.rotated(span*.5)*radius,D.STEEL,3.)
			var p:=wheel+d*radius*.733
			var action:=A.choice("scan",0)+"/sector/"+str(i)
			b.area(A.square(p,radius*.503),action)
			if i==demo.index or b.hovered==action:
				b.draw_arc(wheel,radius,d.angle()-span*.49,d.angle()+span*.49,24,D.ORANGE if i==demo.index else D.SILVER,9.,true)
			A.item(b,entries[i],p,radius*.456)
		b.draw_circle(wheel,radius*.427,D.PAPER,true,-1.,true)
		A.symbol(b,"scanner",wheel,radius*.53)
		var p:=A.at(r,.735,.42)
		A.arrow(b,wheel+Vector2.RIGHT*(radius+9.),p-Vector2.RIGHT*radius*.59)
		A.item(b,material,p,radius*1.08)
		A.caption(b,A.at(r,.735,.77),b.w.item(material),r.size.x*.38,D.INK,32)
		return
	if material=="frost":
		A.sequence(b,r,[["mark","scanner","Find shallow ice"],["piece","oxy_station","Place station"],["mark","oxygen","Dock suit"]])
		return
	if step==1 and industrial(b):
		_industrial_seam(b,r,material)
		return
	var ground:=A.at(r,0,.56).y
	A.Ground.shale(b,r,ground,ground)
	var p:=Vector2(A.at(r,.135,0).x,ground)
	var h:=r.size.y*.455
	A.Ground.suit_figure(b,p,h)
	var dest:=A.at(r,.75,.792)
	var loose:=A.at(r,.40,.51)
	for i in 8:
		var pellet:=dest+Vector2((i-3.5)*r.size.x*.041,sin(i*3.7)*r.size.y*.032)
		A.item(b,material,pellet,h*.424)
	if not industrial(b):A.item(b,material,loose,h*.45)
	if step==1:
		for pair in [["sample","Sample",loose],["seam","Seam",dest]]:
			var y:=r.position.y+r.size.y*.18
			var at:=Vector2(pair[2].x,y)
			A.symbol(b,pair[0],at-Vector2.RIGHT*62.,43.,D.RED)
			b.copy(at-Vector2.RIGHT*26.,pair[1],29,D.INK,D.TITLE)
			b.line(at+Vector2.DOWN*37.,pair[2],D.RED,2.)
			A.point(b,pair[2])
	else:
		var pin:=Vector2(dest.x,ground)
		A.arrow(b,p+Vector2(.31,-.68)*h,pin-Vector2(28.,h*.68),D.RED,3.,true)
		A.caption(b,A.at(r,.457,.13),"Bearing",r.size.x*.29,D.RED)
		A.symbol(b,"pinned",pin-Vector2.DOWN*45.,78.,D.RED)
		b.draw_dashed_line(pin,dest,D.RED,3.,9.,true,true)
		A.target(b,dest)
		A.elbow(b,pin.lerp(dest,.5),A.at(r,.822,.39),r.end.x-6.)
		A.caption(b,A.at(r,.913,.39)-Vector2.DOWN*21.,"Depth",r.size.x*.17,D.RED)

static func _reserve(b,r:Rect2,step:int)->void:
	var foot:=A.at(r,.248,.928)
	var h:=r.size.y*.861
	if step==2:
		var home:=A.at(r,.824,.54)
		var floor_y:=A.at(r,0,.831).y
		A.Ground.shale(b,r,floor_y,floor_y)
		A.Ground.suit_figure(b,Vector2(A.at(r,.11,0).x,floor_y),r.size.y*.51)
		A.machine(b,"hearth",home,minf(r.size.x*.324,r.size.y*.66))
		A.arrow(b,A.at(r,.211,.65),A.at(r,.64,.65),D.GREEN,4.,true)
		A.symbol(b,"walk",A.at(r,.43,.47),71.,D.GREEN)
		A.caption(b,A.at(r,.43,.25),"Return on foot",r.size.x*.37,D.GREEN,31)
		A.symbol(b,"home",A.at(r,.828,.13),50.,D.NOTE)
		return
	if step==0:
		A.sequence(b,r,[["piece","oxy_station","Oxygen station"],["mark","pipe","Water line"],["piece","hearth","Powered refill"]])
		return
	var item:="cell"
	var icon:String=["oxygen","battery"][step]
	var socket:=foot+h*([Vector2(-.155,-.629),Vector2(-.174,-.513)][step] as Vector2)
	var center:=A.at(r,.703,.412)
	A.Ground.suit_figure(b,foot,h)
	var radius:=r.size.y*.298
	A.elbow(b,socket,A.at(r,.405,.41),center.x-radius)
	b.draw_circle(center,radius,D.LIGHT,true,-1.,true)
	b.draw_circle(center,radius,D.RULE,false,2.,true)
	A.item(b,item,center,radius*1.65)
	A.symbol(b,icon,center+Vector2(radius*.85,radius*.68),radius*.58,D.RED)
	A.caption(b,A.at(r,.703,.864),b.w.item(item),r.size.x*.45,D.INK,32)

static func _objectives(b,r:Rect2)->void:
	var w=b.w
	var list:Array=[] if w.sandbox else w.career.checks(w)
	var title:String="Free construction" if w.sandbox else w.career.name_for()
	var p:=A.at(r,.154,.45)
	Programme.patch(b,A.square(p,minf(r.size.y*.621,r.size.x*.255)),9 if w.sandbox else w.career.era,false)
	A.caption(b,A.at(r,.154,.805),"Programme",r.size.x*.28)
	var body:=r.grow_individual(-r.size.x*.336,-8.,0,-7.)
	b.copy(body.position+Vector2.DOWN*21.,title,32,D.RED,D.TITLE)
	if not list:
		D.fit(b,A.at(body,0,.489),"No mandatory objectives",25,body.size.x,D.NOTE)
		return
	var h:=(body.size.y-58.)/list.size()
	var at:=body.position+Vector2.DOWN*58.
	for task in list:
		D.rule(b,at,body.size.x)
		var line:=at+Vector2.DOWN*(h*.5)
		if task.done:A.symbol(b,"checkmark",line+Vector2.RIGHT*20.,38.,D.GREEN)
		else:b.draw_circle(line+Vector2.RIGHT*20.,11.,D.NOTE,false,2.35,true)
		D.fit(b,line+Vector2.RIGHT*58.,task.title,25,body.size.x-62.,D.NOTE if task.done else D.INK,b.strong)
		at.y+=h

static func _work(b,r:Rect2,step:int)->void:
	if step==0:
		_objectives(b,r)
		return
	if step==1:
		var cargo:Dictionary={} if b.w.sandbox else b.w.career.outstanding()
		var left:=r.grow_individual(0,0,-r.size.x*.58,0)
		if cargo:
			_goods(b,left,"Still required",cargo)
		else:
			A.symbol(b,"packing",A.at(left,.5,.41),r.size.y*.44,D.NOTE)
			A.caption(b,A.at(left,.5,.766),"No outstanding cargo",left.size.x,D.NOTE)
		for i in 2:
			var end:=A.at(r,.79,.235+i*.53)
			A.arrow(b,A.at(r,.461,.5),end-Vector2.RIGHT*r.size.x*.144,D.GREEN)
			A.machine(b,["hearth","depot"][i],end,minf(r.size.x*.248,r.size.y*.486))
		return
	var side:=minf(r.size.x*.29,r.size.y*.696)
	for i in 2:
		var key:String=["workbench","lab"][i]
		A.machine(b,key,A.at(r,.223+.548*i,.43),side)
		A.caption(b,A.at(r,.223+.548*i,.878),b.w.works.cards[key].name,r.size.x*.41)
	A.symbol(b,"research",r.get_center(),r.size.y*.24,D.RED)

const BINDINGS:=[
	[["north","Forward","walk"],["run","Sprint","speed"],["jump","Jump","access"],["slow","Precision","pace"],
	["survey","Survey","scanner"],["use","Interact","collect"],["light","Suit lamp","light"],["inventory","Inventory","pack"]],
	[["build","Construction","build"],["wheel","Tool options","config"],["survey","Lock aim","lock"],["action","Place","check"],
	["left","Turn left","rotate"],["right","Turn right","rotate"],["camera","Change view","mast"],["back","Put away","back"]],
	[["log","Orders","desk"],["map","Polar atlas","atlas"],["rows","Selection","queue"],["adjust","Adjust","config"],
	["tabs","Change tab","swap"],["search","Search","search"],["choose","Confirm","checkmark"],["exit","Return","back"]]
]

# Keep the printed labels authoritative. Extra names lead to the sheet
# with the corresponding button, regardless of the pilot's current remap.
const CONTROL_ALIASES:=[
	"walk move run duck crouch helmet light flashlight torch backpack pack use mine gather stick joystick gamepad controller keyboard mouse keys pause",
	"build rotate left rotate right rotation aim camera hide HUD show HUD visor tool wheel trigger triggers cancel",
	"map menu navigate arrows d-pad dpad tabs filter select accept enter back"
]

static func control_terms(step:int)->String:
	var words:String=CONTROL_ALIASES[step]
	for entry in BINDINGS[step]:words+=" "+entry[1]
	return words

static func _controls(b,r:Rect2,step:int)->void:
	var h:=r.size.y/4.
	var w:=r.size.x*.468
	for i in 8:
		var entry:Array=BINDINGS[step][i]
		var p:=r.position+Vector2((r.size.x-w)*(i/4),h*(i%4))
		if i%4:D.rule(b,p,w)
		p.y+=h*.5
		A.symbol(b,entry[2],p+Vector2.RIGHT*23.,42.,D.NOTE)
		var key:=A.binding(b,entry[0])
		var offset:=maxf(29.,b.measure(key,18 if key.length()>3 else 20,b.strong)+14.)
		D.key(b,p+Vector2.RIGHT*(w-offset),key)
		D.fit(b,p+Vector2.RIGHT*61.,entry[1],27,w-offset-73.,D.INK,D.TITLE)

static func draw(b,r:Rect2,id:String,step:int)->void:
	match id:
		"breath":_breath(b,r,step)
		"scan":_scan(b,r,step)
		"reserve":_reserve(b,r,step)
		"gear":
			var entries:Array=[
				[["mark","helmet","15 min"],["item","tank_mk2","22 min 30 s"],["item","tank_mk3","30 min"]],
				[["item","oxygen_pack","Suit cartridge"],["piece","oxy_station","Powered dock"],["mark","oxygen","Release reserve"]],
				[["item","ration","Full health"],["item","produce","+35 health"],["item","meal","Full health"]],
			][step]
			A.sequence(b,r,entries,step!=2)
		"work":_work(b,r,step)
		"controls":_controls(b,r,step)
		"continuity":
			var entries:Array=[
				[["mark","inventory","Load game"],["piece","hearth","Same colony"],["mark","orders","Current job"]],
				[["mark","more","New expedition"],["mark","build","Sandbox"],["mark","switch","Unlimited toggle"]],
				[["mark","port","Mars departure"],["mark","orders","Surface contracts"],["mark","repeat","More flights"]],
			][step]
			A.sequence(b,r,entries)
