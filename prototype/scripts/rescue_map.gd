extends Control
## North-up deck survey. Bearings are horizontal, not a promise of a clear path.
const Dimensions = preload("res://scripts/tower_dimensions.gd")
const Routes = preload("res://scripts/route_catalog.gd")
const FACE = preload("res://assets/fonts/OpenSans-CondBold.ttf")
const TEXT = preload("res://assets/fonts/OpenSans-Regular.ttf")
const CARDINAL := ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
const PLATE := Dimensions.AUBE_CROWN
const PLOT := Rect2(18, 60, 324, 270)
const UNIT := PLOT.size.x / PLATE.size.x
const INK := Color("071920f5")
const PAPER := Color("e6f4f2")
const MUTED := Color("a9c5cb")
const SEA := Color("62ebe0")
const AMBER := Color("ffb762")
const BLUE := Color("8ac4ff")

var enabled := false
var sector := 0
var heading := 0
var target_id := ""
var target_name := ""
var target_position := Vector2.ZERO
var distance := 0.0
var supplies: Array[Vector2] = []
var _origin := Vector2.ZERO
var _bearing := 0
var _walls: Array[Rect2] = []
var _links: Array[Dictionary] = []
var _blocked := false
var _ruins := -1
var _rubble: Array[Rect2] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(28, 166)
	size = Vector2(360, 454)
	hide()

func close() -> void:
	enabled = false
	sector = 0
	hide()

static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

static func _azimuth(direction: Vector2) -> int:
	return posmod(roundi(rad_to_deg(atan2(direction.x, -direction.y))), 360)

func sample(world: Node3D, routes: Array, player: CharacterBody3D, floor_number: int, destination: String) -> void:
	var blocked: bool = floor_number == 28 and world.route_obstacle_body.collision_layer != 0
	if floor_number in [19, 18]:
		blocked = world.residential_visuals.service_gate_body.collision_layer != 0
	if sector != floor_number or _blocked != blocked or _ruins != world.ruins.revision:
		_ruins = world.ruins.revision
		sector = floor_number
		_blocked = blocked
		_survey(world, routes)
	_origin = _flat(player.global_position)
	heading = _azimuth(_flat(-player.global_basis.z))
	target_id = ""
	target_name = ""
	distance = 0.0
	supplies.clear()
	for node: Node3D in world.interactables:
		if node.get_meta("kind") == "supply" and node.get_meta("floor") == sector and node.is_visible_in_tree() and not node.get_meta("used", false):
			supplies.append(_flat(node.global_position))
		elif node.get_meta("id") == destination and node.is_visible_in_tree():
			_locate(destination, node.get_meta("floor"), node.global_position, node.get_meta("title"))
	if destination.begins_with("intake_"):
		_guide_escort(world, player.global_position, destination)
	if not target_id.is_empty():
		distance = _origin.distance_to(target_position)
		_bearing = _azimuth(target_position - _origin)
	show()
	queue_redraw()

func _guide_escort(world: Node3D, leader: Vector3, destination: String) -> void:
	# A follower stops outside the lead radius without switching to "waiting".
	# Find the actual stalled body, even if the other member of the duo arrived.
	if destination == "intake_duo":
		var duo: Node3D = world.continuation_visuals
		for i in duo.people.size():
			var point: Vector3 = duo.people[i].global_position
			if not duo.arrived[i] and leader.distance_to(point) > duo.MAX_LEAD_DISTANCE:
				_regroup("duo_%d" % i, point, duo.NAMES[i])
				return
		_locate(destination, 25, duo.RECEIVING[0], "Accueil du groupe")
		return
	var id := destination.trim_prefix("intake_")
	var station: Node3D = world.commerce_visuals
	if id not in station.RECEIVING:
		station = world.residential_visuals
	for other: String in station.people:
		if station.statuses[other] != "following" or station.arrived[other]:
			continue
		var point: Vector3 = station.people[other].global_position
		if leader.distance_to(point) > station.LEAD_DISTANCE:
			_regroup(other, point, station.person_targets[other].get_meta("title"))
			return
	_locate(destination, 20, station.RECEIVING[id], "Accueil au refuge")

func _regroup(id: String, point: Vector3, full_name: String) -> void:
	var floor_number := roundi((point.y - 0.06) / 6.0) + 24
	var first_name := full_name.get_slice(" ", 0)
	_locate("regroup_" + id, floor_number, point, "Rejoindre " + first_name)
	if floor_number != sector and not target_id.is_empty():
		target_name = first_name + " attend · " + target_name

func _locate(id: String, goal: int, point: Vector3, title: String) -> void:
	if goal == sector:
		target_id = id
		target_position = _flat(point)
		target_name = title
		return
	# The catalogue puts stairs before optional rappels for escorted groups.
	for link: Dictionary in _links:
		if signi(link.to - sector) == signi(goal - sector):
			target_id = link.id
			target_position = link.point
			target_name = ("Rappel" if link.rope else "Escalier") + " vers A%d" % link.to
			return

func _survey(world: Node3D, routes: Array) -> void:
	_links.clear()
	for route: Dictionary in routes:
		if sector not in [route.upper, route.lower]:
			continue
		# The duplex must first be entered by rope to release the service gate.
		if route.id == "S19_18" and _blocked:
			continue
		var descending: bool = route.upper == sector
		_links.append({
			"id": route.id, "rope": route.kind == "rope",
			"to": route.lower if descending else route.upper,
			"point": _flat(route.top_entry if descending else route.bottom_entry),
		})
	# Sample the actual walls, furniture and partitions once per floor. Ignore
	# slabs, ceiling beams and overhead lintels so walkable passages stay open.
	_walls.clear()
	_rubble.clear()
	var deck := world.get_node("RoofCommandPost" if sector == 31 else "Floor%d" % sector)
	var elevation := Routes.floor_height(sector)
	for shape: CollisionShape3D in deck.find_children("*", "CollisionShape3D", true, false):
		if shape.disabled or not shape.get_parent() is StaticBody3D or shape.get_parent().collision_layer == 0:
			continue
		var extent: Vector3
		if shape.shape is BoxShape3D:
			extent = shape.shape.size
		elif shape.shape is CylinderShape3D:
			extent = Vector3(2 * shape.shape.radius, shape.shape.height, 2 * shape.shape.radius)
		else:
			continue
		var box := shape.global_transform * AABB(-extent * 0.5, extent)
		if box.end.y > elevation + 0.35 and box.position.y < elevation + 1.65:
			(_rubble if world.ruins.is_ancestor(shape) else _walls).append(Rect2(_flat(box.position), _flat(box.size)))
	if sector == 28 and _blocked:
		var obstacle: MeshInstance3D = world.route_obstacle
		var box := obstacle.global_transform * obstacle.get_aabb()
		_walls.append(Rect2(_flat(box.position), _flat(box.size)))

static func _plot(point: Vector2) -> Vector2:
	return PLOT.position + (point - PLATE.position) * UNIT

func _caption(pos: Vector2, value: String, font: Font, pixels: int, ink: Color, width: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	while pixels > 16 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > width:
		pixels -= 1
	draw_string(font, pos, value, align, width, pixels, ink)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(Vector2.ZERO, size), Color("50747a"), false, 1)
	draw_rect(Rect2(0, 0, 64, 3), SEA)
	_caption(Vector2(18, 37), "PLAN   /   A%d" % sector, FACE, 24, PAPER, 154)
	_caption(Vector2(148, 37), "N", FACE, 18, MUTED, 64, HORIZONTAL_ALIGNMENT_CENTER)
	draw_colored_polygon(PackedVector2Array([Vector2(180, 10), Vector2(175, 19), Vector2(180, 17), Vector2(185, 19)]), MUTED)
	_caption(Vector2(172, 36), "CAP   %03d°  %s" % [heading, CARDINAL[roundi(heading / 45.0) % 8]], FACE, 21, SEA, 170, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(PLOT, Color("16343c"))
	for axis in 13:
		var x := PLOT.position.x + axis * 6.0 * UNIT
		draw_line(Vector2(x, PLOT.position.y), Vector2(x, PLOT.end.y), Color("27454c"))
	for axis in 11:
		var y := PLOT.position.y + axis * 6.0 * UNIT
		draw_line(Vector2(PLOT.position.x, y), Vector2(PLOT.end.x, y), Color("27454c"))
	for wall in _walls:
		draw_rect(Rect2(_plot(wall.position), (wall.size * UNIT).max(Vector2.ONE * 1.6)), Color("6b8d92"))
	for heap in _rubble:
		draw_rect(Rect2(_plot(heap.position), heap.size * UNIT), Color("b4613f"))
	draw_rect(PLOT, Color("a0c4c6"), false, 1.4)
	draw_rect(Rect2(_plot(Vector2(-2.7, -2.7)), Vector2.ONE * 5.4 * UNIT), INK)
	if sector == 19:
		draw_rect(Rect2(_plot(Vector2(5.7, -2.1)), Vector2(4.6, 4.2) * UNIT), INK)
	for link in _links:
		if not link.rope:
			var start := _plot(Vector2(-2.5, -11.4 if link.point.y < 0 else 5.8))
			for i in 7:
				draw_rect(Rect2(start + Vector2(0, i * 3.8), Vector2(5 * UNIT, 2)), MUTED)
		_mark(_plot(link.point), link.rope)
	for point in supplies:
		_supply(_plot(point))
	var here := _plot(_origin)
	var forward := Vector2.UP.rotated(deg_to_rad(heading))
	var side := forward.orthogonal()
	var cone := PackedVector2Array([here, here + 36 * forward - 19 * side, here + 36 * forward + 19 * side])
	for polygon in Geometry2D.intersect_polygons(cone, PackedVector2Array([PLOT.position, Vector2(PLOT.end.x, PLOT.position.y), PLOT.end, Vector2(PLOT.position.x, PLOT.end.y)])):
		draw_colored_polygon(polygon, Color("60efde33"))
	draw_circle(here, 10.0, INK, true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([here + forward * 9, here - forward * 6 - side * 6, here - forward * 3, here - forward * 6 + side * 6]), SEA)
	if not target_id.is_empty():
		var at := _plot(target_position)
		draw_arc(at, 12, 0, TAU, 32, AMBER, 2.4, true)
		draw_line(at + Vector2.UP * 12, at + Vector2.UP * 18, AMBER, 3)
	_mark(Vector2(25, 353), true)
	_caption(Vector2(39, 359), "Rappel", TEXT, 16, BLUE, 70)
	_mark(Vector2(122, 353), false)
	_caption(Vector2(136, 359), "Escalier", TEXT, 16, MUTED, 70)
	_supply(Vector2(229, 353))
	_caption(Vector2(243, 359), "Réserve", TEXT, 16, SEA, 95)
	draw_line(Vector2(18, 374), Vector2(342, 374), Color("36555d"))
	if target_id.is_empty():
		_caption(Vector2(18, 407), "Rouille : effondrements", FACE, 23, PAPER, 324)
		_caption(Vector2(18, 434), "Nord en haut   ·   M pour fermer", TEXT, 17, MUTED, 324)
		return
	_caption(Vector2(18, 404), target_name, FACE, 22, AMBER, 324)
	var info := "À proximité" if distance < 1 else "%03d° %s   ·   %.1f m à vol d’oiseau" % [_bearing, CARDINAL[roundi(_bearing / 45.0) % 8], distance]
	_caption(Vector2(18, 433), info, TEXT, 17, PAPER, 324)

func _mark(point: Vector2, rope: bool) -> void:
	if rope:
		draw_circle(point, 5, BLUE, true, -1.0, true)
	else:
		draw_rect(Rect2(point - Vector2.ONE * 4.5, Vector2.ONE * 9), PAPER)


func _supply(point: Vector2) -> void:
	draw_circle(point, 8, INK)
	draw_line(point - Vector2.RIGHT * 6, point + Vector2.RIGHT * 6, SEA, 3.5)
	draw_line(point - Vector2.UP * 6, point + Vector2.UP * 6, SEA, 3.5)
