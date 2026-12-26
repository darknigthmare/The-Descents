extends "res://content/a16/architecture.gd"
## Refuge médical : tri de 10 × 8 m, deux alcôves de 4 × 4 m, réserve de 5 × 4 m.
## Pièces intérieures, sans façade : ce sont celles que l’équipe a pu isoler.
const CEILING := 3.2
const ROOMS := {
	"TRI": Rect2(-5, -4, 10, 8), "ALCÔVE 1": Rect2(5.2, -4.2, 4, 4), "ALCÔVE 2": Rect2(5.2, 0.2, 4, 4),
	"RÉSERVE": Rect2(-5, 4.2, 5, 4), "ARRIVÉE": Rect2(0.2, 4.2, 4.8, 4), "SORTIES": Rect2(-9.2, -4, 4, 8)}

func _ready() -> void:
	name = "ArchitectureA15"
	arrival = Vector3(2.6, 0.07, 7.0)
	_palette()
	# Clean, warm finishes: the only floor that has been swept since the wave.
	_materials["wall"].albedo_color = Color("d9d6c7")
	_materials["timber"].albedo_color = Color("6d5139")
	_materials["gold"].albedo_color = Color("b58a45")
	exterior.name = "Interieur"
	add_child(exterior)
	_light()
	_begin("Pieces")
	_rooms()
	_begin("Mobilier")
	_furniture()
	_flush(self)
	var kit := DamageKit.new(15)
	kit.crack(Vector3(-8.6, 0.012, 3.4), Vector3(-3.4, 0.012, 1.9), 0.03)
	kit.crack(Vector3(4.4, 0.012, 7.9), Vector3(1.2, 0.012, 5.2), 0.03)
	kit.stain(Vector3(3.6, 0.013, 6.9), Vector2(2.0, 1.6), "ash")
	kit.scatter(Vector3(4.1, 0.0, 7.4), Vector2(0.7, 0.6), 14)
	_debris.name = "DegatsA15"
	add_child(_debris)
	kit.flush(_debris)

func set_tsunami_damage(enabled: bool) -> void:
	_damaged = enabled

func advance_weather(_delta: float, _reduced: bool) -> void:
	pass

func is_tiled(_at: Vector3) -> bool:
	return true

func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c1417")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfd8d4")
	env.ambient_light_energy = 0.38
	preload("res://scripts/cinematic_lighting.gd").finish(env)
	env.tonemap_exposure = 1.25
	var node := WorldEnvironment.new()
	node.environment = env
	exterior.add_child(node)
	for spot: Array in [[Vector3(-2, 2.75, 0), 1.5, 8.0], [Vector3(2.8, 2.75, 0), 1.3, 7.5], [Vector3(7.2, 2.5, -2.4), 1.0, 5.0], [Vector3(7.2, 2.5, 2.4), 1.0, 5.0], [Vector3(-2.5, 2.7, 6.2), 0.9, 5.5], [Vector3(2.6, 2.7, 6.2), 0.8, 5.5], [Vector3(-7.2, 2.7, 0), 0.9, 6.5]]:
		var lamp := OmniLight3D.new()
		lamp.position = spot[0]
		lamp.light_energy = spot[1] * 0.62
		lamp.omni_range = spot[2]
		lamp.light_color = Color("ffe3bd")
		lamp.shadow_enabled = spot[1] > 1.2
		add_child(lamp)

## A partition along x or z, with one doorway cut out of it.
func _wall(from: Vector2, to: Vector2, door := -1.0, width := 1.5) -> void:
	var along := (to - from).normalized()
	var length := from.distance_to(to)
	var spans := [[0.0, length]] if door < 0.0 else [[0.0, door - width * 0.5], [door + width * 0.5, length]]
	for span: Array in spans:
		_panel(from + along * (span[0] + span[1]) * 0.5, along, span[1] - span[0], 0.0, CEILING)
	if door >= 0.0:
		var at := from + along * door
		_panel(at, along, width, 2.25, CEILING)
		for side: float in [-1.0, 1.0]:
			var jamb := at + along * side * (width * 0.5 + 0.03)
			_box(Vector3(jamb.x, 1.13, jamb.y), Vector3(0.26, 2.26, 0.26) - Vector3(absf(along.x), 0, absf(along.y)) * 0.16, "timber")

func _panel(at: Vector2, along: Vector2, length: float, low: float, high: float) -> void:
	var size3 := Vector3(absf(along.x) * length + absf(along.y) * 0.2, high - low, absf(along.y) * length + absf(along.x) * 0.2)
	_box(Vector3(at.x, (low + high) * 0.5, at.y), size3, "wall", true)
	if low == 0.0:
		_box(Vector3(at.x, 0.55, at.y), Vector3(size3.x + 0.03, 1.1, size3.z + 0.03), "tile")
		_box(Vector3(at.x, 1.13, at.y), Vector3(size3.x + 0.05, 0.06, size3.z + 0.05), "timber")

func _rooms() -> void:
	_box(Vector3(0, -0.15, 2), Vector3(19.4, 0.3, 13), "slab", true)
	_box(Vector3(0, CEILING + 0.1, 2), Vector3(19.4, 0.2, 13), "stone", true)
	for id: String in ROOMS:
		var room: Rect2 = ROOMS[id]
		_box(Vector3(room.get_center().x, 0.006, room.get_center().y), Vector3(room.size.x + 0.2, 0.012, room.size.y + 0.2), "rubber" if id in ["SORTIES", "ARRIVÉE"] else "parquet")
	_wall(Vector2(-9.3, -4.1), Vector2(9.3, -4.1))
	_wall(Vector2(-9.3, 4.1), Vector2(-5.1, 4.1))
	_wall(Vector2(-5.1, 4.1), Vector2(0.1, 4.1), 2.6)
	_wall(Vector2(0.1, 4.1), Vector2(5.1, 4.1), 2.5, 1.9)
	_wall(Vector2(5.1, 4.3), Vector2(9.3, 4.3))
	_wall(Vector2(-5.1, 8.3), Vector2(5.1, 8.3))
	_wall(Vector2(-9.3, -4.1), Vector2(-9.3, 4.1))
	_wall(Vector2(9.3, -4.3), Vector2(9.3, 4.3))
	_wall(Vector2(-5.1, -4.1), Vector2(-5.1, 4.1), 4.1, 1.9)
	_wall(Vector2(5.1, -4.1), Vector2(5.1, 0.0), 2.05, 2.0)
	_wall(Vector2(5.1, 0.0), Vector2(5.1, 4.1), 2.05, 2.0)
	_wall(Vector2(5.1, 0.0), Vector2(9.3, 0.0))
	_wall(Vector2(-5.1, 4.1), Vector2(-5.1, 8.3))
	_wall(Vector2(0.1, 4.1), Vector2(0.1, 8.3))
	_wall(Vector2(5.1, 4.1), Vector2(5.1, 8.3))
	for x: float in [-7.2, -2.5, 2.5]:
		for z: float in [-2.0, 2.0]:
			_box(Vector3(x, CEILING - 0.03, z), Vector3(1.5, 0.05, 0.34), "lamp")
	for p: Vector2 in [Vector2(7.2, -2.2), Vector2(7.2, 2.2), Vector2(-2.5, 6.2), Vector2(2.6, 6.2)]:
		_box(Vector3(p.x, CEILING - 0.03, p.y), Vector3(1.2, 0.05, 0.3), "lamp")
	# Steel shores the crew wedged under the beam before moving anyone in.
	for p: Vector2 in [Vector2(-4.5, -3.5), Vector2(4.5, -3.5), Vector2(-4.5, 3.5), Vector2(4.5, 3.5)]:
		_box(Vector3(p.x, CEILING * 0.5, p.y), Vector3(0.12, CEILING, 0.12), "gold", true)
		_box(Vector3(p.x, CEILING - 0.1, p.y), Vector3(0.7, 0.16, 0.2), "timber")

func _furniture() -> void:
	# Triage desk, chairs along the wall and a trolley of folded blankets.
	_box(Vector3(-1.0, 0.5, -2.9), Vector3(2.6, 1.0, 0.7), "timber", true)
	_box(Vector3(-1.0, 1.03, -2.9), Vector3(2.8, 0.06, 0.85), "wall")
	_box(Vector3(-1.9, 1.2, -2.95), Vector3(0.42, 0.28, 0.3), "ink")
	_box(Vector3(-1.0, 1.065, -2.8), Vector3(0.3, 0.015, 0.4), "stripe")
	_box(Vector3(-0.2, 1.17, -2.95), Vector3(0.13, 0.22, 0.13), "teal")
	for i in 4:
		var x := -3.9 + i * 0.75
		_box(Vector3(x, 0.45, 3.55), Vector3(0.52, 0.07, 0.5), "blue", i == 0 or i == 3)
		_box(Vector3(x, 0.8, 3.8), Vector3(0.52, 0.62, 0.06), "blue")
		_box(Vector3(x, 0.21, 3.55), Vector3(0.4, 0.42, 0.08), "metal")
	_box(Vector3(3.6, 0.45, -3.35), Vector3(1.2, 0.08, 0.6), "steel")
	_box(Vector3(3.6, 0.9, -3.35), Vector3(1.2, 0.08, 0.6), "steel", true)
	for i in 3:
		_box(Vector3(3.25 + i * 0.35, 1.02, -3.35), Vector3(0.3, 0.16 + 0.05 * (i % 2), 0.45), ["sand", "blue", "brick"][i])
	# The register: a white board with real lines, facing the room.
	_box(Vector3(-3.4, 1.65, -3.95), Vector3(1.7, 1.15, 0.05), "timber")
	_box(Vector3(-3.4, 1.65, -3.92), Vector3(1.58, 1.03, 0.04), "stripe")
	for i in 7:
		_box(Vector3(-3.55 + 0.05 * (i % 3), 1.95 - i * 0.12, -3.895), Vector3(0.95 - 0.13 * (i % 3), 0.028, 0.01), "ink")
		_box(Vector3(-2.78, 1.95 - i * 0.12, -3.895), Vector3(0.09, 0.07, 0.01), "teal")
	_label("REGISTRE DES ARRIVÉES", Vector3(-3.4, 2.09, -3.89), 0.0, 0.085, Color("183741"))
	for z: float in [-2.2, 2.2]:
		_cot(Vector3(8.1, 0, z))
		_box(Vector3(6.1, 0.35, z + signf(z) * 1.55), Vector3(0.5, 0.7, 0.45), "timber", true)
		_box(Vector3(6.1, 0.86, z + signf(z) * 1.55), Vector3(0.12, 0.3, 0.12), "amber")
		# Half-drawn curtain on a rail.
		_bar(Vector3(5.32, 2.2, z - 1.0), Vector3(5.32, 2.2, z + 1.0), 0.03, 0.03, "steel")
		for i in 5:
			_box(Vector3(5.32 + 0.03 * (i % 2), 1.2, z + signf(z) * (0.98 - i * 0.1)), Vector3(0.05, 1.95, 0.1), "teal" if i % 2 else "deep_teal")
	# Stores: water, dressings and rope, on two solid racks.
	for x: float in [-4.6, -0.5]:
		_collide(Vector3(x, 1.0, 6.4), Vector3(0.6, 2.0, 2.8))
		for z: float in [5.05, 6.4, 7.75]:
			for dx: float in [-0.27, 0.27]:
				_box(Vector3(x + dx, 1.0, z), Vector3(0.05, 2.0, 0.05), "steel")
		for level in 3:
			_box(Vector3(x, 0.24 + level * 0.62, 6.4), Vector3(0.6, 0.04, 2.8), "steel")
			for i in 5:
				_box(Vector3(x + (0.09 if x < -2 else -0.09), 0.43 + level * 0.62, 5.35 + i * 0.52), Vector3(0.5, 0.34 + 0.05 * (i % 2), 0.4), ["sand", "blue", "stripe", "brick", "teal"][(i + level * 2) % 5])
	_box(Vector3(-2.5, 0.4, 7.7), Vector3(1.6, 0.8, 0.8), "teal", true)
	_box(Vector3(-2.5, 0.83, 7.7), Vector3(1.7, 0.06, 0.9), "stripe")
	_box(Vector3(-2.5, 0.42, 7.285), Vector3(0.34, 0.1, 0.02), "stripe")
	_box(Vector3(-2.5, 0.42, 7.283), Vector3(0.1, 0.34, 0.02), "stripe")
	# Both ways down are shown side by side. Arrival is behind the visitor.
	for exit: Array in [[-1.9, "A14   /   DIRECT", "amber"], [1.9, "A14   /   SERVICE", "way"]]:
		_box(Vector3(-9.12, 1.08, exit[0]), Vector3(0.14, 2.16, 1.3), "deep_teal", true)
		_box(Vector3(-9.03, 1.05, exit[0] + 0.45), Vector3(0.08, 0.06, 0.2), "steel")
		_box(Vector3(-9.08, 2.3, exit[0]), Vector3(0.1, 0.08, 1.4), exit[2])
		_sign(Vector3(-9.12, 2.68, exit[0]), PI / 2.0, exit[1], 2.6)
	_box(Vector3(2.6, 1.08, 8.14), Vector3(1.5, 2.16, 0.14), "deep_teal", true)
	_sign(Vector3(2.6, 2.6, 8.12), PI, "A16   /   REPLI", 2.4)
	_sign(Vector3(0.6, 2.65, -3.93), 0.0, "REFUGE MÉDICAL   /   A15", 4.4)
	_sign(Vector3(-2.5, 2.65, 3.92), PI, "RÉSERVE", 1.9)

func _collide(at: Vector3, size3: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size3
	shape.position = at
	_body.add_child(shape)

func _cot(p: Vector3) -> void:
	_box(p + Vector3(0, 0.46, 0), Vector3(2.0, 0.16, 0.86), "stripe", true)
	_box(p + Vector3(-0.35, 0.55, 0), Vector3(1.2, 0.05, 0.9), "blue")
	_box(p + Vector3(0.78, 0.60, 0), Vector3(0.36, 0.12, 0.6), "wall")
	for x: float in [-0.85, 0.85]:
		_box(p + Vector3(x, 0.2, 0), Vector3(0.06, 0.4, 0.74), "steel")
