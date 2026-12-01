extends Control
## A set of rescue binoculars. Bearings use the map's north (-Z), including
## when the coastal chart is placed in the separate A16 viewport.

const Island = preload("res://scripts/nacre_island.gd")
const FontBody = preload("res://assets/fonts/OpenSans-Regular.ttf")
const FontHead = preload("res://assets/fonts/OpenSans-CondBold.ttf")
const MAGNIFICATION := 4.0
const MAX_ANGLE := 1.65
const NAMES := {
	"phare":"Phare de Nacre", "marina":"Marina", "palace":"Palace",
	"crete":"Crête de Nacre", "promenade":"Promenade", "gare_maritime":"Gare maritime"
}
const CARDINAL := ["N","NE","E","SE","S","SO","O","NO"]
const TEXT := Color("e3f0ed")
const RECOGNIZED := Color("a3ecdc")
const DARK := Color("0a171de0")

var active := false
var landmark_id: StringName = &""
var range_metres := 0.0
var azimuth_degrees := 0.0
var _camera: Camera3D
var _chart: Node3D
var _player: CollisionObject3D
var _fov := 75.0
var _cull_mask := 0
var _landmarks: Dictionary
var _obstacles: Array[MeshInstance3D] = []
var _transparent_bodies: Array[RID] = []
var _weather := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = active

func open_scope(camera: Camera3D, chart: Node3D, player: CollisionObject3D) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(chart) or not camera.is_inside_tree() or not chart.is_inside_tree():
		return
	if camera.get_world_3d() != chart.get_world_3d():
		return
	if active and _camera == camera and _chart == chart and _player == player:
		return
	close_scope()
	_camera = camera
	_chart = chart
	_player = player
	_fov = camera.fov
	_cull_mask = camera.cull_mask
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_fov) * 0.5) / MAGNIFICATION))
	camera.set_cull_mask_value(2,false) # World-space rescue labels.
	camera.set_cull_mask_value(3,false) # Hand-held equipment close to the lens.
	_landmarks = Island.landmarks()
	for pane in chart.get_tree().get_nodes_in_group(&"nacre_optical_glass"):
		if pane is CollisionObject3D and pane.get_world_3d() == camera.get_world_3d():
			_transparent_bodies.append(pane.get_rid())
	for obstacle in chart.get_tree().get_nodes_in_group(&"nacre_optical_obstacles"):
		if obstacle is MeshInstance3D and obstacle.get_world_3d() == camera.get_world_3d():
			_obstacles.append(obstacle)
	active = true
	show()
	queue_redraw()

func close_scope() -> void:
	if active and is_instance_valid(_camera):
		_camera.fov = _fov
		_camera.cull_mask = _cull_mask
	active = false
	_camera = null
	_chart = null
	_player = null
	landmark_id = &""
	range_metres = 0.0
	_obstacles.clear()
	_transparent_bodies.clear()
	_landmarks.clear()
	_weather = ""
	hide()

func _exit_tree() -> void:
	close_scope()

func update_scope(weather_label: String) -> void:
	if not active:
		return
	if not is_instance_valid(_camera) or not is_instance_valid(_chart) or not _camera.is_inside_tree() or not _chart.is_inside_tree():
		close_scope()
		return
	var forward := -_camera.global_basis.z.normalized()
	var map_heading := (_chart.global_basis.inverse() * forward).normalized()
	var bearing := fposmod(rad_to_deg(atan2(map_heading.x,-map_heading.z)),360.0)
	var best := cos(deg_to_rad(MAX_ANGLE))
	var found: StringName = &""
	var distance := 0.0
	for id: String in _landmarks:
		var target: Vector3 = _chart.to_global(_landmarks[id])
		var shift := target - _camera.global_position
		var alignment := forward.dot(shift.normalized())
		if alignment <= best or not _line_of_sight(target):
			continue
		best = alignment
		found = StringName(id)
		distance = shift.length()
	var changed := landmark_id != found or roundi(azimuth_degrees) != roundi(bearing) or roundi(range_metres) != roundi(distance) or _weather != weather_label
	landmark_id = found
	azimuth_degrees = bearing
	range_metres = distance
	_weather = weather_label
	if changed:
		queue_redraw()

func _line_of_sight(target: Vector3) -> bool:
	var origin := _camera.global_position
	var exclusions: Array[RID] = _transparent_bodies.duplicate()
	if is_instance_valid(_player):
		exclusions.append(_player.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(origin,target,0xFFFFFFFF,exclusions)
	ray.hit_from_inside = true
	if not _camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return false
	# Hespérie is a moving visual mesh with no gameplay collider. Check its
	# actual local bounds at the current tilt, including a chapter revisit.
	for obstacle in _obstacles:
		if is_instance_valid(obstacle) and obstacle.is_visible_in_tree():
			if obstacle.get_aabb().intersects_segment(obstacle.to_local(origin),obstacle.to_local(target)) != null:
				return false
	var first := _chart.to_local(origin)
	var last := _chart.to_local(target)
	var flat_distance := Vector2(last.x-first.x,last.z-first.z).length()
	var steps := clampi(ceili(flat_distance / Island.GRID_STEP),2,160)
	for i in range(1,steps):
		var sample := first.lerp(last,float(i)/float(steps))
		if sample.y + 0.55 < Island.ground_height(Vector2(sample.x,sample.z)):
			return false
	return true

func _draw() -> void:
	if not active or size.x < 80.0 or size.y < 80.0:
		return
	var ui_scale := clampf(minf(size.x/900.0,size.y/570.0),0.65,1.3)
	var ink := TEXT if landmark_id.is_empty() else RECOGNIZED
	var midpoint := size*0.5
	var radius := 18.0*ui_scale
	# Corner shapes leave the entire centre of the optical field unobstructed.
	for side in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var origin := Vector2(0.0 if side.x > 0 else size.x,0.0 if side.y > 0 else size.y)
		var cap := PackedVector2Array([origin])
		for i in range(21):
			var t := float(i)*PI/40.0
			cap.append(origin + side*Vector2(size.x*0.31*(1.0-cos(t)),size.y*0.38*(1.0-sin(t))))
		draw_colored_polygon(cap,Color("081116cf"))
	for i in 4:
		var angle := i*PI*0.5 + PI*0.25
		draw_arc(midpoint,radius,angle-0.25,angle+0.25,7,Color("0b181c"),3.6*ui_scale,true)
		draw_arc(midpoint,radius,angle-0.25,angle+0.25,7,ink,1.6*ui_scale,true)
	draw_circle(midpoint,2.0*ui_scale,Color("102025"))
	draw_circle(midpoint,0.9*ui_scale,ink)
	var w := minf(182.0*ui_scale,size.x-12.0)
	var ribbon := Rect2(Vector2((size.x-w)*0.5,12.0*ui_scale),Vector2(w,27.0*ui_scale))
	draw_rect(ribbon,DARK)
	var degrees := roundi(azimuth_degrees) % 360
	var direction: String = CARDINAL[roundi(degrees/45.0)%8]
	_caption("%03d°  %s" % [degrees,direction],ribbon,FontHead,17,ui_scale,TEXT)
	var name_text := "Viser un repère" if landmark_id.is_empty() else "%s   ·   %d m" % [NAMES[String(landmark_id)],roundi(range_metres)]
	var panel_width := minf(350.0*ui_scale,size.x-16.0)
	var h := 58.0*ui_scale if not _weather.is_empty() else 32.0*ui_scale
	var bottom := Rect2(Vector2((size.x-panel_width)*0.5,size.y-h-14.0*ui_scale),Vector2(panel_width,h))
	draw_rect(bottom,DARK)
	draw_rect(Rect2(bottom.position,Vector2(bottom.size.x,1.2*ui_scale)),ink)
	var row := Rect2(bottom.position,Vector2(bottom.size.x,32.0*ui_scale))
	_caption(name_text,row,FontHead,19,ui_scale,ink)
	if not _weather.is_empty():
		row.position.y += row.size.y
		row.size.y = 22.0*ui_scale
		_caption(_weather,row,FontBody,14,ui_scale,TEXT)

func _caption(value: String, box: Rect2, font: Font, font_size: int, ui_scale: float, tint: Color) -> void:
	var actual_size := maxi(9,roundi(font_size*ui_scale))
	var baseline := (box.size.y - font.get_height(actual_size))*0.5 + font.get_ascent(actual_size)
	draw_string(font,box.position+Vector2(0,baseline),value,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,actual_size,tint)
