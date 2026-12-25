extends Node3D
## A30. Axes x = -24 and z = 0 stay open all the way to the ocean.
const Batches = preload("res://scripts/fixture_batches.gd")
const CACHE := Vector3(-36, 0, -4.5)
const SIDES := [-1.0, 1.0]
var _parts := Batches.new()
var _service := Batches.new()
var _solid := StaticBody3D.new()
var _finishes: Dictionary

func build(world: Node3D, y: float) -> void:
	position.y = y
	add_child(_solid)
	_finishes = world.materials.duplicate()
	_finishes.brass = world._mat(Color("dca566"), 0.26, 0.53, 0.12)
	_finishes.jade = world._mat(Color("12605c"), 0.32, 0.18)
	_finishes.opal = world._mat(Color("ffcf8d"), 0.3, 0.0, 1.35)
	_finishes.port = world._mat(Color("652635"), 0.72)
	_finishes.label = world._mat(Color("fae3b2"), 0.7)
	_east_bay()
	_bar()
	_arcade()
	_aid_station()
	# Leave the east transfer from Ana to the hoist free of furniture.
	for seat: Vector3 in [Vector3(-7,0,-7), Vector3(-7,0,7), Vector3(7,0,8)]:
		_round_table(seat)
	for side: float in SIDES:
		for x: float in [-52.0, -40.5, -29.5, -17.0]:
			for z: float in [13.0, 24.0]:
				_banquet(Vector3(x,0,z*side))
		for x: float in [-8.0, 6.0]:
			_banquet(Vector3(x,0,21*side))
		var bench := Vector3(-58.72,0,15*side)
		_block("port", bench + Vector3.UP*0.38, Vector3(1.7,0.76,9))
		_parts.box("wood", bench + Vector3(-0.73,0.95,0), Vector3(0.24,1.08,9))
		for j in range(-5,6):
			_parts.box("port",bench + Vector3(-0.52,1.05,j*0.8), Vector3(0.22,0.62,0.76))
	_parts.flush(self, _finishes)
	var service := Node3D.new()
	service.name = "TableService"
	add_child(service)
	_service.flush(service, _finishes)
	for slab in get_parent().get_children():
		if slab is MeshInstance3D and slab.material_override == _finishes.stone and slab.position.y < y:
			slab.material_override = _floor_material()

func _upholstery(p: Vector3, size: Vector3) -> void:
	_parts.soft("port",p,size)
	_collide(p,size)

func _block(finish: String, p: Vector3, size: Vector3) -> void:
	_parts.box(finish,p,size)
	_collide(p,size)

func _collide(p: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = p
	_solid.add_child(collider)

func _sign(text: String, pos: Vector3, scale_m: float, yaw := 0.0, holder: Node3D = self) -> void:
	var sign_node := Label3D.new()
	sign_node.text = text
	sign_node.font = preload("res://assets/fonts/OpenSans-CondBold.ttf")
	sign_node.font_size = 80
	sign_node.modulate = Color("ffe6af")
	sign_node.pixel_size = scale_m / 80.0
	sign_node.outline_size = 1
	sign_node.double_sided = false
	sign_node.rotation.y = yaw
	sign_node.position = pos
	holder.add_child(sign_node)

func _pool(p: Vector3, tint: Color, strength: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = tint
	light.light_energy = strength
	light.omni_range = radius
	light.omni_attenuation = 0.84
	light.light_volumetric_fog_energy = 0.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 15
	light.distance_fade_length = 7
	add_child(light)

func _east_bay() -> void:
	# Leave the view to the opposite tower and the approach to Ana open.
	for z in [-12.0,-4.0,4.0,12.0]:
		var post := Vector3(11.42,2.7,z)
		_block("wood",post,Vector3(0.42,5.4,0.66))
		for side in SIDES:
			_parts.box("brass",post+Vector3(-0.22,0,side*0.28),Vector3(0.05,5.4,0.06))
		_parts.box("opal",post+Vector3(-0.25,-0.32,0),Vector3(0.08,1.56,0.14))
	for z in [-8.0,0.0,8.0]:
		_parts.box("wood",Vector3(11.42,5.0,z),Vector3(0.42,0.80,7.36))
		_parts.box("jade",Vector3(11.19,5.0,z),Vector3(0.08,0.68,7.28))
		_parts.box("brass",Vector3(11.18,1.14,z),Vector3(0.43,0.09,7.36))
		_parts.box("wood",Vector3(11.42,0.54,z),Vector3(0.42,1.08,7.36))
		_parts.box("opal",Vector3(11.16,4.59,z),Vector3(0.08,0.04,7.36))
		_pendant(Vector3(9.2,3.32,z),0.50)
	_sign("L A   B A I E    /    1 3 0",Vector3(11.10,5.0,-8),0.41,-PI/2)
	_pool(Vector3(6,2.9,-6),Color("ffd39c"),2.8,5.1)
	# Orange floor markers join the pickup zone to the correct hoist without
	# painting across the open shaft. A short gap leaves the beacon unobscured.
	for i in 6:
		_parts.box("orange",Vector3(6.15,0.009,-4.5+i*0.77),Vector3(0.11,0.016,0.43))
	for i in 3:
		_parts.box("orange",Vector3(4.5+i*0.67,0.009,0),Vector3(0.43,0.016,0.11))

func _bar() -> void:
	# The original counter, register and place setting remain at their inspection sockets.
	var bar := Vector3(-7,0,-10.5)
	_block("wood", bar+Vector3.UP*0.70, Vector3(8,1.4,1.5))
	_parts.box("stone", bar+Vector3.UP*1.45, Vector3(8.4,0.10,1.7))
	for i in range(-31,32):
		_parts.box("jade", bar+Vector3(i*0.125,0.74,0.77), Vector3(0.099,1.18,0.12))
	for h in [0.13,1.34,1.45]:
		_parts.box("brass", bar+Vector3(0,h,0.85), Vector3(8.36,0.052,0.035))
	_parts.box("opal", bar+Vector3(0,1.29,0.825), Vector3(7.92,0.025,0.04))
	_block("wood", bar+Vector3(0,2.7,-1.85), Vector3(8,5.4,0.40))
	_parts.box("jade", bar+Vector3(0,3.05,-1.61), Vector3(7.73,4.52,0.1))
	# Fan-shaped brass inlay and backlit case on the ocean side.
	for i in range(-12,13):
		var angle := i*0.108
		var spoke := Vector3(-sin(angle), cos(angle), 0)
		_parts.box("brass",bar+Vector3(0,3.05,-1.53)+spoke*1.25,Vector3(0.039,1.84,0.026),Basis(Vector3.BACK,angle))
	# A sign held by two brackets before the storm, then hanging by its left end.
	var sign_board := Node3D.new()
	sign_board.name = "BarSign"
	sign_board.position = bar + Vector3(0,3.76,-1.46)
	add_child(sign_board)
	var sign_parts := Batches.new()
	sign_parts.box("brass", Vector3.ZERO, Vector3(6.6,0.96,0.14))
	sign_parts.box("dark", Vector3(0,0,0.08), Vector3(6.48,0.84,0.12))
	sign_parts.flush(sign_board, _finishes)
	_sign("L E   B E L V É D È R E", Vector3(0,0,0.16),0.60,0.0,sign_board)
	for x in [-3.88, -2.35, 0.0, 2.35, 3.88]:
		_parts.box("brass", bar+Vector3(x,2.01,-1.34), Vector3(0.065,2.1,0.44))
	for row in 3:
		var shelf := bar + Vector3(0,1.38+row*0.56,-1.32)
		_parts.box("wood",shelf,Vector3(7.85,0.075,0.53))
		_parts.box("lit_amber",shelf+Vector3(0,0.05,-0.16),Vector3(7.72,0.043,0.03))
		for i in range(-15,16):
			if i % 5 == 0: continue
			var bottle := shelf+Vector3(i*0.24,0.045,0)
			var glass: String = ["jade","port","green","gold"][posmod(i+row,4)]
			var h := 0.24 + 0.027 * posmod(i*7+row,4)
			var shelf_stock := _parts if (i * 3 + row) % 7 == 0 else _service
			shelf_stock.drum(glass,bottle+Vector3.UP*h*0.5,0.14,h)
			shelf_stock.drum(glass,bottle+Vector3.UP*(h+0.06),0.063,0.13)
			shelf_stock.drum("label",bottle+Vector3.UP*0.13,0.144,0.094)
			shelf_stock.drum("brass",bottle+Vector3.UP*(h+0.126),0.067,0.045)
	for x in [-3.30,-1.75,1.75,3.30]:
		_pendant(bar+Vector3(x,2.72,0.15),0.36)
		_pool(bar+Vector3(x,2.49,-0.26),Color("ffc280"),1.7,3.1)
	_parts.box("wood",bar+Vector3(0,5.19,-0.4),Vector3(9,0.4,3.5))
	for i in 12:
		_parts.box("brass",bar+Vector3(0,4.96,-1.92+i*0.28),Vector3(8.92,0.07,0.043))

func _pendant(at: Vector3, size: float) -> void:
	_parts.drum("brass",at+Vector3.UP*(5.4-at.y)*0.5,0.028,5.4-at.y)
	_parts.globe("opal",at,size)
	_parts.drum("brass",at+Vector3.UP*size*0.36,size*0.84,size*0.23)
	_parts.drum("dark",at+Vector3.UP*size*0.54,size*0.34,size*0.18)

func _arcade() -> void:
	# Repeated timber ribs and opaline chandeliers mark the route to the aid bay.
	for x in [-14.0,-25.4,-35.6,-46.4,-57.2]:
		for side: float in SIDES:
			var foot := Vector3(x,0,side*6.2)
			_block("wood",foot+Vector3.UP*2.7,Vector3(0.86,5.4,0.86))
			for h in [0.20,3.6,4.81]:
				_parts.box("brass",foot+Vector3.UP*h,Vector3(0.94,0.12,0.94))
			for i in range(-2,3):
				_parts.box("brass",foot+Vector3(0.445,1.9,i*0.16),Vector3(0.035,3.31,0.043))
			_parts.box("opal",foot+Vector3(0,2.36,-side*0.47),Vector3(0.19,1.22,0.095))
			_parts.box("wood",foot+Vector3(0,4.23,-side*1.13),Vector3(0.62,0.42,3.23),Basis(Vector3.RIGHT,side*0.60))
			_parts.box("opal",foot+Vector3(0.32,4.23,-side*1.13),Vector3(0.035,0.05,3.19),Basis(Vector3.RIGHT,side*0.60))
		_parts.box("wood", Vector3(x,5.14,0),Vector3(0.92,0.49,13.4))
		_parts.box("brass",Vector3(x,4.88,0),Vector3(0.65,0.065,9.3))
		if x in [-14.0,-25.4]: continue
		_parts.drum("brass",Vector3(x,3.68,0),2.3,0.13)
		_parts.drum("jade",Vector3(x,3.61,0),2.14,0.08)
		for index in 12:
			var a := index*TAU/12
			_pendant(Vector3(x+cos(a)*0.98,3.34-0.18*(index%2),sin(a)*0.98),0.29)
		_pool(Vector3(x,3,0), Color("ffcd91"), 2.6, 6.4)
	for side: float in SIDES:
		_parts.box("wood",Vector3(-36,5.23,side*6.2),Vector3(47.7,0.32,1.25))
		_parts.box("opal",Vector3(-36,5.03,side*5.69),Vector3(47.7,0.085,0.09))
		for i in 12:
			_parts.box("wood",Vector3(-36,5.36,side*(0.25+i*0.42)),Vector3(47.7,0.078,0.22))
	for z in [-3.9,3.9]:
		_parts.box("brass",Vector3(-59.2,4.60,z),Vector3(0.045,1.6,0.045))
	_parts.box("jade",Vector3(-59.2,3.2,0),Vector3(0.13,1.2,8.4))
	_sign("L E   B E L V É D È R E",Vector3(-59.10,3.2,0),0.80,PI/2)

func _aid_station() -> void:
	# Keep the disposable crate independent from the permanent cabinet and cross.
	var wall := CACHE+Vector3(0,0,-0.75)
	_block("jade",wall+Vector3.UP*1.57,Vector3(3.75,3.14,0.34))
	for side: float in SIDES:
		_block("wood",wall+Vector3(1.76*side,1.57,0.5),Vector3(0.25,3.14,1.0))
		_parts.box("lit_green",wall+Vector3(1.76*side,1.55,1.01),Vector3(0.064,2.95,0.032))
	for size in [Vector3(0.76,0.22,0.046),Vector3(0.22,0.76,0.049)]:
		_parts.box("lit_green",wall+Vector3(0,2.06,0.19),size)
	_sign("P R E M I E R S   S O I N S",wall+Vector3(0,2.80,0.20),0.25)
	_pool(wall+Vector3(0,2.28,1.62),Color("81eddb"),1.6,4.1)
	for x in [-14,-25.4]:
		_parts.box("dark",Vector3(x,4.09,0),Vector3(0.14,0.84,5.15))
		_parts.box("lit_green",Vector3(x,3.67,0),Vector3(0.15,0.036,5.12))
		_sign("+   SOINS     /     ALLÉE NORD",Vector3(x+0.09,4.09,0),0.35,PI/2)
		_sign("A30    /    TREUIL   •   ESCALIER",Vector3(x-0.09,4.09,0),0.34,-PI/2)
		for z in [-2.4,2.4]:
			_parts.box("brass",Vector3(x,4.7,z),Vector3(0.04,0.68,0.04))

func _round_table(p: Vector3) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 1.4
	shape.height = 0.12
	var top := CollisionShape3D.new()
	top.shape = shape
	top.position = p+Vector3.UP
	_solid.add_child(top)
	_parts.drum("cream",top.position,2.8,0.12)
	_parts.drum("brass",p+Vector3.UP*0.94,2.82,0.045)
	_parts.drum("brass",p+Vector3.UP*0.48,0.31,0.96)
	_parts.drum("dark",p+Vector3.UP*0.045,1.25,0.09)
	for side: float in SIDES:
		_seat(p+Vector3(side*1.8,0,0),Vector3(side,0,0))
		_setting(p+Vector3(side*0.94,1.061,0))
	_pendant(p+Vector3.UP*2.62,0.59)
	_pool(p+Vector3.UP*2.27,Color("ffd8a4"),1.36,4.5)

func _banquet(p: Vector3) -> void:
	_block("wood",p+Vector3.UP*0.78,Vector3(3.3,0.16,1.52))
	for x in [-1,1]:
		_parts.box("brass",p+Vector3(x*1.22,0.36,0),Vector3(0.11,0.72,1.22))
		for z in [-1,1]:
			_seat(p+Vector3(x*0.87,0,z*1.17),Vector3(0,0,z))
			_setting(p+Vector3(x*0.87,0.861,z*0.43))
	_parts.drum("brass",p+Vector3.UP*0.91,0.17,0.1)
	_parts.drum("opal",p+Vector3.UP*1.065,0.105,0.21)
	_pendant(p+Vector3.UP*2.64,0.57)
	_pool(p+Vector3.UP*2.18,Color("ffcd90"),1.48,4.0)

func _seat(p: Vector3, back: Vector3) -> void:
	_upholstery(p+Vector3.UP*0.47,Vector3(0.69,0.19,0.69))
	_upholstery(p+Vector3.UP*0.85+back*0.29,Vector3(0.68,0.84,0.68)-back.abs()*0.55)
	_parts.box("brass",p+Vector3.UP*1.26+back*0.29,Vector3(0.68,0.024,0.68)-back.abs()*0.55)
	for x in SIDES:
		for z in SIDES:
			_parts.box("wood",p+Vector3(x*0.26,0.19,z*0.26),Vector3(0.054,0.38,0.054))

func make_extra_setting() -> Node3D:
	var setting := Node3D.new()
	setting.name = "ThirteenthGuest"
	setting.position = Vector3(-6.19,1.065,-6.61)
	_setting(Vector3.ZERO)
	_service.flush(setting, _finishes)
	setting.hide()
	return setting

func _setting(p: Vector3) -> void:
	_service.drum("brass",p+Vector3.UP*0.009,0.41,0.018)
	_service.drum("label",p+Vector3.UP*0.024,0.38,0.018)
	_service.box("jade",p+Vector3.UP*0.047,Vector3(0.116,0.026,0.263))
	for side in SIDES:
		_service.box("metal",p+Vector3(0.255*side,0.011,0),Vector3(0.024,0.02,0.25))
	_service.drum("metal",p+Vector3(0.34,0.094,0),0.016,0.18)
	_service.globe("white",p+Vector3(0.34,0.20,0),0.115)

# Soft contact shading for the permanent fittings in the compatibility renderer.
# At eight texels per metre this uses one 576 × 480 single-channel texture.
const PLATE := preload("res://scripts/tower_dimensions.gd").AUBE_CROWN
const DENSITY := 8
static var _stone: ShaderMaterial

func _floor_material() -> ShaderMaterial:
	if _stone != null:
		return _stone
	var shade := Image.create(int(PLATE.size.x)*DENSITY, int(PLATE.size.y)*DENSITY, false, Image.FORMAT_R8)
	shade.fill(Color.WHITE)
	for body: CollisionShape3D in _solid.get_children():
		var extent: Vector2
		if body.shape is CylinderShape3D:
			extent = Vector2.ONE * body.shape.radius
		else:
			extent = Vector2(body.shape.size.x,body.shape.size.z)*0.5
		var point := Vector2(body.position.x,body.position.z) - PLATE.position
		_stamp(shade,point*DENSITY,extent*DENSITY)
	shade.generate_mipmaps()
	_stone = ShaderMaterial.new()
	_stone.shader = preload("res://shaders/belvedere_stone.gdshader")
	_stone.set_shader_parameter("stone", _finishes.stone.albedo_texture)
	_stone.set_shader_parameter("grain", _finishes.stone.normal_texture)
	_stone.set_shader_parameter("contacts", ImageTexture.create_from_image(shade))
	_stone.set_shader_parameter("origin", PLATE.position)
	_stone.set_shader_parameter("extent", PLATE.size)
	return _stone

func _stamp(shade: Image, center: Vector2, extent: Vector2) -> void:
	var margin := extent + Vector2.ONE * DENSITY
	var bounds := Rect2i(Rect2(center-margin,margin*2)).intersection(Rect2i(Vector2i.ZERO,shade.get_size()))
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var offset := (Vector2(x+0.5,y+0.5)-center).abs()
			var distance := (offset-extent).max(Vector2.ZERO).length()
			if extent.x == extent.y:
				distance = maxf(0,offset.length()-extent.x)
			var ao := smoothstep(0.0, DENSITY, distance)
			var value := minf(0.60+0.40*ao, shade.get_pixel(x,y).r)
			shade.set_pixel(x,y,Color(value,0,0))
