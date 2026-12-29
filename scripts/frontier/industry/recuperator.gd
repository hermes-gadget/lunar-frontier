extends "res://scripts/frontier/industry/enclosure_kit.gd"
## Counterflow distillation skid. Exposed copper plate pack, tie rods, a
## jacketed flash vessel and two separate, correctly oriented wet ports.
const INLET:=Vector3(-1.9,1.62,.864)
const OUTLET:=Vector3(1.9,1.62,.864)
var _available:Node3D
var _running:Node3D

func build(parts:Kit,preview:=false)->void:
	name="HeatExchanger"
	_kit=parts
	if not preview:
		var body:=Solid.fixed(self,"Footing")
		Solid.box(body,Vector3(0,.255,0),Vector3(3.48,.57,3.12))
		Solid.box(body,Vector3(-.48,1.58,-.23),Vector3(2.53,2.27,2.5))
		Solid.column(body,Vector3(1.08,1.41,.114),.614,2.45)
	_skid()
	_counterflow()
	_flash_tank()
	_plumbing()
	_panel()
	_kit.flush(self,not preview)
	_available=Node3D.new()
	_running=Node3D.new()
	_available.name="WarmFeed"
	_running.name="Distilling"
	for i in 6:
		var at:=Vector3(-1.043+.063*i,1.119,-1.581)
		_kit.put("box","amber",at,Vector3(.042,.098,.02))
	_kit.flush(_available)
	_cap(Vector3(.219,1.078,-1.592),.085,.029,"glow")
	_kit.flush(_running)
	for lamp in [_available,_running]:
		lamp.visible=false
		add_child(lamp)

func sample(heat_kj:float,running:bool)->void:
	_available.visible=heat_kj>0.
	_running.visible=running

func _skid()->void:
	for x:float in [-1.439,1.439]:
		for z:float in [-1.292,1.292]:
			var p:=Vector3(x,0,z)
			_tube(p+Vector3.UP*.043,.442,.107,"alloy")
			_tube(p+Vector3.UP*.161,.174,.193,"dark")
			_tube(p+Vector3.UP*.15,.235,.054,"amber")
		_kit.put("box","alloy",Vector3(x,.26,0),Vector3(.241,.216,3.082))
	_kit.put("box","rubber",Vector3.UP*.38,Vector3(3.587,.19,3.226))
	_kit.put("box","shell",Vector3.UP*.39,Vector3(3.612,.134,3.249))
	_kit.put("box","dark",Vector3.UP*.497,Vector3(3.537,.083,3.123))
	for signum:float in [-1.,1.]:
		for j in 13:
			var x:=.25*j-1.5
			_kit.put("box","alloy",Vector3(x,.54,1.478*signum),Vector3(.2,.027,.11))
		for x:float in [-1.12,1.12]:
			var p:=Vector3(x,.384,1.635*signum)
			_kit.put("box","rubber",p,Vector3(.432,.089,.04))
			for j in 3:
				_kit.put("box","amber",p+Vector3((j-1)*.123,0,.022*signum),Vector3(.073,.058,.015),Basis(Vector3.BACK,.343))

func _counterflow()->void:
	# A laminated stack between heavy end plates. Narrow separator ribs
	# and tie rods are visible all the way around the machine.
	const centre:=Vector3(-.478,1.633,-.301)
	_kit.put("box","dark",centre,Vector3(2.01,1.72,1.465))
	for i in 22:
		var p:=centre+Vector3.RIGHT*(i-10.5)*.089
		_kit.put("box","copper" if i%2==0 else "alloy",p,Vector3(.057,1.911,1.632))
		_kit.put("box","dark",p+Vector3.UP*.907,Vector3(.069,.021,1.534))
		for s:float in [-1.,1.]:
			_kit.put("box","amber" if i%2==0 else "cold",p+Vector3.BACK*.816*s,Vector3(.046,1.606,.026))
	for s:float in [-1.,1.]:
		var plate:=centre+Vector3.RIGHT*s*1.071
		_kit.put("box","shell",plate,Vector3(.201,2.109,1.953))
		_kit.put("box","cold",plate+Vector3.RIGHT*.101*s,Vector3(.036,1.628,1.436))
		_kit.put("box","alloy",plate+Vector3.UP*1.044,Vector3(.231,.086,1.754))
		for dy:float in [-.775,.775]:
			for dz:float in [-.684,.684]:
				var stub:=plate+Vector3(.132*s,dy,dz)
				_kit.rod(stub,stub+Vector3.RIGHT*.074*s,.144,"alloy")
		for y:float in [.84,1.67,2.431]:
			var start:=Vector3(-1.727,y,centre.z+s*.906)
			_kit.rod(start,start+Vector3.RIGHT*2.51,.069,"alloy")
			for delta:float in [0.,2.448]:
				var nut:=start+Vector3.RIGHT*delta
				_kit.rod(nut,nut+Vector3.RIGHT*.066,.12,"dark")

func _flash_tank()->void:
	var axis:=Vector3(1.141,0,.104)
	_tube(axis+Vector3.UP*1.52,1.041,1.842,"alloy")
	for y:float in [.712,2.39]:
		_kit.put("dome","shell",axis+Vector3.UP*y,Vector3(1.036,.61,1.036))
	for i in 3:
		var p:=axis+Vector3.UP*(1.018+i*.491)
		_tube(p,1.075,.437,"shell")
		_tube(p+Vector3.UP*.281,1.13,.059,"copper")
	for y:float in [.739,2.391]:
		_tube(axis+Vector3.UP*y,1.158,.103,"dark")
		for i in 14:
			var p:=axis+Vector3.UP*(y+.061)+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/14.)*.537
			_tube(p,.042,.051,"alloy")
	_kit.put("box","rubber",axis+Vector3(0,1.551,-.553),Vector3(.208,1.427,.082))
	for j in 11:
		var p:=axis+Vector3(0,1.014+j*.111,-.604)
		_kit.put("box","water" if j<7 else "alloy",p,Vector3(.121,.066,.014))
	_tube(axis+Vector3.UP*2.737,.303,.184,"dark")
	_tube(axis+Vector3.UP*2.843,.412,.079,"amber")
	_tube(axis+Vector3.UP*2.906,.27,.059,"alloy")

func _plumbing()->void:
	for side:float in [-1.,1.]:
		var p:=INLET if side<0. else OUTLET
		var axis:=Vector3.RIGHT*side
		var trim:="amber" if side<0. else "water"
		_kit.rod(p,p-axis*.842,.246,"alloy")
		for j in 4:
			var q:=p-axis*(.006+.092*j)
			_kit.rod(q,q-axis*.062,.377 if j%2==0 else .314,trim if j!=1 else "rubber")
	_line([Vector3(-1.269,1.604,.864),Vector3(-1.269,1.604,1.261),Vector3(-1.269,2.398,1.261),Vector3(-1.269,2.398,.306)],.164,"copper")
	_line([Vector3(1.14,1.62,.864),Vector3(1.14,1.62,1.269),Vector3(1.14,2.43,1.269),Vector3(1.14,2.43,.412)],.174,"water")
	for i in 4:
		var x:=-.988+i*.337
		_line([Vector3(x,1.86,.457),Vector3(x,1.86,1.358),Vector3(x,.879,1.358),Vector3(x,.879,.418)],.15,"alloy")
	for j in 5:
		var y:=.78+j*.195
		_line([Vector3(.69,y,-.14),Vector3(.785,y,-1.107),Vector3(1.337,y,-1.107),Vector3(1.337,y,-.21)],.109,"copper")
	_line([Vector3(-1.527,2.185,-.67),Vector3(-1.527,2.185,-1.439),Vector3(-1.251,2.185,-1.439),Vector3(-1.251,.528,-1.439)],.101,"copper")
	_cap(Vector3(-1.266,1.885,-1.498),.182,.152,"alloy")
	_cap(Vector3(-1.266,1.885,-1.61),.25,.075,"amber")
	_cap(Vector3(-1.266,1.885,-1.658),.137,.041,"dark")

func _panel()->void:
	_case(Vector3(-.448,1.23,-1.342),Vector3(1.564,.832,.361),.103,"shell")
	_case(Vector3(-.584,1.153,-1.528),Vector3(1.07,.383,.059),.054,"dark")
	_case(Vector3(.219,1.219,-1.528),Vector3(.213,.608,.061),.068,"cold")
	_mark(Vector3(-.574,1.481,-1.533),"HX   /   COUNTERFLOW",.083,Color("202d3c"))
	_mark(Vector3(-.388,1.157,-1.565),"H2O",.123,Color("cee6e8"))
	_mark(Vector3(-.886,1.267,-1.566),"HEAT IN",.043,Color("dbe6d7"))
	_cap(Vector3(.219,1.367,-1.572),.121,.067,"amber")
	_cap(Vector3(.219,1.078,-1.57),.127,.047,"rubber")
	for s:float in [-1.,1.]:
		for i in 4:
			var p:=Vector3(-.456+s*.691,1.004+i*.148,-1.545)
			_cap(p,.052,.039,"alloy")
