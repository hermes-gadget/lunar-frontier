class_name IslandGenerators
extends RefCounted
## Industrial simulation units are deliberately compressed. Each pair of
## gas pallets yields a fixed budget of electrical work. Debit that work
## in kW·s without ever minting a second pair when a batch is interrupted.
const Catalog := preload("res://scripts/sim/catalog.gd")
const CELL_KW := 6.2
const CELL_KJ := 198.4
const LANDER_KW := 40.
const SEPARATION := 1000.
const TRUNK := 1400.
const GASES := ["hydrogen","oxygen"]


static func pairs(u: Dictionary) -> int:
	var fuel := mini(u.stock.get("hydrogen",0),u.stock.get("oxygen",0))
	var space := int(Catalog.CARDS.cell.capacity)-int(u.stock.get("water",0))
	return clampi(fuel,0,maxi(0,space-int(u.get("work_kj",0.)>0.)))


static func reserve_kj(u: Dictionary) -> float:
	return u.get("work_kj",0.)+pairs(u)*CELL_KJ


static func dispense(u: Dictionary, kw: float, dt: float) -> void:
	u.flow=kw
	u.running=kw>.000001
	if not u.running: return
	var need := kw*dt
	while need>.0000001:
		if u.get("work_kj",0.)<.0000001:
			if pairs(u)==0: break
			for gas in GASES:
				u.stock[gas]-=1
				if u.stock[gas]==0: u.stock.erase(gas)
			u.work_kj=CELL_KJ
		var amount := minf(need,u.work_kj)
		need-=amount
		u.work_kj-=amount
		if u.work_kj<.0000001:
			u.work_kj=0.
			u.stock.water=u.stock.get("water",0)+1
			u.batches+=1
	u.shaft+=dt*kw/CELL_KW


static func thermal_rating(heat: float) -> float:
	# A warm unit still runs. Its governor reduces power until the
	# folding fins can carry the rejected heat at the new operating point.
	return LANDER_KW*lerpf(1.,.42,smoothstep(.67,1.,heat))


static func cooling_capacity(u: Dictionary, light: Vector3) -> float:
	var across := absf(Vector3.RIGHT.rotated(Vector3.UP,u.yaw).dot(light))
	return (28.+10.*float(u.get("loop",false)))-across*6.


static func thermal_step(heat: float, power: float, cooling: float, dt: float) -> float:
	var loss := cooling*clampf(heat*2.5,0.,1.)
	return clampf(heat+(power-loss)*dt/3600.,0.,1.)


static func update_lander(u: Dictionary, kw: float, light: Vector3, dt: float) -> void:
	u.flow=kw
	u.running=kw>.000001
	u.cooling=cooling_capacity(u,light)
	u.heat=thermal_step(u.get("heat",0.),kw,u.cooling,dt)
	if u.running: u.shaft+=dt*.38


static func condition(u: Dictionary) -> String:
	if u.kind=="cell":
		if u.running: return "reacting"
		if u.stock.get("water",0)>=Catalog.CARDS.cell.capacity: return "water_full"
		if reserve_kj(u)<=0.: return "fuel"
		return "standby"
	if u.heat>.675: return "hot"
	return "generating" if u.running else "standby"
