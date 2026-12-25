extends "res://content/a16/plan.gd"
## Relevé du refuge : murs réels, pièces nommées et points d’action.
const Refuge = preload("res://content/a15/refuge.gd")
const Rooms = preload("res://content/a15/architecture.gd")
const LETTERS := {"nurse": "T", "stores": "P", "register": "G", "direct": "D", "service": "S"}

func screen(world: Vector2) -> Vector2:
	return paper.get_center() + (world - Vector2(0, 2)) * metre

func _draw() -> void:
	metre = minf((size.x - 20) / 20.0, (size.y - 20) / 13.5)
	if metre <= 0: return
	paper = Rect2(Vector2.ZERO, size)
	for id: String in Rooms.ROOMS:
		var room: Rect2 = Rooms.ROOMS[id]
		draw_rect(Rect2(screen(room.position), room.size * metre), Color("20353b"))
	for points in obstacles:
		var polygon := PackedVector2Array()
		for p in points: polygon.append(screen(p))
		if absf((polygon[1]-polygon[0]).cross(polygon[2]-polygon[0])) > 0.15:
			draw_colored_polygon(polygon, Color("78908c"))
	for id: String in Rooms.ROOMS:
		draw_string(LABEL_FONT, screen(Rooms.ROOMS[id].get_center()) + Vector2(-40, 4), id, HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color("bdd6d0"))
	for id: String in LETTERS:
		var p := screen(_xz(Refuge.POINTS[id][0]))
		draw_circle(p, 9, Color("0c2026"))
		draw_arc(p, 9, 0, TAU, 24, CYAN, 1.5, true)
		draw_string(LABEL_FONT, p + Vector2(-12, 5), LETTERS[id], HORIZONTAL_ALIGNMENT_CENTER, 24, 13, PALE)
	if is_instance_valid(player):
		var p := screen(_xz(player.position))
		var forward := Vector2(-sin(player.rotation.y), -cos(player.rotation.y))
		var side := Vector2(-forward.y, forward.x)
		draw_colored_polygon(PackedVector2Array([p+forward*10,p-forward*6+side*5,p-forward*6-side*5]), ORANGE)
