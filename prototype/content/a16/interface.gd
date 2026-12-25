extends CanvasLayer

signal action(chosen: String)
signal setting_changed(key: String, value: Variant)
const Dimensions = preload("res://scripts/tower_dimensions.gd")
const HEADING = preload("res://content/a16/fonts/OpenSans-CondBold.ttf")
const TYPE = preload("res://content/a16/fonts/OpenSans-Regular.ttf")
const TEXT := Color("f1efe7")
const MINT := Color("8cd6c9")
const GOLD := Color("e8b676")
const INK := Color("11242be8")
## Added after the common hints: keyboard, then gamepad.
var more_hints := ["", ""]
var hud := Control.new()
var overlay := ColorRect.new()
var target_height := 525.0
var card := PanelContainer.new()
var content := VBoxContainer.new()
var objective_label: Label
var compass: Label
var prompt_label: Label
var message_label: Label
var input_hint: Label
var pad_active := false
var crosshair: Label
var map_view: Control
var explorer: CharacterBody3D
var architecture: Node3D

func _ready() -> void:
	layer = 8
	add_child(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _box(INK, false, 14))
	top.position = Vector2(18,16)
	hud.add_child(top)
	var stack := VBoxContainer.new()
	top.add_child(stack)
	compass = _label(stack,"AUBE  /  %s     •     SPORTS ET LOISIRS" % Dimensions.wayfinding_label(16).to_upper(),17,MINT,true)
	objective_label = _label(stack,"",16,TEXT)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var lower := VBoxContainer.new()
	hud.add_child(lower)
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lower.offset_left = 18; lower.offset_right = -18; lower.offset_bottom = -14
	lower.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lower.alignment = BoxContainer.ALIGNMENT_END
	message_label = _label(lower,"",17,TEXT)
	prompt_label = _label(lower,"",20,GOLD,true)
	for field in [message_label,prompt_label]:
		field.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		field.add_theme_color_override("font_outline_color",Color("081317"))
		field.add_theme_constant_override("outline_size",6)
	input_hint = _label(lower,"",14,TEXT)
	show_controls(false)
	input_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	input_hint.add_theme_color_override("font_outline_color",Color("081317"))
	input_hint.add_theme_constant_override("outline_size",5)
	crosshair = _label(hud,"·",24,TEXT)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color("08171db2")
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(card)
	card.add_theme_stylebox_override("panel",_box(Color("10262df7"),true,22))
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	card.add_child(scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",9)
	scroll.add_child(content)
	get_viewport().size_changed.connect(_resize)
	_resize()

func show_controls(gamepad: bool) -> void:
	pad_active = gamepad
	input_hint.text = "A   Interagir       Y   Plan       X   Lampe       Menu   Pause" + more_hints[1] if gamepad else "E   Interagir       M   Plan       F   Lampe       Échap   Pause" + more_hints[0]

func toggle_setting(caption: String, key: String, value: bool) -> void:
	var control := CheckButton.new()
	control.text = caption
	control.button_pressed = value
	control.add_theme_font_override("font",TYPE)
	control.add_theme_font_size_override("font_size",17)
	content.add_child(control)
	control.toggled.connect(func(enabled: bool): setting_changed.emit(key,enabled))

func slider_setting(caption: String, key: String, value: float, limits: Vector2, increment: float, suffix: String) -> void:
	var title := _label(content,caption + "   " + String.num(value,2) + suffix,17,TEXT)
	var control := HSlider.new()
	control.min_value = limits.x
	control.max_value = limits.y
	control.step = increment
	control.value = value
	control.tooltip_text = caption
	control.accessibility_name = caption
	control.custom_minimum_size.y = 25
	content.add_child(control)
	control.value_changed.connect(func(number: float):
		title.text = caption + "   " + String.num(number,2) + suffix
		setting_changed.emit(key,number))

func _resize() -> void:
	var size := get_viewport().get_visible_rect().size
	var width := minf(650,maxf(230,size.x-36))
	var height := minf(target_height,maxf(220,size.y-32))
	card.offset_left = -width/2; card.offset_right = width/2
	card.offset_top = -height/2; card.offset_bottom = height/2
	objective_label.custom_minimum_size.x = minf(485,maxf(160,size.x-73))
	if is_instance_valid(map_view): map_view.custom_minimum_size.y = clampf(height-295,135,325)

func _box(color:Color, stripe:bool, margin:int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=color
	style.set_content_margin_all(margin)
	style.border_color = MINT if stripe else Color("477072")
	style.border_width_left = 3 if stripe else 1
	style.border_width_bottom=1
	style.set_corner_radius_all(3)
	return style

func _label(parent:Node, value:String, size:int, color:Color, condensed:bool=false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font",HEADING if condensed else TYPE)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func paragraph(value:String, color:=TEXT) -> void:
	var line := _label(content,value,17,color)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func button(caption:String, id:String, primary:=false) -> void:
	var item := Button.new()
	item.text = caption
	item.custom_minimum_size.y = 39
	item.add_theme_font_override("font",HEADING)
	item.add_theme_font_size_override("font_size",19)
	item.add_theme_color_override("font_color",Color("10242c") if primary else TEXT)
	item.add_theme_color_override("font_focus_color",Color("10242c") if primary else TEXT)
	item.add_theme_color_override("font_hover_color",TEXT)
	item.add_theme_color_override("font_pressed_color",TEXT)
	item.add_theme_stylebox_override("normal",_box(MINT if primary else Color("273e45"),false,7))
	item.add_theme_stylebox_override("hover",_box(Color("42615c"),false,7))
	item.add_theme_stylebox_override("pressed",_box(Color("42565e"),false,7))
	content.add_child(item)
	item.pressed.connect(func(): action.emit(id))
	if primary: _focus.call_deferred(item.get_instance_id())

func panel(title:String, section:String, preferred_height:=525.0) -> void:
	target_height = preferred_height
	overlay.show(); hud.hide()
	for child in content.get_children():
		content.remove_child(child); child.queue_free()
	map_view = null
	_label(content,section,16,MINT,true)
	_label(content,title,38,TEXT,true)
	_resize()

func map_panel(client: Vector3, from_pause := false, level := 16, drawing: GDScript = preload("res://content/a16/plan.gd"), legend := ["R  Point de repli     S  Secours     C  Caméra", "Le pointillé vert contourne les effondrements par les deux vestiaires. Le câble orange traverse la brèche côté mer."]) -> void:
	panel("Plan du palier","TOUR AUBE     /     %s" % Dimensions.wayfinding_label(level).to_upper(),638)
	map_view = drawing.new()
	content.add_child(map_view)
	map_view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map_view.take_survey(architecture,explorer,client)
	_resize()
	paragraph(legend[0],MINT)
	paragraph(legend[1])
	button("Retour à la pause" if from_pause else "Reprendre","close_map",true)

func playing() -> void:
	overlay.hide(); hud.show()

## A panel replaced in the same frame has already freed its button.
func _focus(id: int) -> void:
	var item := instance_from_id(id) as Button
	if item and item.is_inside_tree():
		item.grab_focus()
