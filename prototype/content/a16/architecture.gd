extends Node3D
## Sports et loisirs, Aube. X/Z en mètres, surface des dalles à Y = 0.
## Les petits détails fixes partagent les maillages et matériaux de leur secteur.

const Dimensions = preload("res://scripts/tower_dimensions.gd")
const FLOOR_SHADER = preload("res://content/a16/surfaces/revetement.gdshader")
const PARQUET = preload("res://content/a16/surfaces/parquet.webp")
const FAIENCE = preload("res://content/a16/surfaces/faience.webp")
const Island = preload("res://scripts/nacre_island.gd")
const TowerExterior = preload("res://scripts/tower_exterior.gd")
const Ocean = preload("res://scripts/nacre_water_surface.gd")
const Weather = preload("res://scripts/maritime_atmosphere.gd")
const DamageKit = preload("res://scripts/damage_kit.gd")
# Aube's centre is at (-12, 0) in the main world, and A16 is at y=-48.
const CHART_ORIGIN := Vector3(12,48,0)
var exterior := Node3D.new()
var maritime_signals: Node3D
var weather: Node3D
var weather_clock := 0.0
var weather_start := 96.0

const Ruins = preload("res://scripts/ruins.gd")
## The floor came down along its middle. Only the wall between the two changing
## rooms gave way instead of being buried: that hole is the way across.
const COLLAPSES := [[Vector2(-23.0, 0), Vector2(0.55, 0)], [Vector2(-5.6, -7.4), Vector2(0.55, -7.4)], [Vector2(-5.6, 7.4), Vector2(0.55, 7.4)]]
const PASSAGE := Vector2(1.55, 3.05)
const PASSAGE_EDGES := [1.55, 3.05]
var ruins: Node3D
var arrival := Vector3(-13.0, 0.07, 16.0)
## Below this height the visitor has left the floor.
var lowest := -4.0
var level := 16
const HALF_EXTENT := 24.0
const DECK_Y := 5.8
const HOLE := Rect2(9.0, -3.0, 15.0, 6.0)
const SOUTH_ANCHOR := Vector3(14, 0, 5.3)
const NORTH_ANCHOR := Vector3(14, 0, -5.3)

var _materials: Dictionary = {}
var _batches: Dictionary = {}
var _meshes: Dictionary = {}
var _body: StaticBody3D
var _zone: String
var _damaged := true
var _intact: StaticBody3D
var _breach: StaticBody3D
var _debris := Node3D.new()

func _ready() -> void:
	name = "ArchitectureA16"
	_palette()
	exterior.name = "ExterieurDeNacre"
	exterior.position = CHART_ORIGIN
	add_child(exterior)
	_environment()
	_begin("Structure")
	_structure()
	_begin("TerrainEtEscalade")
	_court()
	_begin("Vestiaires")
	_lockers()
	_begin("Coursive")
	_promenade()
	_begin("PointDeRepli")
	_reception()
	_begin("PosteVideo")
	_video_station()
	_begin("Horizon")
	_horizon()
	_flush(self)
	_begin("CoursiveIntacte")
	_intact = _body
	_intact_deck()
	_flush(_intact)
	_begin("CoursiveRompue")
	_breach = _body
	_broken_deck()
	_flush(_breach)
	_debris.name = "DegatsA16"
	add_child(_debris)
	_damage_details()
	ruins = Ruins.new()
	add_child(ruins)
	ruins.wall_off(preload("res://scripts/surface_materials.gd").new(), COLLAPSES, 16, DECK_Y)
	set_tsunami_damage(_damaged)

func set_tsunami_damage(enabled: bool) -> void:
	_damaged = enabled
	if not is_instance_valid(_breach):
		return
	# Only the missing bay changes its collision geometry. Debris is cosmetic.
	_intact.visible = not enabled
	_intact.process_mode = PROCESS_MODE_DISABLED if enabled else PROCESS_MODE_INHERIT
	_breach.visible = enabled
	_breach.process_mode = PROCESS_MODE_INHERIT if enabled else PROCESS_MODE_DISABLED
	_debris.visible = enabled
	ruins.set_damage(enabled)
	for pane in exterior.find_children("CurtainWall*", "MeshInstance3D", true, false):
		var glass := pane.material_override as ShaderMaterial
		if glass and glass.shader == TowerExterior.GLASS:
			glass.set_shader_parameter("storm_damage", enabled)
	var twin: Node3D = exterior.get_node("HesperieTower")
	twin.position = Vector3(46,-144,-6) + (Vector3(-0.8,-1.8,0.2) if enabled else Vector3.ZERO)
	twin.rotation_degrees.z = 7.2 if enabled else 0.0
	var tide := 0.0 if enabled else Island.ORDINARY_TIDE_OFFSET
	var sea: MeshInstance3D = exterior.get_node("water")
	sea.position.y = Island.SEA_Y + tide
	sea.material_override.set_shader_parameter("sunlit", not enabled)
	exterior.get_node("NacreSubmergedCity").set_harbour_waterline(tide, float(enabled))
	if is_instance_valid(weather):
		weather.set_fair_weather(not enabled)
		if enabled:
			weather.sample_world(weather_clock,"aftermath",true)
		get_node("JourMaritime").light_color = Color("d5e4e4") if enabled else Color("fff0cd")

func _damage_details() -> void:
	var kit := DamageKit.new(16)
	# Fractured concrete, bent reinforcement and a conduit torn out of the bay.
	for side: float in [-1.0, 1.0]:
		for i in 12:
			var lip := Vector3(9.7 + 1.17 * i, -0.3, side * 2.98)
			var tilt := Basis(Vector3.RIGHT, side * (0.18 + (i % 4) * 0.1))
			kit.box("concrete", lip, Vector3(1.02,0.27,0.34 + 0.09 * (i % 3)), tilt)
			kit.beam("copper", lip, lip + Vector3(0.26,-0.65,-side * 0.84), 0.03,0.03)
		kit.crack(Vector3(17.2,0,side * 3.03), Vector3(20.3,0,side * 8.3), 0.065)
		kit.scatter(Vector3(18.9,0,side * 5.2), Vector2(2.4,1.55), 42,"concrete")
		kit.stain(Vector3(21.3,0,side * 5.1), Vector2(4,3.8))
	kit.cable(Vector3(11,-0.25,3), Vector3(16,-0.28,-3), 2.9)
	kit.cable(Vector3(20,-0.28,3), Vector3(23,-0.38,-3), 1.6)
	# A ceiling panel hangs by one end above the court, clear of the escort route.
	var hinge := Vector3(-12.2,5.74,5.8)
	var loose := Vector3(-10.6,3.65,5.8)
	for z: float in [-0.48,0.48]:
		var offset := Vector3(0,0,z)
		kit.beam("iron", hinge + offset, loose + offset, 0.075,0.08)
	kit.beam("plaster", hinge, loose, 0.91,0.06)
	kit.cable(Vector3(-9.1,5.8,5.8), loose, 1.12)
	kit.scatter(Vector3(-10.4,0.016,6.1), Vector2(2.6,2.1), 46)
	kit.stain(Vector3(-11.2,0.016,5.9), Vector2(3.9,2.7), "ash")
	kit.scatter(Vector3(-15.7,0,18.55), Vector2(2.4,0.74), 12, "paper")
	# A wet trail from the locker room stops at the wall opposite camera 04.
	kit.stain(Vector3(2.3,0.016,-4.2), Vector2(3.0,1.8))
	kit.scatter(Vector3(6.6,0.016,-5.7), Vector2(0.47,1.3), 12, "glass")
	for i in 10:
		var p := Vector3(-0.2 - 0.55 * i,0,-4.2 - 0.57 * i)
		p.x += 0.11 if i % 2 else -0.11
		kit.box("wet", p + Vector3.UP * 0.006, Vector3(0.094,0.009,0.19), Basis(Vector3.UP,0.77))
		kit.stain(p + Vector3(0.11,0,0.115), Vector2(0.095,0.085))
	kit.note("04 h 12   /   encore", Vector3(-5.586,1.62,-9.41), PI / 2.0, 0.093)
	kit.flush(_debris)

func _palette() -> void:
	var colours := {
		"stone": "#8c9694", "slab": "#424e55", "wall": "#d0d5c9",
		"shadow": "#263a43", "metal": "#294552", "ink": "#183741",
		"timber": "#a96e41", "teal": "#087e81", "deep_teal": "#236365",
		"blue": "#3a6e88", "brick": "#ae5539", "sand": "#e1c788",
		"gold": "#e8a34b", "stripe": "#f3e4ca", "rubber": "#364945",
		"glass": "#385b66", "steel": "#869d9d",
		"night": "#1a343f", "sea": "#3d646e", "foam": "#74919a",
		"far": "#45606a", "window": "#66838a", "lamp": "#ffdeb0",
		"way": "#9de6ca", "amber": "#ffb562"
	}
	for key in colours:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(colours[key])
		mat.roughness = 0.84
		if key in ["steel", "metal", "glass", "sea"]:
			mat.metallic = 0.2
			mat.roughness = 0.38
		if key in ["lamp", "way", "amber"]:
			mat.emission_enabled = true
			mat.emission = Color(colours[key])
			mat.emission_energy_multiplier = 0.85 if key == "way" else 1.2
		elif mat.metallic == 0.0:
			preload("res://scripts/surface_materials.gd").add_grain(mat)
		_materials[key] = mat
	_materials["parquet"] = _covering(PARQUET, Vector2(1.6, 3.2), 0.53)
	_materials["tile"] = _covering(FAIENCE, Vector2(1.2, 1.2), 0.65)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_meshes["box"] = box
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 18
	ball.rings = 9
	_meshes["ball"] = ball
	_meshes["volume"] = _climbing_volume()

func _climbing_volume() -> ArrayMesh:
	# Back against the wall. Three flat-shaded plywood faces project over the crash mat.
	var corners := PackedVector3Array([Vector3(0, -0.50, -0.52), Vector3(0, -0.32, 0.53), Vector3(0, 0.53, 0.02)])
	var peak := Vector3(0.40, -0.04, 0.03)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(corners.size()):
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		var normal := (peak - a).cross(b - a).normalized()
		for point: Vector3 in [a, b, peak]:
			surface.set_normal(normal)
			surface.add_vertex(point)
	return surface.commit()

func _covering(texture: Texture2D, repeat_size: Vector2, roughness: float) -> ShaderMaterial:
	var covering := ShaderMaterial.new()
	covering.shader = FLOOR_SHADER
	covering.set_shader_parameter("surface_map", texture)
	covering.set_shader_parameter("metres_per_repeat", repeat_size)
	covering.set_shader_parameter("surface_roughness", roughness)
	return covering

func _environment() -> void:
	if get_world_3d().environment == null:
		var env := Environment.new()
		var sky := Sky.new()
		sky.sky_material = ProceduralSkyMaterial.new()
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#c3d3dc")
		env.ambient_light_energy = 0.72
		preload("res://scripts/cinematic_lighting.gd").finish(env)
		env.tonemap_exposure = 1.25
		var node := WorldEnvironment.new()
		node.environment = env
		node.name = "environment"
		exterior.add_child(node)
		var sun := DirectionalLight3D.new()
		sun.name = "JourMaritime"
		sun.rotation_degrees = Vector3(-18, 69, 0)
		sun.light_color = Color("#d5e4e4")
		sun.light_energy = 0.74
		# Low maritime light reaches the court through the eastern façade.
		sun.shadow_enabled = true
		sun.shadow_opacity = 0.80
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 55.0
		add_child(sun)
		add_child(preload("res://scripts/sun_shafts.gd").new(sun, 0.35))
	for p in [Vector3(-15, 4.5, 1), Vector3(-3, 3.8, -1), Vector3(-12, 4, 16), Vector3(10, 4.2, -13), Vector3(14, 4, 11)]:
		var light := OmniLight3D.new()
		light.position = p
		light.omni_range = 12.0
		light.light_energy = 1.15
		light.light_color = Color("#ffdeb6") if p.x < -5.0 else Color("#c8e2dc")
		add_child(light)

func is_tiled(at: Vector3) -> bool:
	return at.x >= -5.3 and at.x <= 9.0

func _begin(zone: String) -> void:
	_zone = zone
	_body = StaticBody3D.new()
	_body.name = zone
	add_child(_body)

func _instance(shape: String, mat: String, transform3: Transform3D) -> void:
	var key := _zone + "/" + shape + "/" + mat
	if not _batches.has(key):
		_batches[key] = []
	_batches[key].append(transform3)

func _box(p: Vector3, size3: Vector3, mat: String, solid: bool = false, orientation: Basis = Basis.IDENTITY) -> void:
	_instance("box", mat, Transform3D(orientation.scaled_local(size3), p))
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size3
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.transform = Transform3D(orientation, p)
		_body.add_child(collider)

func _ball(p: Vector3, size3: Vector3, mat: String, angle := 0.0) -> void:
	_instance("ball", mat, Transform3D(Basis(Vector3.RIGHT, angle).scaled_local(size3), p))

func _bar(a: Vector3, b: Vector3, width: float, thickness: float, mat: String) -> void:
	var direction := (b - a).normalized()
	var up := Vector3.FORWARD if absf(direction.dot(Vector3.UP)) > 0.99 else Vector3.UP
	_box((a + b) * 0.5, Vector3(width, thickness, a.distance_to(b)), mat, false, Basis.looking_at(direction, up))

func _label(message: String, p: Vector3, yaw: float, height: float, ink: Color = Color("#f6e6c8")) -> void:
	var word := Label3D.new()
	word.text = message
	word.font_size = 64
	word.pixel_size = height / 64.0
	word.modulate = ink
	word.outline_size = 0
	word.double_sided = false
	word.shaded = false
	word.position = p
	word.rotation.y = yaw
	_body.add_child(word)

func _flush(parent: Node3D) -> void:
	for key: String in _batches:
		var fields := key.split("/")
		var items: Array = _batches[key]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = _meshes[fields[1]]
		multi.instance_count = items.size()
		for i in range(items.size()):
			multi.set_instance_transform(i, items[i])
		var drawable := MultiMeshInstance3D.new()
		drawable.name = fields[0] + "_" + fields[1] + "_" + fields[2]
		drawable.multimesh = multi
		drawable.material_override = _materials[fields[2]]
		if fields[0] == "Horizon":
			drawable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(drawable)
	_batches.clear()

func _structure() -> void:
	# Three slabs meet edge to edge. The east bay is open through its full depth.
	_box(Vector3(-7.5, -0.26, 0), Vector3(33, 0.52, 48), "slab", true)
	for sign_z in [-1.0, 1.0]:
		_box(Vector3(16.5, -0.26, sign_z * 13.5), Vector3(15, 0.52, 21), "slab", true)
	_box(Vector3(-8, DECK_Y + 0.12, 0), Vector3(32, 0.24, 48), "stone")
	for sign_z in [-1.0, 1.0]:
		_box(Vector3(16, DECK_Y + 0.12, sign_z * 15.8), Vector3(16, 0.24, 16.4), "stone")
	_box(Vector3(-23.9, 2.9, 0), Vector3(0.2, 5.8, 48), "wall", true)
	for z in [-23.9,23.9]:
		_box(Vector3(0, 1.02, z), Vector3(48, 2.04, 0.2), "wall", true)
		_box(Vector3(0, 2.04, z), Vector3(48, 0.16, 0.3), "steel")
		_box(Vector3(0, 5.35, z), Vector3(48, 0.90, 0.25), "metal", true)
		for x in range(-24,25,4):
			_box(Vector3(x, 3.5, z), Vector3(0.12, 2.95, 0.14), "metal")
	for z in [-20,-10,10,20]:
		_box(Vector3(-7.8, 5.39, z), Vector3(32,0.48,0.34), "stone")
	for x in [-21,-10,2,17]:
		for z in [-15,15]:
			_box(Vector3(x, 5.52, z), Vector3(0.34,0.25,7.5), "ink")
			_box(Vector3(x, 5.38, z), Vector3(0.20,0.035,7.3), "lamp")
	# Keep the full-height edge collider. Rails let a standing player see the flooded city.
	for sign_z in [-1,1]:
		var edge := Vector3(23.83, 0.82, sign_z * 13.5)
		var sill := CollisionShape3D.new()
		var panel := BoxShape3D.new()
		panel.size = Vector3(0.34, 1.64, 21.0)
		sill.shape = panel
		sill.position = edge
		_body.add_child(sill)
		_box(Vector3(23.83, 0.14, sign_z * 13.5), Vector3(0.34, 0.28, 21.0), "metal")
		for rail_height: float in [0.55, 0.97, 1.65]:
			_box(Vector3(23.82, rail_height, sign_z * 13.5), Vector3(0.16, 0.10, 21.0), "steel")
		for upright in range(12):
			_box(Vector3(23.82, 0.84, sign_z * (3.12 + upright * 1.88)), Vector3(0.10, 1.64, 0.10), "metal")
		for z_abs in [6,12,18,23.7]:
			_box(Vector3(23.72, 2.84, sign_z * z_abs), Vector3(0.38,5.68,0.42), "metal", true)
	for x in [-22.7,6.5]:
		for z in [-20,20]:
			_box(Vector3(x, 2.88, z), Vector3(0.65,5.76,0.65), "stone", true)
			_box(Vector3(x, 0.65, z), Vector3(0.74,1.3,0.74), "deep_teal")

func _court() -> void:
	# Hardwood, lane markings and centre circle are flush with the slab.
	var centre := Vector3(-14.6, 0.014, 0.8)
	_box(Vector3(-14.64, 0.007, 0.8), Vector3(15.5, 0.014, 19.2), "parquet")
	for x in [-21.66,-7.54]:
		_box(Vector3(x,0.024,0.8), Vector3(0.07,0.018,17.65), "stripe")
	for z in [-8.0,0.8,9.6]:
		_box(Vector3(-14.6,0.024,z), Vector3(14.2,0.018,0.07), "stripe")
	for i in range(36):
		var a := TAU * i / 36.0
		var b := TAU * (i + 1) / 36.0
		_bar(centre + Vector3(cos(a) * 2.3,0.019,sin(a) * 2.3), centre + Vector3(cos(b) * 2.3,0.019,sin(b) * 2.3), 0.07, 0.014, "stripe")
	for z in [-6.4,8.0]:
		_box(Vector3(-14.6,0.031,z),Vector3(4.6,0.014,0.065),"stripe")
		for x in [-16.9,-12.3]:
			_box(Vector3(x,0.031,z + (-0.8 if z < 0 else 0.8)),Vector3(0.065,0.014,1.66),"stripe")
	# A dedicated climbing wall is composed of coloured panels and real visible grips.
	_box(Vector3(-23.35, 2.3, 0.8), Vector3(0.75,4.6,18.8), "ink", true)
	for i in range(6):
		_box(Vector3(-22.96, 2.36, -6.9 + 3.08 * i), Vector3(0.08,4.42,3.0), ["deep_teal","blue","teal"][i % 3])
		var relief := Basis(Vector3.RIGHT, deg_to_rad(i * 34.0 - 40.0)).scaled_local(Vector3(1, 1.34, 1.82))
		var at := Vector3(-22.903, 1.35 + float(i % 3) * 0.70, -6.90 + 3.08 * i)
		_instance("volume", ["sand", "deep_teal", "blue"][i % 3], Transform3D(relief, at))
		_ball(at + Vector3(0.40, -0.075, 0.02), Vector3(0.21, 0.18, 0.28), "brick", float(i))
		for j in range(5):
			var z := -7.52 + 3.08 * i + 0.36 * ((i * 3 + j * 2) % 5)
			var y := 0.57 + j * 0.79 + 0.09 * (i % 2)
			_ball(Vector3(-22.84, y, z), Vector3(0.3,0.19 + 0.04 * (j % 2),0.32), ["gold","brick","sand"][i % 3], float(i + j) * 0.42)
	_box(Vector3(-22.2, 0.06, 0.8), Vector3(1.45,0.12,18.9), "rubber", true)
	_label("GRIMPE   /   BLOC", Vector3(-23.68, 4.98, 0.8), PI / 2.0, 0.42, Color("#263e46"))
	# Rebound net behind a handball goal on the short side.
	for x in [-16.2,-13.0]:
		_box(Vector3(x,1.0,-8.48),Vector3(0.085,2.0,0.085),"stripe",true)
	_box(Vector3(-14.6,2.02,-8.48),Vector3(3.3,0.085,0.085),"stripe")
	for i in range(9):
		_bar(Vector3(-16.18+i*0.395,0.06,-9.11),Vector3(-16.18+i*0.395,2.0,-8.5),0.018,0.018,"steel")
	for j in range(5):
		_box(Vector3(-14.6,0.13+j*0.44,-9.07+j*0.135),Vector3(3.18,0.02,0.02),"steel")
	for x in [-21.5,-17.6]:
		_bench(Vector3(x,0,12.1),2.7)
	_sign(Vector3(-23.71,3.65,14.0), PI / 2.0, "TERRAIN  01", 4.3)
	# The session stopped mid-drill. A ball and a striped towel were left by a bench.
	_ball(Vector3(-20.72, 0.115, 11.65), Vector3(0.23, 0.23, 0.23), "brick")
	for dx: float in [-0.035, 0.035]:
		_ball(Vector3(-20.72 + dx, 0.115, 11.65), Vector3(0.014, 0.222, 0.222), "sand")
	_bench_towel(Vector3(-17.1, 0.563, 12.1), "blue")

func _bench(p: Vector3, length: float) -> void:
	_box(p + Vector3(0,0.49,0),Vector3(length,0.13,0.56),"timber",true)
	for x in [-0.37,0.37]:
		_box(p + Vector3(x*length,0.235,0),Vector3(0.10,0.47,0.47),"metal")

func _bench_towel(p: Vector3, cloth: String) -> void:
	_box(p, Vector3(0.40, 0.025, 0.57), cloth)
	_box(p + Vector3(0, -0.13, -0.29), Vector3(0.40, 0.28, 0.025), cloth)
	for x: float in [-0.15, -0.105]:
		_box(p + Vector3(x, 0.014, 0), Vector3(0.018, 0.005, 0.56), "stripe")
		_box(p + Vector3(x, -0.13, -0.305), Vector3(0.018, 0.27, 0.005), "stripe")

func _sign(p: Vector3, yaw: float, caption: String, width: float, ink: Color = Color("#e4eee5")) -> void:
	var basis3 := Basis(Vector3.UP,yaw)
	_box(p, Vector3(width,0.66,0.07),"ink",false,basis3)
	_label(caption, p + basis3.z * 0.047, yaw, 0.32, ink)

func _lockers() -> void:
	# Through-corridor x=-3, between two uninterrupted public cross-aisles.
	# The two changing rooms occupy the east side. Physical wall gaps form their entrances.
	_box(Vector3((0.65 + PASSAGE.x) * 0.5,1.85,0),Vector3(PASSAGE.x - 0.65,3.7,0.16),"tile",true)
	_box(Vector3((8.35 + PASSAGE.y) * 0.5,1.85,0),Vector3(8.35 - PASSAGE.y,3.7,0.16),"tile",true)
	_box(Vector3(2.3,3.0,0),Vector3(PASSAGE.y - PASSAGE.x,1.4,0.16),"tile",true)
	for z in [-8.5,8.5]:
		_box(Vector3(4.5,1.85,z),Vector3(7.7,3.7,0.16),"tile",true)
	_box(Vector3(8.3,1.85,0),Vector3(0.17,3.7,17.15),"tile",true)
	_box(Vector3(4.45,3.76,0),Vector3(7.9,0.12,17.35),"wall")
	for z in [-6.75,-1.75,1.75,6.75]:
		_box(Vector3(0.65,1.85,z),Vector3(0.18,3.7,3.52),"tile",true)
		_box(Vector3(0.55,0.51,z),Vector3(0.025,0.32,3.48),"deep_teal")
	for centre_z in [-4.25,4.25]:
		_box(Vector3(0.65,3.05,centre_z),Vector3(0.19,1.3,1.48),"tile",true)
		_box(Vector3(4.47,0.008,centre_z),Vector3(7.5,0.016,8.28),"rubber")
		_sign(Vector3(0.49,2.86,centre_z),-PI/2,"VESTIAIRE  " + ("N" if centre_z < 0 else "S"),2.95)
		# Flat, contrasting jambs identify the actual door openings from a distance.
		for side: float in [-1.0, 1.0]:
			_box(Vector3(0.535, 1.17, centre_z + side * 0.80), Vector3(0.035, 2.34, 0.14), "deep_teal")
		_box(Vector3(0.53, 2.37, centre_z), Vector3(0.04, 0.12, 1.73), "deep_teal")
		_box(Vector3(0.66, 0.018, centre_z), Vector3(0.12, 0.010, 1.44), "steel")
		# Banks of doors, perforations, pulls and feet face the passage inside each room.
		for i in range(8):
			var z: float = centre_z - 3.05 + i * 0.87
			_box(Vector3(7.64,1.05,z),Vector3(0.8,2.1,0.82),"deep_teal",true)
			_box(Vector3(7.22,1.09,z),Vector3(0.05,1.88,0.76),"teal" if i % 3 else "blue")
			for h in [1.66,1.73,1.80]:
				_box(Vector3(7.18,h,z),Vector3(0.022,0.025,0.4),"ink")
			_box(Vector3(7.15,1.0,z+0.22),Vector3(0.07,0.17,0.045),"gold")
		_bench(Vector3(4.5,0,centre_z+2.0),2.7)
		if centre_z < 0:
			_bench_towel(Vector3(4.86, 0.563, centre_z + 2.0), "sand")
			# A small sports bag rests against the occupied bench, away from its aisle.
			_ball(Vector3(3.89, 0.72, centre_z + 2.05), Vector3(0.67, 0.39, 0.43), "brick")
			for x: float in [3.69, 4.07]:
				_bar(Vector3(x, 0.85, centre_z + 1.93), Vector3(x, 0.99, centre_z + 2.05), 0.03, 0.04, "ink")
				_bar(Vector3(x, 0.99, centre_z + 2.05), Vector3(x, 0.85, centre_z + 2.17), 0.03, 0.04, "ink")
		_box(Vector3(4.5,3.58,centre_z),Vector3(2.6,0.12,0.22),"lamp")
	# West wall ends of corridor leave through-views between the court and the route.
	for z in [-7.4,7.4]:
		_box(Vector3(-5.7,1.75,z), Vector3(0.19,3.5,5.15),"wall",true)
		_box(Vector3(-5.59,1.25,z), Vector3(0.04,0.2,5.13),"teal")
	for z in [-8.9,8.9]:
		_box(Vector3(-2.5,3.58,z),Vector3(6.4,0.54,0.21),"ink")
		var yaw: float = 0.0 if z > 0 else PI
		_label("VESTIAIRES  /  PASSAGE INTÉRIEUR",Vector3(-2.5,3.58,z + (0.127 if z > 0 else -0.127)),yaw,0.225)
		var return_yaw: float = PI - yaw
		var return_side: float = -0.127 if z > 0 else 0.127
		_label("POINT DE REPLI   /   SUD" if z > 0 else "RÉGIE   /   SALLE NORD",
			Vector3(-2.5, 3.58, z + return_side), return_yaw, 0.25)

func _promenade() -> void:
	# Grated lane, beacons at both landings and paired building sockets.
	for side in [-1.0,1.0]:
		_box(Vector3(14.0,0.008,side * 12.15),Vector3(4.05,0.016,18.2),"steel")
		for i in range(20):
			_box(Vector3(14,0.021,side * (3.28+i*0.91)),Vector3(3.95,0.018,0.027),"metal")
		_box(Vector3(11.94,0.02,side * 12.15),Vector3(0.09,0.022,18.2),"gold")
		_box(Vector3(16.06,0.02,side * 12.15),Vector3(0.09,0.022,18.2),"gold")
	for z in [-18.3,18.3]:
		_box(Vector3(18.3,0.20,z),Vector3(1.2,0.4,2.5),"ink",true)
		_box(Vector3(18.3,0.43,z),Vector3(0.9,0.08,2.16),"rubber")
		for x in [17.77,18.83]:
			_bar(Vector3(x,0.31,z-0.9),Vector3(x,1.20,z-0.72),0.07,0.07,"steel")
		_box(Vector3(18.3,1.22,z-0.70),Vector3(1.25,0.16,0.24),"teal")

func _intact_deck() -> void:
	_box(Vector3(HOLE.get_center().x,-0.26,0), Vector3(HOLE.size.x,0.52,HOLE.size.y), "slab", true)
	_box(Vector3(14,0.008,0),Vector3(4.05,0.016,6.1),"steel")
	for x in [11.94,16.06]:
		_box(Vector3(x,0.02,0),Vector3(0.09,0.022,6.1),"gold")
	for i in range(-3,4):
		_box(Vector3(14,0.021,i*0.91),Vector3(3.95,0.018,0.027),"metal")
	_guard(Vector3(23.83,0,-3.0),Vector3(23.83,0,3.0))
	_box(Vector3(2.3,1.15,0),Vector3(PASSAGE.y - PASSAGE.x,2.3,0.16),"tile",true)
	for z: float in [-7.0, -1.5, 4.0, 9.5, 14.5]:
		_return_chevrons(Vector3(-3.0, 0.025, z), Vector3.BACK)

func _broken_deck() -> void:
	for side in [-1.0,1.0]:
		var z: float = side * 3.30
		# A single continuous, solid guard ends at the façade. Bars represent its extent.
		_guard(Vector3(8.87,0,z), Vector3(23.83,0,z))
		_sign(Vector3(19.2,1.72,side * 3.37), 0.0 if side > 0 else PI,"COURSIVE  /  RUPTURE",3.9)
		for i in range(10):
			_box(Vector3(9.6+i*1.42,0.023,side*3.87),Vector3(0.48,0.022,0.14),"gold",false,Basis(Vector3.UP,side * 0.57))
		_box(Vector3(20.9,0.04,side*7.9),Vector3(0.22,0.08,3.1),"steel",false,Basis(Vector3.UP,side * 0.4))
		# Chord ends and exposed bars lie down inside the broken edge only.
		for i in range(5):
			_bar(Vector3(10.4+i*2.7,-0.28,side*3.03),Vector3(10.7+i*2.7,-0.65,side*2.42),0.06,0.06,"steel")
	_guard(Vector3(8.87,0,-3.30), Vector3(8.87,0,3.30))
	# Torn tile edges around the hole, then chevrons round the collapses.
	for x: float in PASSAGE_EDGES:
		for i in 6:
			_box(Vector3(x, 0.2 + i * 0.4, 0), Vector3(0.10 + 0.07 * (i % 3), 0.34, 0.19), "tile" if i % 2 else "stone", false, Basis(Vector3.BACK, 0.25 - 0.17 * (i % 4)))
	for stop: Array in [[-4.9,-13.0,-1,0],[-6.7,-10.6,0,1],[-6.7,-6.4,0,1],[-4.6,-3.8,1,0],[-0.9,-4.25,1,0],[2.3,-2.4,0,1],[2.3,2.2,0,1],[-0.9,4.25,-1,0],[-4.6,3.8,-1,0],[-6.7,6.4,0,1],[-6.7,11.0,0,1],[-6.7,15.0,0,1]]:
		_return_chevrons(Vector3(stop[0], 0.034, stop[1]), Vector3(stop[2], 0, stop[3]))

func _guard(a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var direction := (b-a).normalized()
	var frame := Basis.looking_at(direction,Vector3.UP)
	var mid := (a+b)*0.5
	# Visually open rail, one solid collision from the floor to the handrail.
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.18,1.38,length+0.08)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(frame,mid + Vector3.UP * 0.69)
	_body.add_child(collider)
	for height in [0.44,0.84,1.33]:
		_box(mid + Vector3.UP * height,Vector3(0.11,0.085,length+0.08),"steel" if height < 1.0 else "gold",false,frame)
	var count := ceili(length / 1.75)
	for i in range(count + 1):
		_box(a.lerp(b,float(i)/count) + Vector3.UP*0.68,Vector3(0.10,1.36,0.10),"metal")

func _reception() -> void:
	_box(Vector3(-14,1.85,21.6),Vector3(12.6,3.7,0.24),"deep_teal",true)
	_box(Vector3(-14,2.85,21.42),Vector3(12.6,0.14,0.08),"gold")
	_label("AUBE   /   SPORTS & LOISIRS",Vector3(-14,2.13,21.45),PI,0.56)
	_label("%s     •     POINT DE REPLI" % Dimensions.wayfinding_label(16).to_upper(),Vector3(-14,1.31,21.45),PI,0.32)
	_box(Vector3(-17.1,0.57,19.85),Vector3(3.5,1.14,0.92),"timber",true)
	_box(Vector3(-17.1,1.17,19.85),Vector3(3.69,0.12,1.02),"wall")
	_box(Vector3(-17.88,1.38,19.83),Vector3(0.40,0.36,0.32),"teal")
	_box(Vector3(-17.88,1.38,19.65),Vector3(0.23,0.067,0.02),"stripe")
	_box(Vector3(-17.88,1.38,19.645),Vector3(0.072,0.23,0.02),"stripe")
	_sign(Vector3(-12.0,2.1,20.12),PI,"REPLI   •   SUD",3.3)
	_sign(Vector3(0,3.76,22.95),PI,"VESTIAIRES     /     COURSIVE  EST",6.7)
	_box(Vector3(0,3.0,23.04),Vector3(0.13,5.7,0.13),"metal")
	# The double chevron always points along the accessible return. A dark underlay
	# keeps the symbol legible under the portable lamp and against cool daylight.
	for x: float in [10.0, 5.5, 1.0]:
		_return_chevrons(Vector3(x, 0.025, -13.0), Vector3.LEFT)
	for x: float in [-8.2, -11.4]:
		_return_chevrons(Vector3(x, 0.025, 16.0), Vector3.LEFT)
	_sign(Vector3(-2.45, 2.94, -8.90), PI, "REPLI   /   SUIVRE LES CHEVRONS", 5.5)
	# Connect the panel to the existing lintel.
	for x: float in [-4.7, -0.2]:
		_box(Vector3(x, 3.25, -8.90), Vector3(0.05, 0.38, 0.055), "steel")

func _return_chevrons(p: Vector3, forward: Vector3) -> void:
	var across := forward.cross(Vector3.UP)
	var base := p - forward * 0.1
	_box(base, Vector3(0.88, 0.014, 1.03), "ink", false, Basis.looking_at(forward, Vector3.UP))
	for step_length: float in [-0.20, 0.14]:
		var tip := p + forward * step_length + Vector3.UP * 0.017
		for side: float in [-1.0, 1.0]:
			_bar(tip - forward * 0.26 + across * side * 0.28, tip, 0.093, 0.012, "way")

func _video_station() -> void:
	# Monitor face points east to the marked reading position (-6,-12).
	_box(Vector3(-8.16,0.63,-12),Vector3(0.85,1.26,1.55),"metal",true)
	_box(Vector3(-8.16,1.30,-12),Vector3(1.0,0.10,1.78),"timber")
	_box(Vector3(-8.18,1.58,-12),Vector3(0.13,0.53,0.14),"metal")
	_box(Vector3(-8.16,1.93,-12),Vector3(0.13,0.84,1.49),"ink")
	_box(Vector3(-8.085,1.93,-12),Vector3(0.025,0.68,1.32),"glass")
	_label("HESPÉRIE\nCAM. 04",Vector3(-8.064,1.93,-12),PI/2.0,0.15)
	_box(Vector3(-8.065,1.59,-11.47),Vector3(0.035,0.05,0.09),"amber")
	_sign(Vector3(-13,3.00,-23.73),0.0,"RÉGIE VIDÉO   /   NORD",5.2)
	_sign(Vector3(11.5,3.0,-23.73),0.0,"VESTIAIRES   ←       REPLI SUD",6.4)
	_box(Vector3(11.5,2.4,-23.82),Vector3(0.21,1.1,0.16),"metal")
	_box(Vector3(-13,2.4,-23.82),Vector3(0.21,1.1,0.16),"metal")
	_box(Vector3(20,4.68,-21.8),Vector3(0.30,0.22,0.70),"ink",false,Basis(Vector3.UP,-0.45))
	_box(Vector3(20,5.1,-21.8),Vector3(0.13,0.69,0.13),"metal")

func _horizon() -> void:
	var island := Island.new()
	island.name = "NacreSubmergedCity"
	exterior.add_child(island)
	island.build()
	Ocean.add_to(exterior)
	maritime_signals = preload("res://scripts/coastal_signals.gd").new()
	exterior.add_child(maritime_signals)
	var twin := Node3D.new()
	twin.name = "HesperieTower"
	exterior.add_child(twin)
	TowerExterior.add_hesperie(twin)
	# Only this active sport storey is hollow. Lower terraces and the shaft
	# above the gym use the same plate survey and island chart as the campaign.
	TowerExterior.add_aube(exterior, level, true)
	if exterior.has_node("environment"):
		weather = Weather.new()
		exterior.add_child(weather)
		weather.build(exterior)
		weather.set_mission_offset(weather_start)
		weather.sample_world(0.0,"aftermath",true)

func advance_weather(delta: float, reduced: bool) -> void:
	if _damaged and is_instance_valid(weather):
		weather_clock += delta
		weather.sample_world(weather_clock,"aftermath",reduced)
		maritime_signals.sample(weather_start+weather_clock,weather.wind_level(),reduced)
