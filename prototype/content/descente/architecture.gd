extends "res://content/a16/architecture.gd"
## Builds one place of the descent from its drawing (see carte.gd).
const Carte = preload("res://content/descente/carte.gd")
const Furniture = preload("res://content/descente/mobilier.gd")
const Moods = preload("res://content/descente/ambiances.gd")
const Rock = preload("res://content/descente/roche.gd")
const Surfaces = preload("res://scripts/surface_materials.gd")
const Rescue = preload("res://scripts/rescue_asset_catalog.gd")
const Commerce = preload("res://scripts/commerce_asset_catalog.gd")
const Residential = preload("res://scripts/residential_asset_catalog.gd")
const CATALOGUES := [Rescue, Commerce, Residential]
const Decors = preload("res://content/descente/decors.gd")
const SHAPES := "res://content/descente/formes/"
const THIN := 0.22
const DOOR := 2.25
const CRAWL := 1.05
var id := ""
var place: Dictionary
var carte: Carte
var mood: Dictionary
var gates := {}
var lamps: Array[OmniLight3D] = []
## Planes of water, steam or light over the squares of a danger, one per letter.
var veils := {}
var _library := Surfaces.new()
var _facts: Array
var _screens: Array[Node3D] = [Node3D.new(), Node3D.new()]
var _trades: Array[StaticBody3D] = []
var _models: Array[Dictionary] = []
var _rock: ShaderMaterial
var _rng := RandomNumberGenerator.new()

func _init(place_id: String, data: Dictionary, facts: Array) -> void:
	id = place_id
	place = data
	_facts = facts
	mood = Moods.LIST[data.theme]
	carte = Carte.new(data)
	_rng.seed = hash(place_id)
	level = int(data.get("floor", 0))

func _ready() -> void:
	name = "Architecture" + id
	arrival = carte.anchors["S"] + Vector3.UP * 0.07
	lowest = carte.layers[-1].y - 5.0
	_palette()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 1.0
	tube.radial_segments = 14
	tube.rings = 1
	_meshes["tube"] = tube
	_finishes()
	exterior.name = "Exterieur"
	add_child(exterior)
	_light()
	for index in carte.layers.size():
		_begin("Structure%d" % index)
		_storey(index)
	_begin("Habillage")
	if not is_instance_valid(_rock):
		for index in carte.layers.size():
			_dress(index)
	_begin("Mobilier")
	_furnish()
	_begin("Decor")
	Decors.build(self)
	_begin("Signalisation")
	_doors()
	_flush(self)
	_gates()
	_trading_walls()
	_rubble()
	_multi_models()
	for entry: Array in place.get("shapes", []):
		_shape(entry)
	_debris.name = "Degats" + id
	add_child(_debris)
	_wear()

# --- finishes and light ---------------------------------------------------

func _finishes() -> void:
	for key: String in ["floor", "wall", "ceil"]:
		_materials[key] = _library.get_surface(mood[key][0], Color(mood[key][1]))
	if mood.has("rock"):
		_rock = ShaderMaterial.new()
		_rock.shader = preload("res://content/descente/roche.gdshader")
		_rock.set_shader_parameter("surface", _library.get_surface("salt_concrete").albedo_texture)
		_rock.set_shader_parameter("tint", Color(mood.rock))
		_rock.set_shader_parameter("wet", mood.wet)
		_rock.set_shader_parameter("snow", mood.get("snow", 0.0))
		_rock.set_shader_parameter("ember", Color(mood.get("ember", "000000")))
		for key: String in ["floor", "wall", "ceil", "roche"]:
			_materials[key] = _rock
	else:
		_materials["roche"] = _library.get_surface("dark_stone", Color("8c8a84"))
	_materials["bois"] = _library.get_surface("smoked_oak", Color("b98f6b"))
	_materials["acier"] = _library.get_surface("brushed_steel", Color("aab4b6"))
	_materials["noir"] = _library.get_surface("black_rubber", Color("4d5558"))
	for entry: Array in [["blanc", "d9dcd6", 0.6], ["papier", "ddd2b4", 0.9], ["terre", "3a2b20", 1.0], ["feuille", "3f6b3c", 0.8], ["pierre", "8e8f88", 0.9],
			["rouge", "9b2d22", 0.6], ["trim", mood.trim, 0.55], ["accent", mood.accent, 0.62], ["tissu", mood.cloth, 0.95], ["ombre", "0b0d0e", 1.0], ["joint", Color(mood.wall[1]).darkened(0.42).to_html(false), 0.9]]:
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(entry[1])
		paint.roughness = entry[2]
		Surfaces.add_grain(paint)
		_materials[entry[0]] = paint
	for entry: Array in [["ecran", "78c8c0", 1.5], ["ambre", "ffae52", 1.9], ["vert", "79e6b4", 1.7], ["alarme", "ff4a34", 2.2], ["tube", mood.lamp, 2.4], ["braise", "ff7a2c", 3.0]]:
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(entry[1])
		glow.emission_enabled = true
		glow.emission = Color(entry[1])
		glow.emission_energy_multiplier = entry[2]
		_materials[entry[0]] = glow
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.62, 0.80, 0.80, 0.20)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.06
	glass.metallic_specular = 0.8
	_materials["verre"] = glass
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.05, 0.13, 0.13, 0.80)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	water.metallic_specular = 0.9
	water.normal_enabled = true
	water.normal_texture = preload("res://assets/weather/houle_nacre.png")
	water.normal_scale = 0.25
	water.uv1_triplanar = true
	water.uv1_world_triplanar = true
	water.uv1_scale = Vector3.ONE * 0.22
	_materials["eau"] = water

func _light() -> void:
	if place.has("view"):
		_view(place.view)
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("05070a")
	var alpine: bool = mood.get("sky") is String
	if mood.has("sky"):
		var burning := ShaderMaterial.new()
		burning.shader = preload("res://content/descente/montagne_ciel.gdshader") if alpine else preload("res://content/descente/enfer_ciel.gdshader")
		env.sky = Sky.new()
		env.sky.sky_material = burning
		env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(mood.ambient[0])
	env.ambient_light_energy = mood.ambient[1] * 1.45
	preload("res://scripts/cinematic_lighting.gd").finish(env)
	env.tonemap_exposure = 1.25
	if mood.has("fog"):
		env.fog_enabled = true
		env.fog_light_color = Color(mood.fog[0])
		env.fog_density = mood.fog[1]
		env.fog_sky_affect = 0.25
	var node := WorldEnvironment.new()
	node.environment = env
	exterior.add_child(node)
	if mood.has("sky"):
		var furnace := DirectionalLight3D.new()
		furnace.rotation_degrees = Vector3(-24, 205, 0)
		furnace.light_color = Color("ffb48a")
		furnace.light_energy = 0.85
		furnace.shadow_enabled = true
		furnace.directional_shadow_max_distance = 45.0
		furnace.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		add_child(furnace)
		add_child(preload("res://scripts/sun_shafts.gd").new(furnace, 0.30))
		if alpine:
			furnace.rotation_degrees = Vector3(-32, 148, 0)
			furnace.light_color = Color("ffe6c8")
			furnace.light_energy = 1.05
			_snowfall()

## Flakes around whoever walks; the course moves the emitter with the player.
func _snowfall() -> void:
	var flakes := CPUParticles3D.new()
	flakes.name = "Neige"
	flakes.amount = 420
	flakes.lifetime = 5.0
	flakes.preprocess = 5.0
	flakes.local_coords = false
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flakes.emission_box_extents = Vector3(13, 1.0, 13)
	flakes.direction = Vector3(1, -0.7, 0.3)
	flakes.spread = 14.0
	flakes.gravity = Vector3(0.5, -0.5, 0.1)
	flakes.initial_velocity_min = 1.4
	flakes.initial_velocity_max = 2.6
	flakes.scale_amount_min = 0.5
	flakes.scale_amount_max = 1.3
	var flake := QuadMesh.new()
	flake.size = Vector2(0.035, 0.035)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	white.albedo_color = Color(0.93, 0.96, 1.0)
	flake.material = white
	flakes.mesh = flake
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flakes.position = arrival + Vector3.UP * 5.0
	add_child(flakes)

## The island, both towers and the weather, seen from the right height.
func _view(data: Dictionary) -> void:
	var half: float = carte.size.y * carte.CELL * 0.5
	var floor_y: float = Dimensions.floor_y(Dimensions.physical_storey(level)) if not data.has("sea") else Island.SEA_Y + float(data.sea)
	var at := Vector2(data.at[0], data.at[1]) if data.has("at") else Vector2(-26.0, (30.0 if level > 5 else 31.0) - half)
	exterior.position = Vector3(-at.x, -floor_y, -at.y)
	exterior.rotation.y = 0.0
	super._environment()
	for lamp in get_children():
		if lamp is OmniLight3D:
			lamp.free()
	var sun: DirectionalLight3D = get_node_or_null("JourMaritime")
	if sun and data.has("dawn"):
		sun.rotation_degrees = Vector3(-14, 118, 0)
	_begin("Horizon")
	if data.has("sea"):
		level = 1
	_horizon()
	for pane in exterior.find_children("CurtainWall*", "MeshInstance3D", true, false):
		var skin := pane.material_override as ShaderMaterial
		if skin and skin.shader == TowerExterior.GLASS:
			skin.set_shader_parameter("storm_damage", true)
	var twin: Node3D = exterior.get_node("HesperieTower")
	twin.position = Dimensions.HESPERIE_HINGE + Vector3(-0.8, -1.8, 0.2)
	twin.rotation_degrees.z = 7.2
	exterior.get_node("NacreSubmergedCity").set_harbour_waterline(0.0, 1.0)
	if is_instance_valid(weather):
		weather.set_fair_weather(data.has("dawn"))
		if not data.has("dawn"):
			weather.sample_world(weather_clock, "aftermath", true)
		elif sun:
			sun.light_color = Color("ffd9a8")
			sun.light_energy = 1.1

func set_tsunami_damage(enabled: bool) -> void:
	_damaged = enabled

func advance_weather(delta: float, reduced: bool) -> void:
	if is_instance_valid(weather) and not place.view.has("dawn"):
		super(delta, reduced)

func is_tiled(at: Vector3) -> bool:
	return mood.floor[0] in ["porcelain_tile", "ivory_terrazzo", "antistatic_floor"] or carte.mark_at(at) in "~="

func _lamp(at: Vector3, tint: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.3
	add_child(light)
	lamps.append(light)
	return light

# --- walls, floors and ceilings --------------------------------------------

func height_of(index: int) -> float:
	return place.get("tall", mood.height) if index == 0 else minf(place.get("height", 99.0), carte.layers[index - 1].y - carte.layers[index].y - 0.3)

func _storey(index: int) -> void:
	var base: float = carte.layers[index].y
	var tall := height_of(index)
	var roofed: bool = index > 0 or not mood.get("open", false)
	var natural := is_instance_valid(_rock)
	# Floors: a hidden slab under rock, tiles elsewhere.
	for rect in carte.rectangles(index, func(mark: String, _c: Vector3i) -> bool: return mark not in Carte.PITS and mark not in "=-"):
		var box: Array[Vector3] = carte.rect_box(rect, index, -0.3, 0.0)
		if natural: _collide(box[0], box[1])
		else: _box(box[0], box[1], "floor", true)
	for rect in carte.rectangles(index, func(mark: String, _c: Vector3i) -> bool: return mark == "="):
		var box: Array[Vector3] = carte.rect_box(rect, index, -0.09, 0.0)
		_collide(box[0], box[1])
		for i in ceili(box[1].x / 0.15):
			_box(box[0] + Vector3(-box[1].x * 0.5 + 0.07 + i * 0.15, 0, 0), Vector3(0.035, 0.08, box[1].z), "acier")
		for side: float in [-1.0, 1.0]:
			_box(box[0] + Vector3(0, -0.06, side * (box[1].z * 0.5 - 0.05)), Vector3(box[1].x, 0.16, 0.08), "trim")
	for cell: Vector3i in carte.cells.get("-", []):
		if cell.z == index: _bridge(cell)
	if roofed and not natural:
		for rect in carte.rectangles(index, func(mark: String, c: Vector3i) -> bool: return mark != " " and not (index > 0 and carte.at(Vector3i(c.x, c.y, index - 1)) in ",|")):
			var box: Array[Vector3] = carte.rect_box(rect, index, tall, tall + 0.12)
			_box(box[0], box[1], "ceil", true)
	if natural:
		_rock_storey(index, tall, roofed)
	for rect in carte.rectangles(index, func(mark: String, _c: Vector3i) -> bool: return mark == "~"):
		var box: Array[Vector3] = carte.rect_box(rect, index, 0.02, 0.04)
		_box(box[0], box[1], "eau")
	for r in carte.size.y:
		for c in carte.size.x:
			var cell := Vector3i(c, r, index)
			var mark := carte.at(cell)
			var at := carte.world(cell)
			if mark in "123456789":
				_lintel(cell, tall)
			match mark:
				"#", "W":
					if not natural: _wall_from(cell, tall)
				"*", "!": _ceiling_lamp(cell, tall, mark == "!", roofed, natural)
				"^":
					_lamp(at + Vector3.UP * 0.7, Color("ff7a34"), 2.6, 7.5)
					for i in 7:
						_box(at + Vector3(_rng.randf_range(-0.4, 0.4), 0.05, _rng.randf_range(-0.4, 0.4)), Vector3(0.22, 0.1, 0.16), "braise" if i % 2 else "ombre", false, Basis(Vector3.UP, _rng.randf() * TAU))
				"o":
					if natural:
						_lump_column(at, tall)
					elif place.theme == "bains":
						_models.append({"model": "colonne", "pose": Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, tall / 6.0, 1.0)), at), "tint": Color.WHITE})
						_collide(at + Vector3.UP * tall * 0.5, Vector3(0.7, tall, 0.7))
					else:
						_box(at + Vector3.UP * tall * 0.5, Vector3(0.62, tall, 0.62), "wall", true)
						_box(at + Vector3.UP * 0.12, Vector3(0.74, 0.24, 0.74), "trim")
						_box(at + Vector3.UP * (tall - 0.12), Vector3(0.74, 0.24, 0.74), "trim")
				"n": _low_block(at, natural)
				"_":
					if natural or not roofed: _roof_stones(at, index, tall)
				"z":
					for i in 4:
						_box(at + Vector3(0, 0.008, -0.45 + i * 0.3), Vector3(1.1, 0.012, 0.12), "ambre" if not natural else "ombre", false, Basis(Vector3.UP, 0.5))
			if mark in ",|":
				_pit_edges(cell)
	for mark: String in ["z", "~", "=", "-"]:
		if carte.cells.has(mark) and not veils.has(mark):
			veils[mark] = []

## One square of a rope bridge: planks across the way, cords on both sides.
func _bridge(cell: Vector3i) -> void:
	var at := carte.world(cell)
	_collide(at + Vector3.DOWN * 0.05, Vector3(carte.CELL, 0.1, carte.CELL))
	var along_x := carte.at(cell + Vector3i.LEFT) == "-" or carte.at(cell + Vector3i.RIGHT) == "-"
	for i in 5:
		var turn := Basis.from_euler(Vector3(_rng.randf_range(-0.03, 0.03), _rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.03, 0.03)))
		_box(at + _turned(Vector3(-0.48 + i * 0.24, -0.02 + _rng.randf_range(-0.012, 0.012), 0), along_x), _turned(Vector3(0.19, 0.035, 1.02), along_x), "bois", false, turn)
	for side: float in [-1.0, 1.0]:
		_bar(at + _turned(Vector3(-0.6, -0.06, side * 0.44), along_x), at + _turned(Vector3(0.6, -0.06, side * 0.44), along_x), 0.045, 0.045, "terre")
		_bar(at + _turned(Vector3(-0.6, 1.02, side * 0.52), along_x), at + _turned(Vector3(0.0, 0.94, side * 0.54), along_x), 0.032, 0.032, "trim")
		_bar(at + _turned(Vector3(0.0, 0.94, side * 0.54), along_x), at + _turned(Vector3(0.6, 1.02, side * 0.52), along_x), 0.032, 0.032, "trim")
		_bar(at + _turned(Vector3(0.0, -0.05, side * 0.46), along_x), at + _turned(Vector3(0.0, 0.94, side * 0.54), along_x), 0.018, 0.018, "terre")
		var out := _turned(Vector3(0, 0, side * 0.60), along_x)
		_collide(at + out + Vector3.UP * 0.55, _turned(Vector3(carte.CELL, 1.1, 0.06), along_x))

func _rock_storey(index: int, tall: float, roofed: bool) -> void:
	for skin: ArrayMesh in Rock.new().build(carte, index, tall, roofed, hash(id) + index):
		if skin.get_surface_count() > 0:
			var node := MeshInstance3D.new()
			node.name = "Roche"
			node.mesh = skin
			node.material_override = _rock
			node.position.y = carte.layers[index].y
			add_child(node)
	for rect in carte.rectangles(index, func(mark: String, c: Vector3i) -> bool: return mark in "#%" or (mark == " " and _touches_open(c)), 8):
		var box: Array[Vector3] = carte.rect_box(rect, index, 0.0, tall)
		_collide(box[0], box[1])

func _touches_open(cell: Vector3i) -> bool:
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if carte.at(cell + Vector3i(dx, dy, 0)) not in " #%":
				return true
	return false

func _collide(at: Vector3, size3: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size3
	shape.position = at
	_body.add_child(shape)

func _joins(mark: String) -> bool:
	return mark in "#W123456789[]" or _is_door(mark)

func _is_door(mark: String) -> bool:
	return Carte.is_name(mark) and place.points.get(mark, {}).get("kind", "") == "exit"

## Half a square of wall towards each neighbour it meets. Openings stop short.
func _wall_from(cell: Vector3i, tall: float) -> void:
	var at := carte.world(cell)
	var met := false
	for side in Carte.SIDES:
		var other := carte.at(cell + Vector3i(side.x, side.y, 0))
		if not _joins(other):
			continue
		met = true
		# Two solid squares are drawn once, whole, by the first of them.
		var whole := other in "#W"
		if whole and (side == Vector2i.UP or side == Vector2i.LEFT):
			continue
		var length: float = carte.CELL * (1.0 if whole else 0.5)
		var pane := carte.at(cell) == "W" or other == "W"
		_panel(at + Vector3(side.x, 0, side.y) * length * 0.5, side.x != 0, length + (THIN if whole else THIN * 0.5), tall, pane)
	if not met:
		_box(at + Vector3.UP * tall * 0.5, Vector3(0.5, tall, 0.5), "wall", true)

func _panel(at: Vector3, along_x: bool, length: float, tall: float, pane: bool) -> void:
	var size3 := func(deep: float, high: float, extra := 0.0) -> Vector3:
		return Vector3(length + extra, high, deep) if along_x else Vector3(deep, high, length + extra)
	if pane:
		_box(at + Vector3.UP * 0.4, size3.call(THIN, 0.8), "wall")
		_box(at + Vector3.UP * (tall - 0.2), size3.call(THIN, 0.4), "wall")
		_box(at + Vector3.UP * (0.4 + tall * 0.5), size3.call(0.03, tall - 1.2), "verre")
		_box(at + Vector3.UP * 0.83, size3.call(THIN + 0.12, 0.06), "trim")
		_collide(at + Vector3.UP * tall * 0.5, size3.call(THIN, tall))
		_box(at + Vector3.UP * (0.4 + tall * 0.5), Vector3(0.07, tall - 1.2, 0.1) if along_x else Vector3(0.1, tall - 1.2, 0.07), "acier")
		return
	_box(at + Vector3.UP * tall * 0.5, size3.call(THIN, tall), "wall", true)
	_box(at + Vector3.UP * 0.07, size3.call(THIN + 0.05, 0.14), "trim")
	_box(at + Vector3.UP * (tall - 0.05), size3.call(THIN + 0.05, 0.10), "trim")

## Wall above an opening, with its two jambs.
func _lintel(cell: Vector3i, tall: float) -> void:
	if is_instance_valid(_rock):
		return
	var along := _along(cell)
	var at := carte.world(cell)
	var high := tall - DOOR
	_box(at + Vector3.UP * (DOOR + high * 0.5), _turned(Vector3(carte.CELL + 0.02, high, THIN), along), "wall", true)
	for side: float in [-1.0, 1.0]:
		_box(at + _turned(Vector3(side * 0.6, DOOR * 0.5, 0), along), _turned(Vector3(0.12, DOOR, THIN + 0.1), along), "trim")
	_box(at + Vector3.UP * (DOOR + 0.03), _turned(Vector3(1.32, 0.1, THIN + 0.1), along), "trim")

## True when the opening is cut in a wall that runs along X.
func _along(cell: Vector3i) -> bool:
	return carte.at(cell + Vector3i.LEFT) in "#W%" or carte.at(cell + Vector3i.RIGHT) in "#W%"

static func _turned(v: Vector3, along_x: bool) -> Vector3:
	return v if along_x else Vector3(v.z, v.y, v.x)

func _pit_edges(cell: Vector3i) -> void:
	var at := carte.world(cell)
	var deep: float = (carte.layers[cell.z].y - carte.layers[cell.z + 1].y - height_of(cell.z + 1)) if cell.z + 1 < carte.layers.size() else 9.0
	for side in Carte.SIDES:
		var mark := carte.at(cell + Vector3i(side.x, side.y, 0))
		if mark in ",|- ":
			continue
		var out := Vector3(side.x, 0, side.y)
		var along := side.y != 0
		_box(at + out * 0.58 + Vector3.DOWN * deep * 0.5, _turned(Vector3(carte.CELL, deep, 0.06), along), "wall" if deep < 2.0 else "ombre")
		if mark in "#W%":
			continue
		# Everyone stops at the rail; the rope passes over it.
		_collide(at + out * 0.62 + Vector3.UP * 0.55, _turned(Vector3(carte.CELL, 1.1, 0.06), along))
		for high: float in [0.55, 1.05]:
			_box(at + out * 0.62 + Vector3.UP * high, _turned(Vector3(carte.CELL, 0.045, 0.045), along), "trim")
		_box(at + out * 0.62 + Vector3.UP * 0.52, Vector3(0.05, 1.05, 0.05), "acier")

func _ceiling_lamp(cell: Vector3i, tall: float, red: bool, roofed: bool, natural: bool) -> void:
	var at := carte.world(cell)
	var high := minf(tall, 3.4)
	if natural or not roofed:
		# A work light on its stand: nobody wired these places.
		high = 1.7
		_box(at + Vector3.UP * 0.8, Vector3(0.06, 1.6, 0.06), "acier")
		for i in 3:
			_box(at + Vector3.UP * 0.12, Vector3(0.7, 0.04, 0.05), "acier", false, Basis(Vector3.UP, i * TAU / 3))
		_box(at + Vector3.UP * 1.66, Vector3(0.34, 0.22, 0.12), "alarme" if red else "tube")
	elif place.get("lustres", false) and not red:
		high = tall - 0.5
		_models.append({"model": "lustre", "pose": Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.25), at + Vector3.UP * tall), "tint": Color.WHITE})
	elif red:
		_box(at + Vector3.UP * (tall - 0.1), Vector3(0.3, 0.16, 0.3), "alarme")
	else:
		_box(at + Vector3.UP * (tall - 0.05), Vector3(1.1, 0.08, 0.26), "acier")
		_box(at + Vector3.UP * (tall - 0.10), Vector3(1.02, 0.03, 0.18), "tube")
		if tall > 4.0:
			_box(at + Vector3.UP * (tall - 0.8), Vector3(0.02, 1.4, 0.02), "acier")
	_lamp(at + Vector3.UP * (high - 0.35), Color("ff5a40") if red else Color(mood.lamp), 1.1 if red else (2.2 if natural else 2.3), 8.5 if tall < 5.0 else 11.0)

# --- what a trade leaves on its walls and ceilings --------------------------

## Items hung on the walls of each family, the lower strip, then the ceiling.
const HABITS := {
	"bureaux": [["panneau", "cadre", "prise", "aeration", "horloge", "panneau"], "joints", "dalles"],
	"condamne": [["prise", "aeration", "cable", "arrache", "panneau"], "joints", "poutres"],
	"technique": [["coffret", "tuyau", "aeration", "extincteur", "panneau", "coffret"], "bande", "gaines"],
	"salons": [["cadre", "applique", "miroir", "cadre", "applique"], "boiserie", "caissons"],
	"clinique": [["rail", "panneau", "distributeur", "horloge", "rail"], "main", "dalles"],
	"labo": [["coffret", "panneau", "rail", "aeration", "distributeur"], "bande", "gaines"],
	"direction": [["cadre", "applique", "cadre", "prise"], "boiserie", "caissons"],
	"musee": [["cadre", "applique", "cadre", "cadre"], "boiserie", "caissons"],
	"parking": [["tuyau", "extincteur", "coffret", "panneau"], "zebre", "gaines"],
	"hall": [["applique", "cadre", "applique"], "boiserie", "caissons"],
	"liaison": [["tuyau", "cable", "coffret", "arrache"], "bande", "gaines"],
	"terrasse": [["aeration", "tuyau", "coffret"], "joints", ""],
	"hesperie": [["cadre", "applique", "arrache", "miroir", "cadre"], "boiserie", "poutres"],
	"bains": [["tuyau", "miroir", "aeration", "tuyau"], "main", "poutres"],
	"conduites": [["tuyau", "tuyau", "coffret", "cable"], "bande", "gaines"],
	"station": [["arrache", "coffret", "tuyau", "cable", "arrache"], "bande", "gaines"],
	"bunker": [["coffret", "aeration", "panneau", "rail", "extincteur"], "bande", "gaines"],
	"chambre": [["cable", "applique", "cadre", "aeration"], "joints", "poutres"]}

func _dress(index: int) -> void:
	var habit: Array = HABITS.get(place.theme, [])
	if habit.is_empty():
		return
	var tall := height_of(index)
	for r in carte.size.y:
		for c in carte.size.x:
			var cell := Vector3i(c, r, index)
			var mark := carte.at(cell)
			if mark in " #W%[]" or mark in "123456789":
				continue
			var at := carte.world(cell)
			if not habit[2].is_empty() and mark not in ",|":
				_dress_ceiling(at, cell, tall, habit[2])
			for side in Carte.SIDES:
				if carte.at(cell + Vector3i(side.x, side.y, 0)) != "#":
					continue
				# Local frame of the wall: +X along it, +Z into the room.
				var pose := Basis(Vector3.UP, atan2(-side.x, -side.y))
				var face := at + Vector3(side.x, 0, side.y) * (carte.CELL - THIN * 0.5)
				var along := pose.x
				var reach := Vector2.ZERO
				for i in 2:
					var next := carte.at(cell + Vector3i(side.x, side.y, 0) + Vector3i(roundi(along.x), 0, 0) * (i * 2 - 1) + Vector3i(0, roundi(along.z), 0) * (i * 2 - 1))
					reach[i] = 0.6 if _joins(next) else 0.0
					# In a corner the wall goes on past the square, up to the other face.
					if reach[i] > 0.0 and carte.at(cell + Vector3i(roundi(along.x), roundi(along.z), 0) * (i * 2 - 1)) in "#W":
						reach[i] = carte.CELL - THIN * 0.5
				if reach == Vector2.ZERO:
					continue
				_dress_foot(face + along * (reach.y - reach.x) * 0.5, pose, tall, habit[1], c + r, reach.x + reach.y, face)
				if reach.x + reach.y < 1.0:
					continue
				var busy := Carte.is_name(mark) or (Furniture.KEYS.has(mark) and Furniture.solid_height(Furniture.KEYS[mark]) > 1.2)
				if not busy and (hash(id) + c * 7 + r * 13 + side.x * 3 + side.y * 5) % 5 < 2:
					_hang_item(face, pose, tall, habit[0][_rng.randi() % habit[0].size()])

func _on_wall(face: Vector3, pose: Basis, at: Vector3, size3: Vector3, finish: String) -> void:
	_box(face + pose * at, size3, finish, false, pose)

func _dress_foot(face: Vector3, pose: Basis, tall: float, look: String, step: int, wide: float, middle: Vector3) -> void:
	match look:
		"joints":
			_on_wall(middle, pose, Vector3(0, tall * 0.5, 0.002), Vector3(0.012, tall - 0.24, 0.008), "joint")
			_on_wall(face, pose, Vector3(0, 1.02, 0.004), Vector3(wide, 0.010, 0.008), "joint")
		"bande":
			_on_wall(face, pose, Vector3(0, 0.62, 0.006), Vector3(wide, 1.0, 0.012), "accent")
			_on_wall(face, pose, Vector3(0, 1.15, 0.010), Vector3(wide, 0.05, 0.02), "trim")
		"zebre":
			_on_wall(face, pose, Vector3(0, 0.55, 0.006), Vector3(wide, 0.34, 0.012), "trim" if step % 2 else "noir")
		"main":
			_on_wall(face, pose, Vector3(0, 0.94, 0.07), Vector3(wide, 0.07, 0.05), "bois")
			_on_wall(face, pose, Vector3(0, 0.90, 0.03), Vector3(0.05, 0.05, 0.08), "acier")
			_on_wall(face, pose, Vector3(0, 1.72, 0.005), Vector3(wide, 0.05, 0.010), "trim")
		"boiserie":
			_on_wall(face, pose, Vector3(0, 0.56, 0.015), Vector3(wide, 0.86, 0.03), "bois")
			_on_wall(face, pose, Vector3(0, 0.56, 0.035), Vector3(wide - 0.28, 0.58, 0.014), "bois")
			_on_wall(face, pose, Vector3(0, 1.02, 0.03), Vector3(wide, 0.06, 0.06), "trim")

func _dress_ceiling(at: Vector3, cell: Vector3i, tall: float, look: String) -> void:
	var top := at + Vector3.UP * tall
	match look:
		"dalles":
			for i in 2:
				_box(top + Vector3(-0.3 + i * 0.6, -0.006, 0), Vector3(0.012, 0.012, 1.2), "joint")
				_box(top + Vector3(0, -0.006, -0.3 + i * 0.6), Vector3(1.2, 0.012, 0.012), "joint")
		"poutres":
			if cell.x % 4 == 0:
				_box(top + Vector3.DOWN * 0.13, Vector3(0.26, 0.26, 1.2), "bois" if place.theme in ["hesperie", "bains"] else "ceil")
		"caissons":
			if cell.x % 3 == 0: _box(top + Vector3.DOWN * 0.07, Vector3(0.14, 0.14, 1.2), "bois")
			if cell.y % 3 == 0: _box(top + Vector3.DOWN * 0.07, Vector3(1.2, 0.14, 0.14), "bois")
		"gaines":
			if cell.x % 5 == 0:
				_box(top + Vector3.DOWN * 0.12, Vector3(0.2, 0.24, 1.2), "ceil")
			if cell.y % 6 == 2:
				_box(top + Vector3(0, -0.42, 0.1), Vector3(1.2, 0.3, 0.46), "acier")
				_box(top + Vector3(0.58, -0.42, 0.1), Vector3(0.05, 0.36, 0.52), "trim")
			elif cell.y % 6 == 4:
				for i in 3:
					_box(top + Vector3(0, -0.32, -0.2 + i * 0.14), Vector3(1.2, 0.06, 0.06), ["accent", "trim", "noir"][i])

func _hang_item(face: Vector3, pose: Basis, tall: float, item: String) -> void:
	var seed := _rng.randi()
	match item:
		"cadre":
			var wide := 0.62 + 0.3 * float(seed % 3) * 0.5
			_on_wall(face, pose, Vector3(0, 1.72, 0.02), Vector3(wide + 0.1, 0.74, 0.04), "trim")
			_on_wall(face, pose, Vector3(0, 1.72, 0.045), Vector3(wide, 0.64, 0.01), "blanc")
			_on_wall(face, pose, Vector3(0, 1.62, 0.052), Vector3(wide * 0.72, 0.20, 0.01), ["accent", "tissu", "feuille"][seed % 3])
			_on_wall(face, pose, Vector3(-wide * 0.12, 1.80, 0.052), Vector3(wide * 0.38, 0.18, 0.01), ["tissu", "pierre", "accent"][seed % 3])
		"panneau":
			_on_wall(face, pose, Vector3(0, 1.62, 0.02), Vector3(0.96, 0.7, 0.03), "bois")
			for i in 5:
				_on_wall(face, pose, Vector3(-0.34 + 0.17 * i, 1.60 + 0.06 * ((seed >> i) % 4 - 1.5), 0.042), Vector3(0.14, 0.2, 0.006), ["papier", "blanc", "papier", "accent", "blanc"][(i + seed) % 5])
		"prise":
			for i in 2:
				_on_wall(face, pose, Vector3(-0.08 + 0.16 * i, 0.36, 0.008), Vector3(0.09, 0.09, 0.016), "blanc")
			_on_wall(face, pose, Vector3(0.4, 1.12, 0.008), Vector3(0.08, 0.12, 0.016), "blanc")
		"aeration":
			_on_wall(face, pose, Vector3(0, tall - 0.5, 0.02), Vector3(0.66, 0.36, 0.04), "acier")
			for i in 5:
				_on_wall(face, pose, Vector3(0, tall - 0.62 + 0.06 * i, 0.043), Vector3(0.56, 0.025, 0.01), "ombre")
		"horloge":
			_on_wall(face, pose, Vector3(0, 2.22, 0.03), Vector3(0.34, 0.34, 0.05), "noir")
			_on_wall(face, pose, Vector3(0, 2.22, 0.058), Vector3(0.28, 0.28, 0.01), "blanc")
			_on_wall(face, pose, Vector3(0, 2.27, 0.066), Vector3(0.016, 0.11, 0.006), "ombre")
			_on_wall(face, pose, Vector3(0.035, 2.21, 0.066), Vector3(0.08, 0.016, 0.006), "ombre")
		"coffret":
			_on_wall(face, pose, Vector3(0, 1.62, 0.09), Vector3(0.6, 0.8, 0.18), "acier")
			_on_wall(face, pose, Vector3(0, 1.62, 0.185), Vector3(0.52, 0.72, 0.012), "accent")
			_on_wall(face, pose, Vector3(0.18, 1.62, 0.2), Vector3(0.03, 0.12, 0.03), "noir")
			_on_wall(face, pose, Vector3(-0.14, 1.88, 0.195), Vector3(0.05, 0.05, 0.02), ["vert", "ambre", "vert"][seed % 3])
			_on_wall(face, pose, Vector3(0, (tall + 2.02) * 0.5, 0.06), Vector3(0.05, tall - 2.02, 0.05), "noir")
		"tuyau":
			for i in 2 + seed % 2:
				var x := -0.24 + 0.2 * i
				_on_wall(face, pose, Vector3(x, tall * 0.5, 0.11), Vector3(0.09, tall, 0.09), ["acier", "trim", "accent"][i])
				_on_wall(face, pose, Vector3(x, 0.7, 0.10), Vector3(0.14, 0.05, 0.16), "noir")
				_on_wall(face, pose, Vector3(x, tall - 0.6, 0.10), Vector3(0.14, 0.05, 0.16), "noir")
		"cable":
			_on_wall(face, pose, Vector3(0, tall - 0.34, 0.03), Vector3(1.2, 0.05, 0.04), "noir")
			_on_wall(face, pose, Vector3(0.2, tall * 0.62, 0.03), Vector3(0.03, tall * 0.55, 0.03), "noir")
		"extincteur":
			_on_wall(face, pose, Vector3(0, 1.0, 0.11), Vector3(0.17, 0.48, 0.17), "rouge")
			_on_wall(face, pose, Vector3(0, 1.28, 0.11), Vector3(0.07, 0.10, 0.07), "noir")
			_on_wall(face, pose, Vector3(0, 1.72, 0.01), Vector3(0.24, 0.24, 0.014), "rouge")
			_on_wall(face, pose, Vector3(0, 1.72, 0.02), Vector3(0.07, 0.15, 0.008), "blanc")
		"applique":
			_on_wall(face, pose, Vector3(0, 2.02, 0.05), Vector3(0.10, 0.22, 0.10), "trim")
			_on_wall(face, pose, Vector3(0, 2.22, 0.10), Vector3(0.20, 0.22, 0.16), "tube")
		"miroir":
			_on_wall(face, pose, Vector3(0, 1.62, 0.02), Vector3(0.7, 1.06, 0.04), "trim")
			_on_wall(face, pose, Vector3(0, 1.62, 0.045), Vector3(0.6, 0.96, 0.01), "acier")
		"rail":
			_on_wall(face, pose, Vector3(0, 1.5, 0.03), Vector3(1.1, 0.12, 0.05), "acier")
			for i in 3:
				_on_wall(face, pose, Vector3(-0.36 + i * 0.34, 1.50, 0.08), Vector3(0.10, 0.10, 0.06), ["blanc", "vert", "ambre"][(i + seed) % 3] if i == 1 else "blanc")
		"distributeur":
			_on_wall(face, pose, Vector3(0, 1.42, 0.07), Vector3(0.2, 0.34, 0.14), "blanc")
			_on_wall(face, pose, Vector3(0, 1.36, 0.145), Vector3(0.12, 0.10, 0.01), "accent")
		"arrache":
			for i in 3:
				_on_wall(face, pose, Vector3(-0.3 + 0.26 * i, 1.7 - 0.22 * ((seed >> i) % 3), 0.006), Vector3(0.30, 0.62 + 0.2 * ((seed >> (i + 2)) % 3), 0.006), "pierre")
			_on_wall(face, pose, Vector3(0.1, 0.03, 0.2), Vector3(0.7, 0.04, 0.34), "pierre")

# --- furniture and models --------------------------------------------------

func _furnish() -> void:
	for mark: String in carte.cells:
		if not Furniture.KEYS.has(mark):
			continue
		var kind: String = Furniture.KEYS[mark]
		for cell: Vector3i in carte.cells[mark]:
			var side := carte.leaning(cell)
			var at := carte.world(cell) + (Vector3(side.x, 0, side.y) * 0.32 if not is_instance_valid(_rock) else Vector3.ZERO)
			var pose := Basis(Vector3.UP, atan2(side.x, side.y)) if side != Vector2i.ZERO else Basis(Vector3.UP, (hash(cell) % 4) * PI * 0.5)
			if kind in ["papiers", "flaque", "gravats", "eboulis"]:
				continue
			var tall := Furniture.solid_height(kind)
			var shape := Furniture.sculpted(kind, place.theme)
			if not shape.is_empty():
				at = carte.world(cell) + Vector3(side.x, 0, side.y) * shape[1]
				_models.append({"model": shape[0], "pose": Transform3D(pose, at), "tint": Color(mood.cloth).lightened(0.25) if kind == "fauteuil" else Color.WHITE})
			elif Furniture.BOXES.has(kind):
				for part: Array in Furniture.BOXES[kind].slice(1):
					_box(at + pose * Vector3(part[0], part[1], part[2]), Vector3(part[3], part[4], part[5]), part[6], false, pose)
			else:
				# Cars take several squares: only the first letter of a block carries one.
				if kind == "voiture":
					if carte.at(cell + Vector3i.LEFT) == mark or carte.at(cell - Vector3i(0, 1, 0)) == mark:
						continue
					var wide := carte.at(cell + Vector3i.RIGHT) == mark and carte.at(cell + Vector3i(2, 0, 0)) == mark
					at = carte.world(cell) + (Vector3(1.2, 0, 0.6) if wide else Vector3(0.6, 0, 1.2))
					pose = Basis(Vector3.UP, PI * 0.5 if wide else 0.0)
					_collide(at + Vector3.UP * 0.7, _turned(Vector3(4.2, 1.4, 1.8), wide))
					_models.append({"model": kind, "pose": Transform3D(pose, at), "tint": [Color("9fb0b6"), Color("b0443a"), Color("d8d6cc"), Color("39505c"), Color("c39a45")][hash(cell) % 5]})
					continue
				pose = Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.15))
				_models.append({"model": kind, "pose": Transform3D(pose, at), "tint": Color.WHITE})
			_collide(at + Vector3.UP * tall * 0.5, Vector3(1.1, tall, 1.1))

func _multi_models() -> void:
	var groups := {}
	for entry in _models:
		if not groups.has(entry.model):
			groups[entry.model] = []
		groups[entry.model].append(entry)
	for kind: String in groups:
		var scene: Node = load(SHAPES + kind + ".glb").instantiate()
		for source: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.use_colors = true
			multi.mesh = source.mesh
			multi.instance_count = groups[kind].size()
			for i in groups[kind].size():
				multi.set_instance_transform(i, groups[kind][i].pose * source.transform)
				multi.set_instance_color(i, groups[kind][i].tint if source.name == "Body" else Color.WHITE)
			var node := MultiMeshInstance3D.new()
			node.name = "Modele_" + kind
			node.multimesh = multi
			node.material_override = _materials["roche"] if Furniture.MODELS.get(kind, ["", ""])[1] == "roche" else _skin(source.mesh)
			if source.name == "Glow":
				node.material_override.emission_enabled = true
				node.material_override.emission = Color(mood.lamp if kind == "lustre" else "8effe0")
				node.material_override.emission_energy_multiplier = 2.2
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
		scene.free()

## Imported vertex colours need to be told that they are the albedo.
static func _skin(mesh: Mesh) -> StandardMaterial3D:
	var material: StandardMaterial3D = mesh.surface_get_material(0).duplicate()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = false
	return material

## One sculpted landmark: [model, letter, turn, scale, offset].
func _shape(entry: Array) -> void:
	var scene: Node3D = load(SHAPES + entry[0] + ".glb").instantiate()
	scene.name = "Repere_" + entry[0]
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		part.material_override = _materials["roche"] if Furniture.MODELS.get(entry[0], ["", ""])[1] == "roche" else preload("res://content/descente/menace.gd").hide_of(part.mesh, "E10") if entry[0] == "e10" else _skin(part.mesh)
	add_child(scene)
	scene.position = (carte.anchors[entry[1]] if entry[1] is String else Vector3.ZERO) + (Vector3(entry[4][0], entry[4][1], entry[4][2]) if entry.size() > 4 else Vector3.ZERO)
	scene.rotation.y = entry[2]
	scene.scale = Vector3.ONE * float(entry[3])

## A model from the rescue, shop or flat catalogues, standing at a point.
func stand(model: String, at: Vector3, turn: float) -> Node3D:
	if model in ["pavillon", "relais", "cairn", "rotor", "combine"]:
		var piece: Node3D = load(SHAPES + model + ".glb").instantiate()
		for part: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			part.material_override = _materials["roche"] if model == "cairn" else _skin(part.mesh)
		add_child(piece)
		piece.position = at
		piece.rotation.y = turn
		return piece
	for catalogue: GDScript in CATALOGUES:
		if catalogue.MODELS.has(model):
			var node: Node3D = catalogue.instantiate(model)
			if node:
				add_child(node)
				node.position = at
				node.rotation.y = turn
			return node
	return null

# --- doors, barriers and rubble ---------------------------------------------

## Outward side of an exit, towards the outside of the drawing.
func outward(cell: Vector3i) -> Vector2i:
	for side in Carte.SIDES:
		if carte.at(cell + Vector3i(side.x, side.y, 0)) == " ":
			return side
	return carte.leaning(cell)

func _doors() -> void:
	for mark: String in place.points:
		var point: Dictionary = place.points[mark]
		if point.kind != "exit" or not carte.anchors.has(mark):
			continue
		var cell: Vector3i = carte.cells[mark][0]
		var side := outward(cell)
		if side == Vector2i.ZERO:
			continue
		var out := Vector3(side.x, 0, side.y)
		var along := side.y != 0
		var at: Vector3 = carte.anchors[mark] + out * 0.42
		var yaw := atan2(-out.x, -out.z)
		_collide(at + Vector3.UP * 1.3, _turned(Vector3(1.4, 2.6, 0.14), along))
		if point.get("bare", false):
			continue
		if is_instance_valid(_rock):
			_box(at + out * 0.25 + Vector3.UP * 1.2, _turned(Vector3(1.9, 2.9, 0.3), along), "ombre")
			for i in 2:
				_box(at + Vector3.UP * 1.1 + _turned(Vector3(-0.75 + 1.5 * i, 0, 0), along), Vector3(0.1, 2.3, 0.1), "bois")
			_box(at + Vector3.UP * 2.28, _turned(Vector3(1.75, 0.14, 0.14), along), "bois")
		else:
			_lintel(cell, height_of(cell.z))
			_box(at + Vector3.UP * DOOR * 0.5, _turned(Vector3(1.16, DOOR, 0.08), along), "accent")
			_box(at - out * 0.06 + Vector3.UP * 1.02, _turned(Vector3(0.8, 0.07, 0.05), along), "acier")
			_box(at - out * 0.05 + Vector3.UP * 0.2, _turned(Vector3(1.0, 0.24, 0.02), along), "acier")
			_box(at - out * 0.05 + Vector3.UP * 1.62, _turned(Vector3(0.3, 0.42, 0.02), along), "verre")
			for wall: float in [-1.0, 1.0]:
				# No jamb across an open side of the threshold.
				if carte.walkable(carte.at(cell + (Vector3i(int(wall), 0, 0) if along else Vector3i(0, int(wall), 0)))):
					continue
				_box(carte.anchors[mark] + out * 0.2 + _turned(Vector3(wall * 0.62, DOOR * 0.5, 0), along), _turned(Vector3(0.1, DOOR, 0.5), along), "wall", true)
		_sign(carte.anchors[mark] - out * 0.16 + Vector3.UP * 2.62, yaw, point.get("sign", "SORTIE"), maxf(1.3, point.get("sign", "SORTIE").length() * 0.17 + 0.3))
	for entry: Array in place.get("signs", []):
		var cell: Vector3i = carte.cells[entry[0]][0]
		var side := carte.leaning(cell)
		var out := Vector3(side.x, 0, side.y)
		_sign(carte.world(cell) + out * (1.05 - THIN * 0.7) + Vector3.UP * entry[2] if entry.size() > 2 else carte.world(cell) + out * 1.04 + Vector3.UP * 2.05, atan2(-out.x, -out.z), entry[1], entry[1].length() * 0.17 + 0.3)

func _gates() -> void:
	for mark: String in place.get("gates", {}):
		var data: Dictionary = place.gates[mark]
		for cell: Vector3i in carte.cells.get(mark, []):
			var node := StaticBody3D.new()
			node.name = "Porte" + mark
			add_child(node)
			node.position = carte.world(cell)
			var along := _along(cell)
			var look: String = data.get("look", "porte")
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = _turned(Vector3(carte.CELL, DOOR, 0.5 if look == "gravats" else 0.16), along)
			shape.position.y = DOOR * 0.5
			node.add_child(shape)
			var parts: Array = {
				"porte": [[0, 1.12, 0, 1.12, 2.22, 0.07, "accent"], [0.4, 1.05, -0.07, 0.16, 0.05, 0.06, "acier"], [0.4, 1.05, 0.07, 0.16, 0.05, 0.06, "acier"], [0, 1.62, 0, 0.3, 0.42, 0.085, "verre"], [0, 0.2, 0, 1.0, 0.24, 0.085, "acier"]],
				"volet": [[0, 0.32, 0, 1.18, 0.6, 0.06, "acier"], [0, 0.95, 0.01, 1.18, 0.6, 0.06, "acier"], [0, 1.58, 0, 1.18, 0.6, 0.06, "acier"], [0, 2.05, 0.01, 1.18, 0.36, 0.06, "acier"], [0, 0.05, 0, 1.18, 0.1, 0.12, "trim"]],
				"grille": [[-0.5, 1.1, 0, 0.05, 2.2, 0.05, "acier"], [-0.25, 1.1, 0, 0.05, 2.2, 0.05, "acier"], [0, 1.1, 0, 0.05, 2.2, 0.05, "acier"], [0.25, 1.1, 0, 0.05, 2.2, 0.05, "acier"], [0.5, 1.1, 0, 0.05, 2.2, 0.05, "acier"], [0, 0.2, 0, 1.16, 0.08, 0.08, "trim"], [0, 1.9, 0, 1.16, 0.08, 0.08, "trim"]],
				"casiers": [[-0.29, 1.0, 0, 0.56, 2.0, 0.5, "accent"], [0.29, 0.95, 0.06, 0.56, 1.9, 0.5, "accent"], [0, 2.1, 0, 1.1, 0.18, 0.5, "bois"]],
				"gravats": []}[look]
			for part: Array in parts:
				var piece := MeshInstance3D.new()
				piece.mesh = _meshes["box"]
				piece.scale = Vector3(part[3], part[4], part[5])
				piece.position = Vector3(part[0], part[1], part[2])
				piece.material_override = _materials[part[6]]
				node.add_child(piece)
			if look == "gravats":
				Ruins._chunk(0)
				for i in 26:
					var stone := MeshInstance3D.new()
					stone.mesh = _stone(i)
					var s := _rng.randf_range(0.35, 0.75)
					stone.scale = Vector3(s, s * 0.7, s * 0.9)
					stone.position = Vector3(_rng.randf_range(-0.42, 0.42), 0.16 + 0.31 * floori(i / 4.0), _rng.randf_range(-0.2, 0.2))
					stone.rotation = Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5))
					stone.material_override = _materials["roche"] if is_instance_valid(_rock) else _rubble_stone()
					node.add_child(stone)
			elif not along:
				for child in node.get_children():
					if child is MeshInstance3D:
						child.position = Vector3(child.position.z, child.position.y, child.position.x)
						child.rotation.y = PI * 0.5
			if not gates.has(mark):
				gates[mark] = []
			gates[mark].append({"node": node, "shape": shape, "look": look, "along": along, "home": node.position})
		var done: bool = data.fact in _facts
		if done != data.get("shut", false):
			move_gate(mark, true, 0.0)

static var _stones: Array[ArrayMesh] = []
static func _stone(i: int) -> ArrayMesh:
	if _stones.is_empty():
		for n in 5:
			_stones.append(Ruins._chunk(911 + n))
	return _stones[i % 5]

var _broken: ShaderMaterial
func _rubble_stone() -> ShaderMaterial:
	if not _broken:
		_broken = ShaderMaterial.new()
		_broken.shader = preload("res://shaders/rubble.gdshader")
		_broken.set_shader_parameter("surface", _library.get_surface("salt_concrete").albedo_texture)
		_broken.set_shader_parameter("tint", Color("a9a49b"))
	return _broken

## Opens or closes every opening drawn with this figure.
func move_gate(mark: String, open: bool, seconds := 0.9) -> void:
	if open: carte.open_gate(mark)
	else: carte.close_gate(mark)
	for gate: Dictionary in gates.get(mark, []):
		gate.shape.disabled = open
		var aim: Vector3 = gate.home
		if open:
			match gate.look:
				"porte", "casiers": aim += _turned(Vector3(1.12, 0, 0.30 if gate.look == "casiers" else 0.0), gate.along)
				"volet", "grille": aim += Vector3.UP * (DOOR - 0.12)
				"gravats": aim += Vector3.DOWN * 1.95
		if seconds <= 0.0 or not is_inside_tree():
			gate.node.position = aim
		else:
			create_tween().set_trans(Tween.TRANS_QUAD).tween_property(gate.node, "position", aim, seconds)

func _trading_walls() -> void:
	for turn in 2:
		var screen := _screens[turn]
		screen.name = "Cloisons%d" % turn
		add_child(screen)
		var body := StaticBody3D.new()
		screen.add_child(body)
		_trades.append(body)
		for cell: Vector3i in carte.cells.get("[]"[turn], []):
			var tall := height_of(cell.z)
			var along := carte.at(cell + Vector3i.LEFT) in "#W[]" or carte.at(cell + Vector3i.RIGHT) in "#W[]"
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = _turned(Vector3(carte.CELL + 0.02, tall, THIN), along)
			shape.position = carte.world(cell) + Vector3.UP * tall * 0.5
			body.add_child(shape)
			for part: Array in [[tall * 0.5, tall, THIN, "wall"], [0.07, 0.14, THIN + 0.05, "trim"], [tall - 0.05, 0.1, THIN + 0.05, "trim"]]:
				var piece := MeshInstance3D.new()
				piece.mesh = _meshes["box"]
				piece.scale = _turned(Vector3(carte.CELL + 0.02, part[1], part[2]), along)
				piece.position = carte.world(cell) + Vector3.UP * part[0]
				piece.material_override = _materials[part[3]]
				screen.add_child(piece)
	set_shift(0)

## The two sets of partitions never stand together.
func set_shift(value: int) -> void:
	carte.set_shift(value)
	for turn in 2:
		_screens[turn].visible = turn == value
		_trades[turn].collision_layer = 1 if turn == value else 0

func _rubble() -> void:
	var cuts := []
	if not is_instance_valid(_rock):
		for index in carte.layers.size():
			for mark: String in ["%", "_"]:
				for cell: Vector3i in carte.cells.get(mark, []):
					if cell.z != index or carte.at(cell + Vector3i.LEFT) == mark:
						continue
					var last := cell
					while carte.at(last + Vector3i.RIGHT) == mark:
						last += Vector3i.RIGHT
					var a := carte.world(cell)
					var b := carte.world(last)
					for side: Array in [[cell, -1], [last, 1]]:
						if carte.at(side[0] + Vector3i(side[1], 0, 0)) not in "#W%_" and mark == "%":
							for i in 9:
								_loose(carte.world(side[0]) + Vector3(side[1] * (0.42 + _rng.randf() * 0.2), 0.25 + i * height_of(index) * 0.115, _rng.randf_range(-0.2, 0.2)), Vector3(0.8, 0.5, 1.0), true)
					cuts.append([index, [Vector2(a.x - 0.6, a.z), Vector2(b.x + 0.6, b.z), CRAWL if mark == "_" else 0.0]])
	for index in carte.layers.size():
		var mine := cuts.filter(func(cut: Array) -> bool: return cut[0] == index).map(func(cut: Array) -> Array: return cut[1])
		if mine.is_empty():
			continue
		var heap: Node3D = Ruins.new()
		add_child(heap)
		heap.position.y = carte.layers[index].y
		heap.wall_off(_library, mine, hash(id) + index, height_of(index))
		heap.set_damage(true)
		heap.set_process(false)
	for cell: Vector3i in carte.cells.get("x", []):
		_heap(carte.world(cell))

func _heap(at: Vector3) -> void:
	for i in 13:
		var s := _rng.randf_range(0.3, 0.8) * (1.0 - i * 0.03)
		_loose(at + Vector3(_rng.randf_range(-0.35, 0.35), 0.12 + i * 0.075, _rng.randf_range(-0.35, 0.35)), Vector3(s, s * 0.6, s * 0.85))
	_collide(at + Vector3.UP * 0.55, Vector3(1.1, 1.1, 1.1))

func _loose(at: Vector3, size3: Vector3, level_pose := false) -> void:
	var stone := MeshInstance3D.new()
	stone.mesh = _stone(_rng.randi())
	stone.position = at
	stone.basis = Basis.from_euler(Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4)) * (0.2 if level_pose else 1.0)).scaled_local(size3)
	stone.material_override = _materials["roche"] if is_instance_valid(_rock) else _rubble_stone()
	add_child(stone)

func _low_block(at: Vector3, natural: bool) -> void:
	if natural:
		_loose(at + Vector3.UP * 0.4, Vector3(1.15, 0.95, 1.1), true)
		_collide(at + Vector3.UP * 0.42, Vector3(1.05, 0.85, 1.05))
	else:
		_box(at + Vector3.UP * 0.5, Vector3(1.2, 1.0, 0.3), "wall", true)
		_box(at + Vector3.UP * 1.02, Vector3(1.24, 0.06, 0.38), "trim")

func _lump_column(at: Vector3, tall: float) -> void:
	for i in 7:
		var s := 1.05 - 0.22 * sin(PI * i / 6.0)
		_loose(at + Vector3.UP * (tall * i / 6.0), Vector3(s, tall / 4.4, s))
	_collide(at + Vector3.UP * tall * 0.5, Vector3(0.85, tall, 0.85))

func _roof_stones(at: Vector3, index: int, tall: float) -> void:
	var high := minf(tall, 3.4) - CRAWL
	_collide(at + Vector3.UP * (CRAWL + high * 0.5), Vector3(carte.CELL, high, carte.CELL))
	for i in 4:
		_loose(at + Vector3(_rng.randf_range(-0.2, 0.2), CRAWL + 0.42 + i * high * 0.26, _rng.randf_range(-0.2, 0.2)), Vector3(1.6, 0.85, 1.6), true)

func _wear() -> void:
	var kit := DamageKit.new(hash(id) % 900 + 40)
	var index := 0
	for mark: String in ["q", "a", "i"]:
		for cell: Vector3i in carte.cells.get(mark, []):
			var at := carte.world(cell)
			match mark:
				"q": kit.scatter(at + Vector3.UP * 0.01, Vector2(1.5, 1.4), 11, "paper")
				"a": kit.stain(at + Vector3.UP * (0.013 + 0.0004 * index), Vector2(1.7, 1.5))
				"i": kit.scatter(at, Vector2(1.5, 1.5), 16, "concrete")
			index += 1
	kit.flush(_debris)

# --- announced dangers ------------------------------------------------------

## A flat veil over every square of a danger. Phase 0 hidden, 1 announced, 2 live.
func veil(mark: String, look: String, phase: int, strength: float) -> void:
	if not veils.has(mark):
		return
	if look == "rafale":
		_gust(mark, phase)
		return
	if veils[mark].is_empty():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = _meshes["box"]
		multi.instance_count = carte.cells[mark].size()
		var node := MultiMeshInstance3D.new()
		node.name = "Danger_" + mark
		node.multimesh = multi
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.emission_enabled = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		node.material_override = material
		add_child(node)
		veils[mark] = [node, material]
	var node: MultiMeshInstance3D = veils[mark][0]
	node.visible = phase > 0
	if phase == 0:
		return
	var tint: Color = {"eau": Color("5fa6a8"), "vapeur": Color("dfe8e4"), "machine": Color("ffb04a"), "secousse": Color("d8b48a"), "pression": Color("ff5a3a")}[look]
	var high: float = {"eau": 0.9, "vapeur": 2.1, "machine": 1.4, "secousse": 0.25, "pression": 1.8}[look]
	var live := phase == 2
	veils[mark][1].albedo_color = Color(tint, (0.55 if live else 0.14 + 0.12 * strength))
	veils[mark][1].emission = tint
	veils[mark][1].emission_energy_multiplier = 0.7 if live else 0.25
	for i in carte.cells[mark].size():
		var at: Vector3 = carte.world(carte.cells[mark][i])
		var tall := high * (strength * (0.8 + 0.2 * sin(i * 1.7 + strength * 9.0)) if live else 0.04)
		node.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(1.19, maxf(tall, 0.03), 1.19)), at + Vector3.UP * (tall * 0.5 + 0.05)))

## Wind across a rope bridge: thin streaks while it rises, a wall of them after.
func _gust(mark: String, phase: int) -> void:
	if veils[mark].is_empty():
		var area := AABB(carte.world(carte.cells[mark][0]), Vector3.ZERO)
		for cell: Vector3i in carte.cells[mark]:
			area = area.expand(carte.world(cell))
		var streaks := CPUParticles3D.new()
		streaks.name = "Rafale"
		streaks.amount = 220
		streaks.lifetime = 0.7
		streaks.local_coords = false
		streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		streaks.emission_box_extents = Vector3(area.size.x * 0.5 + 1.0, 1.1, 1.0)
		streaks.direction = Vector3(0.1, 0.0, 1.0)
		streaks.spread = 4.0
		streaks.gravity = Vector3.ZERO
		streaks.initial_velocity_min = 12.0
		streaks.initial_velocity_max = 18.0
		streaks.particle_flag_align_y = true
		var streak := QuadMesh.new()
		streak.size = Vector2(0.018, 0.9)
		var pale := StandardMaterial3D.new()
		pale.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pale.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pale.cull_mode = BaseMaterial3D.CULL_DISABLED
		streak.material = pale
		streaks.mesh = streak
		streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streaks.emitting = false
		add_child(streaks)
		streaks.position = area.get_center() + Vector3(0, 1.2, -5.0)
		veils[mark] = [streaks, pale]
	veils[mark][0].emitting = phase > 0
	veils[mark][1].albedo_color = Color(0.93, 0.96, 1.0, [0.0, 0.14, 0.55][phase])
