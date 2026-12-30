extends RefCounted
## Show the selected process within one shared local inventory. These
## numbers are advisory. The player still queues work at each machine.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

static func find_item(row:Dictionary)->String:
	if row.reason in ["stock","pipe"]:return row.item
	if row.transfer:return row.transfer.keys()[0]
	return ""

static func summary(w:Node,row:Dictionary)->String:
	var lines:=PackedStringArray()
	if row.runs:
		if row.transfer:lines.append("Bring %s to machine %03d"%[w.goods(row.transfer),row.site])
		elif row.inputs:lines.append("Inputs already at machine %03d."%row.site)
	match row.reason:
		"stock":
			var note:="%d × %s available   ·   %d more for run %d"%[row.available,w.item(row.item),row.missing,row.runs+1]
			if row.shared:note+=" Another step uses the same stock."
			lines.append(note)
		"pipe":lines.append("Check piped supply of "+w.item(row.item)+". Fluid orders are estimated separately at the machine.")
		"no_maker":
			var next:Dictionary=row.get("nearest",{})
			if next:
				# A machine can round to 22 m on the visor while still outside the workshop.
				var distance:=Sounding.distance(next.metres)
				if roundi(next.metres)<=Supply.RADIUS:
					lines.append("Nearest machine %03d   ·   Step closer to get within %s."%[next.id,Sounding.distance(Supply.RADIUS)])
				else:lines.append("Nearest machine %03d   ·   %s away. Plan within %s."%[next.id,distance,Sounding.distance(Supply.RADIUS)])
			else:lines.append("No matching machine within %s."%Sounding.distance(Supply.RADIUS))
		"held":lines.append("Check power, commissioning and any hold on this machine.")
		"busy":lines.append("Matching machines have work in progress or an active programme.")
		"slot":lines.append("Another step needs the same machine. Run the steps in sequence.")
		"capacity":lines.append("Free buffer space for inputs, deliveries and finished parts.")
		"locked":lines.append("This method still needs an unlock.")
		"limit":lines.append("Split this order into batches of up to 9,999 runs.")
	return "\n".join(lines)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var data:Dictionary=e.details
	var row:Dictionary=data.staging
	var tint:=D.GREEN if row.runs==row.planned else D.RED
	D.heading(b,r,e.note,e.name,"Local stock",tint)
	var side:=minf(229.,r.size.y*.295)
	var box:=Rect2(r.position+Vector2.DOWN*136.,Vector2.ONE*side)
	D.Prints.draw(b,row.maker,box)
	var text:=box.position+Vector2.RIGHT*(side+28.)
	var width:=r.end.x-text.x
	var count:="%d of %d runs"%[row.runs,row.planned] if row.planned>1 else ("1 run covered" if row.runs else "Check supply")
	D.fit(b,text+Vector2.DOWN*side*.22,count,51,width,tint,D.TITLE)
	var overview:="Whole plan   ·   %d of %d machine runs"%[data.staged,data.scheduled]
	D.fit(b,text+Vector2.DOWN*side*.55,overview,25,width,D.INK,b.strong)
	D.fit(b,text+Vector2.DOWN*side*.8,"Estimate only   ·   Confirm at each machine",22,width,D.NOTE,b.strong)
	var top:=box.end.y+16.
	D.rule(b,Vector2(r.position.x,top),r.size.x)
	var notes:=Rect2(r.position.x,top+19.,r.size.x,r.end.y-top-19.)
	D.note(b,notes,e.description,23,D.INK)
