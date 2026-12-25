extends RefCounted
## Aftermath dressing in the local coordinates of each west wing. No gameplay RNG.
const Wing = preload("res://scripts/floor_wing.gd")

static func dress(kit: RefCounted, number: int) -> void:
	var rooms: Array = Wing.ROOMS[number]
	var length := Wing.FOOTPRINT.size.y / rooms.size()
	_gallery(kit, number)
	for i in rooms.size():
		var z := -Wing.HALF_DEPTH + (i + 0.5) * length
		if number == 29:
			_suite(kit, i, z)
		else:
			var main: Variant = Wing.Interiors.ROOMS[number][i][1]
			_room(kit, number, i, z, main if main is String else main[0])

static func _gallery(kit: RefCounted, number: int) -> void:
	# The torn strip starts on one of the ceiling crossbars. Keep all hanging
	# parts above a standing player and the green exit strips unobstructed.
	var bay: float = [-12.0, -4.0, 4.0, 12.0][number % 4]
	_ceiling(kit, Vector3(-22.15, 4.04, bay))
	kit.scatter(Vector3(-20.2, 0.02, bay), Vector2(1.86, 2.45), 16)
	kit.crack(Vector3(-18.28, 0.022, bay - 1.7), Vector3(-22.6, 0.022, bay + 1.1))
	var side := 1.0 if bay < 0 else -1.0
	var leak := side * (3.4 + (number % 3) * 0.75)
	kit.beam("copper", Vector3(-18.37, 3.9, leak - 1.8), Vector3(-18.45, 2.82, leak), 0.105, 0.105)
	kit.beam("iron", Vector3(-18.45, 2.82, leak), Vector3(-18.69, 2.78, leak), 0.14, 0.14)
	kit.stain(Vector3(-19.1, 0.018, leak), Vector2(1.45, 2.4))
	kit.scatter(Vector3(-18.95, 0.02, leak), Vector2(0.52, 1.6), 7, "wood")
	for i in range(5):
		var height := 1.26 + 0.4 * sin(i * 2.17)
		kit.box("ash", Vector3(-18.108, 2.82 - height * 0.5, leak + i * 0.093 - 0.18), Vector3(0.022, height, 0.085))
	if number == 29:
		# The wet steps turn into room 12903, but none return.
		for i in range(14):
			var t := float(i) / 13.0
			var angle := t * PI * 0.5
			var p := Vector3(-19.05 - 5.85 * t * t, 0.03, lerpf(leak, -5.0, sin(angle)))
			_print(kit, p, angle, i)
		_case(kit, Vector3(-22.05, 0.0, -2.35), 0.42)
		kit.scatter(Vector3(-22.0, 0.02, -3.1), Vector2(0.56, 1.28), 6, "paper")

static func _print(kit: RefCounted, p: Vector3, yaw: float, index: int) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var foot := p + basis.x * (0.105 if index % 2 == 0 else -0.105)
	kit.box("wet", foot - basis.z * 0.06, Vector3(0.112, 0.006, 0.14), basis)
	kit.box("wet", foot + basis.z * 0.088, Vector3(0.085, 0.006, 0.083), basis)

static func _ceiling(kit: RefCounted, anchor: Vector3) -> void:
	var end := anchor + Vector3(2.48, -1.23, 0.17)
	kit.box("black", anchor + Vector3(1.27, 0.02, 0), Vector3(2.64, 0.10, 0.88))
	kit.beam("plaster", anchor, end, 0.71, 0.09)
	for side: int in [-1, 1]:
		var edge := Vector3.BACK * (side * 0.36)
		kit.beam("iron", anchor + edge, end + edge, 0.05, 0.11)
	kit.cable(anchor + Vector3(0.1, 0, 0.17), end + Vector3(0.02, -0.02, 0.13), 0.67)
	kit.cable(end, anchor + Vector3(2.6, 0.03, -0.16), 0.69)
	kit.box("ember", end + Vector3(0, -0.062, 0.14), Vector3(0.09, 0.05, 0.13))

static func _case(kit: RefCounted, p: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	kit.box("cloth", p + Vector3.UP * 0.114, Vector3(0.78, 0.21, 0.51), basis)
	for side in [-1, 1]:
		kit.box("black", p + Vector3.UP * 0.113 + basis.x * (side * 0.23), Vector3(0.057, 0.225, 0.53), basis)
	kit.box("iron", p + basis.z * 0.29 + Vector3.UP * 0.12, Vector3(0.23, 0.037, 0.088), basis)
	kit.box("paper", p + basis.x * 0.11 + basis.z * 0.17 + Vector3.UP * 0.221, Vector3(0.09, 0.007, 0.16), basis.rotated(Vector3.UP, 0.23))

static func _suite(kit: RefCounted, index: int, z: float) -> void:
	var side := -1.0 if index % 2 == 0 else 1.0
	# Torn pages under the door, then a different departure in each suite.
	kit.scatter(Vector3(-25.5, 0, z), Vector2(1.74, 0.85), 5, "paper")
	kit.crack(Vector3(-34.1, 0.02, z - side * 2.4), Vector3(-40.6, 0.02, z + side * 1.48))
	kit.scatter(Vector3(-41.18, 0, z + side * 2.26), Vector2(0.75, 1.44), 9, "wood")
	match index:
		0:
			_case(kit, Vector3(-33.8, 0.585, z - 4.41), -0.09)
			_case(kit, Vector3(-34.1, 0, z - 3.11), 0.62)
			kit.scatter(Vector3(-46.8, 0.02, z + 1.52), Vector2(1.58, 1.19), 13, "paper")
		1:
			_sprinkler(kit, Vector3(-39.8, 0, z + 1.25))
			for i in range(10):
				_print(kit, Vector3(-40.04 - i * 0.55, 0.025, z + 1.23), PI / 2.0, i)
		2:
			_ceiling(kit, Vector3(-40.6, 5.37, z - 0.88))
			kit.cable(Vector3(-42, 4.37, z - 1.94), Vector3(-37.1, 5.35, z + 0.75), 2.03)
			kit.scatter(Vector3(-39.7, 0.016, z - 0.68), Vector2(1.47, 1.89), 19)
			kit.scatter(Vector3(-36.0, 0.016, z + 0.96), Vector2(1.23, 0.88), 8, "glass")
			_case(kit, Vector3(-34.69, 0.017, z - 1.81), 0.73)
			kit.stain(Vector3(-46.9, 0.023, z - 1.63), Vector2(2.38, 1.71), "ash")
			kit.scatter(Vector3(-46.8, 0.02, z - 1.63), Vector2(1.68, 1.44), 16)
			kit.scatter(Vector3(-48.7, 0.90, z + 0.18), Vector2(0.27, 0.65), 6, "plaster")
			# The throw has slipped off one corner of the bed.
			for i in 7:
				var start := Vector3(-48.22, 0.91, z + 0.28 + i * 0.13)
				var drop := 0.65 + 0.16 * sin(i * 1.8)
				kit.box("cloth", start - Vector3.RIGHT * 0.36, Vector3(0.74, 0.033, 0.133))
				var turn := Basis(Vector3.BACK, 0.15 + 0.07 * cos(i * 1.8))
				kit.box("cloth", start + turn * Vector3.DOWN * drop * 0.5, Vector3(0.045, drop, 0.133), turn)
			kit.cable(Vector3(-45, 4.25, z - 4.68), Vector3(-49.5, 4.25, z - 4.68), 2.37)
			_broken_blind(kit, z + 2.64)
			_split_wall(kit, Vector3(-48.25, 4.18, z - 4.89))
			kit.note("04 h 12", Vector3(-47.15, 1.88, z - 4.87), 0.0, 0.18)
		3:
			# The same time appears on the opposite wall of the next suite.
			kit.note("04 h 12", Vector3(-47.15, 1.88, z + 4.87), PI, 0.18)
			_split_wall(kit, Vector3(-48.25, 4.18, z + 4.89))
			kit.scatter(Vector3(-47.1, 0, z + 3.98), Vector2(1.8, 0.62), 8)
			_tallies(kit, Vector3(-48.02, 1.28, z + 4.89), 4)
		4:
			_ceiling(kit, Vector3(-32.8, 5.37, z - 1.29))
			kit.scatter(Vector3(-31.0, 0, z - 1.5), Vector2(2.28, 1.95), 24)
			kit.box("cloth", Vector3(-48.25, 0.47, z), Vector3(0.056, 0.88, 1.47), Basis(Vector3.BACK, 0.1))
		5:
			_broken_blind(kit, z - 1.6)
			kit.stain(Vector3(-57.4, 0, z + 1.08), Vector2(2.2, 3.5))
			kit.scatter(Vector3(-57.47, 0, z + 1.08), Vector2(1.95, 2.98), 21, "glass")
			kit.cable(Vector3(-59.2, 5.36, z - 3.36), Vector3(-59.2, 5.36, z + 3.14), 2.73)

static func _broken_blind(kit: RefCounted, z: float) -> void:
	# The east-facing slats hang from a bent ceiling rail. One cord has slipped.
	var hook := Vector3(-59.26, 5.36, z - 1.5)
	var end := hook + Vector3(0.39, -1.02, 3)
	kit.beam("iron", hook, end, 0.11, 0.09)
	kit.cable(end, end + Vector3(-0.4, 1.02, 0), 0.54)
	for i in 12:
		if i in [3, 8, 9]:
			continue
		var length := 1.84 + 0.67 * sin(i * 2.55)
		var top := hook.lerp(end, (i + 0.5) / 12.0)
		var fold := Basis(Vector3.UP, -0.22 * i) * Basis(Vector3.BACK, 0.21 + 0.12 * sin(i))
		kit.box("cloth", top + fold * Vector3.DOWN * length * 0.5, Vector3(0.023, length, 0.24), fold)

static func _split_wall(kit: RefCounted, origin: Vector3) -> void:
	var last := origin
	for i in range(1, 10):
		var next := origin + Vector3(i * 0.084 + sin(i * 2.9) * 0.17, -i * 0.29, 0)
		kit.beam("ash", last, next, 0.012, 0.057 - i * 0.005)
		if i == 3 or i == 6:
			kit.beam("ash", next, next + Vector3(-0.57, -0.23, 0), 0.01, 0.022)
		last = next

static func _tallies(kit: RefCounted, wall: Vector3, groups: int) -> void:
	for group in groups:
		var at := wall + Vector3.RIGHT * group * 0.47
		for tick in range(4):
			kit.box("ash", at + Vector3.RIGHT * tick * 0.07, Vector3(0.025, 0.29, 0.01), Basis(Vector3.BACK, 0.05 * tick))
		kit.box("ash", at + Vector3(0.102, 0.0, -0.004), Vector3(0.39, 0.025, 0.011), Basis(Vector3.BACK, -0.48))

static func _sprinkler(kit: RefCounted, p: Vector3) -> void:
	# A broken riser high over the water line, with runoff confined to the slab.
	kit.beam("copper", p + Vector3(-2.2, 5.37, 0), p + Vector3(0, 4.67, 0), 0.1, 0.1)
	kit.box("red", p + Vector3.UP * 4.6, Vector3(0.19, 0.14, 0.19))
	kit.stain(p + Vector3.UP * 0.018, Vector2(2.4, 1.64))
	kit.scatter(p + Vector3.UP * 0.018, Vector2(1.87, 1.23), 11)

static func _room(kit: RefCounted, number: int, index: int, z: float, fixture: String) -> void:
	var side := -1.0 if (number + index) % 2 == 0 else 1.0
	var rupture := Vector3(-38.0 - (number + index) % 5, 0, z + side * 2.82)
	kit.crack(rupture + Vector3(3.2, 0, -side), rupture + Vector3(-4.3, 0, -side * 3.74))
	if number in [26, 21] or (number + index) % 4 == 0:
		_sprinkler(kit, rupture)
	else:
		_ceiling(kit, rupture + Vector3(-1.3, 5.37, 0))
		kit.scatter(rupture, Vector2(2.22, 1.74), 12)
	var spill := Vector3(-47.24, 0, z + side * 1.18)
	match fixture:
		"stacks", "desks", "council", "audience", "low_shelves", "play_tables", "workbench":
			kit.scatter(spill, Vector2(1.94, 1.63), 13, "paper")
			kit.box("blue", spill, Vector3(0.31, 0.052, 0.46), Basis(Vector3.UP, 0.53))
		"cots", "lounge", "dining", "cabins", "banquet":
			_case(kit, spill + Vector3.RIGHT, 0.57 * side)
			kit.scatter(spill, Vector2(1.47, 1.31), 7, "cloth")
		"servers", "storage", "watch":
			kit.cable(Vector3(-48.82, 2.21, z + side * 1.7), Vector3(-46.1, 5.37, z + side * 1.24), 1.77)
			kit.scatter(spill, Vector2(1.4, 1.2), 8, "iron")
		_:
			kit.scatter(spill, Vector2(1.73, 1.18), 13, "glass")
			kit.stain(spill, Vector2(1.37, 0.88), "ash")
