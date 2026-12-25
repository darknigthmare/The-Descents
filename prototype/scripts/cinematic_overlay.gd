extends Control
class_name DescentCinematicOverlay

signal skip_requested

const TITLE_FONT = preload("res://assets/fonts/OpenSans-CondBold.ttf")
const BODY_FONT = preload("res://assets/fonts/OpenSans-Regular.ttf")
const LIGHT_FONT = preload("res://assets/fonts/OpenSans-Light.ttf")
const GRADE = preload("res://shaders/cinematic_grade.gdshader")
const SCOPE := 2.39
# The lower band carries the subtitles, so it never gets thinner than two lines.
const MIN_BAND := 104.0
const GOLD := Color("d9b36a")
const SOUNDTRACKS := {
	"boot": "res://assets/audio/nacre_ouverture.ogg",
	"prologue": "res://assets/audio/nacre_prologue_fr.ogg",
	"arrival": "res://assets/audio/nacre_arrivee_fr.ogg"
}
const LOOKS := {
	"neutral": {"exposure": 1.0, "contrast": 1.0, "saturation": 1.0, "shadows": Vector3.ZERO, "lights": Vector3.ONE, "wet": 0.0},
	"sun": {"exposure": 0.94, "contrast": 1.22, "saturation": 1.10, "shadows": Vector3(0.0, 0.010, 0.018), "lights": Vector3(1.05, 1.0, 0.92), "wet": 0.0},
	"night": {"exposure": 1.38, "contrast": 1.22, "saturation": 0.88, "shadows": Vector3(0.0, 0.010, 0.022), "lights": Vector3(1.06, 1.0, 0.94), "wet": 0.0},
	"watch": {"exposure": 1.18, "contrast": 1.12, "saturation": 1.06, "shadows": Vector3(0.0, 0.012, 0.020), "lights": Vector3(1.08, 1.0, 0.90), "wet": 0.0},
	"alarm": {"exposure": 1.16, "contrast": 1.18, "saturation": 1.10, "shadows": Vector3(0.010, 0.006, 0.014), "lights": Vector3(1.12, 0.98, 0.88), "wet": 0.0},
	"storm": {"exposure": 1.12, "contrast": 1.24, "saturation": 0.92, "shadows": Vector3(0.0, 0.012, 0.022), "lights": Vector3(1.03, 1.0, 0.95), "wet": 0.0},
	"spray": {"exposure": 1.12, "contrast": 1.24, "saturation": 0.92, "shadows": Vector3(0.0, 0.012, 0.022), "lights": Vector3(1.03, 1.0, 0.95), "wet": 0.75},
	"dawn": {"exposure": 1.16, "contrast": 1.18, "saturation": 1.02, "shadows": Vector3(0.0, 0.010, 0.022), "lights": Vector3(1.10, 1.0, 0.88), "wet": 0.0}
}
var grade: ColorRect
var fade: ColorRect
var bands: Array[ColorRect] = []
var crest: TextureRect
var card: Control
var rule: ColorRect
var ground: TextureRect
var eyebrow: Label
var title: Label
var subtitle: Label
var soundtrack: AudioStreamPlayer
var radio_source: Label
var radio_text: Label
var skip_button: Button
var progress: ProgressBar
var lookout_text: Label
var reticle: Control
var reticle_fill: float = 0.0
var _sequence: String = ""
var _tracking: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	grade = _plate(Color.WHITE)
	var finish := ShaderMaterial.new()
	finish.shader = GRADE
	grade.material = finish
	for i in 2:
		bands.append(_plate(Color.BLACK))
	fade = _plate(Color(0.0, 0.0, 0.0, 0.0))
	card = Control.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	# A soft ground keeps place names legible over a busy picture.
	ground = TextureRect.new()
	var falloff := GradientTexture2D.new()
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(0.0, 1.0)
	falloff.fill_to = Vector2(1.0, 1.0)
	falloff.gradient = Gradient.new()
	falloff.gradient.colors = PackedColorArray([Color(0.0, 0.01, 0.015, 0.82), Color(0.0, 0.01, 0.015, 0.0)])
	ground.texture = falloff
	ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(ground)
	crest = TextureRect.new()
	crest.texture = preload("res://assets/ui/studio_mark.svg")
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(crest)
	rule = ColorRect.new()
	rule.color = GOLD
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(rule)
	eyebrow = _label(16, GOLD, BODY_FONT, 5)
	title = _label(65, Color("f1efe6"), TITLE_FONT, 0)
	subtitle = _label(18, Color("e6ebe8"), BODY_FONT, 2)
	for label: Label in [eyebrow, title, subtitle]:
		label.add_theme_color_override("font_shadow_color", Color(0.0, 0.02, 0.03, 0.30))
		label.add_theme_constant_override("shadow_offset_y", 1)
		label.add_theme_constant_override("shadow_outline_size", 5)
		card.add_child(label)
	visibility_changed.connect(_stop_audio_if_hidden)
	radio_source = _label(13, GOLD, BODY_FONT, 3)
	add_child(radio_source)
	radio_text = _label(24, Color("f4f3ee"), BODY_FONT, 0)
	radio_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	radio_text.add_theme_constant_override("line_spacing", -4)
	add_child(radio_text)
	skip_button = Button.new()
	skip_button.flat = true
	skip_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_button.add_theme_font_override("font", BODY_FONT)
	skip_button.add_theme_font_size_override("font_size", 14)
	skip_button.add_theme_color_override("font_color", Color("aab4b2"))
	skip_button.pressed.connect(func(): skip_requested.emit())
	add_child(skip_button)
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.add_theme_font_size_override("font_size", 1)
	for part: Array in [["background", Color("1b2529")], ["fill", GOLD]]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = part[1]
		progress.add_theme_stylebox_override(part[0], bar)
	add_child(progress)
	lookout_text = _label(17, GOLD, BODY_FONT, 2)
	lookout_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(lookout_text)
	reticle = Control.new()
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reticle.draw.connect(_draw_reticle)
	add_child(reticle)
	set_lookout("", 0.0, false)
	resized.connect(_compose)
	_compose()
	hide()

func _plate(color: Color) -> ColorRect:
	var plate := ColorRect.new()
	plate.color = color
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	return plate

func _label(font_size: int, color: Color, font: Font, tracking: int) -> Label:
	var label := Label.new()
	var spaced := FontVariation.new()
	spaced.base_font = font
	spaced.spacing_glyph = tracking
	_tracking[label] = spaced
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", spaced)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _band() -> float:
	return maxf(MIN_BAND, (size.y - size.x / SCOPE) * 0.5)

func _compose() -> void:
	var band := _band()
	for i in 2:
		bands[i].set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if i else Control.PRESET_TOP_WIDE)
		bands[i].offset_top = -band if i else 0.0
		bands[i].offset_bottom = 0.0 if i else band
	var column := minf(size.x - 160.0, 1240.0)
	radio_source.position = Vector2((size.x - column) * 0.5, size.y - band + 10.0)
	radio_source.size = Vector2(column, 18)
	radio_text.position = Vector2((size.x - column) * 0.5, size.y - band + 28.0)
	radio_text.size = Vector2(column, 68)
	skip_button.size = Vector2(330, 40)
	skip_button.position = Vector2(size.x - 330.0 - 56.0, band * 0.5 - 20.0)
	lookout_text.position = Vector2(72, band * 0.5 - 14.0)
	lookout_text.size = Vector2(size.x - 480.0, 28)
	reticle.position = size * 0.5
	progress.position = Vector2(0, size.y - 2.0)
	progress.size = Vector2(size.x, 2)
	(grade.material as ShaderMaterial).set_shader_parameter("frame", size)

func _place(label: Label, at: Vector2, area: Vector2, font_size: int, tracking: float, side: int) -> void:
	label.position = at
	label.size = area
	label.horizontal_alignment = side as HorizontalAlignment
	label.add_theme_font_size_override("font_size", font_size)
	var spaced: FontVariation = _tracking[label]
	if spaced.spacing_glyph != roundi(tracking):
		spaced.spacing_glyph = roundi(tracking)

func set_frame(data: Dictionary, sequence: String) -> void:
	show()
	if sequence != _sequence:
		stop_soundtrack()
		set_lookout("", 0.0, false)
		set_transmission("", "")
	_sequence = sequence
	var kind: String = data.get("card", "")
	var scenic: bool = sequence in ["arrival", "epilogue", "prologue"]
	var still: bool = data.get("still", false)
	var finish := grade.material as ShaderMaterial
	var look: Dictionary = LOOKS.get(data.get("look", "neutral"), LOOKS.neutral)
	for key: String in look:
		finish.set_shader_parameter(key, look[key])
	if still:
		finish.set_shader_parameter("wet", 0.0)
	finish.set_shader_parameter("clock", 0.0 if still else fposmod(float(data.get("seconds", 0.0)), 600.0))
	finish.set_shader_parameter("shade", float(data.get("shade", 0.0)))
	fade.color.a = clampf(float(data.get("fade", 0.0)), 0.0, 1.0)
	skip_button.text = "VOIR LE BILAN   E" if sequence == "epilogue" else "PASSER   E"
	card.modulate.a = float(data.get("alpha", 1.0))
	crest.visible = kind == "studio"
	rule.visible = scenic and not str(data.get("title", "")).is_empty()
	eyebrow.text = data.get("eyebrow", "")
	title.text = data.get("title", "")
	title.add_theme_constant_override("line_spacing", -38 if kind == "title" else 0)
	ground.visible = kind != "studio" and not title.text.is_empty()
	subtitle.text = data.get("subtitle", "")
	progress.value = float(data.get("progress", 0)) * 100.0
	var middle := size * 0.5
	# Letters settle apart while a card is on screen.
	var settle := 0.5 if still else clampf(float(data.get("settle", 1.0)), 0.0, 1.0)
	if scenic:
		var base := size.y - _band() - 116.0
		var left := HORIZONTAL_ALIGNMENT_LEFT
		ground.position = Vector2(0, size.y - _band() - 260.0)
		ground.size = Vector2(820, 260)
		rule.position = Vector2(72, base + 4.0)
		rule.size = Vector2(2, 74)
		_place(eyebrow, Vector2(92, base - 26.0), Vector2(900, 24), 14, 4, left)
		_place(title, Vector2(92, base - 2.0), Vector2(1100, 50), 38, 7, left)
		_place(subtitle, Vector2(93, base + 51.0), Vector2(1100, 28), 17, 2, left)
		if sequence != "arrival":
			set_transmission(str(data.get("speaker", "")), str(data.get("message", "")))
		return
	var wide := Vector2(size.x, 60)
	ground.position = Vector2.ZERO
	ground.size = Vector2(size.x * 0.86, size.y)
	var centre := HORIZONTAL_ALIGNMENT_CENTER
	match kind:
		"studio":
			crest.size = Vector2(132, 132)
			crest.position = middle + Vector2(-66, -160)
			_place(eyebrow, Vector2(0, middle.y - 2.0), wide, 17, 9, centre)
			_place(title, Vector2(0, middle.y + 24.0), Vector2(size.x, 80), 50, lerpf(9.0, 15.0, settle), centre)
			_place(subtitle, Vector2(0, middle.y + 100.0), wide, 14, 11, centre)
		"title":
			_place(title, Vector2(-size.x * 0.14, middle.y - 196.0), Vector2(size.x, 330), 138, lerpf(10.0, 26.0, settle), centre)
			_place(subtitle, Vector2(-size.x * 0.14, middle.y + 148.0), wide, 19, 3, centre)
		_:
			_place(eyebrow, Vector2(-size.x * 0.14, middle.y - 44.0), wide, 15, 9, centre)
			_place(title, Vector2(-size.x * 0.14, middle.y - 14.0), Vector2(size.x, 70), 36, lerpf(10.0, 15.0, settle), centre)
	set_transmission("", "")

func set_lookout(text: String, filled: float, aiming: bool) -> void:
	lookout_text.text = text
	reticle.visible = aiming
	reticle_fill = clampf(filled, 0.0, 1.0)
	reticle.queue_redraw()

func _draw_reticle() -> void:
	reticle.draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 40, Color(0.95, 0.94, 0.90, 0.55), 1.5, true)
	reticle.draw_circle(Vector2.ZERO, 1.8, Color(0.95, 0.94, 0.90, 0.8))
	if reticle_fill > 0.0:
		reticle.draw_arc(Vector2.ZERO, 19.0, -PI * 0.5, -PI * 0.5 + TAU * reticle_fill, 40, GOLD, 4.0, true)

func set_transmission(speaker: String, message: String) -> void:
	radio_source.text = speaker
	radio_text.text = message

func sample_soundtrack(seconds: float, enabled: bool) -> void:
	if not enabled or not SOUNDTRACKS.has(_sequence) or not is_visible_in_tree():
		stop_soundtrack()
		return
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(soundtrack):
		soundtrack = AudioStreamPlayer.new()
		soundtrack.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(soundtrack)
	var track: AudioStream = load(SOUNDTRACKS[_sequence])
	if soundtrack.stream != track:
		soundtrack.stream = track
	if seconds >= track.get_length():
		stop_soundtrack()
	elif not soundtrack.playing:
		soundtrack.play(maxf(0.0, seconds))
	elif absf(soundtrack.get_playback_position() - seconds) > 0.65:
		soundtrack.seek(seconds)

func stop_soundtrack() -> void:
	if is_instance_valid(soundtrack) and soundtrack.playing:
		soundtrack.stop()

func _stop_audio_if_hidden() -> void:
	if not is_visible_in_tree():
		stop_soundtrack()
