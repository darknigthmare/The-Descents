extends RefCounted
## Local evidence of the shock, relative to each finished floor. The shaft, east
## hoist and stair approaches remain open. No bodies, clocks or gameplay RNG.
const SIDES := [-1.0, 1.0]

static func dress(kit: RefCounted, number: int) -> void:
	match number:
		29: _suite(kit)
		28: _archives(kit)
		27: _nursery(kit)
		26: _baths(kit)
		25: _maintenance(kit)
		24: _auditorium(kit)
		23: _exhibition(kit)
		22: _shops(kit)
		21: _kitchen(kit)
		20: _logistics(kit)
		19: _library(kit)
		18: _salon(kit)
		17: _relay(kit)

# A suspended grid has pulled free from the soffit at y=5.4. The loose pieces
# hinge on the two outer rails, leaving a dark cavity and visible conduits.
static func _suite_ceiling(kit: RefCounted) -> void:
	var p := Vector3(7.5,0,-4.7)
	var turn := Basis(Vector3.UP, 0.15)
	kit.box("black", p + Vector3.UP*5.36, Vector3(4.5,0.07,2.4), turn)
	for i in 5:
		var z := (i - 2)*0.43
		var start := p + turn*Vector3(-2.31,5.27,z)
		var finish := p + turn*Vector3(2.31,5.27,z)
		kit.beam("copper" if i == 2 else "iron",start,finish,0.085,0.085)
	for side: float in SIDES:
		var hinge := p + turn*Vector3(2.19*side,5.24,0)
		kit.box("concrete",hinge,Vector3(0.18,0.28,2.66),turn)
		for j in 3:
			var length := 1.05 + 0.39*posmod(j + int(side),3)
			var angle := 1.18*(0.43 + 0.29*posmod(2*j + int(side),3))
			var tilt := turn*Basis(Vector3.BACK,side*angle)
			var corner := hinge + turn*Vector3(0,-0.05,(j-1)*0.79)
			var end := corner + tilt*Vector3(-side*length,0,0)
			kit.box("plaster" if j != 1 else "concrete",(corner+end)*0.5,Vector3(length,0.104,0.75),tilt)
			kit.beam("iron",corner+turn*Vector3(0,0,0.38),end+turn*Vector3(0,0,0.38),0.065,0.088)
	var a := p + turn*Vector3(-1.85,5.25,-0.32)
	var b := p + turn*Vector3(1.46,5.25,0.62)
	kit.cable(a,b,2.12)
	kit.cable(a+turn*Vector3(0,0,0.3),b+turn*Vector3(0,0,-0.35),1.42)
	kit.scatter(p,Vector2(2.05,1.25),14)

# Thin objects and stains may cross walkable ground. Tall debris is always
# attached to an existing wall, a fixed furnishing or the ceiling.
static func _documents(kit: RefCounted, origin: Vector3, drift: Vector3, count: int) -> void:
	for i in count:
		var p := origin + drift*(float(i)/count) + Vector3(sin(2.8*i)*0.46,0.009+0.001*i,cos(1.8*i)*0.51)
		var turn := Basis(Vector3.UP,2.4*i)
		kit.box("paper",p,Vector3(0.24,0.006,0.32),turn)
		kit.box("blue" if i%3 else "red",p+turn*Vector3(-0.02,0.004,-0.11),Vector3(0.15,0.002,0.026),turn)

static func _suite(kit: RefCounted) -> void:
	_suite_ceiling(kit)
	kit.crack(Vector3(11.3,0,-3.5),Vector3(4.2,0,-5.7),0.065)
	kit.scatter(Vector3(9.7,0,-1.7),Vector2(1.38,1.2),20,"glass")
	# Torn blackout curtain. The sightline straight through the east bay at
	# z=0 remains unobstructed when Bravo abandons the other tower.
	for i in 7:
		var top := Vector3(11.44,5.32,-5.6+i*0.43)
		var length := 1.3+0.46*posmod(i*3,5)
		var tilt := Basis(Vector3.BACK,-0.12-0.09*sin(2.7*i))
		kit.box("cloth",top+tilt*Vector3.DOWN*length*0.5,Vector3(0.055,length,0.42),tilt)
	kit.beam("iron",Vector3(11.45,5.34,-5.95),Vector3(11.45,5.34,-2.61),0.1,0.11)
	# The luggage beside the archive has spilled toward the window.
	kit.box("cloth",Vector3(10.27,0.035,4.81),Vector3(0.81,0.065,0.65),Basis(Vector3.UP,0.39))
	_documents(kit,Vector3(9.75,0,5.36),Vector3(-1.33,0,2.58),6)

static func _archives(kit: RefCounted) -> void:
	# One end of the office strip light now hangs from its supply wire.
	var light_tilt := Basis(Vector3.UP, -0.28)*Basis(Vector3.BACK,-0.49)
	var fixture := Vector3(-8.32,3.54,-7.68)
	kit.box("iron",fixture,Vector3(3.2,0.18,0.64),light_tilt)
	for side: float in SIDES:
		var hanger := fixture+light_tilt*Vector3(1.43*side,0.09,0)
		kit.beam("iron" if side < 0 else "black",hanger,Vector3(hanger.x,5.39,hanger.z),0.031,0.031)
		kit.box("paper" if side < 0 else "glass",fixture+light_tilt*Vector3(0,-0.112,0.15*side),Vector3(2.99,0.066,0.11),light_tilt)
	kit.scatter(Vector3(-7.3,0,-6.92),Vector2(1.4,0.59),10,"glass")
	# Broken louvre rail between the desks. Papers caught in its slats.
	var a := Vector3(-9.88,4.85,-9.6)
	var b := Vector3(-5.27,3.0,-9.51)
	kit.beam("iron",Vector3(a.x,5.4,a.z),a,0.09,0.09)
	kit.beam("iron",a,b,0.11,0.16)
	for i in 12:
		var blade := a.lerp(b,i/11.0)
		var length := 0.45+posmod(i*5,7)*0.19
		var tilt := Basis(Vector3.BACK,0.12*sin(1.7*i))
		kit.box("paper" if i%4 else "blue",blade+tilt*Vector3.DOWN*length*0.5,Vector3(0.35,length,0.052),tilt)
	for x in [-8.0,-5.0]:
		kit.scatter(Vector3(x,0.91,-7.59),Vector2(0.87,0.23),5,"paper")
	_documents(kit,Vector3(-7.45,0,-6.42),Vector3(-1.14,0,8.94),16)
	kit.crack(Vector3(-10.7,0,-6.1),Vector3(-4.3,0,-3.6))
	kit.scatter(Vector3(8.7,0,-2.15),Vector2(1.9,0.62),15,"concrete")
	for x in [-10.7,-9.4,-8.1]:
		var upper := Vector3(x,2.5,10.96)
		kit.beam("iron",upper,upper+Vector3(-0.29,-1.1,0.41),0.066,0.08)
		kit.box("paper",Vector3(x,1.31,11.06),Vector3(0.66,0.062,0.45),Basis(Vector3.RIGHT,0.52))

static func _nursery(kit: RefCounted) -> void:
	# The nursery mobile has tipped. Paper birds all point at the lockers.
	var pivot := Vector3(-8.18,4.27,-7.69)
	kit.beam("wood",Vector3(-8.18,5.39,-7.69),pivot,0.04,0.04)
	for i in 5:
		var arm := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/5.0)*1.28
		var tip := pivot+arm+Vector3.UP*arm.x*0.35
		var bird := tip-Vector3.UP*(0.62+0.29*(i%3))
		kit.beam("wood",pivot,tip,0.033,0.033)
		kit.beam("iron",tip,bird,0.011,0.011)
		for side: float in SIDES:
			var wing := Basis(Vector3.BACK,side*(0.37+0.14*i))
			kit.box("red" if i == 2 else "paper",bird+wing*Vector3.RIGHT*side*0.16,Vector3(0.33,0.027,0.24),wing)
		kit.beam("wood",bird+Vector3.BACK*0.16,bird+Vector3.FORWARD*0.23,0.069,0.065)
	# Half of the paper garland is still clipped to the ceiling.
	var start := Vector3(-10.23,5.39,-9.32)
	var end := Vector3(-5.09,2.24,-9.37)
	kit.beam("wood",start,end,0.055,0.055)
	for i in 10:
		var point := start.lerp(end,(i+0.5)/10.0)
		kit.box(["paper","blue","red"][i%3],point-Vector3.UP*0.25,Vector3(0.32,0.36,0.033),Basis(Vector3.BACK,PI/4))
	kit.crack(Vector3(-10.64,0,-8.56),Vector3(-4.4,0,-5.1),0.047)
	# A second, miniature pair of towers has come apart in front of Alma's drawing.
	for i in 12:
		var p := Vector3(9.65-0.34*i,0.104,5.26+sin(2.6*i)*0.67)
		kit.box(["red","wood","blue"][i%3],p,Vector3(0.21,0.208,0.21),Basis(Vector3.UP,i*1.72))
	for i in 5:
		kit.box("blue" if i%2 else "wood",Vector3(-7,0.728+i*0.19,-6),Vector3(0.24,0.19,0.24),Basis(Vector3.UP,0.13*i))
	# A trail of paper boats runs into the closed lockers.
	for i in 5:
		var hull := Vector3(-5.4-i*0.76,0.045,-8.7+sin(i)*0.4)
		kit.box("paper",hull,Vector3(0.35,0.09,0.11),Basis(Vector3.UP,i*0.21))
		kit.box("paper",hull+Vector3.UP*0.055,Vector3(0.11,0.11,0.05),Basis(Vector3.BACK,PI/4))

static func _baths(kit: RefCounted) -> void:
	# Pool overflow and pressure lines, hundreds of metres above the sea.
	# A split in the return line has soaked the plaster along the joint.
	for i in 9:
		var seam := Vector3(-9.85+i*0.61,5.36,-7.2+0.15*sin(i))
		kit.box("wet",seam,Vector3(0.64,0.032+0.004*i,0.58+0.25*cos(2*i)),Basis(Vector3.UP,0.11*sin(i)))
	kit.beam("copper",Vector3(-10.8,5.14,-7.2),Vector3(-8.27,5.14,-7.2),0.25,0.25)
	kit.beam("copper",Vector3(-8.27,5.14,-7.2),Vector3(-7.5,3.52,-7.2),0.25,0.25)
	for x in [-10.2,-8.6]:
		kit.box("iron",Vector3(x,5.19,-7.2),Vector3(0.12,0.41,0.34))
	kit.box("iron",Vector3(-7.5,3.52,-7.2),Vector3(0.36,0.13,0.36),Basis(Vector3.BACK,0.44))
	kit.scatter(Vector3(-7.5,0.34,-7.2),Vector2(1.52,0.95),7)
	# The filtration cover rests on the water, clear of the dry apron.
	for i in 5:
		var p := Vector3(-7.16+0.49*i,0.37,-7.04+sin(i)*0.66)
		kit.box("wood",p,Vector3(0.19,0.061,1.77),Basis(Vector3.UP,0.29*i))
	kit.scatter(Vector3(-8.94,0.34,-5.12),Vector2(1.02,0.96),8,"glass")
	kit.beam("iron",Vector3(-9.78,5.4,-9.62),Vector3(-9.37,3.21,-9.55),0.13,0.15)
	kit.beam("copper",Vector3(-9.37,3.21,-9.55),Vector3(-6.19,2.74,-9.55),0.15,0.13)
	kit.cable(Vector3(-6.19,2.74,-9.55),Vector3(-4.42,5.34,-9.58),0.76)
	kit.beam("copper",Vector3(-10.8,4.78,2),Vector3(-8.25,3.8,2.1),0.195,0.195)
	kit.beam("copper",Vector3(-8.25,3.8,2.1),Vector3(-8.25,3.03,2.1),0.195,0.195)
	kit.stain(Vector3(-8.19,0,2.1),Vector2(3.49,2.2))
	kit.stain(Vector3(-6,0,-2.57),Vector2(3.85,1.56))
	kit.scatter(Vector3(-6.3,0,-2.85),Vector2(2.29,0.58),18,"blue")
	for i in 9:
		var p := Vector3(-7.3+0.4*sin(0.62*i)+0.13*(i%2),0.015,-2.14+i*0.81)
		kit.box("wet",p,Vector3(0.12,0.007,0.24),Basis(Vector3.UP,0.29*sin(i)))

static func _maintenance(kit: RefCounted) -> void:
	# The refuge remains structurally safe. A pipe has been strapped and a
	# temporary drip tray placed on top of the three cabinet carcasses.
	kit.box("iron",Vector3(-9.6,2.48,-9.47),Vector3(3.27,0.12,1.54))
	for x in [-10.67,-8.57]:
		kit.beam("iron",Vector3(x,2.54,-9.86),Vector3(x,4.59,-10.7),0.11,0.11)
		kit.box("red",Vector3(x,4.6,-10.7),Vector3(0.23,0.44,0.45))
	kit.cable(Vector3(-10.52,4.6,-10.7),Vector3(-8.7,4.6,-10.7),0.87)
	kit.scatter(Vector3(-9.64,0,-8.13),Vector2(1.47,0.58),8)
	kit.stain(Vector3(-9.46,0,-8.22),Vector2(2.72,1.39))

static func _auditorium(kit: RefCounted) -> void:
	kit.scatter(Vector3(9.86,0,6.53),Vector2(1.52,0.78),12,"glass")
	# Bent lighting truss over the empty stalls; its right hanger has failed.
	var a := Vector3(4.12,4.68,6.45)
	var b := Vector3(10.54,3.04,6.74)
	for offset: float in [0.0,0.28]:
		kit.beam("iron",a+Vector3.UP*offset,b+Vector3.UP*offset,0.075,0.075)
	for i in 11:
		kit.beam("iron",a.lerp(b,i/11.0)+Vector3.UP*(i%2)*0.28,a.lerp(b,(i+1)/11.0)+Vector3.UP*((i+1)%2)*0.28,0.044,0.044)
	kit.beam("iron",a,Vector3(a.x,5.4,a.z),0.062,0.062)
	kit.cable(Vector3(9.67,5.39,6.79),b,0.47)
	for i in [1,4,7,10]:
		var lamp := a.lerp(b,i/11.0)
		kit.box("black",lamp-Vector3.UP*0.185,Vector3(0.29,0.37,0.32))
		kit.box("ember" if i == 7 else "glass",lamp-Vector3.UP*0.374,Vector3(0.21,0.022,0.22))
	_documents(kit,Vector3(8.9,0,7.21),Vector3(-3.85,0,-6),10)

static func _exhibition(kit: RefCounted) -> void:
	# Only the hooks remain above the outline of the missing arch.
	for x in [-9.19,-5.61]:
		kit.beam("iron",Vector3(x,5.39,5.52),Vector3(x,3.09,5.52),0.028,0.028)
		kit.box("copper",Vector3(x,3.08,5.52),Vector3(0.17,0.09,0.11))
	kit.stain(Vector3(-7.4,0,5.42),Vector2(2.89,0.77),"ash")
	kit.crack(Vector3(-8,0,7.31),Vector3(-6.7,0,1.42),0.075)
	# A broken twin of the dark arch in the photograph, cast down on the floor.
	for i in 12:
		var angle := PI*i/11
		var p := Vector3(-7.4+1.79*cos(angle),0.036,5.52-1.79*sin(angle))
		kit.box("wood",p,Vector3(0.22,0.072,0.43),Basis(Vector3.UP,angle))
	kit.scatter(Vector3(-7.42,0,5.42),Vector2(1.78,1.03),18,"glass")
	kit.scatter(Vector3(7.64,0,-4.2),Vector2(1.53,0.65),9,"plaster")

static func _shops(kit: RefCounted) -> void:
	# Glass prisms have fallen out of the boutique chandelier.
	var crown := Vector3(7.85,4.26,3.71)
	kit.beam("copper",Vector3(7.98,5.39,3.71),crown,0.076,0.076)
	for i in 12:
		var turn := Basis(Vector3.BACK,0.22)*Basis(Vector3.UP,TAU*i/12.0)
		var rim := crown+turn*Vector3.RIGHT
		kit.box("copper",rim,Vector3(0.06,0.099,0.54),turn)
		if i%3 == 0:
			kit.beam("copper",crown,rim,0.04,0.04)
		if i in [3,4,5,9]:
			continue
		var length := 0.56+0.42*cos(i*2.37)
		kit.box("glass",rim-Vector3.UP*length*0.5,Vector3(0.16,length,0.14),Basis(Vector3.UP,TAU*i/12.0))
	kit.scatter(Vector3(7.9,0,2.17),Vector2(1.33,1.48),19,"glass")
	kit.scatter(Vector3(9.08,0,6.91),Vector2(1.52,0.59),13,"glass")
	# Empty display plinth inserts have slid across the aisle.
	for i in 6:
		var p := Vector3(6.9+cos(i)*1.17,0.05,3.29+sin(i)*0.91)
		var turn := Basis(Vector3.UP,0.8*i)
		kit.box("black",p,Vector3(0.49,0.1,0.36),turn)
		kit.box("cloth",p+Vector3.UP*0.057,Vector3(0.43,0.02,0.3),turn)
	_documents(kit,Vector3(9.1,0,8.81),Vector3(-3.1,0,-1.27),6)

static func _kitchen(kit: RefCounted) -> void:
	# A seized extraction fan has slipped down inside its hood.
	var hub := Vector3(-8.18,4.08,5.85)
	var tilt := Basis(Vector3.RIGHT,0.94)
	kit.box("iron",hub+Vector3.UP*0.94,Vector3(1.92,0.76,1.58))
	kit.box("ash",hub+tilt*Vector3.UP*0.14,Vector3(2.14,0.18,2.14),tilt)
	kit.box("copper",hub,Vector3(0.36,0.27,0.36),tilt)
	for i in 6:
		var blade := tilt*Basis(Vector3.UP,TAU*i/6.0)
		kit.box("iron",hub+blade*Vector3.RIGHT*0.57,Vector3(0.83,0.07,0.26),blade*Basis(Vector3.RIGHT,0.24))
	kit.scatter(Vector3(-8.18,0,5.85),Vector2(1.72,1.14),12,"ash")
	# The existing interactive fire can be put out. Only cold soot remains here.
	kit.stain(Vector3(9.83,0,3.46),Vector2(2.1,3.7),"ash")
	kit.stain(Vector3(9.11,0,-7.95),Vector2(2.3,3.6))
	kit.scatter(Vector3(8.83,0,-7.63),Vector2(1.24,1.48),14,"paper")

static func _logistics(kit: RefCounted) -> void:
	# Keep all six receiving positions clear. The south screen is splinted.
	for side: float in SIDES:
		kit.beam("wood",Vector3(8.2+side*0.76,0.1,9.96),Vector3(8.2-side*0.76,1.76,9.96),0.084,0.085)
	kit.stain(Vector3(7.11,0,-8.85),Vector2(3.07,2.21))
	kit.scatter(Vector3(7.17,0,-8.94),Vector2(1.54,1.16),9,"paper")
	kit.crack(Vector3(10.8,0,-10.4),Vector3(6.02,0,-7.52))

static func _library(kit: RefCounted) -> void:
	# Drenched books and fallen pages trace a leak from the floor above.
	kit.stain(Vector3(-8.5,0,-6.33),Vector2(4.27,4.98))
	for i in 7:
		var p := Vector3(-9.67+i*0.47,5.35,-6.3)
		var tilt := Basis(Vector3.RIGHT,0.19+0.78*sin(i*0.58))
		kit.box("concrete",p+tilt*Vector3.BACK*0.94,Vector3(0.463,0.08,1.88),tilt)
	kit.scatter(Vector3(-8.45,0,-5.7),Vector2(1.73,1.1),11)
	_documents(kit,Vector3(-9.8,0,-8.7),Vector3(4.28,0,5.72),10)
	for i in 8:
		var p := Vector3(-9.62+0.73*sin(i*1.75),0.043,6.15+0.54*i)
		var turn := Basis(Vector3.UP,i*0.94)
		kit.box("paper",p,Vector3(0.275,0.073,0.39),turn)
		kit.box("red" if i%3 else "blue",p+Vector3.UP*0.041,Vector3(0.29,0.011,0.41),turn)
	kit.crack(Vector3(-9.47,0,7.54),Vector3(-5.3,0,9.15))

static func _salon(kit: RefCounted) -> void:
	# Upper storey is open above the duplex landing. Only the south ceiling,
	# well beyond the landing, carries these torn lengths of fabric.
	kit.box("wood",Vector3(7.25,5.3,10.48),Vector3(3.32,0.19,0.18))
	for i in 6:
		var p := Vector3(6.06+0.47*i,5.39,10.48)
		var length := 1.12+0.39*posmod(i*3,4)
		var tilt := Basis(Vector3.RIGHT,-0.16-0.08*cos(i))
		kit.box("cloth",p+tilt*Vector3.DOWN*length*0.5,Vector3(0.45,length,0.054),tilt)
	kit.scatter(Vector3(9.12,0,7.54),Vector2(1.45,0.57),10,"glass")
	_documents(kit,Vector3(-9.9,0,7.6),Vector3(3.21,0,-1.75),8)

static func _relay(kit: RefCounted) -> void:
	# A cable ladder has unseated above the racks. The live patch panel and
	# the west relay reference remain untouched.
	kit.scatter(Vector3(-6.56,0,4.06),Vector2(1.91,1.07),12,"black")
	var a := Vector3(5.87,4.82,-5.06)
	var b := Vector3(9.96,3.33,-5.42)
	for side: float in SIDES:
		var offset := Vector3(0,0,side*0.32)
		kit.beam("iron",a+offset,b+offset,0.08,0.08)
		kit.beam("iron",a+offset,a+offset+Vector3.UP*0.57,0.05,0.05)
	for i in 10:
		var p := a.lerp(b,i/9.0)
		kit.beam("iron",p-Vector3.BACK*0.32,p+Vector3.BACK*0.32,0.06,0.06)
	for i in 5:
		kit.cable(Vector3(6.0+0.86*i,5.32,-8.88),a.lerp(b,i*0.24),1.1+0.23*(i%3))
	kit.scatter(Vector3(9.37,0,-5.13),Vector2(1.58,0.86),12,"black")
	kit.stain(Vector3(9.21,0,-5.21),Vector2(1.53,1.6),"ash")
