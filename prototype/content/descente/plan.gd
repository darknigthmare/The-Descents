extends "res://content/a16/plan.gd"
## Drawn from the same squares as the walls, so it cannot disagree with them.
var carte: RefCounted
var mission: Node3D

func take_survey(rooms: Node3D, explorer: CharacterBody3D, client: Vector3) -> void:
	player = explorer
	carte = rooms.carte
	rescue_location = Vector2(client.x, client.z)
	mission = rooms.get_meta("mission", null)
	queue_redraw()

func _draw() -> void:
	paper = Rect2(Vector2.ZERO, size)
	metre = minf((size.x - 12) / (carte.size.x * carte.CELL), (size.y - 12) / (carte.size.y * carte.CELL))
	if metre <= 0: return
	var layer := maxi(carte.cell_at(player.position).z, 0)
	for rect: Rect2i in carte.rectangles(layer, func(mark: String, _c: Vector3i) -> bool: return mark in "#%W[]" and not (mark in "[]" and carte.walkable(mark)), 99):
		_fill(rect, Color("78908c"))
	for pair: Array in [["~", "2b5663"], ["=", "5b6c50"], ["-", "8a6a3c"], ["_", "6b5a3c"], [",|", "05090b"]]:
		for rect: Rect2i in carte.rectangles(layer, func(mark: String, _c: Vector3i) -> bool: return mark in pair[0], 99):
			_fill(rect, Color(pair[1]))
	for rect: Rect2i in carte.rectangles(layer, func(mark: String, _c: Vector3i) -> bool: return mark not in " #%W[]~=_,|-" and not carte.FLAT.contains(mark) and not carte.is_furniture(mark) and mark not in "on", 99):
		_fill(rect, Color("20353b"))
	for rect: Rect2i in carte.rectangles(layer, func(mark: String, _c: Vector3i) -> bool: return carte.FLAT.contains(mark), 99):
		_fill(rect, Color("20353b"))
	for rect: Rect2i in carte.rectangles(layer, func(mark: String, _c: Vector3i) -> bool: return carte.is_furniture(mark) or mark in "on", 99):
		_fill(rect, Color("3d5458"))
	for mark: String in carte.cells:
		if mark in "123456789":
			for cell: Vector3i in carte.cells[mark]:
				if cell.z == layer: _fill(Rect2i(cell.x, cell.y, 1, 1), Color("4f8f7d") if carte.walkable(mark) else Color("b0603a"))
	if mission:
		for mark: String in mission.place.points:
			var point: Dictionary = mission.place.points[mark]
			if point.kind in ["exit", "rest", "escort"] and carte.anchors.has(mark) and carte.cells[mark][0].z == layer:
				var p := screen(_xz(carte.anchors[mark]))
				draw_circle(p, 8, Color("0c2026"))
				draw_arc(p, 8, 0, TAU, 20, CYAN, 1.5, true)
				draw_string(LABEL_FONT, p + Vector2(-12, 5), {"exit": "S", "rest": "R", "escort": "P"}[point.kind], HORIZONTAL_ALIGNMENT_CENTER, 24, 12, PALE)
	draw_arc(screen(rescue_location), 6, 0, TAU, 20, ORANGE, 2.0, true)
	if is_instance_valid(player):
		var p := screen(_xz(player.position))
		var forward := Vector2(-sin(player.rotation.y), -cos(player.rotation.y))
		var side := Vector2(-forward.y, forward.x)
		draw_colored_polygon(PackedVector2Array([p + forward * 10, p - forward * 6 + side * 5, p - forward * 6 - side * 5]), ORANGE)

func _fill(rect: Rect2i, ink: Color) -> void:
	var corner := screen((Vector2(rect.position) - Vector2(carte.size) * 0.5) * float(carte.CELL))
	draw_rect(Rect2(corner, Vector2(rect.size) * float(carte.CELL) * metre), ink)
