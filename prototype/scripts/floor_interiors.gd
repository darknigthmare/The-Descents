extends RefCounted
## Programme and furniture of Aube's rooms. A room is a sequence of three bands:
## a foyer behind the gallery, the main activity, then a bay facing the sea.
## A pair furnishes both sides of the entrance axis; a single name fills the
## band and is walked around. Coordinates are local to FloorWing, in metres.

const Furniture = preload("res://scripts/core_furniture.gd")
const FOYER := Vector2(-33.8, -28.8)
const MAIN := Vector2(-46.8, -36.5)
const BAY := Vector2(-58.4, -50.0)
const SCREEN := -34.9
const LATTICE := -48.6
const AXIS := 1.35
# The side aisle at +0.40 of the room length runs clear from door to window.
const AISLE := 0.40
const AISLE_HALF := 0.75

const ROOMS := {
	28: [
		[["counter", "lounge"], ["stacks", "stacks"], ["desks", "lounge"]],
		[["lounge", "plants"], "council", ["lounge", "counter"]],
		[["counter", "plinths"], ["desks", "desks"], ["drafting", "drafting"]]],
	27: [
		[["lockers", "cushions"], ["low_shelves", "low_shelves"], "hut"],
		[["lockers", "plinths"], ["play_tables", "play_tables"], ["aquarium", "cushions"]],
		[["lockers", "plants"], ["cots", "cots"], ["cushions", "aquarium"]]],
	26: [
		[["counter", "plants"], ["cabins", "cabins"], ["loungers", "loungers"]],
		[["lockers", "plants"], "basin", ["loungers", "loungers"]]],
	25: [
		[["lockers", "crates"], ["workbench", "workbench"], ["crates", "machines"]],
		[["counter", "lockers"], ["storage", "storage"], ["crates", "crates"]],
		[["lounge", "lockers"], "watch", ["cots", "lounge"]]],
	24: [
		[["counter", "plants"], "audience", ["lounge", "lounge"]],
		[["counter", "plants"], ["banquet", "banquet"], ["buffet", "lounge"]]],
	23: [
		[["counter", "plants"], "relief", ["plinths", "plinths"]],
		[["plinths", "crates"], ["scaffold", "workbench"], ["plinths", "drafting"]],
		[["plinths", "plinths"], "twins", ["lounge", "lounge"]]],
	22: [
		[["counter", "plants"], ["beds_of_plants", "beds_of_plants"], ["plants", "lounge"]],
		[["plants", "lounge"], ["bar", "dining"], ["lounge", "dining"]],
		[["counter", "plinths"], ["clothes", "clothes"], ["cabins", "lounge"]],
		[["counter", "plinths"], ["stacks", "stacks"], ["lounge", "low_shelves"]]],
	21: [
		[["lockers", "crates"], ["range", "range"], ["buffet", "machines"]],
		[["lockers", "crates"], ["storage", "storage"], ["machines", "crates"]],
		[["buffet", "counter"], ["dining", "dining"], ["dining", "lounge"]]],
	20: [
		[["counter", "lockers"], ["cots", "cots"], ["lounge", "dining"]],
		[["counter", "watch_desk"], ["storage", "storage"], ["workbench", "crates"]]],
	19: [
		[["kitchen", "lockers"], ["dining", "lounge"], ["bedroom", "drafting"]],
		[["lockers", "kitchen"], ["lounge", "low_shelves"], ["bedroom", "lounge"]],
		[["kitchen", "plants"], ["lounge", "dining"], ["low_shelves", "bedroom"]]],
	18: [
		[["kitchen", "lockers"], ["lounge", "dining"], ["bedroom", "bedroom"]],
		[["plants", "kitchen"], ["dining", "stacks"], ["bedroom", "lounge"]]],
	17: [
		[["lockers", "machines"], ["servers", "servers"], ["machines", "machines"]],
		[["counter", "lockers"], "watch", ["drafting", "lounge"]],
		[["lockers", "crates"], ["storage", "storage"], ["workbench", "crates"]]]
}

# North then south court beside the core: west, middle and east bays.
const COURTS := {
	29: [["lounge", "plants", "lounge"], ["counter", "lounge", "plants"]],
	28: [["desks", "plants", "lounge"], ["lounge", "counter", "drafting"]],
	27: [["play_tables", "cushions", "lockers"], ["low_shelves", "aquarium", "cushions"]],
	26: [["loungers", "plants", "loungers"], ["counter", "plants", "loungers"]],
	25: [["storage", "crates", "machines"], ["workbench", "crates", "lockers"]],
	24: [["banquet", "plants", "lounge"], ["buffet", "lounge", "plants"]],
	23: [["plinths", "lounge", "plinths"], ["plinths", "plants", "drafting"]],
	22: [["clothes", "plants", "counter"], ["beds_of_plants", "lounge", "low_shelves"]],
	21: [["range", "crates", "lockers"], ["storage", "buffet", "machines"]],
	20: [["cots", "lockers", "crates"], ["dining", "lounge", "crates"]],
	19: [["lounge", "plants", "low_shelves"], ["dining", "plants", "lounge"]],
	18: [["lounge", "low_shelves", "plants"], ["dining", "plants", "lounge"]],
	17: [["servers", "lockers", "machines"], ["desks", "crates", "machines"]]
}
const COURT_BAYS := [Vector2(-15.2, -6.0), Vector2(-4.2, 2.3), Vector2(5.2, 10.8)]
const COURT_DEPTH := Vector2(18.8, 27.6)
const BOOKS := ["books"]

var _wing: Node3D
var _seat := "green"
var _mirrored := false

func room(wing: Node3D, floor_number: int, index: int, z: float, length: float, trim: String) -> void:
	_wing = wing
	_seat = ["green", "blue", "carpet"][(floor_number + index) % 3]
	var low := z - length * 0.5 + 0.55
	var high := z + length * AISLE - AISLE_HALF
	var bands: Array = ROOMS[floor_number][index]
	var spans := [FOYER, MAIN, BAY]
	for i in spans.size():
		var span: Vector2 = spans[i]
		_mirrored = false
		if bands[i] is String:
			_zone(bands[i], Rect2(span.x, low, span.y - span.x, high - low))
		else:
			_zone(bands[i][0], Rect2(span.x, low, span.y - span.x, z - AXIS - low))
			_mirrored = true
			_zone(bands[i][1], Rect2(span.x, z + AXIS, span.y - span.x, high - z - AXIS))
	_threshold(low, high, z, trim)
	# A lit raft marks the destination above the main band.
	var middle := (MAIN.x + MAIN.y) * 0.5
	for side: float in [-1.0, 1.0]:
		wing._block(Vector3(middle, 4.92, z + side * 3.0), Vector3(MAIN.y - MAIN.x, 0.24, 0.3), trim)
		wing._block(Vector3(middle, 4.78, z + side * 3.0), Vector3(MAIN.y - MAIN.x - 0.4, 0.05, 0.1), "lit_amber")
	for x in range(4):
		wing._block(Vector3(lerpf(MAIN.x + 0.3, MAIN.y - 0.3, x / 3.0), 5.08, z), Vector3(0.18, 0.2, 6.6), trim)

func courts(wing: Node3D, floor_number: int) -> void:
	_wing = wing
	_seat = ["green", "blue", "carpet"][floor_number % 3]
	for side in 2:
		_mirrored = side == 1
		for bay in COURT_BAYS.size():
			var span: Vector2 = COURT_BAYS[bay]
			var near := -COURT_DEPTH.y if side == 0 else COURT_DEPTH.x
			_zone(COURTS[floor_number][side][bay], Rect2(span.x, near, span.y - span.x, COURT_DEPTH.y - COURT_DEPTH.x))

## The first screen hides most of the room and frames the sea on the axis. The
## second is open work, so the horizon grows on the way to the windows.
func _threshold(low: float, high: float, z: float, trim: String) -> void:
	for part: Vector2 in [Vector2(low - 0.4, z - 1.6), Vector2(z + 1.6, high - 0.1)]:
		var middle := (part.x + part.y) * 0.5
		var width := part.y - part.x
		_wing._block(Vector3(SCREEN, 1.6, middle), Vector3(0.2, 3.2, width), "cream", true)
		_wing._block(Vector3(SCREEN, 0.5, middle), Vector3(0.27, 1.0, width), trim)
		_wing._block(Vector3(SCREEN, 3.23, middle), Vector3(0.3, 0.09, width), "gold")
		_wing._block(Vector3(LATTICE, 0.45, middle), Vector3(0.3, 0.9, width), trim, true)
		_wing._block(Vector3(LATTICE, 3.3, middle), Vector3(0.22, 0.16, width), trim)
		var slats := maxi(2, floori(width / 0.55))
		for i in slats + 1:
			_wing._block(Vector3(LATTICE, 2.06, lerpf(part.x + 0.05, part.y - 0.05, float(i) / slats)), Vector3(0.12, 2.32, 0.06), trim)
	for side: float in [-1.0, 1.0]:
		for x: float in [SCREEN, LATTICE]:
			_wing._block(Vector3(x, 1.65, z + side * 1.6), Vector3(0.34, 3.3, 0.16), trim, true)
			_wing._block(Vector3(x + 0.19, 1.6, z + side * 1.6), Vector3(0.03, 2.9, 0.05), "lit_amber")

## Points spaced by at least `pitch`, centred in the zone.
func _grid(r: Rect2, pitch: Vector2) -> Array[Vector3]:
	var columns := maxi(1, floori(r.size.x / pitch.x))
	var rows := maxi(1, floori(r.size.y / pitch.y))
	var points: Array[Vector3] = []
	for column in columns:
		for row in rows:
			points.append(Vector3(r.position.x + r.size.x * (column + 0.5) / columns, 0, r.position.y + r.size.y * (row + 0.5) / rows))
	return points

## Wall units stand away from the entrance axis (or the core) and face it.
func _back(r: Rect2, depth: float, forward := 0.0) -> float:
	var inset := depth * 0.5 + forward
	return r.end.y - inset if _mirrored else r.position.y + inset

func _zone(kind: String, r: Rect2) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	match kind:
		"stacks": _shelving(r, 2.3, "wood", BOOKS)
		"storage": _shelving(r, 3.1, "metal", ["wood", "orange", "blue", "cream", "wood"])
		"low_shelves": _shelving(r, 1.05, "wood", BOOKS)
		"servers":
			for p in _grid(r, Vector2(1.5, 2.9)):
				_wing._block(p + Vector3.UP * 1.1, Vector3(1.42, 2.2, 0.95), "black_metal", true)
				for side: float in [-1.0, 1.0]:
					for i in 5:
						_wing._block(p + Vector3(0, 0.4 + i * 0.36, side * 0.485), Vector3(1.2, 0.05, 0.02), "lit_blue" if (i + roundi(p.x)) % 3 else "lit_green")
		"machines":
			for p in _grid(r, Vector2(2.8, 2.8)):
				_wing._block(p + Vector3.UP * 0.95, Vector3(1.5, 1.9, 1.3), "metal", true)
				_wing._block(p + Vector3(0.76, 1.35, 0), Vector3(0.04, 0.5, 0.8), "screen")
				_wing._fixtures.drum("yellow", p + Vector3(0, 3.65, 0), 0.34, 3.5)
		"crates":
			for p in _grid(r, Vector2(2.5, 2.7)):
				var tall := 1.0 + 0.7 * (roundi(p.x + p.z) % 2)
				_wing._block(p + Vector3(0, 0.07, 0), Vector3(1.5, 0.14, 1.4), "wood")
				_wing._block(p + Vector3(0, 0.14 + tall * 0.5, 0), Vector3(1.35, tall, 1.25), "wood", true)
				_wing._block(p + Vector3(0, 0.14 + tall * 0.55, 0), Vector3(1.37, 0.09, 1.27), "orange")
		"lockers":
			var count := floori(r.size.x / 0.62)
			_wing._block(Vector3(c.x, 1.05, _back(r, 0.6)), Vector3(count * 0.62, 2.1, 0.6), "metal", true)
			for i in count:
				var x := c.x + (i - (count - 1) * 0.5) * 0.62
				_wing._block(Vector3(x, 1.08, _back(r, 0.6, 0.31)), Vector3(0.54, 1.9, 0.03), ["blue", "cream", "green"][i % 3])
				_wing._block(Vector3(x + 0.18, 1.1, _back(r, 0.6, 0.34)), Vector3(0.04, 0.18, 0.03), "gold")
			if r.size.y > 3.0:
				_wing._block(Vector3(c.x, 0.23, _back(r, 0.6, 1.7)), Vector3(count * 0.5, 0.46, 0.45), "wood", true)
		"counter": _service(r, false)
		"bar": _service(r, true)
		"desks", "watch_desk":
			for p in _grid(r, Vector2(3.1, 3.0)):
				_desk(p)
		"drafting":
			for p in _grid(r, Vector2(3.4, 3.2)):
				_wing._block(p + Vector3.UP * 0.4, Vector3(0.5, 0.8, 1.6), "metal", true)
				_wing._fixtures.box("white", p + Vector3.UP * 1.05, Vector3(1.3, 0.05, 2.1), Basis(Vector3.BACK, 0.35))
				_wing._fixtures.box("blue", p + Vector3(0, 1.085, 0.2), Vector3(0.9, 0.01, 1.2), Basis(Vector3.BACK, 0.35))
				_stool(p + Vector3(1.1, 0, 0))
		"dining":
			for p in _grid(r, Vector2(3.7, 3.5)):
				_wing._table(p, "wood")
		"play_tables":
			for p in _grid(r, Vector2(3.2, 3.2)):
				_wing._fixtures.drum("yellow", p + Vector3.UP * 0.52, 1.5, 0.08)
				_wing._block(p + Vector3.UP * 0.25, Vector3(0.7, 0.5, 0.7), "cream", true)
				for i in 4:
					var at := Vector3(1.05, 0.17, 0).rotated(Vector3.UP, i * TAU / 4.0 + 0.4)
					_wing._fixtures.drum(["red", "blue", "green", "orange"][i], p + at, 0.42, 0.34)
		"banquet":
			for p in _grid(r, Vector2(3.6, 3.6)):
				_wing._fixtures.drum("white", p + Vector3.UP * 0.4, 1.7, 0.8)
				_solid(p + Vector3.UP * 0.4, Vector3(1.4, 0.8, 1.4))
				_wing._fixtures.globe("lit_amber", p + Vector3.UP * 0.95, 0.22)
				for i in 6:
					_wing._chair(p + Vector3(1.22, 0, 0).rotated(Vector3.UP, i * TAU / 6.0), i * TAU / 6.0 + PI * 0.5, _seat, "wood")
		"lounge": _lounge(r)
		"cushions":
			_rug(r, "blue")
			for p in _grid(r, Vector2(1.7, 1.7)):
				var i := absi(roundi(p.x * 2.0 + p.z))
				_wing._fixtures.drum(["yellow", "red", "green", "cream"][i % 4], p + Vector3(0.2 * sin(i), 0.16, 0.2 * cos(i)), 0.8 + 0.1 * (i % 3), 0.3)
		"plants", "beds_of_plants":
			for p in _grid(r, Vector2(3.3, 3.0) if kind == "plants" else Vector2(5.0, 2.7)):
				var span := 1.2 if kind == "plants" else 4.0
				_wing._block(p + Vector3.UP * 0.3, Vector3(span, 0.6, 1.1), "stone", true)
				_wing._block(p + Vector3.UP * 0.61, Vector3(span - 0.12, 0.03, 0.98), "dark")
				for i in roundi(span / 0.6):
					var height := 1.0 + 0.55 * absf(sin(i * 2.1 + p.x))
					var at := p + Vector3((i + 0.5) * 0.6 - span * 0.5, height, 0.14 * sin(i * 3.0))
					Furniture.leaves(_wing._fixtures, Vector3(at.x, 0.6, at.z), height * 1.1, i)
		"plinths":
			for p in _grid(r, Vector2(3.0, 3.0)):
				var i := absi(roundi(p.x + p.z * 3.0))
				_wing._block(p + Vector3.UP * 0.5, Vector3(0.9, 1.0, 0.9), "stone", true)
				if i % 3 == 0:
					_wing._fixtures.globe("gold", p + Vector3.UP * 1.28, 0.55)
				elif i % 3 == 1:
					_wing._fixtures.box("blue", p + Vector3.UP * 1.38, Vector3(0.3, 0.72, 0.3), Basis(Vector3.UP, 0.7))
				else:
					_wing._fixtures.drum("cream", p + Vector3.UP * 1.3, 0.36, 0.6)
				_wing._block(p + Vector3(0.46, 0.78, 0), Vector3(0.02, 0.2, 0.42), "lit_amber")
		"cots":
			for p in _grid(r, Vector2(2.9, 2.2)):
				_wing._block(p + Vector3.UP * 0.24, Vector3(2.0, 0.36, 0.95), "metal", true)
				_wing._soft(p + Vector3.UP * 0.47, Vector3(1.95, 0.12, 0.9), "cream")
				_wing._soft(p + Vector3(0.3, 0.54, 0), Vector3(1.3, 0.05, 0.94), "blue")
				_wing._soft(p + Vector3(-0.75, 0.57, 0), Vector3(0.38, 0.12, 0.7), "white")
				_wing._block(p + Vector3(-1.2, 0.85, 0), Vector3(0.05, 1.7, 1.5), _seat, true)
		"bedroom":
			_rug(r, "carpet")
			_wing._bed(Vector3(c.x - 0.6, 0, c.z))
			_wing._block(Vector3(c.x - 2.62, 1.1, c.z), Vector3(0.16, 2.2, minf(r.size.y, 3.6)), "wood", true)
			for side: float in [-1.0, 1.0]:
				_wing._block(Vector3(c.x - 2.2, 0.3, c.z + side * 1.55), Vector3(0.6, 0.6, 0.5), "wood", true)
				_wing._block(Vector3(c.x - 2.3, 0.85, c.z + side * 1.55), Vector3(0.2, 0.4, 0.2), "lit_amber")
		"kitchen":
			_wing._block(Vector3(c.x, 0.47, _back(r, 0.7)), Vector3(r.size.x, 0.94, 0.7), "wood", true)
			_wing._block(Vector3(c.x, 0.97, _back(r, 0.7)), Vector3(r.size.x, 0.07, 0.74), "stone")
			_wing._block(Vector3(c.x, 2.1, _back(r, 0.4)), Vector3(r.size.x, 0.8, 0.4), "cream")
			_wing._block(Vector3(c.x, 1.66, _back(r, 0.4, 0.1)), Vector3(r.size.x - 0.3, 0.04, 0.08), "lit_amber")
			_wing._block(Vector3(r.position.x + 0.45, 1.1, _back(r, 0.75)), Vector3(0.9, 2.2, 0.75), "metal", true)
			_wing._block(Vector3(c.x + 0.8, 1.02, _back(r, 0.7)), Vector3(0.7, 0.04, 0.5), "dark")
			if r.size.y > 3.4:
				_wing._block(Vector3(c.x, 0.47, _back(r, 0.7, 2.1)), Vector3(2.2, 0.94, 0.8), "wood", true)
				_wing._block(Vector3(c.x, 0.97, _back(r, 0.7, 2.1)), Vector3(2.4, 0.07, 0.95), "cream")
		"range":
			for p in _grid(r, Vector2(5.0, 3.0)):
				_wing._block(p + Vector3.UP * 0.46, Vector3(4.2, 0.92, 1.1), "metal", true)
				_wing._block(p + Vector3.UP * 2.7, Vector3(4.3, 0.55, 1.35), "metal")
				_wing._block(p + Vector3.UP * 4.2, Vector3(0.6, 2.5, 0.6), "metal")
				_wing._block(p + Vector3.UP * 2.41, Vector3(3.4, 0.04, 0.3), "lit_blue")
				for i in 5:
					_wing._fixtures.drum("dark", p + Vector3(-1.6 + i * 0.8, 0.94, 0), 0.5, 0.05)
					if i % 2 == 0:
						_wing._fixtures.drum("gold" if i == 2 else "edge", p + Vector3(-1.6 + i * 0.8, 1.09, 0), 0.4, 0.26)
		"buffet":
			_wing._block(Vector3(c.x, 0.45, c.z), Vector3(r.size.x, 0.9, 1.1), "wood", true)
			_wing._block(Vector3(c.x, 0.93, c.z), Vector3(r.size.x + 0.1, 0.06, 1.25), "white")
			for i in floori(r.size.x / 0.9):
				_wing._fixtures.drum("gold" if i % 2 else "cream", Vector3(r.position.x + 0.5 + i * 0.9, 1.05, c.z), 0.55, 0.18)
		"loungers":
			for p in _grid(r, Vector2(2.9, 1.9)):
				_wing._block(p + Vector3.UP * 0.2, Vector3(1.9, 0.4, 0.8), "wood", true)
				_wing._soft(p + Vector3(0.2, 0.44, 0), Vector3(1.4, 0.1, 0.76), "cream")
				_wing._fixtures.soft("cream", p + Vector3(-0.72, 0.62, 0), Vector3(0.68, 0.1, 0.76), Basis(Vector3.BACK, -0.6))
		"cabins":
			for p in _grid(r, Vector2(3.5, 6.0)):
				var front := r.end.y - 0.4 if p.z > c.z or r.size.y < 12.0 else p.z + 2.4
				var rear := r.position.y if p.z < c.z or r.size.y < 12.0 else p.z - 2.4
				for side: float in [-1.0, 1.0]:
					_wing._block(Vector3(p.x + side * 1.55, 1.15, (front + rear) * 0.5), Vector3(0.1, 2.3, front - rear), "wood", true)
				_wing._block(Vector3(p.x, 0.3, rear + 0.65), Vector3(2.4, 0.6, 0.9), "cream", true)
				_wing._block(Vector3(p.x, 2.34, (front + rear) * 0.5), Vector3(3.2, 0.08, 0.3), "lit_amber")
				_wing._block(Vector3(p.x - 0.95, 1.1, front), Vector3(0.95, 2.1, 0.05), _seat)
		"workbench":
			for p in _grid(r, Vector2(4.4, 3.4)):
				_wing._block(p + Vector3.UP * 0.86, Vector3(3.2, 0.12, 1.0), "wood", true)
				for x: float in [-1.45, 1.45]:
					_wing._block(p + Vector3(x, 0.4, 0), Vector3(0.14, 0.8, 0.9), "metal", true)
				_wing._block(p + Vector3(0, 1.75, -0.5), Vector3(3.2, 0.9, 0.06), "dark")
				for i in 7:
					_wing._block(p + Vector3(-1.3 + i * 0.43, 1.72, -0.44), Vector3(0.07, 0.3 + 0.2 * (i % 3), 0.05), ["orange", "metal", "yellow"][i % 3])
				for x: float in [-1.55, 1.55]:
					_wing._block(p + Vector3(x, 1.1, -0.5), Vector3(0.07, 2.2, 0.07), "metal")
		"scaffold":
			var bays := _grid(Rect2(r.position + Vector2.ONE * 0.4, r.size - Vector2.ONE * 0.8), Vector2(2.6, 9.0))
			for p in bays:
				_wing._block(p + Vector3.UP * 2.05, Vector3(2.55, 0.08, 1.4), "wood")
				_wing._block(p + Vector3.UP * 3.95, Vector3(2.55, 0.08, 1.4), "wood")
				for x: float in [-1.22, 1.22]:
					for depth: float in [-0.65, 0.65]:
						_wing._block(p + Vector3(x, 2.4, depth), Vector3(0.07, 4.8, 0.07), "orange")
				_solid(p + Vector3.UP * 1.0, Vector3(2.5, 2.0, 1.35))
				_wing._block(p + Vector3.UP * 0.45, Vector3(1.9, 0.9, 0.9), "edge")
		"aquarium":
			_wing._block(Vector3(c.x, 0.4, c.z), Vector3(3.4, 0.8, 1.2), "wood", true)
			_wing._block(Vector3(c.x, 1.45, c.z), Vector3(3.2, 1.3, 1.05), "pool", true)
			_wing._block(Vector3(c.x, 2.14, c.z), Vector3(3.4, 0.1, 1.2), "lit_blue")
			for i in 6:
				_wing._fixtures.box(["orange", "yellow", "white"][i % 3], Vector3(c.x - 1.2 + i * 0.47, 1.2 + 0.4 * absf(sin(i * 2.2)), c.z + 0.53), Vector3(0.22, 0.12, 0.02))
		"hut": _hut(c)
		"council": _council(r, c)
		"audience": _audience(r, c)
		"watch": _watch(r, c)
		"basin": _basin(r, c)
		"relief": _relief(c, r)
		"twins": _twins(c)
		"clothes":
			for p in _grid(r, Vector2(3.4, 2.7)):
				_wing._block(p + Vector3.UP * 1.6, Vector3(2.6, 0.05, 0.05), "gold")
				_solid(p + Vector3.UP * 0.8, Vector3(2.6, 1.6, 0.5))
				for x: float in [-1.28, 1.28]:
					_wing._block(p + Vector3(x, 0.8, 0), Vector3(0.05, 1.6, 0.5), "gold")
				for i in 12:
					_wing._block(p + Vector3(-1.1 + i * 0.2, 1.05, 0), Vector3(0.09, 0.95 + 0.12 * (i % 3), 0.46), ["cream", "white", "blue", "cream", "green"][i % 5])
		_: push_error("Aménagement inconnu : " + kind)

func _solid(p: Vector3, size: Vector3) -> void:
	_wing._collider(p, size)

func _rug(r: Rect2, finish: String) -> void:
	_wing._block(Vector3(r.get_center().x, 0.008, r.get_center().y), Vector3(r.size.x, 0.014, r.size.y), finish)

func _stool(p: Vector3) -> void:
	_wing._fixtures.drum("metal", p + Vector3.UP * 0.35, 0.09, 0.7)
	_wing._fixtures.drum(_seat, p + Vector3.UP * 0.72, 0.42, 0.09)

func _desk(p: Vector3) -> void:
	_wing._block(p + Vector3.UP * 0.74, Vector3(0.85, 0.07, 1.9), "wood", true)
	_wing._block(p + Vector3.UP * 0.35, Vector3(0.6, 0.7, 1.7), "metal", true)
	_wing._block(p + Vector3(-0.46, 0.95, 0), Vector3(0.06, 0.75, 2.0), _seat)
	for z: float in [-0.42, 0.42]:
		_wing._block(p + Vector3(-0.2, 1.08, z), Vector3(0.05, 0.42, 0.7), "screen")
	_wing._soft(p + Vector3(0.95, 0.42, 0), Vector3(0.55, 0.12, 0.58), "dark", true)
	_wing._soft(p + Vector3(1.2, 0.82, 0), Vector3(0.09, 0.7, 0.55), _seat)
	_wing._fixtures.drum("metal", p + Vector3(0.95, 0.2, 0), 0.1, 0.4)

func _shelving(r: Rect2, height: float, finish: String, goods: Array) -> void:
	# Rows run towards the windows, so the sea closes every aisle.
	var rows := maxi(1, floori((r.size.y + 1.5) / 2.35))
	var levels := maxi(2, roundi(height / 0.6))
	for row in rows:
		var z := r.position.y + 0.35 + (r.size.y - 0.7) * (0.0 if rows == 1 else float(row) / (rows - 1))
		var x := r.get_center().x
		_solid(Vector3(x, height * 0.5, z), Vector3(r.size.x, height, 0.7))
		for i in 4:
			_wing._block(Vector3(lerpf(r.position.x + 0.04, r.end.x - 0.04, i / 3.0), height * 0.5, z), Vector3(0.08, height, 0.7), finish)
		for level in levels + 1:
			var y := 0.06 + level * (height - 0.1) / levels
			_wing._block(Vector3(x, y, z), Vector3(r.size.x, 0.05, 0.7), finish)
			if level == levels:
				continue
			var gap := (height - 0.1) / levels
			var step := 0.42 if finish == "wood" else 1.15
			for i in floori(r.size.x / step):
				var pick := absi(roundi(r.position.x) * 3 + row * 7 + level * 5 + i * 11)
				if pick % 6 == 0:
					continue
				var tall := gap * (0.55 + 0.1 * (pick % 4))
				_wing._block(Vector3(r.position.x + (i + 0.5) * step, y + tall * 0.5 + 0.02, z), Vector3(step * (0.72 + 0.06 * (pick % 4)), tall, 0.6), goods[pick % goods.size()])

func _service(r: Rect2, stools: bool) -> void:
	var c := r.get_center()
	var z := _back(r, 0.5, 1.7)
	var toward := -1.0 if _mirrored else 1.0
	var width := minf(r.size.x, 6.0)
	_wing._block(Vector3(c.x, 1.3, _back(r, 0.4)), Vector3(width, 2.6, 0.4), "wood", true)
	for level in 3:
		_wing._block(Vector3(c.x, 1.15 + level * 0.55, _back(r, 0.4, 0.26)), Vector3(width - 0.3, 0.04, 0.3), "gold")
		for i in floori(width / 0.42):
			_wing._fixtures.drum(["green", "gold", "cream", "blue"][(i + level) % 4], Vector3(c.x - width * 0.5 + 0.4 + i * 0.4, 1.3 + level * 0.55, _back(r, 0.4, 0.28)), 0.14, 0.26)
	_wing._block(Vector3(c.x, 2.68, _back(r, 0.4, 0.14)), Vector3(width, 0.06, 0.1), "lit_amber")
	_wing._block(Vector3(c.x, 0.52, z), Vector3(width - 0.9, 1.04, 0.65), "wood", true)
	_wing._block(Vector3(c.x, 1.08, z), Vector3(width - 0.7, 0.08, 0.85), "stone")
	_wing._block(Vector3(c.x, 0.14, z + 0.34 * toward), Vector3(width - 0.9, 0.04, 0.04), "lit_amber")
	if stools:
		for i in floori((width - 1.0) / 0.9):
			_stool(Vector3(c.x - width * 0.5 + 1.0 + i * 0.9, 0.1, z + 0.85 * toward))

func _lounge(r: Rect2) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	_rug(r.grow(-0.15), "stone")
	var reach := minf(r.size.y * 0.5 - 0.55, 2.1)
	var width := minf(r.size.x - 0.6, 3.6)
	for side: float in [-1.0, 1.0]:
		_wing._soft(c + Vector3(0, 0.3, side * reach), Vector3(width, 0.44, 0.95), _seat, true)
		_wing._soft(c + Vector3(0, 0.72, side * (reach + 0.36)), Vector3(width, 0.62, 0.24), _seat)
		for x: float in [-1.0, 1.0]:
			_wing._block(c + Vector3(x * (width * 0.5 - 0.1), 0.45, side * reach), Vector3(0.2, 0.62, 0.95), "wood")
			_wing._soft(c + Vector3(x * width * 0.24, 0.57, side * (reach - 0.05)), Vector3(width * 0.4, 0.13, 0.75), "cream")
	if reach > 1.4:
		_wing._block(c + Vector3.UP * 0.36, Vector3(1.7, 0.08, 0.85), "wood", true)
		_wing._block(c + Vector3.UP * 0.17, Vector3(1.1, 0.34, 0.5), "gold")
		_wing._fixtures.drum("cream", c + Vector3(0.4, 0.47, 0.1), 0.16, 0.16)
	var lamp := Vector3(c.x - width * 0.5 - 0.3, 0, c.z - reach)
	_wing._fixtures.drum("gold", lamp + Vector3.UP * 0.85, 0.05, 1.7)
	_wing._fixtures.drum("lit_amber", lamp + Vector3.UP * 1.78, 0.4, 0.36)

func _council(r: Rect2, c: Vector3) -> void:
	_rug(Rect2(c.x - 5.2, c.z - 2.8, 10.4, 5.6), "blue")
	_wing._block(c + Vector3.UP * 0.76, Vector3(8.2, 0.12, 2.1), "wood", true)
	_wing._block(c + Vector3.UP * 0.35, Vector3(6.4, 0.7, 0.9), "dark", true)
	_wing._block(c + Vector3.UP * 0.83, Vector3(7.0, 0.02, 0.25), "gold")
	for i in 8:
		for side: float in [-1.0, 1.0]:
			var p := c + Vector3(-3.5 + i, 0, side * 1.6)
			_wing._fixtures.drum("metal", p + Vector3.UP * 0.21, 0.08, 0.4)
			_wing._fixtures.drum("metal", p + Vector3.UP * 0.02, 0.5, 0.04)
			_wing._soft(p + Vector3.UP * 0.44, Vector3(0.6, 0.12, 0.6), "dark", true)
			_wing._soft(p + Vector3(0, 0.85, side * 0.3), Vector3(0.58, 0.75, 0.09), _seat)
			_wing._block(p + Vector3(0, 0.83, -side * 0.78), Vector3(0.3, 0.012, 0.22), "white")
	_wing._block(c + Vector3.UP * 3.3, Vector3(7.4, 0.08, 0.5), "lit_amber")
	_wing._block(Vector3(c.x, 1.9, r.position.y + 0.12), Vector3(5.0, 2.4, 0.12), "screen")
	_wing._block(Vector3(c.x, 0.42, r.position.y + 0.35), Vector3(6.4, 0.84, 0.6), "wood", true)

func _audience(r: Rect2, c: Vector3) -> void:
	# Seating faces a stage on the partition; the centre and the sea stay in view.
	var stage := r.position.y + 1.9
	_wing._block(Vector3(c.x, 0.2, stage), Vector3(r.size.x, 0.4, 3.6), "wood", true)
	_wing._block(Vector3(c.x, 2.7, r.position.y + 0.15), Vector3(7.6, 3.2, 0.12), "cream")
	_wing._block(Vector3(c.x, 2.7, r.position.y + 0.22), Vector3(7.2, 2.8, 0.04), "screen")
	_wing._block(Vector3(c.x + 3.4, 0.95, stage + 0.9), Vector3(0.7, 1.1, 0.5), "dark", true)
	_wing._block(Vector3(c.x, 0.42, stage + 1.78), Vector3(r.size.x, 0.05, 0.05), "lit_amber")
	var z := stage + 3.6
	while z < r.end.y - 0.4:
		if absf(z - c.z - 1.7) > AXIS:
			for side: float in [-1.0, 1.0]:
				_solid(Vector3(c.x + side * 2.85, 0.45, z), Vector3(4.3, 0.9, 0.62))
				for i in 6:
					var x := c.x + side * (1.05 + i * 0.72)
					_wing._soft(Vector3(x, 0.42, z), Vector3(0.58, 0.14, 0.55), _seat)
					_wing._soft(Vector3(x, 0.75, z + 0.27), Vector3(0.58, 0.66, 0.1), _seat)
					_wing._block(Vector3(x, 0.18, z), Vector3(0.08, 0.36, 0.5), "metal")
		z += 1.15

func _watch(r: Rect2, c: Vector3) -> void:
	# Two arcs of consoles read a wall of screens, as in a port control room.
	_wing._block(Vector3(c.x, 2.0, r.position.y + 0.2), Vector3(9.4, 3.0, 0.3), "dark", true)
	for column in 5:
		for row in 2:
			_wing._block(Vector3(c.x - 3.6 + column * 1.8, 1.35 + row * 1.25, r.position.y + 0.37), Vector3(1.65, 1.1, 0.04), "lit_blue" if column == 2 and row == 1 else "screen")
	for arc in 2:
		for i in 5:
			var angle := (i - 2) * 0.24
			var radius := 5.4 + arc * 2.8
			var p := Vector3(c.x + sin(angle) * radius, 0, r.position.y - 1.6 + cos(angle) * radius)
			if p.z > r.end.y - 1.5:
				continue
			var turn := Basis(Vector3.UP, angle)
			_wing._fixtures.box("metal", p + Vector3.UP * 0.42, Vector3(1.35, 0.84, 0.75), turn)
			_solid(p + Vector3.UP * 0.42, Vector3(1.2, 0.84, 0.8))
			_wing._fixtures.box("dark", p + Vector3.UP * 0.87, Vector3(1.4, 0.06, 0.85), turn)
			_wing._fixtures.box("screen", p + turn * Vector3(0, 1.12, -0.2), Vector3(0.95, 0.42, 0.05), turn)
			_wing._fixtures.box(_seat, p + turn * Vector3(0, 0.72, 0.95), Vector3(0.5, 0.62, 0.1), turn)
			_wing._fixtures.box("dark", p + turn * Vector3(0, 0.45, 0.72), Vector3(0.52, 0.1, 0.5), turn)

func _basin(r: Rect2, c: Vector3) -> void:
	var size := Vector2(r.size.x - 0.6, minf(r.size.y - 2.0, 16.0))
	_wing._block(Vector3(c.x, 0.2, c.z), Vector3(size.x, 0.4, size.y), "stone", true)
	var water := preload("res://scripts/pool.gd").new(size - Vector2(0.9, 0.9), 0.9, 4.6)
	_wing.add_child(water)
	water.position = Vector3(c.x, 0.425, c.z)
	for x: float in [-1.0, 1.0]:
		for i in 4:
			var p := Vector3(c.x + x * (size.x * 0.5 - 0.35), 0, c.z + (i - 1.5) * size.y / 3.6)
			_wing._fixtures.drum("stone", p + Vector3.UP * 2.7, 0.5, 5.4)
			_solid(p + Vector3.UP * 1.0, Vector3(0.45, 2.0, 0.45))
			_wing._fixtures.drum("gold", p + Vector3.UP * 0.46, 0.62, 0.12)
			_wing._fixtures.drum("lit_blue", p + Vector3.UP * 2.6, 0.53, 0.08)
	_wing._fixtures.drum("stone", Vector3(c.x, 0.7, c.z), 2.0, 0.6)
	_wing._fixtures.globe("lit_blue", Vector3(c.x, 1.25, c.z), 0.8)

func _relief(c: Vector3, r: Rect2) -> void:
	# Stacked contours of Nacre itself: the player recognises the ridge and both towers.
	_wing._block(c + Vector3.UP * 0.4, Vector3(8.6, 0.8, minf(6.4, r.size.y)), "dark", true)
	_wing._block(c + Vector3.UP * 0.81, Vector3(8.4, 0.03, minf(6.2, r.size.y - 0.2)), "pool")
	for i in 5:
		_wing._fixtures.drum(["cream", "green", "green", "edge", "edge"][i], c + Vector3(-0.5 - i * 0.42, 0.88 + i * 0.13, -0.3 - i * 0.22), 5.0 - i * 0.95, 0.14)
	for x: float in [-0.1, 1.3]:
		_wing._block(c + Vector3(x, 1.95, 0.5), Vector3(0.62, 2.1, 0.5), "lit_blue" if x < 0 else "metal")
	_wing._block(c + Vector3.UP * 3.5, Vector3(4.6, 0.08, 0.4), "lit_amber")

func _twins(c: Vector3) -> void:
	_wing._block(c + Vector3.UP * 0.25, Vector3(7.0, 0.5, 4.4), "stone", true)
	for side: float in [-1.0, 1.0]:
		var p := c + Vector3(side * 1.7, 0.5, 0)
		for tier in 4:
			var span := 1.7 - tier * 0.2
			_wing._block(p + Vector3(0, 0.5 + tier, 0), Vector3(span, 1.0, span * 0.8), "blue" if side < 0 else "metal")
			_wing._block(p + Vector3(0, 0.98 + tier, 0), Vector3(span + 0.06, 0.05, span * 0.8 + 0.06), "gold")
		_solid(p + Vector3.UP * 2.0, Vector3(1.7, 4.0, 1.36))
	_wing._block(c + Vector3(0, 0.53, 1.9), Vector3(5.8, 0.05, 0.08), "lit_amber")

func _hut(c: Vector3) -> void:
	# A readable shelter at the end of the room, open towards the entrance.
	_rug(Rect2(c.x - 3.4, c.z - 3.2, 6.8, 6.4), "yellow")
	for side: float in [-1.0, 1.0]:
		_wing._block(c + Vector3(-0.4, 0.9, side * 2.0), Vector3(3.4, 1.8, 0.14), "wood", true)
		_wing._fixtures.box("red", c + Vector3(-0.4, 2.55, side * 1.1), Vector3(3.9, 0.12, 2.9), Basis(Vector3.RIGHT, side * 0.62))
		_wing._block(c + Vector3(1.2, 1.55, side * 1.88), Vector3(0.18, 3.1, 0.18), "wood")
	_wing._block(c + Vector3(-2.05, 0.9, 0), Vector3(0.14, 1.8, 4.0), "wood", true)
	_wing._block(c + Vector3(-1.5, 0.22, 0), Vector3(0.9, 0.44, 3.4), "blue", true)
	for i in 5:
		_wing._fixtures.globe("lit_amber", c + Vector3(1.25, 2.1 + 0.12 * absf(i - 2.0), (i - 2) * 0.7), 0.16)
