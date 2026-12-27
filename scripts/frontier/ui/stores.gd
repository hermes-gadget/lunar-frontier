extends RefCounted
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Gauge:=preload("res://scripts/vehicles/load_gauge.gd")

func _stock(b,source:int,destination:int)->void:
	var w:Node=b.w
	var stock:Dictionary=w.ops.stock(source)
	var keys:=stock.keys()
	keys.sort_custom(func(a,c):return w.item(a)<w.item(c))
	for key in keys:
		var data:Dictionary=w.net.items[key]
		var desc:="Each unit weighs %.2f kg.   /   %.2f kg total."%[data.kg,data.kg*stock[key]]
		var action:="Move" if destination else "Drop"
		if data.fluid:
			desc+="\n\nUse a pipe or pack the material into a sealed drum at a chemical works."
			action=""
		elif w.ops.is_rare(key):
			desc+="\n\nRecovered equipment. Keep it in your pack until you reach a lab or machine."
			action=""
		elif destination:desc+="\n\nMove the selected quantity to "+("the field pack" if destination==1 else "local storage")+". Only available space is used."
		else:desc+="\n\nLeave the selected quantity in a cargo case at your feet."
		var amount:int=mini(b.quantity(),stock[key])
		b.row("stack/"+key,w.item(key),"%.2f kg   /   %s"%[stock[key]*data.kg,data.group],desc,action+"  ×%d"%amount if action!="" else "Plan parts","Plan parts" if action!="" else "","× %d"%stock[key])

func populate(b)->void:
	var w:Node=b.w
	var kg:float=w.pilot.load_kg()
	var summary:="%.1f / %.0f kg"%[kg,w.pilot.load_limit]
	if w.pilot.reserved_kg>.001:summary+="   ·   %.1f kg in tool"%w.pilot.reserved_kg
	match b.page:
		"vehicle":
			b.heading("Kestrel S6","Vehicle    /    %d%% charge"%roundi(w.freight.energy*100.),[],false)
			b.row("board","Driver seat","Six-wheel drive","Brake to a stop before stepping out. Change view switches between the cabin and chase camera.","Board" if not w.freight.driving else "Leave")
			if not w.freight.driving:
				b.row("cargo","Cargo deck","%s / %.0f kg"%[Gauge.kg_text(w.pilot.mass(w.freight.cargo)),w.freight.capacity()],"Transfer goods to or from the parked rover. Within 22 m it can also supply construction.","Transfer")
				b.row("charge","Traction pack","%.2f / 18 kWh"%(w.freight.energy*w.freight.PACK_KWH),"One emergency cell restores 0.94 kWh. The pack needs room for the whole cell.","Use cell")
				var state:="%.2f kW in"%w.net.grid.shore_kw if w.freight.charging else "Standby"
				b.row("dock","Shore power",state+"  ·  "+("Use reserve" if w.freight.use_reserve else "Surplus only"),"Park within 12 m of a bank. Surplus mode protects backup power. Use reserve also draws stored energy after grid loads are served.","Switch mode")
				b.row("upgrade","Cargo suspension","1,600 kg capacity","Strengthen the suspension with a rim upgrade kit. Heavier loads increase energy use.","Install" if not w.freight.upgrade else "")
				var raised:bool=w.freight.rover.jacked and w.freight.rover.basis.y.y>=.64
				if raised:
					var rock:Dictionary=w.ops.keel_rock()
					if not rock.is_empty():
						var confirm:bool=b.context.get("keel")==rock.id
						b.row("keel","Split trapped boulder","Jacks at full travel    /    %.1f m rock"%rock.width,
							"Guide the suit cutter through the jack port to the rock under the chassis. Clear its full width before driving.\n\nCutter    %d%% cost    /    %d%% available"%[rock.cost,roundi(w.pilot.charge*100.)],
							"Confirm cut" if confirm else "Connect cutter","","BLOCKED",b.WARN)
					else:
						b.row("jacks","Recovery jacks","Raised","Drive straight clear. The suspension lowers after %d m."%ceili(w.freight.rover.jack_remaining),"")
				else:
					b.row("jacks","Deploy jacks","Field recovery · %.2f kWh"%w.freight.JACK_KWH,"Right an overturned rover or lift a grounded chassis. Board and crawl straight clear.","Deploy")
			var recorded:bool=w.freight.has_recording()
			var label:String=w.freight.trace.measure()+"   ·   %d samples"%w.freight.trail.size()
			var note:="Record a drive between powered Tern exchanges. Start and stop within 40 m. Either direction works.\n\nBring a Tern drive kit to the cargo origin. Commission there in Freight."
			var replace:bool=recorded and b.context.get("replace_trail",false)
			if replace:note="Replace this recording? Existing services keep their routes.\n\n"+note
			b.row("record","Route recorder",label,note,"Stop" if w.freight.recording else "Replace" if replace else "Record","Plan drive kit" if w.era()>=3 else "")
			if recorded:
				var a:Dictionary=w.freight.trail_pin(true)
				var z:Dictionary=w.freight.trail_pin(false)
				var back:bool=w.freight.rover.position.distance_to(z.pos)<=w.freight.rover.position.distance_to(a.pos)
				var selected:int=w.pilot.pin.get("trace",0)
				if selected:back=selected<0
				var forward:="To "+str(z.name)
				var reverse:="To "+str(a.name)
				var desc:="Follow the bends of your last drive. You steer and brake. Change direction here or select either end on the Freight map.\n\nStart    /    %s\nEnd      /    %s"%[a.name,z.name]
				b.row("follow","Follow recording",w.freight.trace.measure(),desc,"Clear route" if selected else reverse if back else forward,forward if back else reverse)
		"transfer":
			var id:int=b.subject()
			var name:String=w.works.cards[w.works.sites[id].kind].name if id in w.works.sites else "Cargo case"
			b.heading(name,"Cargo    /    "+summary,["Take","Store"] if not w.caches.has(id) else ["Take"])
			if b.tab==1 and id in w.net.machines and not w.net.machines[id].jobs.is_empty():
				var due:Dictionary=w.net.queue_missing(id)
				var need:int=w.net.total(due)
				var note:String="Inputs for all orders\n"+(w.goods(due) if need else "Queue supplied")+"\n\nUse matching cargo from your pack. This leaves room for goods on the way. Supply fluids by pipe."
				b.row("supply","Store queued inputs","%d still required"%need if need else "All inputs covered",note,"Load from pack" if need else "")
			_stock(b,id if b.tab==0 else 1,1 if b.tab==0 else id)
		"inventory","equipment":
			b.heading("Field inventory","Pilot 01    /    "+summary,["Pack","Equipment","Nearby"])
			if b.tab==0:
				_stock(b,1,0)
			elif b.tab==1:
				b.row("cell","Emergency cell","%d carried"%w.pilot.cargo.get("cell",0),"Refill your lamp and cutter battery. Your suit also recharges inside a breathable habitat.","Fit cell")
				b.row("gas","Gas cartridge","%d carried"%w.pilot.cargo.get("cartridge",0),"Restore the EVA oxygen reserve. Keep one cartridge for your first Hearth.","Use cartridge")
				b.row("thrust","Flight pack","%.0f / 180 s"%w.pilot.propellant,"Unlock orbital engineering at a lab. Carry under 90 kg and fill your pack at a hydrogen reservoir. Climb with Jump, descend with Precision.","Toggle flight","Refuel")
				b.row("craft","Portable fabricator","Hand tooling","Make basic parts from rock samples.","Fabricate")
				w.return_walk.update(w,true)
				b.row("walk","Return on foot",w.return_walk.summary(),w.return_walk.detail(w),"Mark entrance" if w.return_walk.safe else "Mark landmark")
			else:
				for p in w.works.sites.values():
					var d:float=w.actor.position.distance_to(p.pos)
					if d>10.:continue
					if p.kind=="kestrel" or (p.id in w.net.machines and w.net.machines[p.id].capacity>0):
						b.row("near/"+str(p.id),w.works.cards[p.kind].name,"%.1f m"%d,w.goods(w.ops.stock(p.id)),"Transfer")
				for cache in w.caches.values():
					if w.actor.position.distance_to(cache.pos)<9.:b.row("near/"+str(cache.id),"Field case","Local cache",w.goods(cache.stock),"Open")
				b.row("locator","Stock finder","Search other sites","Find stores beyond arm’s reach. Mark a location or open a nearby hold.","Locate cargo")
		"craft":
			b.heading("Fabricator","Portable tools    /    "+summary,["Basic parts","Emergency","Current batch"])
			if b.tab==2:
				if w.ops.forge.is_empty():b.row("idle","Ready","No batch running","Choose a field process to begin crafting.","")
				else:
					var f:Dictionary=w.ops.forge
					var recipe:Dictionary=w.net.recipes[f.key]
					b.row("cancel",recipe.name,"%d remaining"%f.remaining,"Unused inputs\n"+w.goods(f.escrow),"Cancel batch")
				return
			for r in w.net.recipes.values():
				if r.maker!="field":continue
				if (b.tab==1)!=(r.id in ["field_cell","field_liner","field_cartridge","field_regulator"]):continue
				var cost:={}
				Supply.add(cost,r.inputs,b.quantity())
				var missing:=Supply.shortfall(cost,w.pilot.cargo)
				var part:String=r.outputs.keys()[0]
				var active:Dictionary=w.ops.forge
				var in_progress:bool=active.get("key")==r.id
				var count:int=active.get("total",active.remaining) if in_progress else b.quantity()
				var quantity:int=count*r.outputs[part]
				var seconds:float=r.seconds*count*(.5 if w.career.has("processing") else 1.)
				var note:="Makes %d    ·    %d run%s"%[quantity,count,"" if count==1 else "s"]
				var desc:=""
				var tag:="%.0f s"%seconds
				if in_progress:
					note="In production    ·    "+note
					desc="Reserved in the tool\n"+w.goods(active.escrow)+"\n\nYour pack keeps room for the finished parts."
					tag="MAKING"
				else:
					desc="Ingredients    /    carried and required"
					for ingredient in cost:
						var have:int=w.pilot.cargo.get(ingredient,0)
						desc+="\n%s     %d / %d"%[w.item(ingredient),have,cost[ingredient]]
						if ingredient in missing:desc+="   ·   %d short"%missing[ingredient]
				var needed:int=w.works.cards.hearth.cost.get(part,0)
				if needed and not w.works.count("hearth"):
					desc+="\n\nFirst Hearth    /    %d of %d carried"%[w.pilot.cargo.get(part,0),needed]
				var colour:Color=b.OKAY if in_progress or missing.is_empty() else b.WARN
				b.row(r.id,r.name,note,desc,"Fabricate" if active.is_empty() else "Current batch","Scan input" if not in_progress else "",tag,colour)

func invoke(b,k:String,aux:bool)->void:
	var w:Node=b.w
	if k!="record" or aux:b.context.erase("replace_trail")
	if k!="keel" or aux:b.context.erase("keel")
	if b.page=="craft":
		if k=="cancel":
			w.ops.cancel_craft()
			b.tip("Unused inputs returned")
		elif aux:
			var recipe:Dictionary=w.net.recipes[k]
			var parts:={}
			Supply.add(parts,recipe.inputs,b.quantity())
			var missing:=Supply.shortfall(parts,w.pilot.cargo)
			var key:String=recipe.inputs.keys()[0] if missing.is_empty() else missing.keys()[0]
			if key not in ["ore","basalt","silica"]:b.tip("Make "+w.item(key)+" in Basic parts")
			else:
				w.pilot.preferred=key
				b.close()
				w.wheel.seam=false
				w.scan()
		elif not w.ops.forge.is_empty():b.change_tab(2-b.tab)
		else:b.tip(w.ops.craft(k,b.quantity()))
		return
	if k.begins_with("near/"):
		b.child("transfer",{"id":int(k.substr(5))})
		return
	if k=="locator":
		b.child("locator")
		return
	if k.begins_with("stack/"):
		var item:=k.substr(6)
		if aux or b.current().verb=="Plan parts":b.child("plan",{"item":item})
		elif b.page=="inventory":b.tip(w.ops.drop(item,b.quantity()))
		else:
			b.tip(w.ops.transfer(b.subject() if b.tab==0 else 1,1 if b.tab==0 else b.subject(),item,b.quantity()))
			if b.subject() not in w.caches and b.subject() not in w.works.sites:b.back()
		return
	match k:
		"supply":b.tip(w.ops.load_queue(b.subject()))
		"board":
			b.close()
			if w.freight.driving:w.freight.leave()
			else:w.freight.board(w.freight.vehicle)
		"cargo":b.child("transfer",{"id":w.freight.vehicle})
		"record":
			if aux and w.era()>=3:b.child("plan",{"item":"hauler","n":1})
			elif w.freight.has_recording() and not b.context.get("replace_trail",false):
				b.context.replace_trail=true
				b.tip("Select Replace to erase the recorded drive")
			else:
				w.freight.record()
				b.close()
		"follow":
			if not w.freight.has_recording():return
			var pin:Dictionary=w.pilot.pin
			if pin.has("trace") and not aux:
				w.pilot.pin={}
				b.tip("Route cleared")
				return
			var path:Array=w.freight.trail
			var point:Vector3=w.freight.rover.position
			var back:bool=point.distance_to(path.back())<=point.distance_to(path.front())
			if pin.has("trace"):back=pin.trace<0
			w.pilot.pin=w.freight.trail_pin(back!=aux)
			b.tip("Following   /   "+w.pilot.pin.name)
		"charge":b.tip(w.freight.fit_cell())
		"dock":w.freight.use_reserve=not w.freight.use_reserve
		"upgrade":
			if w.works.spend(w.actor.position,{"traction":1}):w.freight.upgrade=true
			else:b.tip("Need a rim upgrade")
		"keel":
			var rock:Dictionary=w.ops.keel_rock()
			if rock.is_empty():b.tip("No boulder supporting the jacks")
			elif b.context.get("keel")!=rock.id:
				b.context.keel=rock.id
				b.tip("Confirm to split the rock under Kestrel")
			else:
				var result:String=w.ops.cut_keel(rock.id)
				b.context.erase("keel")
				if result.begins_with("Boulder split"):b.finish(result)
				else:b.tip(result)
		"jacks":
			var reason:String=w.freight.recover()
			if reason!="":b.tip(reason)
			elif w.freight.rover.jacked:b.finish("Jacks deployed · board and drive straight clear")
			else:b.finish("Kestrel upright")
		"craft":b.child("craft")
		"walk":
			w.return_walk.mark(w)
			b.close()
		"cell":
			if w.pilot.charge>.999:b.tip("Cell at capacity")
			elif w.pilot.take("cell",1):w.pilot.charge=1.
			else:b.tip("Need an emergency cell")
		"gas":
			if w.pilot.reserve>2300.:b.tip("Suit already full")
			elif w.pilot.take("cartridge",1):w.pilot.reserve=2400.
			else:b.tip("Need a gas cartridge")
		"thrust":
			if aux:b.tip(w.ops.fuel())
			else:
				b.close()
				w.tool_command("jet")
