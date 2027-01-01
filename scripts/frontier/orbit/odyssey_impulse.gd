extends "res://scripts/vehicles/plume.gd"
## Four cold-gas outlets behind the pylon feet. These are separate from
## the three combustion chambers so their low-flow state can be inspected
## and replayed without lighting an engine inside the open yard.
const Drive:=preload("res://scripts/frontier/orbit/odyssey_power.gd")


func make(quality:int)->void:
	_bank=Node3D.new()
	_bank.name="ManoeuvringJets"
	add_child(_bank)
	for j in JETS.size():
		var at:=Drive.PAD+Vector3.BACK*Drive.LIP
		if j<2:at.x=-at.x
		if j%2:at.y=-at.y
		_attach(JETS[j],at,Vector3.BACK,Vector3.ONE*Drive.NOZZLE,13.46,.52,Kind.VALVE)
	set_detail(quality)


func fire(clock:float,age:float,window:float)->void:
	var enable:=smoothstep(-.086,.156,age)-smoothstep(window-.4,window+.142,age)
	visible=enable>.003
	if not visible:return
	var flow:=enable*lerpf(.983,.574,smoothstep(.354,1.136,age))
	var phase:=fposmod(clock,TAU)
	for key:String in JETS:_fire(outlets[key],flow,phase)
