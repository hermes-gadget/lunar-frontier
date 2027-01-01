extends RefCounted
## The booking and the workshop invoice live at the Hearth that owns them.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Visit:=preload("res://scripts/frontier/crew/visit.gd")
const T:=preload("res://scripts/frontier/sim/neighbourhood.gd")
const COPPER:=Color("ffc487")

static func rows(b,home:int)->void:
	var d=b.w.districts
	var town=d.town
	var map:Dictionary=town.floorplan(home)
	var count:int=town.count(home)
	var note:="%d of 12 places   ·   %d nearby berths"%[count,map.beds]
	var supply:="Each person needs a sealed supply kit on arrival and every 30 minutes on shift. Connect beds and tables on this pressure circuit. Teams have their own stations."
	Visit.row(b,home)
	b.row("team/rack","Room and board",note,supply,"View rack","Build",str(town.total()+d.roster.size()),b.TEXT)
	var local:bool=d.console(home)
	for i in T.TEAMS.size():
		var team:Array=T.TEAMS[i]
		var g:Dictionary=town.groups.get(i,{})
		if b.w.career.staffing_era(b.w.era())<team[1] and not g:continue
		var issue:String=town.conditions(i,home)
		var detail:String=team[5]+"   ·   "+team[7]
		var data:={"team":i}
		if g.is_empty() and not b.w.unlimited:
			var reserve:float=d.homes.get(home,{}).get("credit",0.)+d.sealed(home)*d.KIT
			var minutes:=floori(reserve/maxi(1,count+3)/60.)
			detail+="   After arrival   ·   %d min of kits for %d people at current stock."%[minutes,count+3]
		var status:=issue
		var action:=""
		var extra:=""
		var tag:=""
		var tone:Color=b.TEXT
		if g.is_empty():
			tag="+3"
			if issue:
				detail="Needs a free "+T.FUNCTIONS[team[3]]+", three berths and three places at the table. "+detail
				action="View rack" if issue.contains("kit") else "Room plans"
				if map.blocked and issue.begins_with("Clear "):
					data.fixture=map.blocked.fixture
					action="Mark obstruction"
					detail="The wing has air, but the crew cannot get through this doorway. Move the marked fitting away from the hatch, then check the invitation again."
			else:
				status="Three places available"
				action="Invite team" if local else "Mark entrance"
				tone=b.OKAY
		elif g.home!=home:
			action="View home"
			data.home=g.home
		else:
			if g.arrival>0.:
				if not issue:status="Inbound   ·   %d s"%ceili(g.arrival)
				action="Cancel seats"
			elif g.ready:
				if not issue:status="On shift   ·   "+team[5]
				tag="LIVE" if not issue else "HOLD"
				tone=b.OKAY if not issue else b.WARN
				if i==5:
					var off:bool=home in town.manual
					action="Auto restart" if off else "Manual restart"
					detail="Restart is "+("manual" if off else "automatic")+" after shelter. A full set of kits and working oxygen are required."
					data.off=off
				elif not issue:action="Find post"
				else:action="View rack"
				extra="Transfer out"
			elif g.paid:
				if not issue:status="Fitting   ·   %d s left"%ceili(T.INSTALL-g.seconds)
				tag="%d%%"%floori(100.*g.seconds/T.INSTALL)
				action="Find post"
			else:
				var cost:Dictionary=town.order(i)
				data.bill=cost
				if not issue:
					status="Supply   ·   "+team[5] if cost.missing.is_empty() else "Short   ·   "+b.w.goods(cost.missing)
					action="Supply project" if cost.missing.is_empty() else "Plan part"
				else:action="View rack"
				extra="Transfer out"
			if not local:
				action="Mark entrance"
				extra=""
			var active:bool=b.context.get("release_team",-1)==i
			if active and local:
				status="Return three seats to dispatch?"
				detail="The team and its service will leave this home. Installed parts stay with the team. Reinviting them starts a fresh project."
				action="Confirm transfer"
				extra="Keep team"
		b.row("team/"+str(i),team[0],status,detail,action,extra,tag,tone,data)

static func invoke(b,home:int,row:Dictionary,aux:bool)->void:
	var w=b.w
	var d=w.districts
	var town=d.town
	var i:int=row.details.get("team",-1)
	var action:String=row.aux if aux else row.verb
	b.context.erase("release_team")
	match action:
		"Work together":b.tip(Visit.assist(w,home,row.details.speaker))
		"View rack":b.change_tab(-b.tab)
		"View home":b.child("district",{"id":row.details.home})
		"Room plans","Build":b.child("build")
		"Cancel seats","Transfer out":b.context.release_team=i
		"Confirm transfer":b.tip(town.release(i))
		"Invite team":b.tip(town.invite(i,home))
		"Plan part":
			var missing:Dictionary=row.details.bill.missing
			if missing:
				var item:String=missing.keys()[0]
				b.child("plan",{"item":item,"n":missing[item]})
		"Mark obstruction":
			var fixture:int=row.details.fixture
			if fixture in w.works.sites:
				w.pilot.pin=w.works.site_pin(fixture)
				b.close()
			else:b.tip("Layout changed")
		"Find post":
			if i in town.groups:
				var station:int=town.groups[i].work
				if station in w.works.sites:
					w.pilot.pin=w.works.site_pin(station)
					b.close()
				else:b.tip("Reconnect this team’s station")
		"Supply project":b.tip(town.install(i,row.details.bill))
		"Manual restart","Auto restart":
			if not d.console(home) or i not in town.groups or town.groups[i].home!=home:return
			if row.details.off:town.manual.erase(home)
			else:town.manual[home]=true

static func draw(b,area:Rect2,home:int,e:Dictionary)->void:
	var town=b.w.districts.town
	var map:Dictionary=town.floorplan(home)
	var i:int=e.details.get("team",-1)
	var crew:int=town.count(home)
	var band:=Rect2(area.position,Vector2(area.size.x,clampf(area.size.y*.44,154.,222.)))
	b.draw_rect(band,D.DARK)
	var inlay:=band.grow(-24.)
	var gap:=inlay.size.x/3.
	var labels:=["SLEEP","DINE","SUPPLY"]
	var counts:=[map.beds,map.seats,b.w.districts.sealed(home)]
	for j in 3:
		var pos:=inlay.position+Vector2.RIGHT*j*gap
		D.fit(b,pos+Vector2.DOWN*16.,labels[j],18,gap-8.,D.SILVER,b.strong)
		var need:int=crew+int(i>=0 and i not in town.groups)*T.GROUP
		if j==2:need=b.w.districts.outstanding(home)+int(i>=0 and i not in town.groups)*T.GROUP
		var supported:bool=counts[j]>=need or (j==2 and b.w.unlimited)
		var amount:="%d / %d"%[counts[j],need] if j!=2 or not b.w.unlimited else "Free"
		D.fit(b,pos+Vector2.DOWN*54.,amount,31,gap-13.,D.MINT if supported else COPPER,D.TITLE)
	var names:String=",   ".join(T.TEAMS[i][4]) if i>=0 else "Surface roster   ·   %d / 36"%(town.total()+b.w.districts.roster.size())
	D.fit(b,inlay.position+Vector2.DOWN*(inlay.size.y-3.),names,23,inlay.size.x,D.LIGHT,b.strong)
	var body:=area.grow_individual(0.,-band.size.y-20.,0.,0.)
	D.fit(b,body.position+Vector2.DOWN*19.,e.note,26,body.size.x,D.INK,b.strong)
	var copy:String=e.description
	if e.id=="team/talk":
		D.note(b,body.grow_individual(0,-44.,0,0),copy,25,D.INK)
		return
	if e.details.has("bill"):
		copy+="  Bill   ·   "+b.w.goods(T.TEAMS[i][6])
	elif i>=0 and not i in town.groups:copy+="  Post   ·   "+T.FUNCTIONS[T.TEAMS[i][3]]
	if i<0 or body.size.y<295.:
		D.note(b,body.grow_individual(0,-44.,0,0),copy,22)
		return
	var lower:=body.end.y-165.
	D.note(b,Rect2(body.position+Vector2.DOWN*40.,Vector2(body.size.x,lower-body.position.y-46.)),copy,22)
	D.rule(b,Vector2(body.position.x,lower),body.size.x,D.SILVER,1.)
	var team:Array=T.TEAMS[i]
	var group:Dictionary=town.groups.get(i,{})
	var deployed:bool=group.get("home",0)==home and group.arrival<=0.
	var heading:="ON THE WATCH" if deployed else "PROPOSED WATCH"
	D.fit(b,Vector2(body.position.x,lower+29.),heading,18,body.size.x,D.NOTE,b.strong)
	for n in 3:
		var id:=3+i*3+n
		var at:=Vector2(body.position.x,lower+68.+n*38.)
		var slot:Dictionary=Visit.person(b.w,id)
		var note:String=[T.FUNCTIONS[team[3]].capitalize(),"Inspection","Relief"][n]
		if deployed and slot:
			var duty:String=slot.get("action","idle")
			var task:String={"walk":"Walking","idle":"Standing by","operate":"Working","inspect":"Checking","sit":"At table","rest":"Resting"}.get(duty,duty.capitalize())
			note=task+"    /    "+b.w.works.site_name(slot.room) if slot.room in b.w.works.sites else task
		elif group and group.home!=home:note=b.w.districts.name(group.home)
		elif group and group.arrival>0.:note="Inbound"
		D.fit(b,at,team[4][n],23,body.size.x*.26,D.INK,b.strong)
		D.fit(b,at+Vector2.RIGHT*body.size.x*.27,note,22,body.size.x*.73,D.NOTE)
