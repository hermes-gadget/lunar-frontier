extends RefCounted
## Preserve a single allocation across the entire bill. Opening a branch
## must not re-price it as though the other orders didn't exist.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Methods:=preload("res://scripts/frontier/industry/parts_forecast.gd")
var expanded:={}
var _order:={}

func rows(b,plan:Dictionary,local:Dictionary)->void:
	if _order!=b.context:
		expanded.clear()
		_order=b.context.duplicate(true)
	for node in plan.tree.values():_add(b,node,local,"",0)

func _add(b,node:Dictionary,local:Dictionary,path:String,level:int)->void:
	var w:Node=b.w
	var item:String=node.item
	var slot:=path+"/"+item
	var id:="chain/"+item+slot
	var opened:bool=expanded.has(id)
	var title:String="   ".repeat(mini(3,level))+("↳  " if level else "")+w.item(item)
	var mark:="%d / %d"%[node.used,node.n]
	var label:="Covered in this order"
	var action:="Sources"
	var other:=""
	if node.recipe:
		var r:Dictionary=w.net.recipes[node.recipe]
		var tool:String="Suit" if r.maker=="field" else w.net.cards.get(r.maker,{}).get("name",r.maker.capitalize())
		label="%s    ×%d"%[tool,node.runs]
		action="Collapse" if opened else "Expand"
		other="Craft" if r.maker=="field" else "Methods"
	elif node.required>0:
		label="Need %d more"%node.required
		action="Scan" if item in w.net.book.RAW else "Methods"
	b.row(id,title,label,"",action,other,mark,b.OKAY if not node.required else b.TEXT,{"node":node,"local":local,"level":level})
	if opened:
		for child in node.children:_add(b,child,local,slot,level+1)

func invoke(b,id:String,aux:bool)->void:
	var n:Dictionary=b.current().details.node
	var w:Node=b.w
	if n.children:
		if not aux:
			if expanded.has(id):expanded.erase(id)
			else:expanded[id]=true
			b.rebuild()
		elif w.net.recipes[n.recipe].maker=="field":w.open_recipe(n.recipe,true)
		else:b.child("catalog",{"output":n.item,"unlocked_only":true})
	elif aux or n.required==0:b.child("sources",{"item":n.item,"exclude":0})
	elif n.item in w.net.book.RAW:
		b.close()
		w.pilot.preferred=n.item
		w.scan()
	else:b.child("catalog",{"output":n.item,"unlocked_only":true})

static func draw(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var n:Dictionary=e.details.node
	var local:Dictionary=e.details.local
	var item:String=n.item
	var recipe:Dictionary=w.net.recipes.get(n.recipe,{})
	var maker:String=recipe.get("maker","")
	var title:String="Suit fabricator" if maker=="field" else w.net.cards.get(maker,{}).get("name","Field supply")
	if not n.required:title="Allocated to this order"
	D.heading(b,r,title,w.item(item),e.readout)
	var top:=r.position+Vector2(0.,127.)
	var side:=clampf(r.size.y*.24,113.,174.)
	var image:=Rect2(top,Vector2.ONE*side)
	Art.study(b,image,item)
	var at:=top+Vector2(side+26.,side*.19)
	var width:=r.end.x-at.x
	var status:="Covered" if not n.required else "Make %d"%n.required if recipe else "Find %d"%n.required
	D.fit(b,at,status,38,width,D.INK,D.TITLE)
	var hint:="%d allocated    /    %d needed"%[n.used,n.n]
	D.fit(b,at+Vector2.DOWN*42.,hint,23,width,D.NOTE)
	if recipe:
		var use:="%d runs    /    %.1f s"%[n.runs,n.runs*recipe.seconds]
		if maker!="field" and not local.ready.get(maker,false):use+="    ·    Check station"
		D.fit(b,at+Vector2.DOWN*78.,use,22,width,D.NOTE,b.strong)
	var y:=image.end.y+27.
	D.rule(b,Vector2(r.position.x,y),r.size.x)
	var brief:="Open Sources to locate stock."
	if recipe:
		var parts:=[]
		for child in n.children:parts.append("%d %s"%[child.n,w.item(child.item)])
		brief="Inputs    "+"    +    ".join(parts)
	elif n.required:brief="Scan for "+w.item(item) if item in w.net.book.RAW else "Check unlocked production methods."
	var spacing:=minf(48.,(r.end.y-y-118.)/4.)
	for metric in [["Free on site",local.free],["Committed to jobs",local.committed],["In transit, unallocated",local.arriving],["Funded work in progress",local.pending]]:
		y+=spacing
		D.fit(b,Vector2(r.position.x,y),metric[0],23,r.size.x-106.,D.INK)
		b.copy(Vector2(r.end.x-4.,y),str(metric[1].get(item,0)),25,D.INK,b.strong,1.)
	D.note(b,Rect2(Vector2(r.position.x,y+spacing*.72),Vector2(r.size.x,r.end.y-y-spacing*.72)),brief,22)
