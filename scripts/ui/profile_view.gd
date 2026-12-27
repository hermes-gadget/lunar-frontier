extends RefCounted
## Expedition planning bench. The photographs come from the original
## checkpoints described in art/ui/README.md. The relief and landing circles
## use the same north-up metres and origins as the actual polar survey.
const F:=preload("res://scripts/ui/front_style.gd")
const S:=F.S
const Regions:=preload("res://scripts/frontier/sim/manifest.gd")
const CHART:=preload("res://assets/identity/landing_chart.webp")
const INTERIOR:=preload("res://assets/identity/inspection_interior.webp")
const FREIGHT:=preload("res://assets/identity/inspection_freight.webp")
const DESCRIPTIONS:=[
	"Land alone. Mine ore, build a shelter and automate your factory. Supply a crew and launch a tanker.",
	"Every design is unlocked. You still have to supply power, air and freight to keep the factory running."]
const SCALE:=16000.

static func expedition(b)->void:
	var r:=F.plate(b,Vector2(1454.,870.),"New expedition","locator","01 / 02")
	var cells:=F.body(r)
	var width:=(cells.size.x-21.)*.5
	var h:=cells.size.y-109.
	for i in 2:
		var slot:=Rect2(cells.position+Vector2(i*(width+21.),0.),Vector2(width,h))
		_mode(b,slot,i)
	var strip:=Rect2(cells.position.x,cells.end.y-85.,cells.size.x,85.)
	var mid:=strip.get_center()
	if b._scheme==1:
		b.area(strip,"unlimited",1)
		var active:bool=b.selected==1
		b.draw_rect(strip,S.KEY if active else S.DEEP)
		if active:b.draw_rect(strip,S.FOCUS,false,3.)
		F.mark(b,"inventory",Vector2(strip.position.x+43.,mid.y),42.,S.TEXT)
		b.copy(Vector2(strip.position.x+87.,mid.y),"Unlimited construction materials",25,S.TEXT,b.strong)
		F.toggle(b,strip.grow(-20.),b._unlimited)
	else:
		F.mark(b,"orders",Vector2(strip.position.x+37.,mid.y),41.,S.SECOND)
		b.copy(Vector2(strip.position.x+78.,mid.y),"Nine eras",25,S.SHELL,b.strong)
		b.copy(Vector2(strip.position.x+243.,mid.y),"Keep building after the departure for Mars.",24,S.SECOND)
	var idx:int=b._tabs.find("start")
	F.back(b,r,b._tabs.find("back"))
	var p:=Vector2(r.position.x+270.,r.end.y-F.FOOT*.5)
	S.hint(b,p,"LB / RB" if b.inputs.pad else "Q / E","Change mode")
	var focus:bool=b.selected==idx
	var confirm:="A" if b.inputs.pad else "Enter"
	F.button(b,F.right(r,347.),"Select district","start",idx,focus,confirm if focus else "",true)

static func photo(b,r:Rect2,tex:Texture2D)->void:
	# Frame the action between the helmet readouts in the source capture.
	var size:=tex.get_size()
	var safe:=Rect2(size*Vector2(.03,.162),size*Vector2(.94,.565))
	var half:=r.size*.5*minf(safe.size.x/r.size.x,safe.size.y/r.size.y)
	var source:=Rect2(safe.get_center()-half,half*2.)
	b.draw_texture_rect_region(tex,r,source)
	b.draw_rect(r,Color(0.,0.,0.,.36),false,2.)

static func _mode(b,r:Rect2,index:int)->void:
	var campaign:=index==0
	var id:="campaign" if campaign else "sandbox"
	var active:bool=b._scheme==index
	var focus:bool=b.selected==0 and active
	b.area(r,id,0)
	b.draw_rect(r,S.SHELL if active else S.METAL)
	var hot:bool=focus or b.hovered==id
	var image:=Rect2(r.position,Vector2(r.size.x,r.size.y-211.))
	photo(b,image,INTERIOR if campaign else FREIGHT)
	if active:
		b.draw_rect(Rect2(r.position,Vector2(r.size.x,8.)),S.STRIPE)
		b.draw_rect(Rect2(image.position.x,image.end.y-5.,image.size.x,5.),S.STRIPE)
	if hot:b.draw_rect(r.grow(3.),S.ACCENT if active else S.FOCUS,false,4.)
	var p:=Vector2(r.position.x+31.,image.end.y+52.)
	var colour:=S.DEEP if active else S.SHELL
	var light:=S.PRINT if active else S.SECOND
	var target:=Vector2(r.end.x-51.,p.y)
	b.copy(p,"Campaign" if campaign else "Sandbox",38,colour,b.strong)
	b.draw_circle(target,21.,S.DEEP if active else S.KEY,true,-1,true)
	if active:F.mark(b,"checkmark",target,32.,S.SHELL)
	else:b.draw_circle(target,20.,S.SECOND,false,2.,true)
	b.paragraph(p+Vector2(0.,60.),DESCRIPTIONS[index],24,r.size.x-62.,light,null,1.27)

static func district(b)->void:
	var note:String="CAMPAIGN" if b._scheme==0 else ("UNLIMITED" if b._unlimited else "SANDBOX")
	var r:=F.plate(b,Vector2(1560.,992.),"Landing district","polar",note+"    02 / 02")
	var cells:=F.body(r)
	var side:=minf(cells.size.y,cells.size.x*.495)
	var chart:=Rect2(cells.position+Vector2(0.,(cells.size.y-side)*.5),Vector2.ONE*side)
	_survey(b,chart)
	var x:=chart.end.x+24.
	var width:=cells.end.x-x
	var row:=(cells.size.y-103.)/5.
	for i in 5:
		var rect:=Rect2(x,cells.position.y+i*row,width,row)
		b.area(rect,b._tabs[i],i)
		_site(b,rect.grow_individual(0.,0.,0.,-5.),i)
	var seed:=Rect2(x,cells.end.y-85.,width,85.)
	S.rule(b,seed.position,seed.size.x)
	F.button(b,Rect2(seed.position+Vector2(0.,14.),Vector2(247.,67.)),"Reroll   %06d"%b.world_seed,"reroll",5,b.selected==5)
	var hint:=Vector2(seed.position.x+268.,seed.position.y+31.)
	b.paragraph(hint,"Seed affects samples, side caves and discoveries.",21,width-272.,S.SECOND,null,1.22)
	F.back(b,r,7)
	var target:="Land at "+str(Regions.DISTRICTS[b.district])
	var key:="A" if b.inputs.pad else "Enter"
	F.button(b,F.right(r,447.),target,"launch",6,b.selected==6,key if b.selected==6 else "",true)
	var p:=Vector2(r.position.x+271.,r.end.y-F.FOOT*.5)
	if b.selected<5:S.hint(b,p,key,"Choose district")
	if b.selected==5:S.hint(b,p,key,"Reroll seed")

static func _site(b,r:Rect2,i:int)->void:
	var active:bool=b.selected==i
	var chosen:bool=b.district==i
	var mid:=r.get_center()
	var text:=S.DEEP if active else S.TEXT
	var sub:=S.PRINT if active else S.SECOND
	b.draw_rect(r,S.FOCUS if active else (S.KEY if chosen else S.METAL))
	if active:b.draw_rect(Rect2(r.position,Vector2(7.,r.size.y)),S.STRIPE)
	if chosen:F.mark(b,"checkmark",Vector2(r.end.x-35.,mid.y-17.),31.,S.DARK_ACCENT if active else S.ACCENT)
	var p:=Vector2(r.position.x+86.,mid.y)
	S.fit(b,p-Vector2(0,17.),Regions.DISTRICTS[i],28,r.size.x-157.,text,b.strong)
	S.fit(b,p+Vector2(0,20.),Regions.BRIEF[i],22,r.size.x-106.,sub)
	b.copy(Vector2(r.position.x+43.,mid.y-17.),"%02d"%(i+1),23,S.DARK_ACCENT if active else S.ACCENT,b.SMALL,.5)

static func _survey(b,r:Rect2)->void:
	b.draw_texture_rect(CHART,r,false)
	b.draw_rect(r,Color("0b192c38"))
	S.reticle(b,r,r.size.x*.125,S.SHELL)
	var s:=r.size.x/8.
	var top:=r.position+Vector2(14.,14.)
	var tag:=Rect2(top,Vector2(232.,46.))
	b.draw_rect(tag,Color("071116e1"))
	b.copy(tag.get_center(),"SOUTH POLAR SURVEY",20,S.TEXT,b.SMALL,.5)
	var bar:=Vector2(r.position.x+32.,r.end.y-36.)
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
	# A chosen district is pinned in orange. White marks the row under
	# inspection. Both the map and the matching row point to a single ID.
	for i in 5:
		var data:Array=b.landings[i]
		var at:=r.get_center()+Vector2(data[0],data[1])*(r.size.x/SCALE)
		var chosen:bool=i==b.district
		var active:bool=i==b.selected
		var hue:=S.ACCENT if chosen else S.FOCUS
		var radius:=30. if active or chosen else 25.
		if active:b.draw_circle(at,radius+10.,S.FOCUS,false,3.2,true)
		b.draw_circle(at,radius+4.,S.DEEP,true,-1.,true)
		b.draw_circle(at,radius,hue,true,-1.,true)
		b.copy(at,"%02d"%(i+1),24,S.DEEP,b.strong,.5)
		b.area(Rect2(at-Vector2.ONE*43.,Vector2.ONE*86.),b._tabs[i],i)
	if b.selected>=5:return
	var index:int=b.selected
	var at:Vector2=r.get_center()+Vector2(b.landings[index][0],b.landings[index][1])*(r.size.x/SCALE)
	var detail:String="Elev. %d m"%int(b.landings[index][2])
	var y:=at.y-71. if at.y>r.get_center().y+2. else at.y+71.
	var plate:=Rect2(Vector2(at.x-84.,y-20.),Vector2(168.,40.))
	b.draw_rect(plate,S.DEEP)
	b.copy(plate.get_center(),detail,22,S.SHELL,b.strong,.5)
