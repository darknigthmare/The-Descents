extends RefCounted
## Survey in metres on the island chart. The roof is a deck above storey 130.
const STOREYS := 130
const BASE_Y := -500.0
const ROOF_Y := 42.0
const SUMMIT_Y := 50.0
const MAX_WIDTH := 120.0
const MAX_DEPTH := 90.0
const AUBE_CROWN := Rect2(-60.0, -30.0, 72.0, 60.0)
const AUBE_GROUND := Rect2(-108.0, -59.0, MAX_WIDTH, MAX_DEPTH)
const HESPERIE_GROUND := Rect2(34.0, -51.0, MAX_WIDTH, MAX_DEPTH)
const HESPERIE_CROWN := Rect2(34.0, -30.0, 64.0, 48.0)
const HESPERIE_HINGE := Vector3(46.0, -144.0, -6.0)
const CROWN_FIRST := 116
const CROWN_BASE_Y := -48.0
const LOWER_PITCH := (CROWN_BASE_Y - BASE_Y) / (CROWN_FIRST - 1)
const UPPER_PITCH := (ROOF_Y - CROWN_BASE_Y) / (STOREYS - CROWN_FIRST + 1)
const TIER_STARTS: Array[int] = [1, 43, 77, 98, 108, CROWN_FIRST]
const PLATES: Array[Vector2] = [Vector2(120,90), Vector2(114,86), Vector2(106,80), Vector2(96,74), Vector2(84,66)]

static func physical_storey(sector: int) -> int:
	# The express shaft joins 106 to the fire station of the 5: the lowest
	# sectors keep the ground numbering, just above the drowned streets.
	return 100 + sector if sector > 5 else sector

static func floor_y(storey: int) -> float:
	var n := clampi(storey, 1, STOREYS + 1)
	if n >= CROWN_FIRST:
		return CROWN_BASE_Y + (n - CROWN_FIRST) * UPPER_PITCH
	return BASE_Y + (n - 1) * LOWER_PITCH

static func footprint(tower: StringName, storey: int) -> Rect2:
	if storey < TIER_STARTS[1]:
		return AUBE_GROUND if tower == &"aube" else HESPERIE_GROUND
	var crown := AUBE_CROWN if tower == &"aube" else HESPERIE_CROWN
	if storey >= CROWN_FIRST:
		return crown
	var tier := 0
	for i in range(1, PLATES.size()):
		if storey >= TIER_STARTS[i]:
			tier = i
	var size := PLATES[tier]
	if tower == &"aube":
		# The broad north and west setbacks leave the quay and the east rescue bay clear.
		var south := crown.end.y + (size.y - crown.size.y) / (MAX_DEPTH - crown.size.y)
		return Rect2(crown.end.x - size.x, south - size.y, size.x, size.y)
	return Rect2(crown.position.x, crown.get_center().y - size.y * 0.5, size.x, size.y)

static func gross_area(tower: StringName) -> float:
	var result := 0.0
	for storey in range(1, STOREYS + 1):
		result += footprint(tower, storey).get_area()
	return result

static func wayfinding_label(sector: int) -> String:
	return "Toit · A31" if sector == 31 else "Étage %d · A%02d" % [physical_storey(sector), sector]
