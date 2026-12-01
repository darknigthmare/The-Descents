extends Control
## Fixed exterior-camera recording. All motion is local to this replay control.
const DURATION := 8.0
const PAPER := Color("#b9d5ca")
const INK := Color("#101c22")
const SHADE := Color("#253d43")
var elapsed := 0.0

func _ready() -> void:
	custom_minimum_size.y = 172.0
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func _process(delta: float) -> void:
	elapsed = fmod(elapsed + delta, DURATION)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101b20"))
	if size.x < 40 or size.y < 40:
		return
	var scale_factor := minf(size.x / 480.0, size.y / 164.0)
	var margin := (size - Vector2(480, 164) * scale_factor) * 0.5
	draw_set_transform(margin, 0.0, Vector2.ONE * scale_factor)
	draw_rect(Rect2(0, 0, 480, 164), Color("#435962"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 93),Vector2(34, 89),Vector2(82, 93),Vector2(116, 84),Vector2(185, 94),Vector2(234, 83),Vector2(330, 91),Vector2(409, 85),Vector2(480, 89),Vector2(480, 164),Vector2(0, 164)]), Color("#344a52"))
	# The left-hand wing and the front glazing retain the same camera throughout.
	draw_colored_polygon(PackedVector2Array([Vector2(87, 30),Vector2(176, 20),Vector2(176, 164),Vector2(87, 164)]), Color("#283c43"))
	draw_colored_polygon(PackedVector2Array([Vector2(176, 20),Vector2(400, 24),Vector2(400, 164),Vector2(176, 164)]), Color("#53696c"))
	for level in range(5):
		var top := 32.0 + level * 24.0
		draw_colored_polygon(PackedVector2Array([Vector2(88, top + 5),Vector2(176, top - 3),Vector2(176, top + 12),Vector2(88, top + 19)]), SHADE)
		draw_rect(Rect2(178, top, 220, 15), SHADE)
		for column in range(6):
			var x := 180.0 + column * 36
			var colour := Color("#405657")
			if (column + level * 3) % 5 == 0:
				colour = Color("#647774")
			draw_rect(Rect2(x, top + 1, 30, 12), colour)
	var pane := Rect2(252, 73, 66, 28)
	draw_rect(pane.grow(2.0), INK)
	draw_rect(pane, Color("#8c9f94") if elapsed > 1.0 and elapsed < 6.6 else Color("#4c6766"))
	if elapsed > 2.20 and elapsed < 5.35:
		var travel := (elapsed - 2.20) / 3.15
		var figure := Vector2(260 + travel * 50, 84 + 0.50 * sin(travel * 25.0))
		draw_circle(figure, 2.5, INK, true, -1, true)
		draw_line(figure + Vector2(0, 3), figure + Vector2(-0.4, 10), INK, 4.1, true)
		draw_line(figure + Vector2(0, 10), figure + Vector2(2.5 * sin(travel * 22), 16), INK, 2.3, true)
	draw_line(Vector2(283, 73), Vector2(283, 102), SHADE, 2)
	for i in range(22):
		var rain_x := fmod(i * 71.0 + elapsed * 18.0, 480.0)
		var rain_y := fmod(i * 33.0 + elapsed * 75.0, 164.0)
		draw_line(Vector2(rain_x, rain_y), Vector2(rain_x + 2.3, rain_y + 8), Color(0.65,0.76,0.78,0.20), 0.8)
	draw_rect(Rect2(0, 0, 480, 20), Color("#16282b"))
	draw_rect(Rect2(0, 145, 480, 19), Color("#16282b"))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(10, 14), "AUBE 16    /    CAMÉRA 04", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
	draw_string(font, Vector2(392, 14), "04:12:%02d" % (4 + floori(elapsed)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
	draw_string(font, Vector2(10, 158), "FAÇADE OUEST   •   HESPÉRIE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PAPER)
	draw_rect(Rect2(320, 152, 147, 3), Color("#395351"))
	draw_rect(Rect2(320, 152, 147 * elapsed / DURATION, 3), PAPER)
