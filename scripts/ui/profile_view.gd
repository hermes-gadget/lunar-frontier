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
	"Land with 15 minutes of air. Build an oxygen station or Hearth first. Prove a reliable home, automate the colony and fuel the voyage to Mars.",
	"Build with every design unlocked. Supply power, air and freight to keep your settlement running."]
const SCALE:=16000.

static func expedition(b)->void:
	var frame:=F.frame(b,Vector2(1740.,971.))
	var scene:=frame.grow_individual(0.,0.,0.,-118.)
	var campaign:bool=b._scheme==0
	var focus:String=b._tabs[b.selected]
	var key:="A" if b.inputs.pad else "Enter"
	var name:="Campaign" if campaign else "Sandbox"
	var photo:=scene.grow_individual(-scene.size.x*.30,0.,0.,0.)
	b.draw_rect(scene,F.RECESS)
	F.photo(b,photo,INTERIOR if campaign else FREIGHT)
	# The selector sits in the shadow of a single, full-height preview.
	var shade:=Rect2(photo.position,Vector2(photo.size.x*.13,photo.size.y))
	b.draw_rect(shade,F.RECESS)
	b.fade(Rect2(shade.end.x,photo.position.y,photo.size.x*.31,photo.size.y),F.RECESS,Color(F.RECESS,0.))
	var w:=floorf(scene.size.x*.427)
	var p:=scene.position+Vector2(51.,55.)
	b.copy(p,"New expedition    /    1 of 2",26,D.SILVER,b.strong)
	D.fit(b,p+Vector2.DOWN*85.,name+(" preview" if focus=="mode" else " selected"),70,w,D.LIGHT,D.TITLE)
	var control:=Rect2(p+Vector2.DOWN*160.,Vector2(w,97.))
	b.draw_rect(control.grow(5.),Color("060e11"))
	for i in 2:_mode(b,Rect2(control.position+Vector2.RIGHT*w*.5*i,Vector2(w*.5,control.size.y)),i)
	p.y=control.end.y+46.
	p.x+=D.key(b,p,"LB   RB" if b.inputs.pad else "Q   E",true)+13.
	b.copy(p,"Switch mode",24,D.PAPER,b.strong)
	if focus=="mode":
		p.x=control.position.x+w*.51
		p.x+=D.key(b,p,key,true)+13.
		b.copy(p,"Select mode",24,D.PAPER,b.strong)
	p=Vector2(control.position.x,p.y+88.)
	b.paragraph(p,DESCRIPTIONS[b._scheme],28,w-11.,D.LIGHT,null,1.32)
	var strip:=Rect2(p.x,scene.end.y-144.,w,99.)
	D.rule(b,strip.position-Vector2.DOWN*13.,w,D.STEEL)
	var y:=strip.get_center().y
	if campaign:
		F.mark(b,"orders",Vector2(p.x+20.,y),44.,F.SAFETY)
		D.fit(b,Vector2(p.x+63.,y-21.),"Death before proof ends this colony.",32,w-63.,F.SAFETY,D.TITLE)
		D.fit(b,Vector2(p.x+63.,y+22.),"Prove oxygen and backup power at Hearth.",25,w-63.,D.PAPER)
	else:
		b.area(strip,"unlimited",1)
		var on_switch:bool=focus=="unlimited"
		var ink:=D.INK if on_switch else D.LIGHT
		if on_switch:b.draw_rect(strip,D.PAPER)
		elif b.hovered=="unlimited":b.draw_rect(strip,D.LIFT)
		F.mark(b,"inventory",Vector2(p.x+34.,y),40.,ink)
		b.copy(Vector2(p.x+70.,y-19.),"Unlimited",32,ink,D.TITLE)
		b.copy(Vector2(p.x+70.,y+20.),"Building materials",24,ink)
		F.toggle(b,Vector2(strip.end.x-64.,y),b._unlimited,b.hovered=="unlimited",b.pressed("unlimited"),ink)
	var base:=Rect2(scene.position.x,scene.end.y,scene.size.x,118.)
	b.draw_rect(base,D.PAPER)
	var footer:=base.grow_individual(-42.,-24.,-39.,-24.)
	F.action(b,Rect2(footer.position,Vector2(172.,70.)),"Back","back","B" if b.inputs.pad else "Esc")
	var cue:=Vector2(footer.position.x+219.,footer.get_center().y)
	if focus=="mode":
		F.mark(b,"atlas",cue+Vector2.RIGHT*16.,33.,D.INK)
		b.copy(cue+Vector2.RIGHT*47.,"Next, choose a landing district",25,D.INK,b.strong)
	elif focus=="unlimited":
		cue.x+=D.key(b,cue,key)+13.
		b.copy(cue,"Toggle materials",25,D.INK,b.strong)
	else:
		F.mark(b,"checkmark",cue+Vector2.RIGHT*16.,33.,D.GREEN)
		b.copy(cue+Vector2.RIGHT*47.,name+" selected",25,D.INK,b.strong)
	F.action(b,Rect2(footer.end-Vector2(403.,70.),Vector2(403.,70.)),"Next   /   Landing site" if focus!="mode" else "Use "+name+"   /   Next","start",key)

static func _mode(b,r:Rect2,index:int)->void:
	var id:="campaign" if index==0 else "sandbox"
	var active:bool=b._scheme==index
	var focus:bool=b.selected==0 and active
	var hover:bool=b.hovered==id
	b.area(r,id,0)
	var cap:=r.grow(-3.)
	var ink:=D.INK if active else D.LIGHT
	b.draw_rect(cap,F.COPPER if active else D.STEEL if hover else D.LIFT)
	if active:
		b.draw_rect(cap.grow_individual(0.,0.,0.,-6.),D.LIGHT)
		if focus:D.rule(b,cap.position,cap.size.x,D.ORANGE,7.)
	var p:=Vector2(r.position.x+40.,r.get_center().y-2.)
	var confirmed:bool=active and not focus
	b.draw_circle(p,17.,ink,confirmed,-1. if confirmed else 2.8,true)
	if confirmed:F.mark(b,"checkmark",p,29.,D.LIGHT)
	elif focus:b.draw_circle(p,9.,D.ORANGE,true,-1.,true)
	if hover:b.draw_circle(p,24.,D.ORANGE,false,3.,true)
	D.fit(b,p+Vector2.RIGHT*35.,"Campaign" if index==0 else "Sandbox",39,r.size.x-86.,ink,D.TITLE)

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
	var focus:Array=preload("res://scripts/frontier/geo/provinces.gd").FOCUS[inspect]
	var label:String=("Selected" if chosen else "Preview")+"    /    "+focus[1]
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
	var note:="Death ends this run until Hearth passes its life-support test." if b._scheme==0 else "Seed affects samples, side caves and discoveries."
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
		var cap:float=D.key_width(b,key)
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
