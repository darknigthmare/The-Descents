extends RefCounted
## A place drawn in text, one character per 1.2 m square. The same drawing
## feeds walls, collisions, the player's plan, the threats' paths and the tests.
##
##   # wall   W window   % rubble or rock   . floor   _ crawl   ~ water   = grating
##   - rope bridge over a pit
##   space , pit      | rope in a pit     1-9 gate    [ ] walls that trade places
##   * ceiling lamp   ! emergency lamp    ^ low flame o column  n low obstacle
##   lower case: furniture (see mobilier.gd)   upper case: named point, except W
const CELL := 1.2
const WALLS := "#W"
const PITS := " ,|"
## Lower-case letters that lie flat on the floor.
## "z" is the striped floor of an announced danger.
const FLAT := "qaiz"
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
var layers: Array[Dictionary] = []
var anchors := {}
var cells := {}
var size := Vector2i.ZERO
var open_gates := {}
var shift := 0
## First row in the open air when a cave gives onto the outside, 0 otherwise.
var mouth := 0

func _init(place: Dictionary) -> void:
	mouth = place.get("mouth", 0)
	var drawings: Array = place.get("maps", [[0.0, place.get("map", [])]])
	for drawing: Array in drawings:
		size.y = maxi(size.y, drawing[1].size())
		for row: String in drawing[1]:
			size.x = maxi(size.x, row.length())
	for drawing: Array in drawings:
		var rows: Array[String] = []
		for r in size.y:
			rows.append((drawing[1][r] if r < drawing[1].size() else "").rpad(size.x))
		layers.append({"y": float(drawing[0]), "rows": rows})
	for index in layers.size():
		for r in size.y:
			for c in size.x:
				var mark: String = layers[index].rows[r][c]
				if not cells.has(mark):
					cells[mark] = []
				cells[mark].append(Vector3i(c, r, index))
				if is_name(mark) and not anchors.has(mark):
					anchors[mark] = world(Vector3i(c, r, index))
		_survey(index)

static func is_name(mark: String) -> bool:
	return mark >= "A" and mark <= "Z" and mark != "W"

static func is_furniture(mark: String) -> bool:
	return mark == "&" or (mark >= "a" and mark <= "z" and mark not in FLAT and mark not in "on")

func at(cell: Vector3i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		return " "
	return layers[cell.z].rows[cell.y][cell.x]

func walkable(mark: String) -> bool:
	if mark in "1234567890":
		return open_gates.has(mark)
	if mark in "[]":
		return (mark == "]") == (shift == 0)
	return mark in "._~=*!^-" or mark in FLAT or is_name(mark)

func world(cell: Vector3i) -> Vector3:
	return Vector3((cell.x - (size.x - 1) * 0.5) * CELL, layers[cell.z].y, (cell.y - (size.y - 1) * 0.5) * CELL)

## The square under a point, on the deck it stands on. Layer -1 when in the air.
func cell_at(point: Vector3) -> Vector3i:
	var layer := -1
	for index in layers.size():
		if point.y > layers[index].y - 0.8 and point.y < layers[index].y + 2.6:
			layer = index
	return Vector3i(roundi(point.x / CELL + (size.x - 1) * 0.5), roundi(point.z / CELL + (size.y - 1) * 0.5), layer)

func mark_at(point: Vector3) -> String:
	var cell := cell_at(point)
	return at(cell) if cell.z >= 0 else " "

## Direction of the wall a square leans on, zero in the open.
func leaning(cell: Vector3i) -> Vector2i:
	for side in SIDES:
		if at(cell + Vector3i(side.x, side.y, 0)) in "#W%":
			return side
	return Vector2i.ZERO

## Something stands here after all: nobody is led through it. Returns the square's middle.
func fill(point: Vector3) -> Vector3:
	var cell := cell_at(point)
	layers[cell.z].rows[cell.y][cell.x] = "u"
	_survey(cell.z)
	return world(cell)

func open_gate(mark: String) -> void:
	open_gates[mark] = true
	for index in layers.size():
		_survey(index)

func close_gate(mark: String) -> void:
	open_gates.erase(mark)
	for index in layers.size():
		_survey(index)

func set_shift(value: int) -> void:
	shift = value
	for index in layers.size():
		_survey(index)

func _survey(index: int) -> void:
	for key: String in ["grid", "wide"]:
		var grid := AStarGrid2D.new()
		grid.region = Rect2i(Vector2i.ZERO, size)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		for r in size.y:
			for c in size.x:
				var blocked := not walkable(at(Vector3i(c, r, index)))
				if key == "wide" and not blocked:
					for side in SIDES:
						blocked = blocked or not walkable(at(Vector3i(c + side.x, r + side.y, index)))
				grid.set_point_solid(Vector2i(c, r), blocked)
		layers[index][key] = grid

## Way between two points of one deck, empty when there is none.
func path(from: Vector3, to: Vector3, wide := false) -> PackedVector3Array:
	var a := cell_at(from)
	var b := cell_at(to)
	var result := PackedVector3Array()
	if a.z < 0 or a.z != b.z:
		return result
	var grid: AStarGrid2D = layers[a.z]["wide" if wide else "grid"]
	var start := Vector2i(a.x, a.y)
	if not grid.is_in_bounds(b.x, b.y) or not grid.is_in_bounds(a.x, a.y):
		return result
	if grid.is_point_solid(start):
		start = _nearest_open(grid, start)
	for step in grid.get_id_path(start, Vector2i(b.x, b.y), wide):
		result.append(world(Vector3i(step.x, step.y, a.z)))
	return result

func _nearest_open(grid: AStarGrid2D, from: Vector2i) -> Vector2i:
	for reach in range(1, 4):
		for dx in range(-reach, reach + 1):
			for dy in range(-reach, reach + 1):
				var p := from + Vector2i(dx, dy)
				if grid.is_in_boundsv(p) and not grid.is_point_solid(p):
					return p
	return from

## Squares joined into as few rectangles as a row-first sweep allows.
## `block` cuts them on a grid, so that no lit surface spans the whole place.
func rectangles(index: int, keep: Callable, block := 6) -> Array[Rect2i]:
	var used := {}
	var result: Array[Rect2i] = []
	for r in size.y:
		for c in size.x:
			var here := Vector2i(c, r)
			if used.has(here) or not keep.call(at(Vector3i(c, r, index)), Vector3i(c, r, index)):
				continue
			var right := c
			while right + 1 < size.x and (right + 1) % block != 0 and not used.has(Vector2i(right + 1, r)) and keep.call(at(Vector3i(right + 1, r, index)), Vector3i(right + 1, r, index)):
				right += 1
			var bottom := r
			while bottom + 1 < size.y and (bottom + 1) % block != 0:
				var full := true
				for x in range(c, right + 1):
					full = full and not used.has(Vector2i(x, bottom + 1)) and keep.call(at(Vector3i(x, bottom + 1, index)), Vector3i(x, bottom + 1, index))
				if not full:
					break
				bottom += 1
			for x in range(c, right + 1):
				for y in range(r, bottom + 1):
					used[Vector2i(x, y)] = true
			result.append(Rect2i(c, r, right - c + 1, bottom - r + 1))
	return result

func rect_box(rect: Rect2i, index: int, low: float, high: float) -> Array[Vector3]:
	var a := world(Vector3i(rect.position.x, rect.position.y, index))
	var b := world(Vector3i(rect.end.x - 1, rect.end.y - 1, index))
	return [Vector3((a.x + b.x) * 0.5, layers[index].y + (low + high) * 0.5, (a.z + b.z) * 0.5), Vector3(b.x - a.x + CELL, high - low, b.z - a.z + CELL)]
