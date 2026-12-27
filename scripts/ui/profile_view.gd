extends RefCounted
## Expedition planning bench. The photographs come from the original
## checkpoints described in art/ui/README.md. The relief and landing circles
## use the same north-up metres and origins as the actual polar survey.
const F:=preload("res://scripts/ui/front_style.gd")
const Section:=preload("res://scripts/ui/landing_section.gd")
const S:=F.S
const D:=F.D
const Regions:=preload("res://scripts/frontier/sim/manifest.gd")
const CHART:=preload("res://assets/identity/landing_chart.webp")
const INTERIOR:=preload("res://assets/identity/inspection_interior.webp")
const FREIGHT:=preload("res://assets/identity/inspection_freight.webp")
const DESCRIPTIONS:=[
	"Land alone. Mine ore, build a shelter and automate your factory. Supply a crew and launch a tanker.",
	"Every design is unlocked. You still have to supply power, air and freight to keep the factory running."]
const SCALE:=16000.

static func expedition(b)->void:
	var frame:=F.frame(b,Vector2(1736.,980.))
	b.draw_rect(frame,D.PAPER)
	b.draw_rect(Rect2(frame.position,Vector2(frame.size.x,108.)),D.DARK)
	var top:=frame.position+Vector2(38.,53.)
	F.mark(b,"locator",top+Vector2.RIGHT*26.,52.,D.PAPER)
	b.copy(top+Vector2.RIGHT*73.,"New expedition",54,D.LIGHT,D.TITLE)
	b.copy(Vector2(frame.end.x-39.,top.y),"1 / 2     Choose a mode",25,D.PAPER,b.strong,1.)
	var width:=frame.size.x*.5
	for i in 2:
		var rect:=Rect2(frame.position+Vector2(i*width,108.),Vector2(width,frame.size.y-306.))
		_mode(b,rect,i)
	var strip:=Rect2(frame.position.x+37.,frame.end.y-187.,frame.size.x-74.,81.)
	var y:=strip.get_center().y
	D.rule(b,strip.position-Vector2.DOWN*11.,strip.size.x,D.RULE)
	if b._scheme==1:
		b.area(strip,"unlimited",1)
		var focus:bool=b.selected==1
		var ink:=D.LIGHT if focus else D.INK
		if focus or b.hovered=="unlimited":b.draw_rect(strip,D.INK if focus else D.LIGHT)
		F.mark(b,"inventory",Vector2(strip.position.x+35.,y),41.,ink)
		b.copy(Vector2(strip.position.x+78.,y),"Unlimited construction materials",26,ink,b.strong)
		var on:bool=b._unlimited
		var rail:=Rect2(strip.end.x-112.,y-20.,90.,40.)
		b.draw_rect(rail,D.GREEN if on else D.STEEL)
		b.draw_rect(Rect2(rail.position+Vector2(47. if on else 5.,5.),Vector2(38.,30.)),D.LIGHT)
		b.copy(Vector2(rail.position.x-24.,y),"On" if on else "Off",25,ink,b.strong,1.)
	else:
		F.mark(b,"orders",Vector2(strip.position.x+28.,y),41.,D.INK)
		b.copy(Vector2(strip.position.x+71.,y),"Nine eras",31,D.INK,D.TITLE)
		b.copy(Vector2(strip.position.x+241.,y),"Keep building after the departure for Mars.",24,D.NOTE)
	var foot:=Rect2(strip.position.x,frame.end.y-91.,strip.size.x,65.)
	D.rule(b,foot.position-Vector2.DOWN*11.,foot.size.x,D.RULE)
	F.action(b,Rect2(foot.position,Vector2(185.,65.)),"Back","back","B" if b.inputs.pad else "Esc")
	var p:=Vector2(foot.position.x+254.,foot.get_center().y)
	p.x+=D.key(b,p,"LB  RB" if b.inputs.pad else "Q  E")+14.
	b.copy(p,"Change mode",22,D.NOTE)
	if b.selected<b._tabs.find("start"):
		var key:="A" if b.inputs.pad else "Enter"
		var action:=Vector2(foot.end.x-672.,p.y)
		action.x+=D.key(b,action,key)+12.
		b.copy(action,"Toggle" if b._tabs[b.selected]=="unlimited" else "Confirm mode",22,D.NOTE)
	var primary:=Rect2(foot.end-Vector2(363.,65.),Vector2(363.,65.))
	F.action(b,primary,"Select district","start","A" if b.inputs.pad else "Enter")

static func _mode(b,r:Rect2,index:int)->void:
	var campaign:=index==0
	var id:="campaign" if campaign else "sandbox"
	var active:bool=b._scheme==index
	var focus:bool=b.selected==0 and active
	var hover:bool=b.hovered==id
	b.area(r,id,0)
	var summary:=209. if r.size.y>=606. else 191.
	var image:=r.grow_individual(0.,0.,0.,-summary)
	F.photo(b,image,INTERIOR if campaign else FREIGHT)
	if not active:b.draw_rect(image,Color("09131a22") if hover else Color("09131a5c"))
	var sheet:=Rect2(r.position.x,image.end.y,r.size.x,summary)
	if active or hover:b.draw_rect(sheet,D.LIGHT if active else D.FAINT)
	if campaign:b.draw_rect(Rect2(r.end.x-1.,r.position.y,2.,r.size.y),D.RULE)
	if active:D.rule(b,sheet.position-Vector2.DOWN*3.,sheet.size.x,D.ORANGE,8.)
	var p:=sheet.position+Vector2(39.,55.)
	var ink:=D.INK if active else D.NOTE
	b.copy(p,"Campaign" if campaign else "Sandbox",46,ink,D.TITLE)
	var button:=Vector2(sheet.end.x-57.,p.y)
	b.draw_circle(button,21.,D.INK if active else D.NOTE,active,3. if not active else -1.,true)
	if active:F.mark(b,"check",button,34.,D.LIGHT)
	if focus or hover:b.draw_circle(button,29.,D.ORANGE,false,3.,true)
	b.paragraph(p+Vector2.DOWN*57.,DESCRIPTIONS[index],24,r.size.x-78.,ink,null,1.27)

static func district(b)->void:
	var pages:=F.spread(b,Vector2(1750.,1000.),.476)
	var left:Rect2=pages[0]
	var body:Rect2=pages[1]
	var mode:="Campaign" if b._scheme==0 else ("Unlimited sandbox" if b._unlimited else "Sandbox")
	var inspect:int=b.selected if b.selected<5 else b.district
	var side:=minf(left.size.x,left.size.y-(270. if b.sections else 175.))
	var map:=Rect2(left.get_center().x-side*.5,left.position.y+57.,side,side)
	_survey(b,map,inspect)
	var id:=Vector2(map.position.x,left.position.y+18.)
	b.copy(id,"South polar survey",40,D.PAPER,D.TITLE)
	b.copy(Vector2(map.end.x,id.y),"16 × 16 km",23,D.SILVER,b.strong,1.)
	var under:=Rect2(map.position.x,map.end.y+12.,map.size.x,left.end.y-map.end.y-12.)
	var chosen:bool=b.district==inspect
	var label:String=("Selected" if chosen else "Preview")+"    /    "+Regions.DISTRICTS[inspect]
	Section.readout(b,under,inspect,label,S.ACCENT if chosen else D.LIGHT)
	var title:=body.position+Vector2.DOWN*27.
	var details:="2 / 2     "+mode
	var width:float=b.measure(details,24,D.TITLE)
	D.fit(b,title,"Landing district",54,body.size.x-width-24.,D.INK,D.TITLE)
	b.copy(Vector2(body.end.x,title.y),details,24,D.NOTE,D.TITLE,1.)
	D.rule(b,body.position+Vector2.DOWN*75.,body.size.x,D.RULE)
	var rows:=body.grow_individual(0.,-86.,0.,-202.)
	var h:=rows.size.y/5.
	for i in 5:
		var rect:=Rect2(rows.position+Vector2.DOWN*i*h,Vector2(rows.size.x,h))
		b.area(rect,b._tabs[i],i)
		_site(b,rect,i)
	var seed:=Rect2(body.position.x,body.end.y-176.,body.size.x,70.)
	F.action(b,Rect2(seed.position,Vector2(265.,70.)),"Reroll   %06d"%b.world_seed,"reroll","A" if b.inputs.pad else "Enter")
	var note:="Seed affects samples, side caves and discoveries."
	var space:=seed.size.x-285.
	var y:=22. if b.measure(note,21)>space else 35.
	b.paragraph(seed.position+Vector2(285.,y),note,21,space,D.NOTE,null,1.22)
	var footer:=Rect2(body.position.x,body.end.y-69.,body.size.x,69.)
	D.rule(b,footer.position-Vector2.DOWN*19.,footer.size.x,D.RULE)
	F.action(b,Rect2(footer.position,Vector2(147.,69.)),"Back","back","B" if b.inputs.pad else "Esc")
	var target:="Land at "+str(Regions.DISTRICTS[b.district])
	var primary:=Rect2(footer.position.x+169.,footer.position.y,footer.size.x-169.,69.)
	F.action(b,primary,target,"launch","A" if b.inputs.pad else "Enter")

static func _site(b,r:Rect2,i:int)->void:
	var active:bool=b.selected==i
	var chosen:bool=b.district==i
	if active:b.draw_rect(r,D.LIGHT)
	elif chosen:b.draw_rect(r,Color("dce0d7"))
	if chosen:b.draw_rect(Rect2(r.position,Vector2(7.,r.size.y)),D.ORANGE)
	D.rule(b,Vector2(r.position.x,r.end.y),r.size.x)
	var y:=r.get_center().y
	var p:=Vector2(r.position.x+75.,y-17.)
	b.copy(Vector2(r.position.x+39.,p.y),"%02d"%(i+1),24,D.RED if chosen else D.NOTE,D.TITLE,.5)
	var end:=r.end.x-15.
	if active:
		var text:="Confirm" if chosen else "Select"
		var key:="A" if b.inputs.pad else "Enter"
		var cap:float=maxf(29.,b.measure(key,18 if key.length()>3 else 20,b.strong)+14.)
		end-=b.measure(text,22,b.strong)+cap+11.
		D.key(b,Vector2(end,p.y),key)
		b.copy(Vector2(r.end.x-15.,p.y),text,22,D.NOTE,b.strong,1.)
	elif chosen:
		b.copy(Vector2(end,p.y),"Selected",22,D.GREEN,b.strong,1.)
		end-=b.measure("Selected",22,b.strong)+26.
		F.mark(b,"checkmark",Vector2(end,p.y),31.,D.GREEN)
	D.fit(b,p,Regions.DISTRICTS[i],34,end-p.x-24.,D.INK,D.TITLE)
	D.fit(b,p+Vector2.DOWN*37.,Regions.BRIEF[i],22,r.size.x-89.,D.NOTE)

static func legend(b,r:Rect2,s:float,right:=false)->void:
	var bar:=Vector2(r.end.x-s-105. if right else r.position.x+32.,r.end.y-36.)
	b.draw_rect(Rect2(bar-Vector2(16.,22.),Vector2(s+102.,43.)),Color("071116e1"))
	b.line(bar,bar+Vector2.RIGHT*s,S.SHELL,3.)
	for i in 3:
		var p:=bar+Vector2.RIGHT*s*i*.5
		b.line(p-Vector2(0,6),p+Vector2(0,6),S.SHELL,2.)
	b.copy(bar+Vector2(s+12.,0.),"2 km",20,S.SHELL,b.SMALL)
	var north:=r.position+Vector2(r.size.x-46.,53.)
	b.draw_rect(Rect2(north-Vector2(28.,40.),Vector2(56.,82.)),Color("071116dd"))
	b.copy(north+Vector2.DOWN*21.,"N",20,S.SHELL,b.SMALL,.5)
	b.draw_colored_polygon(PackedVector2Array([north+Vector2(0.,-28.),north+Vector2(-12.,5.),
			north-Vector2(0.,2.),north+Vector2(12.,5.)]),S.SHELL)

static func _survey(b,r:Rect2,inspect:int)->void:
	b.draw_texture_rect(CHART,r,false)
	b.draw_rect(r,Color("0b192c38"))
	S.reticle(b,r,r.size.x*.125,S.SHELL)
	legend(b,r,r.size.x/8.)
	# A chosen district is pinned in orange. White marks the row under
	# inspection. Both the map and the matching row point to a single ID.
	for i in 5:
		var data:Array=b.landings[i]
		var at:=r.get_center()+Vector2(data[0],data[1])*(r.size.x/SCALE)
		var chosen:bool=i==b.district
		var active:bool=i==b.selected
		var hue:=D.ORANGE if chosen else D.LIGHT
		var radius:=30. if active or chosen else 25.
		if i==inspect and b.sections:Section.section_line(b,at,r.size.x*Section.WIDTH_M/(2.*SCALE),S.ACCENT if chosen else D.LIGHT)
		if active:b.draw_circle(at,radius+10.,S.FOCUS,false,3.2,true)
		b.draw_circle(at,radius+4.,S.DEEP,true,-1.,true)
		b.draw_circle(at,radius,hue,true,-1.,true)
		b.copy(at,"%02d"%(i+1),24,S.DEEP,b.strong,.5)
		b.area(Rect2(at-Vector2.ONE*43.,Vector2.ONE*86.),b._tabs[i],i)
