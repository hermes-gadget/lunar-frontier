extends RefCounted
## Research and recovered recipes share a laboratory bench. The same
## technology terms determine both the action and its three indicators.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const ICONS:={"construction":"blueprints","geology":"scanner","processing":"production",
	"logistics":"pack","energy":"battery","life":"oxygen","robotics":"mast","orbit":"jet"}

static func picture(b,id:String)->Array:
	var path:=id.get_slice("/",0)
	var key:=id.get_slice("/",1)
	if path=="tech":return ["mark",ICONS.get(key,"research")]
	if path=="method" and key in b.w.net.recipes:return ["item",S.product(b.w,key)]
	return []

static func draw(b,r:Rect2,e:Dictionary,notes:Callable)->bool:
	if b.page!="research":return false
	if e.id.begins_with("tech/") and e.details.has("terms"):
		_technology(b,r,e)
		return true
	if e.id.begins_with("method/") and e.details.has("standard"):
		return _method(b,r,e,notes)
	return false

static func _technology(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var k:String=e.id.get_slice("/",1)
	var tech:Array=w.career.TECH[k]
	var terms:Dictionary=e.details.terms
	var fitted:bool=e.details.fitted
	var model:=minf(197.,r.size.y*.308)
	var box:=Rect2(r.position,Vector2.ONE*model)
	S.window(b,box)
	S.reticle(b,box,31.)
	S.Prints.draw(b,tech[2],box.grow(-6.))
	var p:=Vector2(box.end.x+24.,r.position.y+23.)
	var wide:=r.end.x-p.x
	S.fit(b,p,e.name,32,wide,S.TEXT,b.strong)
	b.paragraph(p+Vector2.DOWN*51.,tech[4],23,wide,S.SECOND,null,1.2)
	var hint:="Installed" if fitted else ("Ready for installation" if terms.ready else "Installation requirements")
	var hue:=S.READY if fitted or terms.ready else S.LACK
	S.fit(b,Vector2(p.x,box.end.y-12.),hint,21,wide,hue,b.strong)
	var tests:=Rect2(r.position.x,box.end.y+17.,r.size.x,60.)
	var station:String=w.works.cards[tech[2]].name
	var era:="Era %02d"%(tech[0]+1)
	var phase:String=era+"  ·  "+w.career.ERAS[tech[0]]
	if b.measure(phase,18,b.strong)>tests.size.x*.417-57.:phase=era
	var gates:=[[phase,terms.available],
			[station,terms.here],["Parts",terms.missing.is_empty()]]
	if fitted:
		gates[2][0]="Paid"
	elif w.sandbox:gates[1][0]="Sandbox"
	for i in 3:
		var at:Vector2=tests.position+Vector2.RIGHT*tests.size.x*[0.,.417,.782][i]
		var width:float=tests.size.x*[.417,.365,.218][i]-4.
		var ok:bool=fitted or gates[i][1]
		var tint:=S.READY if ok else S.LACK
		var cell:=Rect2(at,Vector2(width,tests.size.y))
		b.draw_rect(cell,S.DEEP)
		var y:=cell.get_center().y
		S.Marks.draw(b,"checkmark" if ok else "lock",Rect2(at.x+11.,y-14.,28.,28.),tint)
		S.fit(b,Vector2(at.x+48.,y),gates[i][0],20,width-53.,tint,b.strong)
	var top:=tests.end.y+39.
	b.copy(Vector2(r.position.x,top),"Installation cost" if fitted else "Local materials",23,S.SHELL,b.strong)
	b.copy(Vector2(r.end.x,top),"Paid" if fitted else "Have / Need",20,S.SECOND,null,1.)
	var items:Dictionary=tech[3]
	var row:=minf(98.,(r.end.y-top-107.)/items.size())
	for i in items.size():
		var key:String=items.keys()[i]
		var required:int=items[key]
		var count:int=required if fitted or w.unlimited else e.details.stock.get(key,0)
		var ink:=S.READY if count>=required else S.LACK
		var tile:=Rect2(r.position.x,top+25.+row*i,r.size.x,row)
		var side:=minf(row-7.,78.)
		var y:=tile.get_center().y
		S.rule(b,tile.position,tile.size.x)
		S.Parts.draw(b,key,Rect2(tile.position.x,y-side*.5,side,side))
		var x:=tile.position.x+side+18.
		S.fit(b,Vector2(x,y),w.item(key),24,r.position.x+r.size.x*.516-x,S.SHELL,b.strong)
		var ratio:=count/float(required)
		S.band(b,Rect2(r.position.x+r.size.x*.53,y-5.,r.size.x*.231,10.),ratio,ink,required if required<11 else 0)
		var amount:="%d / %d"%[count,required]
		if fitted:amount=str(required)
		elif w.unlimited:amount="Unlimited"
		S.fit(b,Vector2(r.end.x,y),amount,23,r.size.x*.21,ink,b.strong,1.)
	var note:="Use the "+station.to_lower()+" in a powered, breathable room."
	if tech[2]=="workbench":note="Use a work bench inside Hearth or a Research wing."
	if fitted:note="Installed in this settlement."
	elif w.sandbox:note="In Sandbox, installation works away from the bench."
	elif terms.here:note=station+" in range."
	b.paragraph(Vector2(r.position.x,r.end.y-46.),note,21,r.size.x,S.SECOND,null,1.22)

static func _method(b,r:Rect2,e:Dictionary,notes:Callable)->bool:
	var net=b.w.net
	var alt:Dictionary=net.recipes.get(e.id.get_slice("/",1),{})
	var base:Dictionary=net.recipes.get(e.details.standard,{})
	if alt.is_empty() or base.is_empty():return false
	var key:String=alt.outputs.keys()[0]
	var between:=19.
	var width:=(r.size.x-between)*.5
	var foot:=clampf(r.size.y*.16,81.,102.)
	var cells:=Rect2(r.position.x,r.position.y+89.,width,r.size.y-89.-foot)
	var rows:=maxi(1,maxi(base.inputs.size(),alt.inputs.size()))+maxi(base.outputs.size(),alt.outputs.size())
	if (cells.size.y-199.)/rows<27.:return false
	S.Parts.draw(b,key,Rect2(r.position,Vector2.ONE*72.))
	var p:=r.position+Vector2(88.,18.)
	S.fit(b,p,e.name,29,r.size.x-232.,S.TEXT,b.strong)
	S.fit(b,p+Vector2.DOWN*37.,"Era %02d    /    "%(alt.era+1)+b.w.career.ERAS[alt.era],21,r.size.x-106.,S.SECOND)
	b.copy(Vector2(r.end.x,p.y),e.readout,21,S.READY if e.readout=="KNOWN" else S.LACK,b.strong,1.)
	_column(b,cells,base,alt,key,rows,false)
	cells.position.x+=width+between
	_column(b,cells,alt,base,key,rows,true)
	notes.call(b,Rect2(r.position.x,cells.end.y+15.,r.size.x,foot-15.),e.details.guidance)
	return true

static func _column(b,r:Rect2,recipe:Dictionary,other:Dictionary,key:String,count:int,alt:bool)->void:
	b.draw_rect(r,S.DEEP)
	var head:=Rect2(r.position,Vector2(r.size.x,41.))
	b.draw_rect(head,S.SHELL if alt else S.KEY)
	b.copy(head.get_center(),"Alternate" if alt else "Standard",22,S.DEEP if alt else S.SHELL,b.strong,.5)
	var p:=r.position+Vector2(14.,69.)
	S.Prints.draw(b,recipe.maker,Rect2(p-Vector2(0.,25.),Vector2.ONE*50.))
	S.fit(b,p+Vector2(62.,0.),b.w.net.cards[recipe.maker].name,22,r.size.x-91.,S.TEXT,b.strong)
	S.fit(b,p+Vector2.DOWN*41.,"%.1f s per run    /    %.2f kW"%[recipe.seconds,recipe.kw],20,r.size.x-26.,S.SECOND)
	var h:=minf(61.,(r.size.y-199.)/count)
	var at:=Vector2(r.position.x,r.position.y+135.)
	for out in 2:
		if out:at.y=r.end.y-61.-h*maxi(recipe.outputs.size(),other.outputs.size())
		var items:Dictionary=recipe.outputs if out else recipe.inputs
		if not out and items.is_empty():items={"":1}
		for item in items:
			var box:=Rect2(at,Vector2(r.size.x,h))
			var y:=box.get_center().y
			var side:=minf(h-3.,49.)
			S.rule(b,at,box.size.x,S.METAL)
			var ink:=S.READY if out else S.SECOND
			b.copy(Vector2(at.x+9.,y),"OUT" if out else "IN",17,ink,b.SMALL)
			if item!="":S.Parts.draw(b,item,Rect2(at.x+44.,y-side*.5,side,side))
			else:S.Marks.draw(b,"seam",Rect2(at.x+44.,y-side*.5,side,side),S.MUTED)
			var label:String="Seam" if item=="" else "%d × "%items[item]+b.w.item(item)
			S.fit(b,Vector2(at.x+side+53.,y),label,21,box.size.x-side-67.,ink,b.strong)
			at.y+=h
	var rate:float=recipe.outputs[key]*60./recipe.seconds
	var other_rate:float=other.outputs[key]*60./other.seconds
	var energy:float=recipe.kw*recipe.seconds/(3.6*recipe.outputs[key])
	var other_energy:float=other.kw*other.seconds/(3.6*other.outputs[key])
	var result:=Vector2(r.position.x+13.,r.end.y-29.)
	var throughput:=S.SHELL if not alt or is_equal_approx(rate,other_rate) else (S.READY if rate>other_rate else S.LACK)
	var cost:=S.SHELL if not alt or is_equal_approx(energy,other_energy) else (S.READY if energy<other_energy else S.LACK)
	S.rule(b,result-Vector2(0.,29.),r.size.x-26.)
	S.fit(b,result,"%.1f/min"%rate,22,r.size.x*.465,throughput,b.strong)
	S.fit(b,Vector2(r.end.x-13.,result.y),"%.2f Wh each"%energy,21,r.size.x*.455,cost,b.strong,1.)
