extends RefCounted
## At 542 m above chart datum, the damage on A31 comes from wind and roof
## fragments. Leave the touchdown square, cable mouth and blue lane clear.

static func dress(kit: RefCounted) -> void:
	_broken_lights(kit)
	_wind_screen(kit)
	_torn_cladding(kit)
	_drag_marks(kit)
	_west_plant(kit)

# A section of light track is hanging off the south face of the gantry.
# The intact hoist cable is on the other side, further east at x=1.8.
static func _broken_lights(kit: RefCounted) -> void:
	var hinge := Vector3(0.55, 2.92, 0.15)
	var end := Vector3(-1.32, 2.38, 0.32)
	kit.beam("black", hinge, end, 0.14, 0.14)
	kit.beam("iron", hinge + Vector3.UP * 0.08, end + Vector3.UP * 0.08, 0.045, 0.17)
	for i in 5:
		var lamp := hinge.lerp(end, 0.10 + i * 0.195)
		kit.box("iron", lamp + Vector3.DOWN * 0.08, Vector3(0.27, 0.09, 0.18), Basis(Vector3.BACK, 0.28))
		kit.box("ember" if i in [0, 3] else "ash", lamp + Vector3.DOWN * 0.13, Vector3(0.20, 0.04, 0.13), Basis(Vector3.BACK, 0.28))
	kit.cable(Vector3(-2.95, 2.88, 0.13), end, 0.49)
	kit.cable(Vector3(-1.87, 2.86, 0.13), end, 0.28)
	kit.cable(Vector3(3.43, 2.95, 0.16), Vector3(2.78, 1.12, 1.25), 0.60)
	kit.beam("copper", end, end + Vector3(-0.09, -0.22, 0.06), 0.018, 0.018)

# Wind has pinned a ripped, striped fabric screen against the east guard.
# Unequal tails fold back over the rail, with a split open to the shaft.
static func _wind_screen(kit: RefCounted) -> void:
	for i in 11:
		if i == 7:
			continue
		var z := 0.97 + i * 0.16
		var x := 2.87 + sin(i * 1.6) * 0.035
		var top := 1.19 + sin(i * 1.8) * 0.03
		var length := 0.86 - 0.28 * cos(i * 1.1) - (0.50 if i == 6 else 0.0)
		var lean := -0.13 - 0.10 * cos(i * 1.7)
		var fold := Basis(Vector3.BACK, lean)
		var origin := Vector3(x, top, z)
		kit.box("red", origin + fold * Vector3.DOWN * length * 0.5, Vector3(0.035, length, 0.164), fold)
		if length > 0.24:
			kit.box("paper", origin + fold * Vector3(0.021, -0.18, 0), Vector3(0.011, 0.104, 0.164), fold)
		kit.box("red", origin + Vector3(-0.12, -0.01, 0), Vector3(0.27, 0.032, 0.164))
	kit.beam("iron", Vector3(2.96, 0.17, 0.98), Vector3(3.06, 0.08, 2.81), 0.06, 0.07)
	kit.cable(Vector3(2.85, 1.06, 2.7), Vector3(3.34, 0.09, 2.39), 0.22)
	kit.stain(Vector3(3.61, 0, 2.06), Vector2(1.48, 0.75))
	kit.scatter(Vector3(3.64, 0, 2.7), Vector2(0.66, 0.5), 14, "glass")

# Corrugations run right across the fold of each sheet. Low fragments have
# settled on the deck, the tall ones are caught on existing plant housings.
static func _sheet(kit: RefCounted, at: Vector3, yaw: float, length: float, pitch: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var edge := at + turn * Vector3.RIGHT * length * 0.5
	var bent := turn * Basis(Vector3.BACK, pitch)
	var lip := edge + bent * Vector3.RIGHT * length * 0.16
	kit.box("iron", at, Vector3(length, 0.026, 0.88), turn)
	kit.box("ash", lip, Vector3(length * 0.32, 0.026, 0.88), bent)
	for i in 7:
		var rib := Vector3(0, 0.022, i * 0.13 - 0.39)
		kit.box("ash", at + turn * rib, Vector3(length, 0.022, 0.042), turn)
		kit.box("iron", lip + bent * rib, Vector3(length * 0.32, 0.022, 0.042), bent)
	kit.box("red", at + turn * Vector3(-length * 0.41, 0.036, 0), Vector3(0.11, 0.012, 0.88), turn)

static func _torn_cladding(kit: RefCounted) -> void:
	_sheet(kit, Vector3(4.79, 0.04, 2.62), -0.36, 1.67, 0.26)
	_sheet(kit, Vector3(-1.51, 0.04, 6.66), 0.24, 2.3, 0.20)
	kit.scatter(Vector3(-1.33, 0, 6.33), Vector2(2.67, 0.84), 22, "concrete")
	kit.scatter(Vector3(5.5, 0, 3.17), Vector2(0.87, 0.8), 13, "plaster")
	kit.scatter(Vector3(1.64, 0, 6.35), Vector2(1.45, 0.65), 14, "glass")
	for i in 6:
		kit.box("paper", Vector3(3.1 - i * 0.83, 0.018, 6.65 + sin(i * 3.44) * 0.48),
			Vector3(0.21, 0.006, 0.30), Basis(Vector3.UP, i * 1.47))

static func _drag_marks(kit: RefCounted) -> void:
	# Two sets of gouges follow the windsock's prevailing bearing (-X, -Z).
	for start: Vector3 in [Vector3(10, 0, 4.3), Vector3(3.47, 0, 8.22)]:
		for i in 3:
			var a := start + Vector3(-0.28 * i, 0.012, 0.13 * i)
			var b := a + Vector3(-4.46 + 0.44 * i, 0, -1.49)
			kit.beam("ash", a, b, 0.045, 0.009)
			kit.beam("iron", a.lerp(b, 0.49) + Vector3.UP * 0.007, b, 0.014, 0.006)
	kit.crack(Vector3(2.86, 0, 2.82), Vector3(5.93, 0, 3.74), 0.052)
	kit.crack(Vector3(4.86, 0, 3.4), Vector3(5.83, 0, 1.93))
	kit.stain(Vector3(1.24, 0, 6.07), Vector2(1.64, 0.66))
	kit.stain(Vector3(6.39, 0, 2.11), Vector2(1.52, 0.44))
	# A lone set of wet boot prints ends at the closed section of railing.
	for i in 6:
		var step := Vector3(5.96 - i * 0.59, 0.016, 1.45 + 0.24 * (i % 2))
		var turn := Basis(Vector3.UP, -0.14 if i % 2 == 0 else 0.12)
		kit.box("wet", step, Vector3(0.17, 0.006, 0.104), turn)
		kit.box("wet", step + turn * Vector3.RIGHT * 0.16, Vector3(0.071, 0.006, 0.087), turn)

static func _west_plant(kit: RefCounted) -> void:
	# Ripped condenser shrouds on the west deck, off both walking axes.
	for x in [-42.0, -51.0]:
		var elbow := Vector3(x, 1.5, -5.08)
		kit.beam("iron", elbow, elbow + Vector3(-1.46, 1.56, -0.53), 0.13, 0.09)
		kit.cable(elbow + Vector3(-1.46, 1.56, -0.53), elbow + Vector3(-2.27, -0.45, 0), 0.58)
		kit.stain(Vector3(x, 0, -4.2), Vector2(2.45, 0.7))
		_sheet(kit, Vector3(x - 1.26, 0.05, -4.33), 0.16, 2.62, 0.77)
		kit.scatter(Vector3(x - 1.2, 0, -3.48), Vector2(1.9, 0.85), 12, "iron")
