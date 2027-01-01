extends "res://scripts/frontier/orbit/ride_forms.gd"
## Metre-scale silhouette for control-room feeds and the moving light
## over the settlement. This path never loads a flight vehicle or a port.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const ALONG:=Basis(X,PI*.5)


func _draw(key:String)->void:
	match key:
		"Arm":
			put("box","alloy",-Z*7.68,Vector3(.86,.83,15.36))
			put("box","amber",-Z*15.36,Vector3(1.26,.81,.788))
		"Spine":_spine()
		"Power":_power()
		"Shield":
			_skin(Vector3.ZERO,[[3.67,-10.843],[6.739,-10.843,"dark"],
				[7.262,-10.271,"shell"],[7.262,-9.286],[7.262,-8.577,"amber"],
				[7.262,-7.41,"shell"],[6.517,-6.948],[3.67,-6.948,"dark"],
				[3.67,-10.843]],10,ALONG)
		"Habitat":_habitat()
		"Plant":_plant()
		"Hot":
			for s:float in SIDES:
				_skin(X*s*5.155,[[0.,37.82],[2.583,37.82,"glow"],
					[1.014,49.22,"shell"],[0.,63.811,"water"]],8,ALONG)
		"Tanker":_tanker()


func _spine()->void:
	put("box","dark",Vector3.ZERO,Vector3(4.148,4.221,62.307))
	for s:float in SIDES:
		for h:float in SIDES:
			var post:=Vector3(2.513*s,h*2.285,0.)
			put("box","alloy",post,Vector3(.432,.549,63.522))
			for j in 7:
				var brace:=post+Z*(j-3)*9.059
				put("box","amber",brace-X*s*.438,Vector3(1.114,.636,.717))
	put("box","shell",-Z*14.+Y*3.326,Vector3(3.27,3.27,15.18))
	rod(Vector3(0.,5.,-15.),Vector3(-1.,10.,-14.),1.149,"dark")
	put("tube","shell",Vector3(-1.,9.616,-14.),Vector3(6.51,.823,6.51),Basis(X,.898))
	put("tube","dark",-Y*4.5,Vector3(5.89,5.813,5.89))
	put("tube","amber",-Y*7.648,Vector3(5.77,1.084,5.77))
	put("box","alloy",Vector3(6.,-3.363,4.03),Vector3(12.,.477,.511))


func _power()->void:
	for s:float in SIDES:
		_skin(X*6.12*s,[[0.,8.19],[1.47,8.19,"copper"],[3.08,10.194],
			[3.08,12.483,"amber"],[3.08,25.925,"shell"],[3.08,28.075,"dark"],
			[1.53,29.681,"copper"],[0.,29.681]],10,ALONG)
		for j in 3:
			put("tube","dark",Vector3(6.12*s,0.,14.8+j*4.04),Vector3(6.44,.522,6.44),ALONG)
		put("box","shell",Vector3(s*12.488,-1.667,19.04),Vector3(6.544,.32,10.978),
			Basis(Z,-s*.18))
		_skin(X*5.155*s,[[0.,30.505],[2.821,30.505,"alloy"],[1.146,33.424,"dark"],
			[3.054,37.8,"copper"],[0.,37.8,"rubber"]],10,ALONG)
	put("box","dark",Z*30.416,Vector3(14.972,4.105,1.69))
	_skin(Vector3.ZERO,[[.915,31.146],[1.703,35.821,"dark"],[0.,35.821,"rubber"]],8,ALONG)


func _habitat()->void:
	for s:float in SIDES:
		var p:=X*s*5.574+Z*s*2.336
		_skin(p,[[0.,-39.5],[1.876,-39.5,"dark"],[3.144,-37.758,"shell"],
			[3.571,-36.481,"amber"],[3.571,-34.149,"dark"],[3.365,-18.563,"shell"],
			[3.365,-16.665,"amber"],[2.108,-14.398,"alloy"],[0.,-14.398]],12,ALONG)
		put("box","dark",p+X*s*3.338-Z*23.825,Vector3(.214,1.026,9.821))


func _plant()->void:
	for s:float in SIDES:
		put("tube","alloy",Vector3(5.574*s,4.77,-22.45),Vector3(2.34,8.169,2.34),ALONG)
		rod(Vector3(s*2.637,2.372,.74),Vector3(s*5.18,4.09,.74),.667,"amber")
		var bank:=Vector3(s*10.08,4.577,.74)
		var frame:=Basis(Z,.09*s)
		put("box","cold",bank,Vector3(10.728,.147,13.936),frame)
		for i in 4:
			put("box","alloy",bank+frame.x*(i-1.5)*3.57,Vector3(.216,.217,13.94),frame)
		for h:float in SIDES:
			put("box","shell",bank+Z*h*6.891,Vector3(10.746,.213,.232),frame)


func _tanker()->void:
	_skin(Vector3.ZERO,[[0.,.112],[1.872,.112,"dark"],[3.207,2.819],
		[3.207,4.295,"shell"],[3.207,6.149,"amber"],[2.918,11.21,"shell"],
		[1.707,13.881,"alloy"],[1.707,14.60,"dark"],[0.,14.60]],10)
	for s:float in SIDES:
		rod(X*s*2.33+Y*4.587,X*s*4.39,.309,"dark")
		put("tube","copper",X*s*2.42+Y*8.172,Vector3(2.33,6.22,2.33))
