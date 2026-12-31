extends RefCounted
## Local hysteresis controller. It can watch its own output or a single
## directly connected buffer. Queued finite orders always take precedence.
const LIMIT:=8


static func product(net,row:Dictionary)->String:
	return net.recipes[row.recipe].outputs.keys()[0]


static func sensors(net,m:Dictionary,key:String)->Array[int]:
	var result:Array[int]=[m.id]
	var fluid:bool=net.items[key].fluid
	for line:Dictionary in net._senders.get(m.id,[]):
		if (line.kind=="pipe")!=fluid or line.b in result:continue
		if line.filter!="" and line.filter!=key:continue
		if line.kind=="pipe" and (line.head<0. or line.medium not in ["",key]):continue
		var relay:Dictionary=net.machines[line.b]
		if (relay.kind in ["depot","tank"] or net.Holds.owns(relay)) and net.accepts(relay,key):result.append(line.b)
	return result


static func read(net,m:Dictionary,row:Dictionary,readings:Dictionary={})->Dictionary:
	var item:=product(net,row)
	var count:int=m.stock.get(item,0)
	var sensor:int=row.sensor
	if sensor==m.id:return {"count":count,"ready":true,"pending":0,"reason":""}
	if sensor not in sensors(net,m,item):return {"count":count,"ready":false,"pending":0,"reason":"Reconnect stock sensor"}
	var dest:Dictionary=net.machines[sensor]
	if not dest.enabled or net.held.has(sensor):return {"count":count,"ready":false,"pending":0,"reason":"Stock sensor isolated"}
	# Read the last completed grid tick. On reconnection the bay has
	# to regain power before dispatch can assign its cargo again.
	if dest.has("served_last") and not dest.powered:return {"count":count,"ready":false,"pending":0,"reason":"Stock sensor offline"}
	var linked:=false
	for line:Dictionary in net._senders.get(m.id,[]):
		if line.b!=sensor or not line.enabled or line.filter not in ["",item]:continue
		if line.kind=="pipe" and (line.head<0. or line.medium not in ["",item] or line.get("water_share",100)==0):continue
		linked=true
		break
	if not linked:return {"count":count,"ready":false,"pending":0,"reason":"Stock route closed"}
	# Count each physical unit once, including reservations already moving
	# to the buffer, before authorising another batch.
	var pending:int=net.incoming(sensor).get(item,0)
	if not readings.has("freight"):readings.freight=net.freight_bookings()
	pending+=int(readings.freight.get(sensor,{}).get(item,0))
	count+=pending+int(dest.stock.get(item,0))
	return {"count":count,"ready":true,"pending":pending,"reason":""}


static func _valid_row(row:Dictionary)->bool:
	if not row.get("recipe") is String or not row.get("sensor") is int or row.sensor<=0:return false
	if not row.get("low") is int or not row.get("high") is int:return false
	return row.low>=0 and row.low<row.high and row.high<=9999 and row.get("calling",false) is bool


static func valid(m:Dictionary,recipes:Dictionary)->bool:
	if m.has("stock_hold") and (not m.has("program") or not m.stock_hold is String):return false
	if not m.has("program"):return true
	if not m.program is Array or m.program.is_empty() or m.program.size()>LIMIT:return false
	var seen:={}
	for row in m.program:
		if not row is Dictionary or not _valid_row(row) or not row.has("calling"):return false
		if row.recipe in seen or row.recipe not in recipes or recipes[row.recipe].maker!=m.kind:return false
		if m.kind in ["digger","bore"] and not recipes[row.recipe].outputs.has(m.ore):return false
		seen[row.recipe]=true
	return true


static func disable(m:Dictionary)->void:
	m.erase("program")
	m.erase("stock_hold")


static func install(net,m:Dictionary,rows:Array,era:int,sandbox:bool)->String:
	if rows.size()>LIMIT:return "Up to eight local rules"
	var allowed:Array=net.options(m.id,era,sandbox)
	var changed:=[]
	var seen:={}
	for row in rows:
		if not row is Dictionary or not _valid_row(row):return "Choose a low mark below the high mark"
		if row.recipe not in allowed:return "Unavailable process"
		if row.recipe in seen:return "Each recipe can appear once"
		var item:=product(net,row)
		if row.sensor not in sensors(net,m,item):return "Connect a compatible storage unit"
		var dest:Dictionary=net.machines[row.sensor]
		if row.high>mini(dest.capacity,dest.limits.get(item,dest.capacity)):return "High mark exceeds storage limit"
		seen[row.recipe]=true
		changed.append({"recipe":row.recipe,"low":row.low,"high":row.high,
			"sensor":row.sensor,"calling":row.get("calling",false)})
	disable(m)
	if not changed.is_empty():m.program=changed
	net.revision+=1
	return ""


static func _fed(m:Dictionary,rule:Dictionary)->bool:
	for key:String in rule.inputs:
		if m.stock.get(key,0)<rule.inputs[key]:return false
	return true


static func choose(net,m:Dictionary,readings:Dictionary={})->void:
	m.erase("stock_hold")
	if m.progress>0. or not m.batch.is_empty() or not m.jobs.is_empty():return
	m.limited=false
	var selected:=""
	var reason:="Stock within limits"
	for row:Dictionary in m.program:
		var reading:=read(net,m,row,readings)
		if not reading.ready:
			reason=reading.reason
			row.calling=false
			continue
		if reading.count<=row.low:row.calling=true
		elif reading.count>=row.high:row.calling=false
		if not row.calling:continue
		if selected=="":selected=row.recipe
		# A hungry priority lane should not starve a lower lane with
		# ingredients in hand. Switch only at the next paid boundary.
		if _fed(m,net.recipes[row.recipe]):
			selected=row.recipe
			break
	if selected=="":
		m.stock_hold=reason
		return
	if selected!=m.recipe:
		m.recipe=selected
		m.status="Ready"
		net.revision+=1
