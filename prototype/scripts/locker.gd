extends HBoxContainer
## The locker: one row per tool and one for the gloves, with the thing itself
## turning beside them. Choices are ordinary settings.
signal picked(setting: String, value: float)
const Loadout := preload("res://scripts/loadout.gd")
const Hands := preload("res://scripts/mains.gd")
const Lighting := preload("res://scripts/cinematic_lighting.gd")
const GOLD := Color("d2b582")
const MUTED := Color("97a8ad")

var pickers: Dictionary[String, OptionButton] = {}
var _note := Label.new()
var _stage := SubViewport.new()
var _table := Node3D.new()
var _shown := "fire_axe"
var _built := -1
var still := true

func _init() -> void:
	add_theme_constant_override("separation", 34)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	rows.custom_minimum_size.x = 560
	add_child(rows)
	for slot: String in Loadout.SLOTS:
		var line := _row(rows, Loadout.SLOT_TITLES[slot])
		_picker(line, "tool_" + slot, Loadout.TOOLS[slot], slot)
		_picker(line, "finish_" + slot, Loadout.FINISHES, slot)
	_picker(_row(rows, "Gants"), "gloves", Loadout.GLOVES, "gloves")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(560, 78)
	_note.add_theme_color_override("font_color", MUTED)
	rows.add_child(_note)
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(420, 470)
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.add_child(_stage)
	_light()

func _row(parent: Node, title: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 92
	line.add_child(label)
	parent.add_child(line)
	return line

func _picker(line: Node, key: String, entries: Array, subject: String) -> void:
	var picker := OptionButton.new()
	picker.name = "Setting_" + key
	picker.custom_minimum_size = Vector2(0, 46)
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.clip_text = true
	picker.tooltip_text = "Modèle" if key.begins_with("tool_") else "Finition"
	for entry: Dictionary in entries:
		picker.add_item(entry.title)
	picker.item_selected.connect(func(index: int) -> void:
		picked.emit(key, float(index))
		present(subject))
	picker.focus_entered.connect(present.bind(subject))
	line.add_child(picker)
	pickers[key] = picker

func _light() -> void:
	_stage.own_world_3d = true
	_table.rotation.z = -0.22
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color("16262d")
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color("a9c4cf")
	air.environment.ambient_light_energy = 0.8
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("8fb4c4")
	sky.sky_horizon_color = Color("f0d9b4")
	sky.ground_bottom_color = Color("0a1216")
	air.environment.sky = Sky.new()
	air.environment.sky.sky_material = sky
	air.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	Lighting.finish(air.environment)
	_stage.add_child(air)
	for lamp: Array in [[Vector3(-38, 35, 0), "ffe6c0", 2.6], [Vector3(-12, -120, 0), "7fc0dc", 1.9], [Vector3(-20, 175, 0), "ffffff", 1.6]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = Color(lamp[1])
		light.light_energy = lamp[2]
		_stage.add_child(light)
	var eye := Camera3D.new()
	eye.position = Vector3(0, 0, 1.55)
	eye.fov = 33.0
	_stage.add_child(eye)
	eye.current = true
	_stage.add_child(_table)

func apply(settings: Dictionary) -> void:
	still = bool(settings.reduced_motion)
	for key: String in pickers:
		pickers[key].select(int(settings[key]))
	if is_visible_in_tree():
		present(_shown)

## Puts one thing on the table, unless it is already there.
func present(subject: String) -> void:
	if subject == _shown and _built == Loadout.revision and _table.get_child_count() > 0:
		return
	_shown = subject
	_built = Loadout.revision
	for old in _table.get_children():
		old.free()
	if subject == "gloves":
		var pair: Node3D = Hands.glove(1.0)
		_table.add_child(pair)
		pair.scale *= 1.7
		pair.position = Vector3(-0.05, 0.04, -0.30)
		for part: VisualInstance3D in pair.find_children("*", "VisualInstance3D", true, false):
			part.layers = 1
		_note.text = "Les gants d’Alex, en jeu comme dans les séquences."
		return
	var model := Loadout.instantiate(subject)
	if model:
		_table.add_child(model)
		model.position.y = -float(Loadout.tool(subject).get("tall", Loadout.Assets.dimensions(subject).y)) * 0.5
		if model.position.y > -0.36:
			model.scale *= 1.35
			model.position.y *= 1.35
	var entry := Loadout.tool(subject)
	_note.text = "%s\nTravail %+d %%   ·   Marche %+d %%" % [entry.note, roundi(entry.work * 100.0) - 100, roundi(entry.walk * 100.0) - 100]

func _process(delta: float) -> void:
	if is_visible_in_tree() and not still:
		_table.rotation.y += delta * 0.7
