extends RefCounted
## A30. The pressure wave has stripped the suspended ceiling. The wash on
## the floor comes from the overhead fire main, well above the harbour.
static func dress(kit: RefCounted) -> void:
	_bar(kit)
	_bay(kit)
	for seat: Vector3 in [Vector3(-7,0,-7), Vector3(-7,0,7), Vector3(7,0,8)]:
		kit.scatter(seat + Vector3.UP*1.065, Vector2(1.2,0.84), 17, "glass")
		kit.scatter(seat + Vector3.UP*1.065, Vector2(0.7,0.64), 5, "plaster")
		kit.stain(seat + Vector3.UP*1.066, Vector2(1.27,0.8), "red")
		kit.scatter(seat + Vector3(0,0,1.52), Vector2(2.4,1.4), 24)
		kit.crack(seat + Vector3(1,0,0), seat + Vector3(5,0,2.1))
		kit.stain(seat + Vector3(0.9,0,1.2), Vector2(5.2,2.9))
	for side: int in [-1,1]:
		for x in [-52.0,-40.5,-29.5,-17.0]:
			for z in [13.0,24.0]:
				var p := Vector3(x,0,z*side)
				kit.scatter(p + Vector3(0,0.871,0),Vector2(1.36,0.45),9,"glass")
				kit.scatter(p + Vector3(1.6,0,0),Vector2(2.1,2.4),12,"paper")
				kit.crack(p + Vector3(-2,0,1.2),p + Vector3(1.4,0,-2.3))
		kit.scatter(Vector3(-32,0,side*4.2),Vector2(8,1.25),62,"wood")
		kit.scatter(Vector3(-36,0,side*2.7),Vector2(3.2,0.6),15,"paper")
	for i in 4:
		_breach(kit, Vector3(-17.2 - i*11.1,0,2.15 if i%2 else -1.85),i)
	_breach(kit, Vector3(-4.7,0,-5.7),4)
	_breach(kit, Vector3(6.7,0,-4),5)
	# A lone set of prints walks east from the post, then stops.
	for i in 18:
		var step := Vector3(-34+i*0.78,0.027,-3.6+sin(i*0.19)*2.5+(i%2)*0.20)
		var rot := Basis(Vector3.UP,0.12 if i%2 else -0.15)
		kit.box("wet",step,Vector3(0.16,0.004,0.10),rot)
		kit.box("wet",step+Vector3.RIGHT*0.14,Vector3(0.074,0.004,0.094),rot)

static func _bar(kit: RefCounted) -> void:
	kit.cable(Vector3(-10.8,4.92,-10.7),Vector3(-6.3,4.9,-10.4),1.65)
	kit.cable(Vector3(-6.3,4.9,-10.4),Vector3(-4.1,3.8,-11.65),1.28)
	kit.beam("copper",Vector3(-3.9,4.95,-11.85),Vector3(-4.6,2.74,-11.4),0.072,0.14)
	kit.stain(Vector3(-6.4,1.502,-10.25),Vector2(3.7,0.93),"red")
	kit.scatter(Vector3(-7,1.505,-10.5),Vector2(3.93,0.64),45,"glass")
	kit.scatter(Vector3(-7,0,-9.3),Vector2(4.4,0.68),54,"glass")
	for i in 6:
		var a := Vector3(-9.8+i*1.14,1.58,-10.4+sin(i*4.3)*0.22)
		var d := Vector3(cos(i),0,sin(i))*0.31
		kit.beam("blue" if i%2 else "wood",a,a+d,0.14,0.14)
		kit.beam("paper",a+d*0.32,a+d*0.59,0.149,0.149)
		kit.beam("copper",a+d,a+d*1.44,0.068,0.068)
	# The service board at the bar holds a message that cannot be a receipt.
	kit.box("ash",Vector3(-5.66,1.91,-9.98),Vector3(1.41,0.82,0.062))
	kit.note("TABLE 04\n12 COUVERTS",Vector3(-5.66,1.95,-9.943),0,0.138).name = "Reservation"
	# An upturned chair caught on the tabletop.
	var p := Vector3(-7.35,1.21,-7.2)
	var rot := Basis(Vector3.UP,0.51) * Basis(Vector3.BACK,0.18)
	kit.box("cloth",p,Vector3(0.72,0.19,0.69),rot)
	kit.box("wood",p+rot*Vector3(0.32,0.34,0),Vector3(0.14,0.82,0.72),rot)
	for x in [-1,1]:
		for z in [-1,1]:
			var foot := p+rot*Vector3(x*0.26,0.05,z*0.26)
			kit.beam("wood",foot,foot+rot*Vector3(0,0.53,0),0.065,0.065)

static func _breach(kit: RefCounted, p: Vector3, index: int) -> void:
	kit.box("black", p+Vector3.UP*5.25, Vector3(4.6,0.08,2.4))
	for j in 7:
		var start := p + Vector3((j-3)*0.68,5.23,-1.23)
		var end := start + Vector3(0.035, -0.15 - absf(cos(j*1.7+index))*1.56, 1.78)
		kit.beam("iron",start,end,0.055,0.077)
		if (index+j)%3 != 1:
			kit.beam("concrete" if j%2 else "plaster",start+Vector3.RIGHT*0.32,end+Vector3.RIGHT*0.32,0.55,0.073)
	for z in [-1,1]:
		kit.beam("wood",p+Vector3(-2.39,5.2,z),p+Vector3(1.14,3.6,z*0.84),0.1,0.15)
		kit.cable(p+Vector3(-1.95,5.0,z),p+Vector3(2.04,4.87,z*0.6),1.91+z*0.29)
	kit.cable(p+Vector3(1.09,4.97,0),p+Vector3(0.53,2.64,0.35),0.32)
	kit.box("ember",p+Vector3(0.53,2.61,0.35),Vector3(0.1,0.085,0.11))
	kit.stain(p,Vector2(4.4,2.9))
	kit.scatter(p,Vector2(3.66,2.05),54)
	kit.scatter(p,Vector2(3.1,1.4),21,"concrete")
	kit.crack(p+Vector3(-3,0,-1.2),p+Vector3(3.3,0,1.18),0.065)
	for k in 5:
		var hinge := p + Vector3(-1.56+k*0.73,0.054,sin(k*2.8+index))
		kit.box("plaster" if k%2 else "wood",hinge,Vector3(1.42,0.077,0.33 if k%2 else 0.11),Basis(Vector3.UP,k*1.25))

static func _bay(kit: RefCounted) -> void:
	for z in [-8.0,1.0,14.0,-19.0]:
		var origin := Vector3(11.57,2.9,z)
		for j in 13:
			var dir := Vector3(0,sin(j*2.4),cos(j*2.4))
			var elbow := origin+dir*(0.37+0.14*sin(j*4.0))
			var tip := origin+dir*(1.13+0.48*cos(j*1.53))+Vector3.UP*0.21
			kit.beam("glass",origin,elbow,0.026,0.034)
			kit.beam("plaster",elbow,tip,0.017,0.018)
			if j%2:
				kit.beam("glass",elbow,elbow+dir*0.35+Vector3.BACK*0.29,0.012,0.015)
		kit.scatter(Vector3(10,0,z),Vector2(1.48,2.2),38,"glass")
	kit.cable(Vector3(10.9,4.5,-11),Vector3(10.8,4.5,-4),2.16)
	kit.stain(Vector3(8.7,0,-4.8),Vector2(3.8,4.02))
