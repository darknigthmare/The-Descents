extends Control
## Still views of the same rooms on either side of the tsunami. Only the
## architecture is built for A16. Neither view advances the campaign.
signal closed

const World = preload("res://scripts/world_builder.gd")
const Generator = preload("res://scripts/floor_generator.gd")
const Sports = preload("res://content/a16/architecture.gd")
const FACE = preload("res://assets/fonts/OpenSans-CondBold.ttf")
const INK := Color("071920eb")
const GOLD := Color("efce92")
const SEA := Color("9ae0da")
const DESIGN := Vector2(1440, 900)
const VIEWS := [
	["A31", "La terrasse de la tour Aube", Vector3(7, 43.72, 7), Vector3(-2, 43.35, -3)],
	["A30", "Le Belvédère", Vector3(-12.2, 37.68, 1.9), Vector3(-32, 38, -3.6)],
	["A30", "Le dernier service", Vector3(-3.6, 37.68, -4.9), Vector3(-8.2, 37.8, -10.5)],
	["A30", "La baie est", Vector3(3.3, 37.68, -1.9), Vector3(9, 37.5, -7.4)],
	["A29", "La galerie ouest", Vector3(-20.35, 31.62, 1.8), Vector3(-20.9, 31.75, -15.0)],
	["A29", "Le seuil de la 12903", Vector3(-20.65, 31.72, -0.5), Vector3(-22.65, 31.45, -5.7)],
	["A29", "Les suites de Nacre", Vector3(-43.3, 31.62, -3.5), Vector3(-50.3, 31.4, -5)],
	["A28", "Les bureaux Pélagos", Vector3(-4.3, 25.65, -3.4), Vector3(-7.3, 25.4, -8.7)],
	["A27", "Le jardin des Marées", Vector3(-4, 19.58, -2.7), Vector3(-7.35, 19.38, -8.4)],
	["A26", "Les bains suspendus", Vector3(-4.05, 13.65, -1.35), Vector3(-7.7, 13.3, -7.5)],
	["A25", "La maintenance", Vector3(-4.3, 7.65, -4.5), Vector3(-9.45, 7.52, -9.6)],
	["A24", "Le centre de congrès", Vector3(3.4, 1.66, -3.3), Vector3(7, 2.4, 6.6)],
	["A23", "La sculpture de Nacre", Vector3(4.0, -4.31, 6.9), Vector3(9, -4.2, 5.7)],
	["A22", "Les vitrines", Vector3(4.6, -10.28, -2.4), Vector3(7.85, -10.2, 3.8)],
	["A21", "Les fourneaux", Vector3(4.6, -16.3, -1.6), Vector3(10, -16.36, 1.6)],
	["A20", "La galerie de service", Vector3(-20.3, -22.3, 0.12), Vector3(-21, -22.24, 10.8)],
	["A19", "La bibliothèque", Vector3(-4.6, -28.31, 1.1), Vector3(-8.6, -28.19, -5.7)],
	["A18", "Le salon du duplex", Vector3(3.7, -34.38, 5.0), Vector3(7.9, -34.3, 8.6)],
	["A17", "Le relais", Vector3(4.0, -40.4, -4.9), Vector3(8.4, -39.4, -8.6)],
	["A16", "Le mur d’escalade", Vector3(-9.3, 1.64, 1.1), Vector3(-15, 1.6, 6.65)],
	["A16", "La coursive", Vector3(14.8, 2.4, 8.5), Vector3(15, 0, -0.6)],
	["NACRE", "Les façades du port", Vector3(26, -455, 98), Vector3(-19, -462, 16)],
]

var world := World.new()
var camera := Camera3D.new()
var index := 0
var after := false
var viewport := SubViewport.new()
var _sports_view: SubViewport
var _sports: Sports
var _photo := TextureRect.new()
var _layout := Control.new()
var _title := Label.new()
var _phase := Label.new()
var _toggle: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	viewport.add_child(world)
	world.build(271104, Generator.generate(271104), true, true, true)
	world.set_process(false)
	world.hide_roof_deployment()
	for person: CharacterBody3D in world.find_children("*", "CharacterBody3D", true, false):
		person.hide()
	for target in world.interactables:
		if target.get_meta("kind") == "survivor":
			target.hide()
	viewport.add_child(camera)
	camera.fov = 68
	camera.far = 4600
	camera.cull_mask = 1
	camera.current = true
	var black := ColorRect.new()
	black.color = INK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	add_child(_layout)
	_layout.size = DESIGN
	_photo.texture = viewport.get_texture()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.size = DESIGN
	_photo.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_photo.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			toggle_phase()
	)
	_layout.add_child(_photo)
	_build_controls()
	resized.connect(_fit)
	_fit()
	select_view(0)

func _fit() -> void:
	var factor := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_layout.scale = Vector2.ONE * factor
	_layout.position = (size - DESIGN * factor) * 0.5
	# Cap the GPU allocation for large windows. Render only on a view change.
	viewport.size = Vector2i(DESIGN * clampf(factor, 0.5, 1.25))
	if _sports_view:
		_sports_view.size = viewport.size
	camera.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE

func _use_sports_view(enabled: bool) -> void:
	# A16 uses a local origin and its own sky. Allocate this world only on
	# the first visit and keep both worlds still while the other is in use.
	if enabled and not _sports_view:
		_sports_view = SubViewport.new()
		_sports_view.own_world_3d = true
		_sports_view.size = viewport.size
		_sports_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_sports_view)
		_sports = Sports.new()
		_sports_view.add_child(_sports)
	var target := _sports_view if enabled else viewport
	if camera.get_viewport() != target:
		camera.reparent(target, false)
		camera.current = true
		_photo.texture = target.get_texture()

func select_view(next: int) -> void:
	index = posmod(next, VIEWS.size())
	var view: Array = VIEWS[index]
	_use_sports_view(view[0] == "A16")
	camera.position = view[2]
	camera.look_at(view[3])
	_title.text = "%02d / %02d     ·     %s     %s" % [index + 1, VIEWS.size(), view[0], view[1]]
	_apply_phase()

func toggle_phase() -> void:
	after = not after
	_apply_phase()

func _apply_phase() -> void:
	world.sample_prologue_coast(&"aftermath" if after else &"sunny")
	if camera.get_viewport() == _sports_view:
		_sports.set_tsunami_damage(after)
	_phase.text = "APRÈS LE TSUNAMI" if after else "AVANT LE TSUNAMI"
	_phase.add_theme_color_override("font_color", GOLD if after else SEA)
	_toggle.text = "ESPACE     Voir avant" if after else "ESPACE     Voir après"
	camera.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		_exit()
		return
	if event.is_action("ui_left"):
		select_view(index - 1)
	elif event.is_action("ui_right"):
		select_view(index + 1)
	elif event is InputEventKey and event.keycode == KEY_SPACE:
		toggle_phase()
	else:
		return
	get_viewport().set_input_as_handled()

func _exit() -> void:
	hide()
	closed.emit()

func _build_controls() -> void:
	var banner := ColorRect.new()
	banner.color = INK
	banner.position = Vector2(32, 32)
	banner.size = Vector2(670, 106)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(banner)
	for label in [_phase, _title]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", FACE)
		label.add_theme_font_size_override("font_size", 22 if label == _phase else 32)
		label.position = Vector2(24, 13 if label == _phase else 42)
		banner.add_child(label)
	_button("ÉCHAP    Retour", 1198, 32, 210, _exit)
	_button("‹    Précédente", 278, 802, 252, func(): select_view(index - 1))
	_toggle = _button("", 544, 802, 352, toggle_phase)
	_toggle.grab_focus()
	_button("Suivante    ›", 910, 802, 252, func(): select_view(index + 1))

func _button(caption: String, x: int, y: int, width: int, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = Vector2(x, y)
	button.size = Vector2(width, 64)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", FACE)
	button.add_theme_font_size_override("font_size", 26)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = INK if state == "normal" else Color("18414afa")
		style.border_width_bottom = 3
		style.border_color = Color("66878d") if state == "normal" else GOLD
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(action)
	_layout.add_child(button)
	return button
