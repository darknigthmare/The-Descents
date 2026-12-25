extends SceneTree
## The wave turns each straight crossing into a detour, and never into a trap.
## Floods every built floor with the real capsule, standing and crawling, and
## crosses each barricade only from the side where the axe can work.
const World = preload("res://scripts/world_builder.gd")
const Generator = preload("res://scripts/floor_generator.gd")
const Routes = preload("res://scripts/route_catalog.gd")
const Ruins = preload("res://scripts/ruins.gd")

const CELL := 0.2
const COLS := 360
const ROWS := 300
const SPAWN := Vector2(4.2, 0.55)
## Calm floors: maintenance refuge, crew refuge and the garden.
const REST := [27, 25, 20]
const LINE := {"rope": Vector2(-3.8, 0), "south": Vector2(0, 5), "north": Vector2(0, -5)}
## Arrival and next descent of each sector.
const CROSSINGS := {30: ["rope", "south"], 29: ["south", "rope"], 28: ["rope", "south"], 27: ["south", "rope"], 26: ["rope", "south"], 25: ["south", "north"],
	24: ["north", "rope"], 23: ["rope", "south"], 22: ["south", "north"], 21: ["north", "south"], 20: ["south", "north"], 19: ["north", "south"], 18: ["south", "north"]}

var checks := 0
var failures: Array[String] = []
var world: Node3D
var query := PhysicsShapeQueryParameters3D.new()
var tall := CapsuleShape3D.new()
var low := CapsuleShape3D.new()
var report := OS.get_cmdline_user_args()

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)

func _run() -> void:
	tall.radius = 0.34
	tall.height = 1.72
	low.radius = 0.34
	low.height = 1.10
	query.collision_mask = 1
	world = World.new()
	root.add_child(world)
	world.build(271104, Generator.generate(271104), true, true, true)
	world.set_process(false)
	for f in 3:
		await physics_frame
	_check(world.ruins.active and world.ruins.gates.size() == Ruins.TITLES.size(), "The ruin table and its barricades disagree.")
	var lines: Array[String] = []
	var intact := {}
	for damaged: bool in [false, true]:
		world.set_tsunami_damage(damaged)
		# Barricades are handled as one-way cells, so open them physically here.
		world.ruins.sync(world.ruins.gates.keys())
		await physics_frame
		await physics_frame
		for number in range(30, 16, -1):
			var grid := _survey(number)
			var arrival: String = CROSSINGS[number][0] if CROSSINGS.has(number) else "north"
			var from := _nearest(grid, LINE[arrival])
			var walk := _flood(grid, number, from, damaged)
			if not damaged:
				intact[number] = {"targets": _served(number, walk), "length": _length(walk, number)}
				continue
			_check_targets(number, grid, walk, intact[number].targets, "arrival")
			_check_targets(number, grid, _flood(grid, number, _nearest(grid, SPAWN), true), intact[number].targets, "saved landing")
			if report:
				_picture(number, grid, walk)
			if not CROSSINGS.has(number):
				continue
			var direct: float = intact[number].length
			var detour := _length(walk, number)
			lines.append("A%d %.0f → %.0f m" % [number, direct, detour])
			_check(direct < 16.0, "A%d is no longer a plain walk while intact: %.1f m." % [number, direct])
			_check(is_finite(detour), "A%d has no way down after the wave." % number)
			if number not in REST:
				_check(detour > maxf(28.0, direct * 2.5), "A%d is still crossed in %.1f m after the wave." % [number, detour])
			# The way back up is as real as the way down.
			var back := _flood(grid, number, _nearest(grid, LINE[CROSSINGS[number][1]]), true)
			_check(is_finite(_reach(back, LINE[arrival])), "A%d cannot be climbed back." % number)
			if number in [30, 28, 26]:
				var carry := _flood(grid, number, _nearest(grid, Vector2(7, -5)), true, true)
				_check(_reach(carry, Vector2(3.6, 0)) < 16.0, "The casualty on A%d cannot be carried to the hoist." % number)
	# With its crawl brought down, every floor keeps all its goals from both ends.
	world.ruins.sync(world.ruins.gates.keys() + world.ruins.falls.keys())
	await physics_frame
	await physics_frame
	_check(world.ruins.falls.size() == Ruins.FALLS.size(), "A crawl that should fall was not built.")
	for number: int in Ruins.FALLS:
		var grid := _survey(number)
		var fall: Dictionary = world.ruins.falls["fall_%d" % number]
		_check(grid[_cell(Vector2(fall.at.x, fall.at.z)).y * COLS + _cell(Vector2(fall.at.x, fall.at.z)).x] == 0, "The fallen crawl on A%d is still open." % number)
		for side: float in [-1.0, 1.0]:
			_check_targets(number, grid, _flood(grid, number, _nearest(grid, Vector2(fall.at.x, fall.at.z) + fall.across * side * 2.4), true), intact[number].targets, "side %.0f of the fall" % side)
		_check_targets(number, grid, _flood(grid, number, _nearest(grid, SPAWN), true), intact[number].targets, "saved landing after the fall")
		for end: String in CROSSINGS[number]:
			var walk := _flood(grid, number, _nearest(grid, LINE[end]), true)
			_check_targets(number, grid, walk, intact[number].targets, "the %s after the fall" % end)
			for other: String in CROSSINGS[number]:
				_check(is_finite(_reach(walk, LINE[other])), "A%d loses its %s once the crawl is down." % [number, other])
	world.ruins.sync(world.ruins.gates.keys())
	_escorts()
	world.free()
	if failures.is_empty():
		print("PASS ruin routes: %d checks; %s." % [checks, ", ".join(lines)])
	else:
		for failure in failures:
			printerr("FAIL ", failure)
		print("FAIL ruin routes: %d of %d; %s." % [failures.size(), checks, ", ".join(lines)])
	quit(0 if failures.is_empty() else 1)

func _survey(number: int) -> PackedByteArray:
	var grid := PackedByteArray()
	grid.resize(COLS * ROWS)
	var y := Routes.floor_height(number)
	var space := world.get_world_3d().direct_space_state
	for i in COLS:
		for j in ROWS:
			var at := _point(Vector2i(i, j))
			query.shape = tall
			query.transform.origin = Vector3(at.x, y + 0.92, at.y)
			var fit := 2
			if not space.intersect_shape(query, 1).is_empty():
				query.shape = low
				query.transform.origin.y = y + 0.61
				fit = 1 if space.intersect_shape(query, 1).is_empty() else 0
			if fit and space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 0.3, at.y), Vector3(at.x, y - 0.3, at.y), 1)).is_empty():
				fit = 0
			grid[j * COLS + i] = fit
	return grid

static func _point(cell: Vector2i) -> Vector2:
	return Vector2(-60 + (cell.x + 0.5) * CELL, -30 + (cell.y + 0.5) * CELL)

static func _cell(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x + 60) / CELL), floori((point.y + 30) / CELL))

func _nearest(grid: PackedByteArray, point: Vector2) -> Vector2i:
	var best := Vector2i.ZERO
	var distance := INF
	var center := _cell(point)
	for i in range(-6, 7):
		for j in range(-6, 7):
			var cell := center + Vector2i(i, j)
			if Rect2i(0, 0, COLS, ROWS).has_point(cell) and grid[cell.y * COLS + cell.x] == 2 and _point(cell).distance_to(point) < distance:
				best = cell
				distance = _point(cell).distance_to(point)
	return best

## Shortest walks, in tenths of a cell, from one start.
func _flood(grid: PackedByteArray, number: int, start: Vector2i, damaged: bool, standing := false) -> PackedInt32Array:
	var gates: Array[Dictionary] = []
	for cut: Array in Ruins.CUTS.get(number, []) if damaged else []:
		var way := Ruins.passage(cut)
		if not way.is_empty() and not str(way.id).is_empty():
			way.side = world.ruins.open_side(way.id)
		if way.get("side", Vector2.ZERO) != Vector2.ZERO and not standing:
			gates.append(way)
	var cost := PackedInt32Array()
	cost.resize(COLS * ROWS)
	cost.fill(1 << 30)
	cost[start.y * COLS + start.x] = 0
	var rings: Array[Array] = [[start]]
	var at := 0
	while at < rings.size():
		for cell: Vector2i in rings[at]:
			var here := cell.y * COLS + cell.x
			if cost[here] != at:
				continue
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var next := cell + Vector2i(dx, dz)
					if next == cell or next.x < 0 or next.y < 0 or next.x >= COLS or next.y >= ROWS:
						continue
					var there := next.y * COLS + next.x
					if grid[there] < (2 if standing else 1) or at + 10 >= cost[there] or (dx and dz and (not grid[cell.y * COLS + next.x] or not grid[next.y * COLS + cell.x])):
						continue
					var shut := false
					for way in gates:
						var offset: Vector2 = _point(next) - way.at
						shut = shut or (absf(offset.dot(way.across)) < 0.3 and absf(offset.dot(way.along)) < 1.0 and Vector2(dx, dz).dot(way.side) > 0.0)
					var reach := at + (14 if dx and dz else 10)
					if shut or reach >= cost[there]:
						continue
					cost[there] = reach
					while rings.size() <= reach:
						rings.append([])
					rings[reach].append(next)
		at += 1
	return cost

func _reach(cost: PackedInt32Array, point: Vector2, radius := 1.2) -> float:
	var best := 1 << 30
	var center := _cell(point)
	var span := ceili(radius / CELL)
	for i in range(-span, span + 1):
		for j in range(-span, span + 1):
			var cell := center + Vector2i(i, j)
			if Vector2(i, j).length() * CELL <= radius and Rect2i(0, 0, COLS, ROWS).has_point(cell):
				best = mini(best, cost[cell.y * COLS + cell.x])
	return INF if best == 1 << 30 else best * CELL / 10.0

func _length(cost: PackedInt32Array, number: int) -> float:
	return _reach(cost, LINE[CROSSINGS[number][1]]) if CROSSINGS.has(number) else INF

func _served(number: int, cost: PackedInt32Array) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for target: Node3D in world.interactables:
		if int(target.get_meta("floor", 0)) == number and target.get_meta("kind") != "equipment" and absf(target.global_position.y - Routes.floor_height(number)) < 2.5 and is_finite(_reach(cost, Vector2(target.global_position.x, target.global_position.z), 2.0)):
			result.append(target)
	return result

func _check_targets(number: int, _grid: PackedByteArray, cost: PackedInt32Array, targets: Array[Node3D], origin: String) -> void:
	for target in targets:
		_check(is_finite(_reach(cost, Vector2(target.global_position.x, target.global_position.z), 2.0)), "A%d: %s is walled in from the %s." % [number, target.get_meta("id"), origin])
	for id: String in world.ruins.gates:
		var gate: Dictionary = world.ruins.gates[id]
		if gate.floor == number:
			var at := Vector2(gate.node.global_position.x, gate.node.global_position.z)
			var side: Vector2 = world.ruins.open_side(id)
			_check(is_finite(_reach(cost, at + side * 1.4, 0.8)), "A%d: the open face of %s is out of reach from the %s." % [number, id, origin])

## Once their barricades are cut, the people who walk keep an upright route.
func _escorts() -> void:
	var space := world.get_world_3d().direct_space_state
	var walker := CapsuleShape3D.new()
	walker.radius = 0.30
	walker.height = 1.72
	query.shape = walker
	for visuals in [world.continuation_visuals, world.commerce_visuals, world.residential_visuals]:
		for id in visuals.people.size() if visuals.people is Array else visuals.people:
			var from: Vector3 = visuals.people[id].global_position
			for to: Vector3 in visuals.paths[id]:
				# Flights and duplex gates have their own suites.
				if absf(to.y - from.y) < 0.1:
					query.transform.origin = from + Vector3.UP * 0.92
					query.motion = to - from
					query.exclude = visuals.people.map(func(p): return p.get_rid()) if visuals.people is Array else visuals.people.values().map(func(p): return p.get_rid())
					var clear := space.cast_motion(query)[0] > 0.999
					if not clear:
						world.ruins.set_damage(false)
						clear = space.cast_motion(query)[0] < 0.999
						world.ruins.set_damage(true)
					_check(clear, "%s is stopped by the ruins between %s and %s." % [id, from, to])
				from = to

func _picture(number: int, grid: PackedByteArray, cost: PackedInt32Array) -> void:
	var image := Image.create(COLS, ROWS, false, Image.FORMAT_RGB8)
	for i in COLS:
		for j in ROWS:
			var n := j * COLS + i
			image.set_pixel(i, j, [Color.BLACK, Color.ORANGE, Color.WHITE][grid[n]] if cost[n] < 1 << 30 else ([Color.BLACK, Color.DARK_ORANGE, Color.GRAY][grid[n]]))
	if CROSSINGS.has(number):
		var goal := _cell(LINE[CROSSINGS[number][1]])
		for i in range(-6, 7):
			for j in range(-6, 7):
				var c := _cell(LINE[CROSSINGS[number][1]]) + Vector2i(i, j)
				if cost[c.y * COLS + c.x] < cost[goal.y * COLS + goal.x]:
					goal = c
		while cost[goal.y * COLS + goal.x] > 0 and cost[goal.y * COLS + goal.x] < 1 << 30:
			image.set_pixel(goal.x, goal.y, Color.BLUE)
			var best := goal
			for i in [-1, 0, 1]:
				for j in [-1, 0, 1]:
					var c := goal + Vector2i(i, j)
					if Rect2i(0, 0, COLS, ROWS).has_point(c) and cost[c.y * COLS + c.x] < cost[best.y * COLS + best.x]:
						best = c
			if best == goal:
				break
			goal = best
	image.resize(COLS * 3, ROWS * 3, Image.INTERPOLATE_NEAREST)
	image.save_png("%s/f%d.png" % [report[0], number])
