extends RefCounted
## Furniture round the vertical core. One batch per floor; the few solid pieces
## keep the footprints that the routes and rescue sockets were laid out around.
const Pool = preload("res://scripts/pool.gd")
const Batches = preload("res://scripts/fixture_batches.gd")
const FONT = preload("res://assets/fonts/OpenSans-CondBold.ttf")
const SIDES := [-1.0, 1.0]
static var _foliage: ArrayMesh
var _parts := Batches.new()
var _host: Node3D
var _root := Node3D.new()

func _init(host: Node3D, floor_node: Node3D, y: float) -> void:
	_host = host
	_root.name = "CoreFurniture"
	floor_node.add_child(_root)
	_root.position.y = y

func finish() -> void:
	_parts.flush(_root, _host.materials, true)

func _collide(p: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	_root.add_child(body)
	body.position = p

## Hung from the slab instead of floating: rods, board and lit edge.
func hanging_sign(text: String, p: Vector3, size: Vector2, ink: Color) -> void:
	_parts.box("dark", p, Vector3(size.x, size.y, 0.10))
	for side: float in SIDES:
		_parts.box("gold", p + Vector3(0, side * size.y * 0.5, 0), Vector3(size.x + 0.06, 0.035, 0.13))
		_parts.box("metal", Vector3(p.x + side * size.x * 0.38, (p.y + 5.4) * 0.5, p.z), Vector3(0.025, 5.4 - p.y, 0.025))
		var label: Label3D = _host._label(_root, p + Vector3(0, 0, side * 0.056), text, 64, ink, size.y / (100.0 if "\n" not in text else 190.0), false)
		label.font = FONT
		label.outline_size = 0
		label.double_sided = false
		label.rotation.y = 0.0 if side > 0 else PI

## A slatted ceiling with recessed discs, open over the shaft and both stairs.
func ceiling(warm: bool) -> void:
	for i in 24:
		var x := -17.2 + i * 1.24
		if absf(x) < 3.3:
			for z: float in [-21.0, 21.0]:
				_parts.box("wood" if warm else "cream", Vector3(x, 5.27, z), Vector3(0.09, 0.20, 17.4))
			continue
		_parts.box("wood" if warm else "cream", Vector3(x, 5.27, 0), Vector3(0.09, 0.20, 59.2))
	for x: float in [-15.0, -11.0, 9.4]:
		for z: float in [-25.0, -15.0, -5.0, 5.0, 15.0, 25.0]:
			_parts.drum("dark", Vector3(x, 5.20, z), 0.74, 0.12)
			_parts.drum("lit_amber" if warm else "lit_blue", Vector3(x, 5.13, z), 0.60, 0.03)

func plant(p: Vector3, height: float) -> void:
	_parts.drum("stone", p + Vector3.UP * 0.31, 0.80, 0.62)
	_parts.drum("dark", p + Vector3.UP * 0.63, 0.72, 0.02)
	_parts.drum("gold", p + Vector3.UP * 0.60, 0.83, 0.03)
	leaves(_parts, p + Vector3.UP * 0.6, height - 0.6, roundi(p.x * 7.0 + p.z))

static func leaves(parts: RefCounted, foot: Vector3, height: float, turn: int) -> void:
	if _foliage == null:
		_foliage = _leaf_mesh()
	parts._add(_foliage, "leaf", foot, Vector3(height * 0.9, height, height * 0.9), Basis(Vector3.UP, turn * 1.3))

## Arching stems with folded, tapering leaves, one metre tall.
static func _leaf_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6113
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stem in 13:
		var yaw := stem * 2.39996
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var tip := out * rng.randf_range(0.14, 0.40) + Vector3.UP * rng.randf_range(0.55, 0.98)
		var bend := Vector3(tip.x * 0.25, tip.y * 0.75, tip.z * 0.25)
		var last := Vector3.ZERO
		for i in range(1, 9):
			var t := i / 8.0
			var at := (bend * 2.0 * (1.0 - t) + tip * t) * t
			var side := (at - last).cross(out).normalized() * 0.005
			surface.set_normal(out)
			for v: Vector3 in [last - side, last + side, at + side, last - side, at + side, at - side]:
				surface.add_vertex(v)
			if i > 2:
				for hand: float in SIDES:
					var way := (out.rotated(Vector3.UP, hand * rng.randf_range(0.5, 1.5)) + Vector3.UP * rng.randf_range(-0.25, 0.5)).normalized()
					_leaf(surface, at, way, rng.randf_range(0.13, 0.21))
			last = at
		_leaf(surface, tip, (out + Vector3.UP * 0.4).normalized(), 0.2)
	return surface.commit()

static func _leaf(surface: SurfaceTool, root: Vector3, way: Vector3, length: float) -> void:
	var across := way.cross(Vector3.UP).normalized() * length * 0.24
	var up := across.cross(way).normalized()
	for side: float in SIDES:
		var edge := root + way * length * 0.45 + across * side + up * length * 0.09
		var middle := root + way * length * 0.5
		var tip := root + way * length - Vector3.UP * length * 0.30
		var normal := (up - across.normalized() * side * 0.35).normalized()
		surface.set_normal(normal)
		for v: Vector3 in ([root, edge, middle, middle, edge, tip] if side > 0 else [root, middle, edge, middle, tip, edge]):
			surface.add_vertex(v)

func hotel() -> void:
	for p: Vector3 in [Vector3(-7, 0, -7), Vector3(8, 0, -8)]:
		_collide(p + Vector3(0, 0.35, 0), Vector3(3.2, 0.7, 3.9))
		_collide(p + Vector3(0, 1.2, -2), Vector3(3.4, 1.8, 0.25))
		_parts.box("dark", p + Vector3(0, 0.08, 0), Vector3(2.7, 0.16, 3.4))
		_parts.box("wood", p + Vector3(0, 0.27, 0), Vector3(3.2, 0.22, 3.9))
		_parts.soft("cream", p + Vector3(0, 0.52, 0.03), Vector3(3.04, 0.34, 3.72))
		_parts.soft("white", p + Vector3(0, 0.72, 0.32), Vector3(3.24, 0.20, 3.05))
		_parts.soft("white", p + Vector3(0, 0.79, -0.98), Vector3(3.22, 0.16, 0.66), Basis(Vector3.RIGHT, 0.05))
		_parts.soft("blue", p + Vector3(0.04, 0.80, 1.18), Vector3(3.3, 0.10, 0.98), Basis(Vector3.UP, 0.03))
		for side: float in SIDES:
			_parts.soft("white", p + Vector3(side * 0.77, 0.94, -1.52), Vector3(1.24, 0.30, 0.56), Basis(Vector3.RIGHT, -0.62))
			_parts.soft("cream", p + Vector3(side * 0.72, 0.98, -1.20), Vector3(1.06, 0.24, 0.48), Basis(Vector3.RIGHT, -0.66) * Basis(Vector3.BACK, side * 0.07))
			# Bedside: drawer, stem and shade.
			_parts.box("wood", p + Vector3(side * 1.98, 0.29, -1.62), Vector3(0.58, 0.46, 0.5))
			_parts.box("gold", p + Vector3(side * 1.98, 0.34, -1.36), Vector3(0.2, 0.02, 0.03))
			_parts.drum("gold", p + Vector3(side * 1.98, 0.70, -1.66), 0.03, 0.40)
			_parts.drum("gold", p + Vector3(side * 1.98, 0.53, -1.66), 0.20, 0.02)
			_parts.drum("lit_amber", p + Vector3(side * 1.98, 0.98, -1.66), 0.30, 0.26)
		_parts.soft("blue", p + Vector3(0, 1.38, -1.93), Vector3(3.36, 1.40, 0.18))
		for i in 6:
			_parts.soft("blue", p + Vector3(-1.4 + i * 0.56, 1.42, -1.85), Vector3(0.55, 1.24, 0.14))
		_parts.box("wood", p + Vector3(0, 1.2, -2.06), Vector3(4.9, 2.0, 0.12))
		_parts.box("gold", p + Vector3(0, 2.21, -2.04), Vector3(4.92, 0.03, 0.15))
		_parts.soft("blue", p + Vector3(0, 0.36, 2.34), Vector3(2.3, 0.22, 0.56))
		for side: float in SIDES:
			_parts.box("gold", p + Vector3(side * 0.95, 0.13, 2.34), Vector3(0.05, 0.26, 0.42))
	# Ribbed timber screens on a bronze frame, with the same solid outline as before.
	for wall: Array in [[Vector3(-4.2, 0, -7.5), 7.0, true], [Vector3(-9.5, 0, 3.7), 3.0, false], [Vector3(-5, 0, 3.7), 2.0, false]]:
		var p: Vector3 = wall[0]
		var along := Vector3.BACK if wall[2] else Vector3.RIGHT
		var out := Vector3.RIGHT if wall[2] else Vector3.BACK
		_collide(p + Vector3.UP * 1.8, along * wall[1] + out * 0.25 + Vector3.UP * 3.6)
		_parts.box("dark", p + Vector3.UP * 1.8, along * wall[1] + out * 0.08 + Vector3.UP * 3.5)
		for i in roundi(wall[1] / 0.16):
			var at: Vector3 = p + along * ((i + 0.5) * 0.16 - wall[1] * 0.5) + Vector3.UP * 1.8
			_parts.box("wood", at, along * 0.085 + out * 0.23 + Vector3.UP * 3.5)
		for height: float in [0.05, 3.57]:
			_parts.box("gold", p + Vector3.UP * height, along * (wall[1] + 0.02) + out * 0.27 + Vector3.UP * 0.07)
	hanging_sign("SUITE 2908", Vector3(6, 3.3, -10.8), Vector2(3.0, 0.62), Color("e8cf9f"))
	# A cabin trunk left by the bay.
	_collide(Vector3(10, 0.35, 4), Vector3(1.1, 0.7, 0.8))
	_parts.soft("red", Vector3(10, 0.37, 4), Vector3(1.1, 0.66, 0.74))
	for side: float in SIDES:
		_parts.box("dark", Vector3(10 + side * 0.33, 0.37, 4), Vector3(0.07, 0.68, 0.77))
		_parts.box("gold", Vector3(10 + side * 0.33, 0.45, 3.61), Vector3(0.10, 0.10, 0.03))
	_parts.box("dark", Vector3(10, 0.44, 3.60), Vector3(0.24, 0.05, 0.05))

func _office_chair(p: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	_collide(p + Vector3.UP * 0.5, Vector3(0.7, 1.0, 0.7))
	for i in 5:
		var arm := Basis(Vector3.UP, TAU * i / 5.0)
		_parts.box("black_metal", p + arm * Vector3(0, 0.09, 0.16), Vector3(0.05, 0.05, 0.34), arm)
		_parts.globe("dark", p + arm * Vector3(0, 0.035, 0.32), 0.07)
	_parts.drum("metal", p + Vector3.UP * 0.27, 0.05, 0.34)
	_parts.soft("blue", p + turn * Vector3(0, 0.49, 0), Vector3(0.52, 0.11, 0.50), turn)
	_parts.soft("blue", p + turn * Vector3(0, 0.86, 0.25), Vector3(0.48, 0.58, 0.10), turn * Basis(Vector3.RIGHT, 0.13))
	for side: float in SIDES:
		_parts.box("black_metal", p + turn * Vector3(side * 0.29, 0.60, 0.05), Vector3(0.04, 0.22, 0.04), turn)
		_parts.box("dark", p + turn * Vector3(side * 0.29, 0.71, 0.0), Vector3(0.07, 0.035, 0.28), turn)

func offices() -> void:
	var desk := 0
	for p: Vector3 in [Vector3(-8, 0, -8), Vector3(-5, 0, -8), Vector3(-8, 0, 7), Vector3(8, 0, 8)]:
		_collide(p + Vector3(0, 0.83, 0), Vector3(2.3, 0.15, 1.5))
		_parts.box("wood", p + Vector3(0, 0.88, 0), Vector3(2.3, 0.045, 1.5))
		_parts.box("metal", p + Vector3(0, 0.84, 0), Vector3(2.2, 0.04, 1.4))
		for side: float in SIDES:
			_parts.box("metal", p + Vector3(side * 1.0, 0.42, 0), Vector3(0.06, 0.80, 0.08))
			_parts.box("metal", p + Vector3(side * 1.0, 0.03, 0), Vector3(0.09, 0.05, 1.2))
		_parts.box("dark", p + Vector3(0, 0.55, -0.55), Vector3(1.9, 0.5, 0.03))
		_parts.box("cream", p + Vector3(0.72, 0.36, -0.1), Vector3(0.42, 0.58, 0.8))
		for i in 3:
			_parts.box("metal", p + Vector3(0.72, 0.18 + i * 0.19, 0.31), Vector3(0.18, 0.02, 0.02))
		# Screen on a stand, keyboard, papers and lamp: a desk someone just left.
		_parts.box("dark", p + Vector3(0, 0.92, -0.35), Vector3(0.32, 0.02, 0.22))
		_parts.box("dark", p + Vector3(0, 1.06, -0.38), Vector3(0.05, 0.28, 0.04))
		_parts.box("dark", p + Vector3(0, 1.36, -0.35), Vector3(1.0, 0.60, 0.035))
		_parts.box("screen", p + Vector3(0, 1.37, -0.33), Vector3(0.96, 0.54, 0.01))
		for i in 5:
			_parts.box("lit_blue" if i == desk else "dark", p + Vector3(-0.30 + 0.03 * i, 1.55 - i * 0.08, -0.322), Vector3(0.30 - 0.04 * i, 0.022, 0.004))
		_parts.soft("dark", p + Vector3(-0.05, 0.92, 0.18), Vector3(0.5, 0.025, 0.17))
		_parts.soft("dark", p + Vector3(0.36, 0.92, 0.19), Vector3(0.07, 0.03, 0.11))
		for i in 4:
			_parts.box("white", p + Vector3(-0.78 + 0.03 * i, 0.912 + i * 0.004, 0.1 + 0.05 * i), Vector3(0.21, 0.004, 0.30), Basis(Vector3.UP, 0.2 * i - 0.2))
		_parts.drum("cream", p + Vector3(0.62, 0.95, 0.24), 0.08, 0.10)
		_parts.drum("metal", p + Vector3(-0.86, 0.92, -0.42), 0.20, 0.025)
		_parts.box("metal", p + Vector3(-0.86, 1.15, -0.42), Vector3(0.018, 0.46, 0.018))
		_parts.box("metal", p + Vector3(-0.72, 1.38, -0.36), Vector3(0.32, 0.018, 0.018), Basis(Vector3.UP, -0.4))
		_parts.drum("lit_amber", p + Vector3(-0.60, 1.35, -0.31), 0.13, 0.05)
		_office_chair(p + Vector3(0.1 * desk, 0, 1.3), 0.35 * desk - 0.3)
		desk += 1
	for x: float in [-10.7, -9.4, -8.1]:
		_collide(Vector3(x, 1.3, 10.6), Vector3(1.15, 2.6, 0.8))
		_parts.box("metal", Vector3(x, 1.3, 10.6), Vector3(1.15, 2.6, 0.78))
		for i in 4:
			_parts.box("cream", Vector3(x, 0.36 + i * 0.63, 11.0), Vector3(1.07, 0.58, 0.03))
			_parts.box("gold", Vector3(x, 0.50 + i * 0.63, 11.03), Vector3(0.30, 0.03, 0.035))
			_parts.box("white", Vector3(x, 0.38 + i * 0.63, 11.02), Vector3(0.20, 0.08, 0.01))
	hanging_sign("PELAGOS\nDivision des fondations", Vector3(4.2, 3.5, -10.8), Vector2(3.9, 1.0), Color("bfe0e2"))

func children(rng: RandomNumberGenerator) -> void:
	for i in 6:
		var at := Vector3(-10.1 + i * 1.05, 0, -10)
		var tint: String = ["red", "yellow", "blue"][i % 3]
		_collide(at + Vector3.UP * 0.8, Vector3(0.95, 1.6, 0.7))
		_parts.box("wood", at + Vector3.UP * 0.8, Vector3(1.03, 1.6, 0.66))
		for half in 2:
			_parts.soft(tint, at + Vector3(0, 0.46 + half * 0.74, 0.34), Vector3(0.92, 0.68, 0.06))
			_parts.globe("gold", at + Vector3(0.34, 0.46 + half * 0.74, 0.39), 0.06)
			_parts.box("white", at + Vector3(-0.12, 0.60 + half * 0.74, 0.375), Vector3(0.36, 0.14, 0.01))
		for side: float in SIDES:
			_parts.drum("black_metal", at + Vector3(side * 0.14, 1.69, 0.05), 0.02, 0.10)
	for p: Vector3 in [Vector3(-7, 0, -6), Vector3(-7, 0, 7)]:
		var body: MeshInstance3D = _host._cylinder(_root, p + Vector3(0, 0.55, 0), 1.3, 0.15, _host.materials["yellow"], true)
		body.hide()
		_parts.drum("yellow", p + Vector3(0, 0.60, 0), 2.6, 0.05)
		_parts.drum("wood", p + Vector3(0, 0.555, 0), 2.54, 0.05)
		_parts.drum("wood", p + Vector3(0, 0.29, 0), 0.34, 0.50)
		_parts.drum("dark", p + Vector3(0, 0.03, 0), 1.0, 0.05)
		for side: float in SIDES:
			_collide(p + Vector3(side * 1.6, 0.3, 0), Vector3(0.7, 0.6, 0.7))
			for level in 2:
				_parts.soft("blue" if level else "cream", p + Vector3(side * 1.6, 0.16 + level * 0.23, 0), Vector3(0.74, 0.26, 0.74), Basis(Vector3.UP, 0.4 * side + level * 0.1))
		# Drawings and pencils.
		for i in 7:
			var turn := i * 0.9
			var at := p + Vector3(cos(turn) * 0.85, 0.63, sin(turn) * 0.85)
			_parts.box("white", at, Vector3(0.30, 0.003, 0.21), Basis(Vector3.UP, -turn + 0.2 * sin(i)))
			_parts.box(["red", "blue", "orange"][i % 3], at + Vector3(0.10, 0.008, 0.05), Vector3(0.15, 0.012, 0.012), Basis(Vector3.UP, i * 1.7))
	for i in 7:
		var at := Vector3(8 + rng.randf_range(-1, 1), 0.2, -8 + rng.randf_range(-1, 1))
		var turn := Basis(Vector3.UP, rng.randf_range(0, PI))
		_host._box(_root, at, Vector3.ONE * 0.4, _host.materials["red"]).hide()
		_parts.soft("red" if i % 2 else "blue", at, Vector3.ONE * 0.4, turn)
		_parts.soft("white", at, Vector3(0.24, 0.24, 0.41), turn)
	_parts.drum("green", Vector3(8, 0.012, -8), 3.6, 0.02)
	_parts.drum("cream", Vector3(8, 0.016, -8), 3.1, 0.02)
	hanging_sign("LE JARDIN DES MARÉES", Vector3(-7, 3.4, -11.4), Vector2(5.4, 0.72), Color("f0dc9c"))
	# Children's towers, cut out and pinned to a framed board.
	_parts.box("wood", Vector3(10.95, 2.0, 6), Vector3(0.05, 1.76, 3.76))
	_parts.box("cream", Vector3(10.91, 2.0, 6), Vector3(0.03, 1.6, 3.6))
	for z: float in [5.4, 6.4]:
		_parts.box("blue", Vector3(10.885, 1.95, z), Vector3(0.012, 1.1, 0.42), Basis(Vector3.RIGHT, 0.03))
		for i in 8:
			_parts.box("yellow", Vector3(10.876, 1.52 + (i / 2) * 0.25, z - 0.09 + (i % 2) * 0.18), Vector3(0.008, 0.10, 0.09))
	for i in 5:
		_parts.box(["white", "orange", "yellow"][i % 3], Vector3(10.882, 1.6 + 0.3 * (i % 3), 4.6 + i * 0.13 + (2.0 if i > 2 else 0.0)), Vector3(0.008, 0.28, 0.2), Basis(Vector3.RIGHT, 0.2 * sin(i * 2.0)))

func spa() -> void:
	_collide(Vector3(-7, 0.15, -6.8), Vector3(7, 0.3, 6.5))
	_parts.box("stone", Vector3(-7, 0.13, -6.8), Vector3(7, 0.26, 6.5))
	for side: float in SIDES:
		_parts.soft("cream", Vector3(-7, 0.30, -6.8 + side * 3.08), Vector3(7.1, 0.11, 0.44))
		_parts.soft("cream", Vector3(-7 + side * 3.32, 0.30, -6.8), Vector3(0.44, 0.11, 6.0))
		# Hand rails over the coping.
		for z: float in [-5.3, -4.5]:
			_parts.drum("metal", Vector3(-7 + side * 3.46, 0.72, z), 0.05, 0.86)
		_parts.box("metal", Vector3(-7 + side * 3.46, 1.15, -4.9), Vector3(0.05, 0.05, 0.85))
	var water := Pool.new(Vector2(6.3, 5.8), 1.5, 4.82)
	_root.add_child(water)
	water.position = Vector3(-7, 0.33, -6.8)
	for i in 5:
		_parts.drum("lit_blue", Vector3(-9.4 + i * 1.2, 0.333, -9.45), 0.20, 0.006)
	for p: Vector3 in [Vector3(-8, 0, 7), Vector3(-5, 0, 7), Vector3(9, 0, -9)]:
		_collide(p + Vector3(0, 0.45, 0), Vector3(1.6, 0.3, 3.4))
		for side: float in SIDES:
			_parts.box("wood", p + Vector3(side * 0.74, 0.36, 0.1), Vector3(0.09, 0.11, 3.3))
			for z: float in [-1.2, 1.4]:
				_parts.box("wood", p + Vector3(side * 0.74, 0.16, z), Vector3(0.08, 0.32, 0.09))
		for i in 11:
			_parts.box("wood", p + Vector3(0, 0.40, -0.65 + i * 0.22), Vector3(1.46, 0.03, 0.15))
		_parts.soft("cream", p + Vector3(0, 0.50, 0.42), Vector3(1.40, 0.18, 2.5))
		_parts.soft("cream", p + Vector3(0, 0.90, -1.18), Vector3(1.40, 0.18, 1.16), Basis(Vector3.RIGHT, 0.80))
		_parts.soft("white", p + Vector3(0, 1.17, -1.35), Vector3(0.9, 0.20, 0.30), Basis(Vector3.RIGHT, 0.80))
		for i in 2:
			_parts.soft("white", p + Vector3(-0.2 + i * 0.4, 0.66, 1.32), Vector3(0.36, 0.17, 0.44))
		_parts.drum("wood", p + Vector3(1.2, 0.42, -0.6), 0.52, 0.04)
		_parts.drum("dark", p + Vector3(1.2, 0.21, -0.6), 0.07, 0.40)
		_parts.drum("clear_glass", p + Vector3(1.2, 0.51, -0.55), 0.09, 0.14)
	for x: float in [-10.8, -10.1]:
		_parts.drum("copper", Vector3(x, 2.6, 2), 0.16, 5.2)
		for height: float in [0.9, 2.4, 3.9]:
			_parts.drum("metal", Vector3(x, height, 2), 0.24, 0.09)
	_parts.drum("red", Vector3(-10.1, 1.5, 2.16), 0.24, 0.04)
	for p: Vector3 in [Vector3(-10.9, 0, -2.6), Vector3(10.6, 0, -6.4)]:
		plant(p, 2.3)
	hanging_sign("LES BAINS SUSPENDUS", Vector3(-7, 3.6, -11.2), Vector2(5.2, 0.74), Color("b4ece8"))

func maintenance() -> void:
	for x: float in [-10.7, -9.6, -8.5]:
		_collide(Vector3(x, 1.2, -9.5), Vector3(0.85, 2.4, 1.4))
		_parts.box("dark", Vector3(x, 0.05, -9.5), Vector3(0.84, 0.10, 1.36))
		_parts.box("metal", Vector3(x, 1.25, -9.5), Vector3(0.85, 2.3, 1.4))
		_parts.box("cream", Vector3(x, 1.25, -8.785), Vector3(0.77, 2.18, 0.03))
		_parts.box("dark", Vector3(x, 1.78, -8.765), Vector3(0.50, 0.40, 0.02))
		_parts.box("screen", Vector3(x, 1.80, -8.752), Vector3(0.42, 0.28, 0.01))
		for i in 6:
			_parts.box("dark", Vector3(x, 0.32 + i * 0.07, -8.766), Vector3(0.52, 0.025, 0.012))
		for i in 4:
			_parts.drum("lit_green" if i % 3 else "lit_amber", Vector3(x - 0.18 + i * 0.12, 1.46, -8.77), 0.045, 0.03)
		_parts.box("black_metal", Vector3(x + 0.30, 1.12, -8.75), Vector3(0.04, 0.20, 0.05))
		_parts.drum("metal", Vector3(x, 3.9, -9.6), 0.13, 3.0)
	for x: float in [-9, -7, -5]:
		_parts.drum("orange", Vector3(x, 0.74, 8), 0.46, 1.40)
		_parts.globe("orange", Vector3(x, 1.43, 8), 0.46)
		_parts.drum("gold", Vector3(x, 1.72, 8), 0.10, 0.16)
		_parts.drum("dark", Vector3(x, 1.82, 8), 0.20, 0.035)
		_parts.drum("cream", Vector3(x, 1.05, 8), 0.47, 0.14)
		_parts.drum("dark", Vector3(x, 0.03, 8), 0.50, 0.06)
	_parts.box("black_metal", Vector3(-7, 1.0, 8.28), Vector3(4.8, 0.06, 0.05))
	# Rolling stretcher with a made mattress.
	_collide(Vector3(8, 0.45, -8), Vector3(4.4, 0.35, 1.7))
	_parts.box("metal", Vector3(8, 0.50, -8), Vector3(4.3, 0.07, 1.5))
	_parts.soft("green", Vector3(8, 0.64, -8), Vector3(4.2, 0.22, 1.45))
	_parts.soft("white", Vector3(8.35, 0.75, -8), Vector3(3.2, 0.10, 1.52))
	_parts.soft("white", Vector3(6.3, 0.83, -8), Vector3(0.55, 0.20, 1.05))
	for side: float in SIDES:
		for end: float in SIDES:
			_parts.box("metal", Vector3(8 + end * 1.8, 0.29, -8 + side * 0.62), Vector3(0.05, 0.42, 0.05))
			_parts.globe("dark", Vector3(8 + end * 1.8, 0.07, -8 + side * 0.62), 0.14)
		_parts.box("metal", Vector3(8.2, 0.95, -8 + side * 0.76), Vector3(1.9, 0.035, 0.035))
	for z: float in [-10.7, 10.7]:
		var pipe: MeshInstance3D = _host._cylinder(_root, Vector3(0, 4.6, z), 0.13, 23, _host.materials["yellow"])
		pipe.rotation.z = PI * 0.5
		for i in 7:
			_parts.box("metal", Vector3(-10.5 + i * 3.5, 4.95, z), Vector3(0.05, 0.75, 0.05))
			_parts.box("metal", Vector3(-10.5 + i * 3.5, 4.6, z), Vector3(0.10, 0.34, 0.34))
	hanging_sign("REFUGE 25\nSECTEUR SÉCURISÉ", Vector3(0, 3.6, -13.0), Vector2(4.4, 1.12), Color("b9f0cd"))
	_host._human(_root, Vector3(9, 0, 2.5), _host.materials["orange"], true)
	for x in range(-11, 12):
		_parts.box("yellow", Vector3(x, 0.015, 3.3), Vector3(0.45, 0.03, 0.12), Basis(Vector3.UP, 0.5))

## Portable recorder found on evidence floors: same reach and footprint as a crate.
func archive(target: Node3D) -> void:
	var p := Vector3.ZERO
	var body := Batches.new()
	body.soft("dark", p + Vector3(0, 0.40, 0), Vector3(1.1, 0.76, 0.7))
	for side: float in SIDES:
		body.box("metal", p + Vector3(side * 0.42, 0.40, 0), Vector3(0.06, 0.78, 0.72))
	body.box("metal", p + Vector3(0, 0.80, 0), Vector3(1.08, 0.04, 0.68))
	body.box("dark", p + Vector3(0, 1.04, -0.28), Vector3(1.0, 0.50, 0.05), Basis(Vector3.RIGHT, -0.22))
	body.box("lit_blue", p + Vector3(-0.12, 1.05, -0.245), Vector3(0.62, 0.34, 0.012), Basis(Vector3.RIGHT, -0.22))
	for side: float in SIDES:
		body.drum("metal", p + Vector3(side * 0.22, 0.83, 0.02), 0.30, 0.025)
		body.drum("dark", p + Vector3(side * 0.22, 0.85, 0.02), 0.11, 0.03)
	for i in 6:
		body.box("cream" if i else "red", p + Vector3(-0.3 + i * 0.12, 0.83, 0.25), Vector3(0.08, 0.03, 0.06))
	_face_shaft(body, target)

## Radio desk of the refuge: rack, sloped console and handset.
func relay(target: Node3D) -> void:
	var p := Vector3.ZERO
	var body := Batches.new()
	body.box("dark", p + Vector3(0, 0.05, 0), Vector3(1.6, 0.10, 0.8))
	body.box("metal", p + Vector3(0, 0.46, 0), Vector3(1.7, 0.76, 0.9))
	body.box("metal", p + Vector3(0, 1.27, -0.16), Vector3(1.7, 0.86, 0.56))
	body.box("dark", p + Vector3(0, 0.90, 0.24), Vector3(1.62, 0.05, 0.46), Basis(Vector3.RIGHT, 0.22))
	body.box("dark", p + Vector3(0, 1.30, 0.13), Vector3(1.58, 0.74, 0.03))
	body.box("lit_green", p + Vector3(-0.36, 1.36, 0.15), Vector3(0.74, 0.46, 0.012))
	for i in 4:
		body.box("dark", p + Vector3(-0.40 + 0.05 * i, 1.50 - i * 0.09, 0.158), Vector3(0.52 - 0.08 * i, 0.025, 0.004))
	for i in 6:
		body.drum("gold", p + Vector3(0.20 + (i % 3) * 0.20, 1.44 - (i / 3) * 0.22, 0.16), 0.09, 0.05)
		body.box("lit_amber" if i % 2 else "lit_green", p + Vector3(-0.6 + i * 0.16, 0.95, 0.20), Vector3(0.05, 0.03, 0.05))
	body.soft("black_metal", p + Vector3(0.62, 0.98, 0.24), Vector3(0.09, 0.09, 0.28))
	body.drum("metal", p + Vector3(0.7, 2.05, -0.3), 0.02, 0.8)
	for i in 5:
		body.box("dark", p + Vector3(0, 0.22 + i * 0.07, 0.455), Vector3(1.2, 0.025, 0.01))
	_face_shaft(body, target)

## The bounded pocket west of the shaft: one of three pieces, by mission seed.
func banquette(p: Vector3) -> void:
	_parts.box("dark", p + Vector3(0.03, 0.07, 0), Vector3(0.86, 0.14, 2.6))
	_parts.box("wood", p + Vector3(0, 0.27, 0), Vector3(1.0, 0.28, 2.7))
	for i in 3:
		_parts.soft("blue", p + Vector3(0.08, 0.52, (i - 1) * 0.89), Vector3(0.84, 0.24, 0.87))
		_parts.soft("blue", p + Vector3(-0.32, 0.98, (i - 1) * 0.89), Vector3(0.22, 0.78, 0.87), Basis(Vector3.BACK, 0.13))
	_parts.box("wood", p + Vector3(-0.47, 0.85, 0), Vector3(0.06, 1.5, 2.7))
	_parts.box("gold", p + Vector3(-0.47, 1.61, 0), Vector3(0.09, 0.03, 2.72))

func lantern(p: Vector3) -> void:
	_parts.drum("stone", p + Vector3.UP * 0.75, 0.86, 1.5)
	for height: float in [0.04, 1.48]:
		_parts.drum("gold", p + Vector3.UP * height, 0.90, 0.05)
	leaves(_parts, p + Vector3.UP * 1.45, 0.95, roundi(p.z * 3.0))

func trolley(p: Vector3) -> void:
	for side: float in SIDES:
		for end: float in SIDES:
			_parts.drum("dark", p + Vector3(side * 0.38, 0.09, end * 1.0), 0.17, 0.17)
			_parts.box("metal", p + Vector3(side * 0.44, 0.78, end * 1.12), Vector3(0.04, 1.2, 0.04))
	_parts.box("metal", p + Vector3(0, 0.24, 0), Vector3(0.96, 0.08, 2.35))
	_parts.box("metal", p + Vector3(0, 1.36, 0), Vector3(0.92, 0.05, 2.28))
	for i in 5:
		_parts.soft(["orange", "dark", "cream"][i % 3], p + Vector3(0.05 * sin(i * 2.0), 0.46, -0.86 + i * 0.43), Vector3(0.72, 0.36, 0.38), Basis(Vector3.UP, 0.1 * sin(i * 3.0)))
		if i % 2 == 0:
			_parts.soft("cream", p + Vector3(0, 1.48, -0.8 + i * 0.4), Vector3(0.6, 0.2, 0.5))

## Upholstered conference chair, same solid outline as the old one.
func seat(p: Vector3, yaw: float, finish_id: String) -> void:
	var turn := Basis(Vector3.UP, yaw)
	for part: Array in [[Vector3(0, 0.5, 0), Vector3(0.75, 0.15, 0.8)], [Vector3(0, 0.95, 0.34), Vector3(0.75, 0.8, 0.15)]]:
		_collide(p + turn * part[0], part[1])
		_root.get_child(-1).rotation.y = yaw
	_parts.soft(finish_id, p + turn * Vector3(0, 0.50, 0), Vector3(0.58, 0.13, 0.58), turn)
	_parts.soft(finish_id, p + turn * Vector3(0, 0.93, 0.32), Vector3(0.56, 0.62, 0.11), turn * Basis(Vector3.RIGHT, 0.14))
	for side: float in SIDES:
		_parts.box("metal", p + turn * Vector3(side * 0.30, 0.66, 0.02), Vector3(0.035, 0.04, 0.56), turn)
		for z: float in [-0.25, 0.28]:
			_parts.box("metal", p + turn * Vector3(side * 0.30, 0.33, z), Vector3(0.035, 0.66, 0.035), turn)

## Consoles belong to their interaction and turn their controls to the shaft.
func _face_shaft(body: RefCounted, target: Node3D) -> void:
	var holder := Node3D.new()
	target.add_child(holder)
	holder.rotation.y = PI
	body.flush(holder, _host.materials, true)
