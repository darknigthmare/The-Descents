extends "res://content/a16/chapitre.gd"
## From the shared offices of the 14 to the daylight gallery. One player and
## one interface; the place around them is rebuilt at each threshold.
const Places = preload("res://content/descente/catalogue.gd")
const Rooms = preload("res://content/descente/architecture.gd")
const Course = preload("res://content/descente/parcours.gd")
const Player = preload("res://content/descente/joueur.gd")
const Dimensions = preload("res://scripts/tower_dimensions.gd")
var state := {}
## The way down chosen at the refuge decides which door of the 14 opens.
var by_service := false
## What the mountain says otherwise: where it starts and the words around it.
var start_place := "A14"
var banner := "OPÉRATION ORPHÉE"
var leave_text := "Retour au bilan du 17"
var stay_text := "Regarder l’île encore un moment"
## What is heard of a place itself, where walls keep the sea out.
const AIRS := {
	"neige": [preload("res://assets/audio/gestes/vent.ogg"), -13.0], "gouffre": [preload("res://assets/audio/gestes/cavite.ogg"), -11.0],
	"grotte": [preload("res://assets/audio/gestes/cavite.ogg"), -14.0], "station": [preload("res://assets/audio/gestes/station.ogg"), -20.0],
	"bunker": [preload("res://assets/audio/gestes/station.ogg"), -23.0]}
const STEPS := {"neige": preload("res://assets/audio/gestes/neige.ogg"), "gouffre": preload("res://assets/audio/gestes/pierre.ogg"), "grotte": preload("res://assets/audio/gestes/pierre.ogg")}
var _air := AudioStreamPlayer.new()
var _gust := AudioStreamPlayer.new()
var _page := ""
var _status: Label
var _alert: Label
var _shake := 0.0
var _swing := 0.0
var _resume := false

func _init() -> void:
	name = "Descente"
	record = preload("res://content/descente/pointage.gd")

func _ready() -> void:
	checkpoint_path = record.path_for(campaign_key)
	checkpoint = record.load_checkpoint(checkpoint_path)
	state = checkpoint.duplicate(true) if not checkpoint.is_empty() else record.initial(start_place)
	for sound: AudioStreamPlayer in [_air, _gust]:
		sound.add_to_group("boucles")
		add_child(sound)
	_gust.stream = AIRS.neige[0]
	super()
	_listen()
	ui.more_hints = ["       C   Se baisser       Maj   Courir       R   Radio", "       B   Se baisser       L3   Courir       Croix haut   Radio"]
	ui.show_controls(ui.pad_active)
	_status = ui._label(ui.hud, "", 16, Interface.TEXT, true)
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_status.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_status.position += Vector2(-20, 20)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_alert = ui._label(ui.hud, "", 21, Color("ff9b74"), true)
	_alert.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_alert.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_alert.position.y = 118
	for label: Label in [_status, _alert]:
		label.add_theme_color_override("font_outline_color", Color("081317"))
		label.add_theme_constant_override("outline_size", 6)
	_title()

func _new_player() -> CharacterBody3D:
	return Player.new()

func _new_architecture() -> Node3D:
	return Rooms.new(state.place, Places.get_place(state.place), _local_facts())

func _local_facts() -> Array:
	return state.facts.filter(func(f: String) -> bool: return f.begins_with(state.place + ".")).map(func(f: String) -> String: return f.get_slice(".", 1)) + state.facts

func _new_mission() -> Node3D:
	var course := Course.new()
	course.by_service = by_service
	course.setup(state.place, state, architecture, int(comfort.get("difficulty", 1)))
	course.page_requested.connect(_open_page)
	course.travel_requested.connect(func(to: String) -> void: _go.call_deferred(to))
	course.shaken.connect(func(force: float) -> void: _shake = 0.0 if comfort.reduced_motion else maxf(_shake, force))
	architecture.set_meta("mission", course)
	return course

func _on_promenade() -> bool:
	return false

func _exit_tree() -> void:
	_air.stop()
	_gust.stop()

func _theme() -> String:
	return Places.get_place(state.place).theme

func _listen() -> void:
	var air: Array = AIRS.get(_theme(), [null, 0.0])
	if _air.stream != air[0]: # Two caves in a row share one breath.
		_air.stream = air[0]
		if air[0]: _air.play()
		_air.stream_paused = mode != "play"
	_air.volume_db = air[1]
	step_sound.stream = STEPS.get(_theme(), preload("res://content/a16/sound/pas.wav"))

func _menu_mode(value: String) -> void:
	super(value)
	get_tree().call_group("boucles", "set_stream_paused", true)

func _title() -> void:
	var floor_number: int = Places.get_place(state.place).get("floor", 0)
	ui.compass.text = "%s     •     %s" % [Dimensions.wayfinding_label(floor_number).to_upper() if floor_number > 0 else state.place.replace("_", " "), Places.get_place(state.place).title.to_upper()]

## Leaves one place for another. The record is written before anything is freed.
func _go(to: String) -> void:
	if not Places.has(to) or to == state.place:
		if to == "A15":
			_save_checkpoint()
			level_requested.emit(15)
		return
	state.from = state.place
	state.place = to
	var known: bool = to in state.visited
	speech.stop()
	if is_instance_valid(architecture.weather):
		exterior_time = float(architecture.weather.snapshot().weather_time)
	for old: Node in [mission, architecture]:
		remove_child(old)
		old.free()
	architecture = _new_architecture()
	architecture.weather_start = exterior_time
	add_child(architecture)
	mission = _new_mission()
	add_child(mission)
	ui.architecture = architecture
	mission.checkpoint_reached.connect(_save_checkpoint)
	mission.notice.connect(_notice)
	mission.completed.connect(_report)
	player.lamp.visible = false if Places.get_place(to).has("view") else player.lamp.visible
	mission.start(player)
	_apply_comfort()
	_title()
	_listen()
	_save_checkpoint()
	if known: _action("play")
	else: _brief()

func _save_checkpoint() -> void:
	write_failed = record.save_checkpoint(checkpoint_path, mission.snapshot()) != OK
	if write_failed:
		_notice("Pointage indisponible sur cet appareil.")
	else:
		checkpoint = mission.snapshot()

func _brief() -> void:
	_menu_mode("brief")
	var place := Places.get_place(state.place)
	ui.panel(place.title, "%s     /     %s" % [banner, place.group.to_upper()], 560)
	for line: String in place.intro:
		ui.paragraph(line)
	if not checkpoint.is_empty() and checkpoint.visited.is_empty() == false and not _resume:
		ui.paragraph(_checkpoint_text(), Interface.MINT)
	elif checkpoint.is_empty():
		_controls()
	_resume = true
	ui.button("Avancer", "enter", true)
	_ways_out()

func _controls() -> void:
	ui.paragraph("ZQSD ou WASD pour marcher, Maj pour courir, C ou Ctrl pour se baisser. E pour agir, parfois en maintenant. M pour le plan, F pour la lampe, R pour la radio.")
	ui.paragraph("Manette : A pour agir, B pour se baisser, stick gauche pour courir, Y pour le plan, X pour la lampe, croix haut pour la radio.", Interface.MINT)

func _checkpoint_text() -> String:
	if write_failed:
		return "Écriture du pointage impossible. La partie continue pour cette session."
	return "Pointage : %d lieux parcourus, %d preuves, %d personnes confiées à un relais." % [state.visited.size(), Places.proofs(state.facts), Places.people(state.facts).size()]

func can_climb_back() -> bool:
	return "S01" not in state.visited

func _ways_out() -> void:
	if embedded:
		if can_climb_back(): ui.button("Remonter au refuge du 15", "level_15")
		ui.button(leave_text, "return")
	else:
		ui.button("Quitter le chapitre", "return")

func _pause() -> void:
	_menu_mode("pause")
	ui.panel("Intervention suspendue", Places.get_place(state.place).title.to_upper(), 640)
	ui.paragraph(mission.objective())
	ui.paragraph(_checkpoint_text(), Interface.MINT)
	ui.button("Reprendre", "play", true)
	ui.button("Consulter le plan", "map")
	ui.button("Carnet des preuves", "notes")
	ui.button("Réglages du son et du regard", "settings")
	_ways_out()

func _settings() -> void:
	super()
	ui.content.get_child(-1).free()
	ui.slider_setting("Difficulté : 0 accompagné, 1 référence, 2 pression", "difficulty", comfort.difficulty, Preferences.LIMITS.difficulty, 1.0, "")
	ui.button("Retour à la pause", "pause", true)

func _setting(key: String, value: Variant) -> void:
	super(key, value)
	if key == "difficulty":
		mission.profile = int(comfort.difficulty)
		for foe in mission.foes:
			foe.harm = Course.PROFILES[mission.profile][0]
			foe.patience = Course.PROFILES[mission.profile][1]

func _notes() -> void:
	_menu_mode("recording")
	ui.panel("Carnet des preuves", "%d SUR %d" % [Places.proofs(state.facts), Places.proofs_total(start_place)], 640)
	for id: String in Places.places():
		for point: Dictionary in Places.get_place(id).points.values():
			if point.get("proof", false) and Places.fact(id, point.fact) in state.facts:
				ui.paragraph("%s. %s" % [Places.get_place(id).title, point.title])
	var people := Places.people(state.facts)
	ui.paragraph("Personnes confiées : %s." % (", ".join(people) if not people.is_empty() else "aucune pour l’instant"), Interface.MINT)
	ui.button("Refermer", "play", true)

func _plan() -> void:
	map_origin = mode
	_menu_mode("map")
	ui.map_panel(mission.client_position(), map_origin == "pause", 0, preload("res://content/descente/plan.gd"),
		["S  Sorties     P  Personne à conduire     R  Repos     Cercle orange : objectif", "Orange : passage fermé. Vert : passage ouvert. Brun : il faut se baisser."])
	ui.content.get_child(0).text = Places.get_place(state.place).title.to_upper()

func _open_page(mark: String) -> void:
	_page = mark
	var point: Dictionary = Places.get_place(state.place).points[mark]
	_menu_mode("recording" if point.kind == "read" else "choice")
	ui.panel(point.title, Places.get_place(state.place).title.to_upper(), 560)
	for line: String in (point.text if point.text is Array else [point.text]):
		ui.paragraph(line)
	if point.kind == "read":
		if point.get("proof", false):
			ui.paragraph("Pièce versée au carnet des preuves.", Interface.GOLD)
		ui.button("Refermer", "play", true)
		return
	for i in point.options.size():
		var option: Dictionary = point.options[i]
		if option.get("needs", []).all(mission.has_fact):
			ui.button(option.label, "option_%d" % i, i == 0)
		else:
			ui.paragraph("%s. %s" % [option.label, option.get("locked", "Il vous manque de quoi le faire.")], Interface.GOLD)
	ui.button("Ne pas décider maintenant", "play")

func _report() -> void:
	_menu_mode("report")
	var ending: String = Places.ending(state.facts)
	state.ending = ending
	_save_checkpoint()
	ui.panel(Places.ENDINGS[ending], banner + "     /     ÉPILOGUE", 640)
	for line in Places.epilogue(ending, state.facts, campaign_record):
		ui.paragraph(line)
	ui.button(stay_text, "play", true)
	ui.button(leave_text if embedded else "Quitter le chapitre", "return")

func _action(chosen: String) -> void:
	if chosen.begins_with("option_"):
		_action("play")
		mission.choose(_page, chosen.get_slice("_", 1).to_int())
		return
	match chosen:
		"enter":
			if state.place not in state.visited:
				state.visited.append(state.place)
			_save_checkpoint()
			_action("play")
		"notes": _notes()
		"ending": _report()
		_: super(chosen)
	if mode == "play":
		get_tree().call_group("boucles", "set_stream_paused", false)

func _physics_process(delta: float) -> void:
	super(delta)
	if mode != "play":
		return
	if not Places.get_place(state.place).has("view"):
		ambient.volume_db = -40.0
	_blow(delta)
	_shake = move_toward(_shake, 0.0, delta * 1.8)
	player.camera.h_offset = sin(notice_time * 91.0 + _shake * 40.0) * 0.05 * _shake
	player.camera.v_offset = cos(_shake * 53.0) * 0.04 * _shake
	_swing += delta * 3.4
	player.camera.rotation.z = 0.0 if comfort.reduced_motion else sin(_swing) * 0.07 * player.sway
	var snow: Node3D = architecture.get_node_or_null("Neige")
	if snow: snow.position = player.position + Vector3.UP * 5.0

## A gust is heard rising before it throws anyone down.
func _blow(delta: float) -> void:
	var phase: int = mission.gust()
	_gust.volume_db = move_toward(_gust.volume_db, [-60.0, -12.0, -2.0][phase], delta * (30.0 if phase > 0 else 14.0))
	_gust.pitch_scale = move_toward(_gust.pitch_scale, [1.0, 1.15, 1.4][phase], delta * 0.5)
	if _gust.volume_db > -45.0 and not _gust.playing: _gust.play()
	elif _gust.volume_db <= -59.0: _gust.stop()

func _refresh() -> void:
	super()
	if not is_instance_valid(_status):
		return
	var reach: String = Places.get_place(state.place).get("radio", "")
	var radio := "COUPÉE" if not player.radio else ("ALLUMÉE" if reach.is_empty() or mission.has_fact(reach) else "SANS RELAIS")
	_status.text = "ÉTAT %d %%     RADIO %s     %d PREUVES" % [ceili(player.health), radio, Places.proofs(state.facts)]
	_alert.text = mission.danger()

func _input(event: InputEvent) -> void:
	super(event)
	if not is_node_ready() or mode != "play":
		return
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_DPAD_UP):
		player.radio = not player.radio
		_notice("Radio allumée. Le canal est ouvert." if player.radio else "Radio coupée. Plus rien n’émet sur vous.")
