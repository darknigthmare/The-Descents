extends ColorRect
## Smoothness measured on the player's own machine: eleven views, the frame
## time of each, and a report that can be copied. Opened from the options.
signal closed
const Dimensions = preload("res://scripts/tower_dimensions.gd")
const Places = preload("res://content/descente/catalogue.gd")
const Rooms = preload("res://content/descente/architecture.gd")
const Course = preload("res://content/descente/parcours.gd")
const Player = preload("res://content/descente/joueur.gd")
const Record = preload("res://content/descente/pointage.gd")
const REPORT := "user://fluidite.txt"
## What a view must hold for 60 and 30 images per second, in milliseconds.
const SMOOTH := 16.7
const PLAYABLE := 33.4
## Storeys of the tower, then places below. 0 is the island seen from the menu.
const STOREYS := [0, 30, 28, 26]
const BELOW := ["A14", "A05", "H_SALON", "S01", "I03", "SORTIE", "M02"]
## Set by the tests: seconds spent on each view, and before it counts.
var span := 2.4
var warm := 0.8
var results: Array[Dictionary] = []
var _host: Node
var _title: Label
var _lines: Label
var _advice: Label
var _actions: HBoxContainer
var _again: Button
var _screen: SubViewportContainer
var _view: SubViewport
var _camera: Camera3D
var _veil: ColorRect
var _running := false
var _sync := DisplayServer.VSYNC_ENABLED
var _cap := -1
var _frames: PackedFloat32Array = []

func setup(host: Node) -> void:
	_host = host

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0, 0, 0, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_screen = SubViewportContainer.new()
	_screen.stretch = true
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.hide()
	_veil = ColorRect.new()
	_veil.color = Color(0.018, 0.032, 0.045, 0.80)
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_veil.offset_right = 760
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	_veil.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 44)
	var menu: Control = _host.hud.menu
	_title = menu._label("MESURE DE LA FLUIDITÉ", 34, menu.WHITE, menu.TITLE_FONT)
	column.add_child(_title)
	_lines = menu._label("", 17, menu.WHITE)
	column.add_child(_lines)
	_advice = menu._label("", 18, menu.GOLD)
	_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advice.custom_minimum_size.x = 660
	column.add_child(_advice)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 12)
	column.add_child(_actions)
	for entry: Array in [["COPIER LE RAPPORT", _copy], ["MESURER ENCORE", measure], ["RETOUR", _close]]:
		var button: Button = menu._button(entry[0], entry[1], entry[0] == "RETOUR")
		button.custom_minimum_size.x = 0
		_actions.add_child(button)
		_again = button
	measure()

func _process(delta: float) -> void:
	if _running:
		_frames.append(delta * 1000.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func measure() -> void:
	if _running:
		return
	_running = true
	results.clear()
	_actions.hide()
	_advice.text = "Laissez la fenêtre au premier plan. Échap arrête la mesure."
	_sync = DisplayServer.window_get_vsync_mode()
	_cap = Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for storey: int in STOREYS:
		if _running and is_inside_tree(): await _tower(storey)
	for id: String in BELOW:
		if _running and is_inside_tree(): await _place(id)
	if not is_inside_tree() or not _running:
		return
	_running = false
	_restore()
	_actions.show()
	_again.grab_focus()
	_conclude()

func _tower(storey: int) -> void:
	var world: Node3D = _host.world
	world.show_floors_near(storey)
	if storey > 0:
		if not is_instance_valid(_camera):
			_camera = Camera3D.new()
			_camera.fov = float(_host.preferences.field_of_view)
			_host.add_child(_camera)
		_camera.global_position = Vector3(7.0, world.floor_heights[storey] + 1.6, 7.0)
		_camera.current = true
	await _sample("L’île et les tours" if storey == 0 else Dimensions.wayfinding_label(storey), get_viewport().get_viewport_rid(), _camera if storey > 0 else null)

func _place(id: String) -> void:
	get_tree().root.disable_3d = true
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.scaling_3d_scale = get_tree().root.scaling_3d_scale
	_screen.add_child(_view)
	_screen.show()
	var rooms := Rooms.new(id, Places.get_place(id), [])
	_view.add_child(rooms)
	var walker := Player.new()
	_view.add_child(walker)
	var course := Course.new()
	course.setup(id, Record.initial(id), rooms, 1)
	_view.add_child(course)
	course.start(walker)
	await _sample(Places.get_place(id).title, _view.get_viewport_rid(), walker)
	# Out of the tree first, as the chapters do: the rooms own the materials.
	for part: Node in [course, walker, rooms]:
		_view.remove_child(part)
		part.free()
	_view.free()

## Turns on the spot while counting. Whatever is slow behind you counts too.
func _sample(title: String, viewport: RID, pivot: Node3D) -> void:
	_lines.text = _table() + "\n%s…" % title
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var clock := 0.0
	var gpu := 0.0
	var drawn := 0
	var triangles := 0
	var start := pivot.rotation.y if pivot else 0.0
	while (clock < warm + span or _frames.is_empty()) and _running:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if clock < warm:
			_frames.clear()
		clock += maxf(get_process_delta_time(), 0.001)
		if pivot:
			pivot.rotation.y = start + clock / (warm + span) * TAU
		gpu = maxf(gpu, RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		var calls := 0
		var prims := 0
		for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			calls += RenderingServer.viewport_get_render_info(viewport, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			prims += RenderingServer.viewport_get_render_info(viewport, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		drawn = maxi(drawn, calls)
		triangles = maxi(triangles, prims)
	RenderingServer.viewport_set_measure_render_time(viewport, false)
	if _running and not _frames.is_empty():
		results.append(summary(title, _frames).merged({"gpu": gpu, "draws": drawn, "triangles": triangles}))

## Mean and slow frames: the twentieth worst says more than the average.
static func summary(title: String, frames: PackedFloat32Array) -> Dictionary:
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	for frame in sorted: total += frame
	return {"title": title, "mean": total / sorted.size(), "slow": sorted[mini(sorted.size() - 1, int(sorted.size() * 0.95))], "frames": sorted.size()}

func _table() -> String:
	var text := ""
	for line in results:
		text += "%s     %d images/s     lentes : %.1f ms\n" % [line.title, roundi(1000.0 / maxf(line.mean, 0.01)), line.slow]
	return text

static func advice(lines: Array[Dictionary], clouds: bool, fineness: float) -> String:
	var worst := lines[0]
	for line in lines:
		if line.slow > worst.slow: worst = line
	if worst.slow <= SMOOTH + 1.0:
		return "Tout tient 60 images par seconde. Rien à changer."
	var steps: Array[String] = []
	if clouds: steps.append("couper les nuages volumétriques")
	if fineness > 0.8: steps.append("baisser la finesse de l’image vers 75 %")
	elif fineness > 0.6: steps.append("baisser la finesse de l’image vers 60 %")
	var state := "reste jouable" if worst.slow <= PLAYABLE + 1.0 else "descend sous 30 images par seconde"
	return "Le plus lourd : %s, qui %s. %s" % [worst.title, state, ("Dans les options : " + ", puis ".join(steps) + ".") if not steps.is_empty() else "Les réglages sont déjà au plus léger : réduisez la fenêtre, et envoyez-nous ce rapport."]

func report() -> String:
	var size_now := get_viewport().get_visible_rect().size
	var text := "THE TOWER DESCENT %s, mesure de fluidité\nCarte : %s (%s)\nImage : %d x %d, finesse %d %%, nuages %s\n" % [ProjectSettings.get_setting("application/config/version", ""), RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), size_now.x, size_now.y, roundi(get_tree().root.scaling_3d_scale * 100.0), "oui" if _host.preferences.volumetric_clouds else "non"]
	for line in results:
		text += "%s : %.1f ms en moyenne, %.1f ms pour les lentes, carte %.1f ms, %d appels, %d triangles\n" % [line.title, line.mean, line.slow, line.gpu, line.draws, line.triangles]
	return text

func _conclude() -> void:
	_lines.text = _table()
	_advice.text = advice(results, _host.preferences.volumetric_clouds, _host.preferences.render_scale)
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	if file: file.store_string(report())

func _copy() -> void:
	DisplayServer.clipboard_set(report())
	_advice.text = "Rapport copié. Collez-le où vous voulez."

func _restore() -> void:
	if _cap >= 0:
		DisplayServer.window_set_vsync_mode(_sync)
		Engine.max_fps = _cap
		_cap = -1
	get_tree().root.disable_3d = false
	_screen.hide()
	if is_instance_valid(_camera):
		_camera.free()
	_host.menu_camera.current = true
	_host.world.show_floors_near(0)

func _close() -> void:
	_running = false
	_restore()
	closed.emit()
