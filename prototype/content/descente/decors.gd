extends RefCounted
## Scenery that belongs to one place only: what makes the clinic a clinic and
## the basin a cathedral. "&" squares of a drawing are kept free for it.
const SHAPES := "res://content/descente/formes/"

static func build(a: Node3D) -> void:
	for cell: Vector3i in a.carte.cells.get("&", []):
		a._collide(a.carte.world(cell) + Vector3.UP * 0.7, Vector3(1.2, 1.4, 1.2))
	match a.id:
		"A09": _clinic(a)
		"H_SALON": _salon(a)
		"S01": _basin(a)
		"P666": _listening_room(a)
		"I04": _knot(a)
		"M01": _camp(a)
		"M02": _slope(a)
		"M03": _mouth(a)

# --- tools -------------------------------------------------------------------

static func _at(a: Node3D, c: float, r: float, y := 0.0) -> Vector3:
	return a.carte.world(Vector3i.ZERO) + Vector3(c, 0, r) * a.carte.CELL + Vector3.UP * y

static func _put(a: Node3D, model: String, at: Vector3, turn := 0.0, size := 1.0, tint := Color.WHITE) -> void:
	a._models.append({"model": model, "pose": Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at), "tint": tint})

static func _tube(a: Node3D, at: Vector3, wide: float, tall: float, finish: String) -> void:
	a._instance("tube", finish, Transform3D(Basis.IDENTITY.scaled(Vector3(wide, tall, wide)), at + Vector3.UP * tall * 0.5))

static func _paint(a: Node3D, name: String, tint: String, rough := 0.8, glow := 0.0) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(tint)
	paint.roughness = rough
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		paint.emission_enabled = true
		paint.emission = Color(tint)
		paint.emission_energy_multiplier = glow
	a._materials[name] = paint

static func _show(a: Node3D, name: String, surface: SurfaceTool, finish: Variant, shadow := true) -> MeshInstance3D:
	surface.generate_normals()
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = surface.commit()
	node.material_override = a._materials[finish] if finish is String else finish
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.add_child(node)
	return node

static func _sheet() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

static func _quad(surface: SurfaceTool, p: Array[Vector3]) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		surface.add_vertex(p[i])

## A hanging cloth from a to b, gathered in folds and heavier at the hem.
static func _cloth(surface: SurfaceTool, from: Vector3, to: Vector3, top: float, foot: float, fold := 0.05, gather := 1.0) -> void:
	var along := (to - from).normalized()
	var out := Vector3(-along.z, 0, along.x)
	var steps := maxi(6, roundi(from.distance_to(to) * 14.0 * gather))
	for i in steps:
		var p: Array[Vector3] = []
		for corner: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 1.0]]:
			var t: float = float(corner[0]) / steps
			var wave: float = sin(corner[0] * 1.55) * fold * (0.55 + 0.45 * corner[1]) + sin(t * 5.0) * 0.02
			p.append(from.lerp(to, t) + out * wave + Vector3.UP * lerpf(top, foot, corner[1]))
		_quad(surface, p)

## A half-ellipse of masonry between two springing points.
static func _arch(surface: SurfaceTool, from: Vector3, to: Vector3, rise: float, deep: float, wide: float) -> void:
	var along := (to - from) * 0.5
	var middle := (from + to) * 0.5
	var out := Vector3(-along.z, 0, along.x).normalized() * wide * 0.5
	var inner: Array[Vector3] = []
	var outer: Array[Vector3] = []
	for i in 19:
		var angle := PI * i / 18.0
		inner.append(middle - along * cos(angle) + Vector3.UP * rise * sin(angle))
		outer.append(middle - along * cos(angle) * (1.0 + deep / along.length()) + Vector3.UP * (rise + deep) * sin(angle))
	for i in 18:
		_quad(surface, [inner[i] - out, inner[i] + out, inner[i + 1] + out, inner[i + 1] - out])
		_quad(surface, [inner[i] + out, outer[i] + out, outer[i + 1] + out, inner[i + 1] + out])
		_quad(surface, [outer[i] - out, inner[i] - out, inner[i + 1] - out, outer[i + 1] - out])

## Light coming down through dust: two crossed fading sheets.
static func _shaft(a: Node3D, top: Vector3, foot: Vector3, wide: float, tint: Color) -> void:
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.vertex_color_use_as_albedo = true
	haze.disable_fog = true
	var surface := _sheet()
	for turn: float in [0.0, PI / 3.0, PI * 2.0 / 3.0]:
		var side := Vector3(cos(turn), 0, sin(turn))
		for half: float in [-1.0, 1.0]:
			var p: Array = [[top, 1.0], [top + side * half * wide * 0.4, 0.0], [foot + side * half * wide, 0.0], [foot, 0.35]]
			for i: int in [0, 1, 2, 0, 2, 3]:
				surface.set_color(tint * float(p[i][1]))
				surface.add_vertex(p[i][0])
	_show(a, "Rayon", surface, haze, false)

## Dresses the inside of one room, floor and walls up to a height, like a set.
static func _clad(a: Node3D, area: Rect2i, wall: String, ground: String, high: float) -> void:
	for r in range(area.position.y, area.end.y):
		for c in range(area.position.x, area.end.x):
			var cell := Vector3i(c, r, 0)
			if a.carte.at(cell) in "#[] W":
				continue
			var at: Vector3 = a.carte.world(cell)
			a._box(at + Vector3.UP * 0.006, Vector3(1.2, 0.012, 1.2), ground)
			for side: Vector2i in a.carte.SIDES:
				if a.carte.at(cell + Vector3i(side.x, side.y, 0)) != "#":
					continue
				var out := Vector3(side.x, 0, side.y)
				var face: Vector3 = at + out * (a.carte.CELL - a.THIN * 0.5 - 0.03)
				a._box(face + Vector3.UP * high * 0.5, a._turned(Vector3(1.2, high, 0.05), side.y != 0), wall)
				a._box(face - out * 0.01 + Vector3.UP * high, a._turned(Vector3(1.2, 0.09, 0.09), side.y != 0), "bois")

# --- A09, the clinic -----------------------------------------------------------

static func _clinic(a: Node3D) -> void:
	_paint(a, "rideau", "9cc9bd", 0.95)
	_paint(a, "ligne", "3f9f8d", 0.5)
	_paint(a, "ligne_2", "d9a441", 0.5)
	_put(a, "anneau", _at(a, 12.0, 8.5), -PI * 0.5)
	a._lamp(_at(a, 12.0, 8.5, 1.9), Color("8effe0"), 1.6, 5.0)
	for i in 2:
		a._box(_at(a, 12.0, 8.5 + (i * 2 - 1) * 1.02, 0.007), Vector3(4.2, 0.012, 0.08), "ligne_2")
		a._box(_at(a, 12.0 + (i * 2 - 1) * 1.75, 8.5, 0.007), Vector3(0.08, 0.012, 2.5), "ligne_2")
	var surface := _sheet()
	# One bed, its stand and a half-drawn curtain in each observation room.
	for cell: Vector3i in a.carte.cells["b"]:
		var at: Vector3 = a.carte.world(cell)
		_put(a, "potence", at + Vector3(0.78, 0, -0.55), 0.4)
		_cloth(surface, at + Vector3(-0.95, 0, -0.9), at + Vector3(-0.95, 0, 0.35), 2.25, 0.28, 0.045, 1.3)
		_cloth(surface, at + Vector3(0.62, 0, 1.25), at + Vector3(1.15, 0, 1.25), 2.25, 0.28, 0.06, 2.4)
		a._box(at + Vector3(-0.95, 2.28, 0.15), Vector3(0.03, 0.03, 2.2), "acier")
		a._box(at + Vector3(0.1, 2.28, 1.25), Vector3(2.1, 0.03, 0.03), "acier")
		# Reading lamp and monitoring strip over the bed head.
		a._box(at + Vector3(0, 1.45, -1.05), Vector3(1.7, 0.22, 0.09), "blanc")
		a._box(at + Vector3(-0.4, 1.58, -1.02), Vector3(0.7, 0.03, 0.12), "tube")
		for i in 3:
			_tube(a, at + Vector3(0.2 + i * 0.2, 1.42, -0.99), 0.06, 0.05, ["vert", "ambre", "acier"][i])
		a._box(at + Vector3(0.62, 1.95, -1.03), Vector3(0.5, 0.34, 0.06), "noir")
		a._box(at + Vector3(0.62, 1.95, -0.995), Vector3(0.44, 0.28, 0.01), "ecran")
	for x: float in [-0.7, 0.0, 0.7]:
		_cloth(surface, _at(a, 15.6, 7.1) + Vector3(x, 0, 0), _at(a, 15.6, 7.1) + Vector3(x + 0.62, 0, 0.1), 2.2, 0.35, 0.04, 1.4)
	_show(a, "Rideaux", surface, "rideau")
	# The painted lines that lead a visitor from the entrance to the ring.
	a._box(_at(a, 3.6, 4.62, 0.006), Vector3(6.6, 0.01, 0.07), "ligne")
	a._box(_at(a, 13.5, 5.3, 0.006), Vector3(17.0, 0.01, 0.07), "ligne")
	a._box(_at(a, 13.5, 5.42, 0.006), Vector3(17.0, 0.01, 0.07), "ligne_2")
	for i in 3:
		a._label("CHAMBRE %d" % (i + 1), _at(a, 8.9 + i * 5.0, 4.12, 2.42), 0.0, 0.13, Color("1f5f55"))
	a._label("EXPOSITION", _at(a, 12.0, 6.11, 2.55), 0.0, 0.17, Color("1f5f55"))
	a._label("Le silence fait partie du soin.", _at(a, 12.0, 6.11, 2.3), 0.0, 0.10, Color("3f7f75"))

# --- Hespérie, the sealed lounge --------------------------------------------------

static func _salon(a: Node3D) -> void:
	_paint(a, "velours", "6d2430", 0.95)
	_paint(a, "tapis", "5b2a2e", 1.0)
	_paint(a, "tapis_2", "b08a4a", 1.0)
	_paint(a, "nuit", "2b5257", 0.3, 0.55)
	_paint(a, "propre", "efe6cf", 0.9)
	for color: Array in [["fiole", "3f6b3c"], ["fiole_2", "8a4a22"], ["fiole_3", "b9c6bd"]]:
		_paint(a, color[0], color[1], 0.15)
	_put(a, "piano", _at(a, 23.35, 7.45), -PI * 0.5)
	_put(a, "chaise", _at(a, 22.0, 7.5), PI * 0.5 + 0.3)
	_put(a, "horloge", _at(a, 13.0, 0.33), PI, 1.12)
	# The hands stopped at the hour of the first incident.
	a._label("02 h 17", _at(a, 13.0, 0.6, 2.75), 0.0, 0.10, Color("d8b878"))
	var turn := 0
	for cell: Vector3i in a.carte.cells["t"]:
		for i in 3:
			var angle := 0.7 + turn * 0.9 + i * TAU / 3.0
			var out := Vector3(cos(angle), 0, sin(angle))
			# One chair pushed back at every table: they rose in good order.
			_put(a, "chaise", a.carte.world(cell) + out * (0.92 if i == turn % 3 else 0.70), atan2(out.x, out.z))
		turn += 1
	# Two carpets with a gold border.
	for area: Array in [[13.5, 3.5, 15.2, 5.4], [14.0, 7.6, 15.6, 2.4]]:
		a._box(_at(a, area[0], area[1], 0.005), Vector3(area[2], 0.01, area[3]), "tapis_2")
		a._box(_at(a, area[0], area[1], 0.008), Vector3(area[2] - 0.3, 0.012, area[3] - 0.3), "tapis")
	# Tall windows, buried since the tower lay down: green water light behind.
	var surface := _sheet()
	var wall := _at(a, 0, 0).z + 0.11
	for c: float in [8.0, 10.5, 15.5, 18.0, 20.5, 23.0]:
		var x := _at(a, c, 0).x
		a._box(Vector3(x, 1.65, wall + 0.02), Vector3(1.3, 2.4, 0.03), "nuit")
		for i in 3:
			a._box(Vector3(x - 0.65 + i * 0.65, 1.65, wall + 0.05), Vector3(0.06, 2.4, 0.07), "bois")
		a._box(Vector3(x, 1.65, wall + 0.05), Vector3(1.3, 0.05, 0.06), "bois")
		_cloth(surface, Vector3(x - 1.12, 0, wall + 0.17), Vector3(x - 0.52, 0, wall + 0.17), 2.98, 0.05, 0.07, 1.6)
		_cloth(surface, Vector3(x + 0.52, 0, wall + 0.17), Vector3(x + 1.12, 0, wall + 0.17), 2.98, 0.05, 0.07, 1.6)
		_cloth(surface, Vector3(x - 1.2, 0, wall + 0.24), Vector3(x + 1.2, 0, wall + 0.24), 3.06, 2.68, 0.05, 1.2)
	# The tapestry over the service door.
	_cloth(surface, _at(a, 21.55, 9.8), _at(a, 22.3, 9.8), 3.05, 0.05, 0.06, 1.4)
	_show(a, "Velours", surface, "velours")
	for x: float in [_at(a, 9.2, 0).x, _at(a, 18.0, 0).x]:
		a._lamp(Vector3(x, 1.7, wall + 1.1), Color("6fb8b4"), 1.0, 5.5)
	# The one square of ceiling that kept its colour.
	a._box(_at(a, 17.0, 4.0, a.height_of(0) - 0.012), Vector3(1.9, 0.02, 1.9), "propre")
	# Bottles behind the bar.
	for shelf in 2:
		a._box(_at(a, 8.5, 9.78, 1.35 + shelf * 0.5), Vector3(3.6, 0.04, 0.24), "bois")
		for i in 22:
			var tall: float = 0.22 + 0.10 * a._rng.randf()
			var at := _at(a, 8.5, 9.78, 1.37 + shelf * 0.5) + Vector3(-1.7 + i * 0.162, 0, a._rng.randf_range(-0.05, 0.05))
			var glass: String = ["fiole", "fiole_2", "fiole_3"][a._rng.randi() % 3]
			_tube(a, at, 0.085, tall * 0.68, glass)
			_tube(a, at, 0.032, tall, glass)
	for cell: Vector3i in a.carte.cells["k"]:
		for i in 4:
			_tube(a, a.carte.world(cell) + Vector3(-0.42 + i * 0.27, 1.06, 0.1), 0.07, 0.12, "fiole_3")

# --- S01, the basin under the town ----------------------------------------------------

static func _basin(a: Node3D) -> void:
	_paint(a, "or", "c49a52", 0.35)
	_paint(a, "emeraude", "1f6f63", 0.3)
	_paint(a, "ivoire", "ddd6bd", 0.4)
	var tall: float = a.height_of(0)
	var surface := _sheet()
	# Ribs over the nave, then the arcade along both quays.
	var tops: Array = [5.0, 11.0, 17.0]
	for c: float in tops:
		_arch(surface, _at(a, c, 1.2, tall - 2.6), _at(a, c + 0.5, 10.8, tall - 2.6), 2.25, 0.34, 0.55)
	for row: Array in [[1.0, 5.0, 11.0], [1.0, 11.0, 17.0], [11.0, 6.0, 12.0], [11.0, 12.0, 18.0]]:
		_arch(surface, _at(a, row[1] + 0.3, row[0], tall - 2.4), _at(a, row[2] - 0.3, row[0], tall - 2.4), 1.9, 0.3, 0.6)
	_show(a, "Voutes", surface, "ivoire")
	# The dry pool: sloping floor, tiled sides, lane lines, what fell into it.
	var left := _at(a, 0.5, 3.5)
	var right := _at(a, 21.5, 6.5)
	var middle := (left + right) * 0.5
	var size := right - left
	a._box(middle + Vector3.DOWN * 2.5, Vector3(size.x, 0.1, size.z), "floor")
	for side: float in [-1.0, 1.0]:
		a._box(middle + Vector3(0, -1.35, side * (size.z * 0.5 + 0.02)), Vector3(size.x, 2.3, 0.05), "wall")
		a._box(middle + Vector3(0, -0.34, side * (size.z * 0.5 - 0.02)), Vector3(size.x, 0.14, 0.05), "or")
		a._box(middle + Vector3(side * (size.x * 0.5 + 0.02), -1.35, 0), Vector3(0.05, 2.3, size.z), "wall")
	for i in 3:
		a._box(middle + Vector3(0, -2.44, (i - 1) * 1.1), Vector3(size.x - 2.0, 0.012, 0.16), "emeraude")
	a._box(middle + Vector3(5.0, -2.42, 0.2), Vector3(7.0, 0.02, 2.6), "eau")
	_put(a, "morceau", middle + Vector3(-4.5, -1.5, 0.1), 0.6, 1.15)
	_put(a, "morceau", middle + Vector3(6.2, -2.1, -0.3), 2.2, 0.8)
	for i in 26:
		a._loose(middle + Vector3(a._rng.randf_range(-7.5, 8.5), -2.3, a._rng.randf_range(-1.4, 1.4)), Vector3.ONE * a._rng.randf_range(0.2, 0.55))
	# Two bands of mosaic round the hall and the name of the house.
	for r in range(1, 13):
		for c in range(1, 22):
			for side: Vector2i in a.carte.SIDES:
				if a.carte.at(Vector3i(c, r, 0)) == "#" or a.carte.at(Vector3i(c + side.x, r + side.y, 0)) != "#":
					continue
				var out := Vector3(side.x, 0, side.y)
				var face: Vector3 = _at(a, c, r) + out * 1.075
				for i in 6:
					var along: Vector3 = Vector3(-out.z, 0, out.x) * (-0.5 + i * 0.2)
					for band in 3:
						a._box(face + along + Vector3.UP * (2.55 + band * 0.19), a._turned(Vector3(0.17, 0.16, 0.02), side.y != 0), ["emeraude", "or", "ivoire"][(i + band * 2 + c + r) % 3])
	a._label("BAINS DE NACRE", _at(a, 11.0, 0.42, 3.75), 0.0, 0.62, Color("e6c98a"))
	a._label("L’EAU RÉPOND À QUI SE TAIT", _at(a, 11.0, 0.42, 3.32), 0.0, 0.20, Color("e6c98a"))
	# The hole they fell through: daylight, slabs held by their steel, a cut rope.
	var hole := _at(a, 7.2, 8.6, tall)
	a._box(hole + Vector3.DOWN * 0.01, Vector3(3.4, 0.03, 2.9), "ombre")
	_put(a, "morceau", hole + Vector3(-1.4, -0.7, -0.6), 0.4, 0.9)
	_put(a, "morceau", hole + Vector3(1.6, -0.45, 0.8), 2.6, 0.75)
	for i in 9:
		a._bar(hole + Vector3(a._rng.randf_range(-1.6, 1.6), 0, a._rng.randf_range(-1.3, 1.3)), hole + Vector3(a._rng.randf_range(-1.9, 1.9), -1.0 - a._rng.randf(), a._rng.randf_range(-1.6, 1.6)), 0.03, 0.03, "acier")
	_tube(a, hole + Vector3(0.2, -3.1, 0.1), 0.03, 3.1, "trim")
	_shaft(a, hole + Vector3.DOWN * 0.1, _at(a, 7.6, 8.8, 0.05), 2.3, Color(0.42, 0.50, 0.46))
	var beam := SpotLight3D.new()
	beam.position = hole + Vector3.DOWN * 0.4
	beam.rotation_degrees = Vector3(-90, 0, 0)
	beam.light_color = Color("d4ede2")
	beam.light_energy = 9.0
	beam.spot_range = tall + 2.0
	beam.spot_angle = 26.0
	a.add_child(beam)
	a._lamp(_at(a, 14.0, 8.5, 0.9), Color("3fae9c"), 1.8, 8.0)
	a._lamp(middle + Vector3(3.0, -1.2, 0), Color("3f8f86"), 1.6, 8.0)

# --- 666, the room that listens ---------------------------------------------------------

static func _listening_room(a: Node3D) -> void:
	for color: Array in [["bar", "24474a"], ["soin", "cfdeda"], ["ciel", "7fb3cc"], ["gazon", "4d7d3c"], ["dalle", "c8d3cf"], ["laiton", "a77f3c"], ["secours", "b8632c"], ["beton", "8d9190"], ["nuage", "eef3f4"]]:
		_paint(a, color[0], color[1], 0.85)
	# Four sets lifted from upstairs. Their walls stop short of the ceiling.
	_clad(a, Rect2i(6, 1, 7, 5), "bar", "bois", 2.7)
	_clad(a, Rect2i(14, 1, 8, 5), "soin", "dalle", 2.7)
	_clad(a, Rect2i(23, 1, 4, 5), "secours", "beton", 2.7)
	_clad(a, Rect2i(8, 10, 7, 5), "ciel", "gazon", 2.7)
	_put(a, "toboggan", _at(a, 13.0, 11.6), PI)
	for i in 7:
		var at := _at(a, 7.7, 10.3 + i * 0.62, 1.6 + 0.35 * sin(i * 2.3)) + Vector3(0.08, 0, 0)
		for k in 3:
			a._ball(at + Vector3(0, 0.05 * k, 0.16 * (k - 1)), Vector3(0.05, 0.20 + 0.06 * (k % 2), 0.34), "nuage")
	# The bar of the 30: bottles, stools and a neon that spells the wrong floor.
	for i in 16:
		_tube(a, _at(a, 6.75 + i * 0.32, 0.42, 1.62), 0.08, 0.24, ["accent", "laiton", "verre"][i % 3])
	a._box(_at(a, 9.2, 0.42, 1.6), Vector3(6.6, 0.04, 0.22), "bois")
	for cell: Vector3i in a.carte.cells["k"]:
		_tube(a, a.carte.world(cell) + Vector3(0, 0, 0.95), 0.34, 0.06, "accent")
		_tube(a, a.carte.world(cell) + Vector3(0, 0, 0.95), 0.05, 0.72, "acier")
		_tube(a, a.carte.world(cell) + Vector3(0, 0.70, 0.95), 0.34, 0.07, "tissu")
	a._label("BAR DU 30", _at(a, 9.0, 0.17, 2.35), 0.0, 0.28, Color("ffb36a"))
	for cell: Vector3i in a.carte.cells["b"]:
		_put(a, "potence", a.carte.world(cell) + Vector3(0.75, 0, -0.5))
	a._label("REFUGE", _at(a, 25.0, 0.17, 2.3), 0.0, 0.34, Color("ffd9a0"))
	for tint: Array in [[9.5, 3.0, "ffb070"], [18.0, 3.0, "c8f4ea"], [25.0, 3.0, "ff9a50"], [10.5, 12.0, "bfe4ff"]]:
		a._lamp(_at(a, tint[0], tint[1], 2.3), Color(tint[2]), 1.5, 6.0)
	# Raw timber holds every set up from behind: seen from the corridor.
	for c: float in [7.0, 10.0, 15.0, 18.0, 24.0]:
		a._bar(_at(a, c, 6.62, 0.0), _at(a, c, 6.15, 2.5), 0.07, 0.07, "bois")
	a._lamp(_at(a, 19.0, 11.0, 2.6), Color("ffb890"), 1.8, 8.0)
	_breach(a, _at(a, 21.0, 14.62), 1.0)

## The breach: a leaning ring of stones round something that is not a wall.
static func _breach(a: Node3D, at: Vector3, size: float) -> void:
	for i in 13:
		var angle := -0.35 + (PI + 0.7) * i / 12.0
		var out := Vector3(cos(angle) * 1.05, sin(angle) * 1.42, 0)
		a._loose(at + Vector3(0, 1.15, 0) + out * size + Vector3(0, 0, 0.05 * sin(i * 3.0)), Vector3(0.42, 0.46, 0.4) * size)
	var rift := ShaderMaterial.new()
	rift.shader = preload("res://content/descente/breche.gdshader")
	var plane := MeshInstance3D.new()
	plane.name = "Breche"
	plane.mesh = QuadMesh.new()
	plane.mesh.size = Vector2(2.1, 2.7) * size
	plane.material_override = rift
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.add_child(plane)
	plane.position = at + Vector3(0, 1.3, -0.12)
	plane.rotation.y = PI
	a._lamp(at + Vector3(0, 1.4, -1.0), Color("ff5a2c"), 2.4, 6.5)

# --- I04, the knot of the choir -----------------------------------------------------------

static func _knot(a: Node3D) -> void:
	_paint(a, "gravure", "ff6a2a", 0.6, 1.4)
	var heart: Vector3 = a.carte.anchors["Z"] + Vector3(0, 0, 2.6)
	# Rings cut in the floor around the choir, open towards the hall.
	for ring in 5:
		var far := 3.4 + ring * 2.3
		var count := 14 + ring * 9
		for i in count:
			var angle := PI + PI * (i + 0.5) / count
			var at := heart + Vector3(cos(angle), 0, sin(angle)) * far
			if a.carte.mark_at(at) in "#% ":
				continue
			a._box(at + Vector3.UP * 0.05, Vector3(PI * far / count * 0.7, 0.03, 0.05), "gravure", false, Basis(Vector3.UP, PI * 0.5 - angle))
	# Listening horns, rank upon rank, all turned to the same mouth.
	for i in 9:
		var angle := PI + 0.42 + (PI - 0.84) * i / 8.0
		var at: Vector3 = heart + Vector3(cos(angle), 0, sin(angle)) * 6.6
		if a.carte.mark_at(at) in "#% zGH" or i == 4:
			continue
		at = a.carte.fill(at)
		var out := heart - at
		_put(a, "pavillon", at, atan2(-out.x, -out.z), 1.25)
		a._collide(at + Vector3.UP * 0.7, Vector3(0.6, 1.4, 0.6))
	for i in 5:
		var angle := PI + 0.3 + (PI - 0.6) * i / 4.0
		_put(a, "aiguille", heart + Vector3(cos(angle), 0, sin(angle) * 0.4) * 3.6 + Vector3.DOWN * 0.8, i * 1.3, 0.55)
	a._lamp(heart + Vector3(-2.2, 1.4, -1.9), Color("ff8a4a"), 6.0, 10.0)
	a._lamp(heart + Vector3(2.4, 4.0, -2.2), Color("ffb487"), 5.5, 10.0)

# --- the mountain ------------------------------------------------------------------

## Firs on the rock around a place, never on a square one can walk.
static func _firs(a: Node3D, every: int) -> void:
	var index := 0
	for r in a.carte.size.y:
		for c in a.carte.size.x:
			var cell := Vector3i(c, r, 0)
			if a.carte.at(cell) != "#" or not a._touches_open(cell):
				continue
			index += 1
			if index % every == 0:
				var h := absi(hash(cell))
				_put(a, "sapin", _at(a, c + (h % 5) * 0.12 - 0.24, r, a.height_of(0) - 0.9 - (h % 4) * 0.15), h % 7, 0.55 + (h % 9) * 0.07, Color.WHITE)

static func _camp(a: Node3D) -> void:
	_firs(a, 4)
	_put(a, "tente", _at(a, 6.5, 2.5), 0.15, 1.5, Color("ffb27a"))
	_put(a, "tente", _at(a, 17.5, 8.5), PI * 0.5, 1.2, Color("9fd0e6"))
	a._lamp(_at(a, 6.5, 2.5, 1.2), Color("ffb060"), 1.8, 5.0)
	a.stand("relais", _at(a, 24.0, 2.0), 0.6)

static func _slope(a: Node3D) -> void:
	_firs(a, 6)

static func _mouth(a: Node3D) -> void:
	# The last daylight, coming in from behind the way back.
	_shaft(a, _at(a, 1.0, 2.0, 6.0), _at(a, 7.0, 3.6, 0.1), 2.6, Color(0.30, 0.36, 0.42))
	a._lamp(_at(a, 2.0, 3.0, 3.0), Color("cfe2f5"), 3.2, 12.0)
