extends Node3D
signal return_requested
signal level_requested(floor_number: int)
signal comfort_changed(key: String, value: Variant)
const Pointage = preload("res://content/a16/pointage.gd")
const Voix = preload("res://scripts/voix.gd")
const Preferences = preload("res://scripts/preferences_store.gd")
const MARKER_NAMES := {
	"repli": "point de repli sud", "ancrage_nord": "ancrage nord",
	"ancrage_sud": "ancrage sud", "camera": "caméra 04", "client": "auprès de Rémi",
	"vestiaires_nord": "vestiaires nord", "vestiaires_centre": "passage entre les vestiaires",
	"vestiaires_sud": "vestiaires sud"
}
var campaign_key := ""
## What the campaign knows: read only, filled by the bridge.
var campaign_record: Dictionary = {}
var transferred := false
var record: GDScript = Pointage
var comfort: Dictionary = {}
var checkpoint_path := ""
var checkpoint: Dictionary = {}
var write_failed := false
var map_origin := "play"
var right_step := false
var exterior_time := 96.0
var embedded := false
const Architecture = preload("res://content/a16/architecture.gd")
const Intervention = preload("res://content/a16/intervention.gd")
const Explorer = preload("res://content/a16/explorateur.gd")
const CoastalScope = preload("res://scripts/coastal_scope.gd")
var coastal_scope: Control
const Interface = preload("res://content/a16/interface.gd")
var architecture: Node3D
var _damaged := true
var player: CharacterBody3D
var mission: Node3D
var ui: CanvasLayer
var mode := "brief"
var notice_time := 0.0
var sound_enabled := true
var ambient := AudioStreamPlayer.new()
var step_sound := AudioStreamPlayer.new()
var cue := AudioStreamPlayer.new()
var speech := AudioStreamPlayer.new()
var step_distance := 0.0

func set_tsunami_damage(enabled: bool) -> void:
	_damaged = enabled
	if is_instance_valid(architecture):
		architecture.set_tsunami_damage(enabled)
	if is_instance_valid(mission):
		mission.visible = enabled

func _ready() -> void:
	checkpoint_path = record.path_for(campaign_key)
	checkpoint = record.load_checkpoint(checkpoint_path)
	if not embedded:
		comfort = Preferences.load_settings()
	comfort = Preferences.normalize(comfort)
	architecture = _new_architecture()
	architecture.set_tsunami_damage(_damaged)
	architecture.weather_start = exterior_time
	add_child(architecture)
	player = _new_player()
	add_child(player)
	mission = _new_mission()
	mission.visible = _damaged
	add_child(mission)
	ui = Interface.new()
	add_child(ui)
	coastal_scope = CoastalScope.new()
	ui.hud.add_child(coastal_scope)
	ui.explorer = player
	ui.architecture = architecture
	ui.action.connect(_action)
	ui.setting_changed.connect(_setting)
	_apply_comfort()
	mission.checkpoint_reached.connect(_save_checkpoint)
	mission.notice.connect(_notice)
	mission.completed.connect(_report)
	mission.recording_requested.connect(_recording)
	mission.start(player)
	_audio(ambient,preload("res://content/a16/sound/mer.wav"),-19.0)
	_audio(step_sound,preload("res://content/a16/sound/pas.wav"),-17.0)
	_audio(cue,preload("res://content/a16/sound/radio.wav"),-19.0)
	_audio(speech, null, -3.0)
	_brief()

func _new_player() -> CharacterBody3D:
	return Explorer.new()

func _new_architecture() -> Node3D:
	return Architecture.new()

func _new_mission() -> Node3D:
	var intervention := Intervention.new()
	intervention.transferred = transferred
	return intervention

func _audio(node:AudioStreamPlayer, stream:AudioStream, db:float) -> void:
	node.stream=stream; node.volume_db=db; add_child(node)

func _brief() -> void:
	_menu_mode("brief")
	ui.panel("Sports et loisirs","OPÉRATION ORPHÉE     /     AUBE • A16")
	ui.paragraph("À l’autre bout du terrain, la monitrice veille sur un client. Le point de repli est au sud, à l’abri de la façade.")
	ui.paragraph("Le plafond a coupé la salle en deux. Dégage la cloison entre les vestiaires pour l’accompagner. Seul, tu peux franchir la brèche de la coursive par le câble. Près des vestiaires nord, une caméra a gardé un enregistrement.",Interface.MINT)
	if checkpoint.is_empty():
		_controls()
		ui.button("Entrer dans la salle","start",true)
	else:
		ui.paragraph(_checkpoint_text(),Interface.MINT)
		ui.button("Reprendre au dernier pointage","resume_save",true)
		ui.button("Recommencer le palier","confirm_new")
		if embedded and checkpoint.phase == "received": ui.button("Descendre au refuge médical du 15","level_15")
	if embedded: ui.button("Retour au bilan du 17","return")

func _checkpoint_text() -> String:
	if write_failed:
		return "Écriture du pointage impossible. La partie continue pour cette session."
	if checkpoint.is_empty():
		return "Le premier pointage se fait à l’entrée sur le palier."
	var names := {"search": "Reconnaissance", "escort": "Escorte de Rémi", "received": "Rémi au repli"}
	var info := "Dernier pointage • %s • %s." % [names[checkpoint.phase], MARKER_NAMES[checkpoint.marker]]
	if checkpoint.film_read:
		info += " Caméra 04 consultée."
	return info

func _save_checkpoint() -> void:
	var latest: Dictionary = mission.snapshot()
	write_failed = record.save_checkpoint(checkpoint_path,latest) != OK
	if write_failed:
		_notice("Pointage indisponible sur cet appareil.")
	else:
		checkpoint = latest

func _confirm_new() -> void:
	_menu_mode("confirm_new")
	ui.panel("Recommencer le palier ?", "OPÉRATION ORPHÉE     /     POINTAGE",360)
	ui.paragraph("Repartir au repli sud remet l’escorte de Rémi et la consultation de la caméra à zéro pour ce palier.")
	ui.button("Garder le pointage","brief",true)
	ui.button("Recommencer le palier","start")

func _apply_comfort() -> void:
	player.apply_comfort(comfort)
	if is_instance_valid(architecture.weather):
		architecture.weather.set_volumetric_clouds(bool(comfort.volumetric_clouds))
	sound_enabled = bool(comfort.audio)
	if not sound_enabled:
		ambient.stop()
		cue.stop()
		speech.stop()
		step_sound.stop()
	if not embedded:
		var volume: float = comfort.master_volume
		AudioServer.set_bus_volume_db(0,linear_to_db(volume) if volume > 0.0 else -80.0)
		AudioServer.set_bus_mute(0,not sound_enabled)

func _setting(key: String, value: Variant) -> void:
	if not Preferences.valid_value(key,value):
		return
	comfort[key] = value
	_apply_comfort()
	if embedded:
		comfort_changed.emit(key,value)
	elif Preferences.save_settings(comfort) != OK:
		ui.paragraph("Réglage appliqué pour cette visite. L’écriture sur disque a échoué.",Interface.GOLD)

func _settings() -> void:
	_menu_mode("settings")
	ui.panel("Réglages", "TOUR AUBE     /     CONFORT",580)
	ui.toggle_setting("Sons du jeu","audio",comfort.audio)
	ui.slider_setting("Volume","master_volume",comfort.master_volume,Preferences.LIMITS.master_volume,0.05,"")
	ui.slider_setting("Sensibilité du regard","mouse_sensitivity",comfort.mouse_sensitivity,Preferences.LIMITS.mouse_sensitivity,0.05," ×")
	ui.slider_setting("Champ de vision","field_of_view",comfort.field_of_view,Preferences.LIMITS.field_of_view,1.0,"°")
	ui.toggle_setting("Inverser le regard vertical","invert_y",comfort.invert_y)
	ui.button("Retour à la pause","pause",true)

func _controls() -> void:
	ui.paragraph("ZQSD ou WASD pour marcher. Souris ou flèches pour regarder. E pour agir, M pour le plan, F pour la lampe. Sur la coursive, B sort les jumelles.")
	ui.paragraph("Manette : sticks pour marcher et regarder, A pour agir, Y pour le plan, X pour la lampe et Menu pour la pause.",Interface.MINT)

func _menu_mode(value:String) -> void:
	coastal_scope.close_scope()
	mode = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.velocity = Vector3.ZERO
	ambient.stream_paused = true
	step_sound.stop()

func _pause() -> void:
	_menu_mode("pause")
	ui.panel("Intervention suspendue","TOUR AUBE     /     PALIER 16",582)
	ui.paragraph(mission.objective())
	ui.paragraph(_checkpoint_text(),Interface.MINT)
	ui.button("Reprendre","play",true)
	ui.button("Consulter le plan","map")
	ui.button("Réglages du son et du regard","settings")
	ui.button("Retour au bilan du 17" if embedded else "Quitter le chapitre","return")

func _plan() -> void:
	map_origin = mode
	_menu_mode("map")
	ui.map_panel(mission.client_position(),map_origin == "pause")

func _recording() -> void:
	_menu_mode("recording")
	ui.panel("Poste de vidéosurveillance","ARCHIVES LOCALES     /     A16 • CAMÉRA 04")
	ui.content.add_child(preload("res://content/a16/enregistrement.gd").new())
	ui.paragraph("04 h 12. Dans la tour Hespérie, une silhouette traverse une fenêtre éclairée. Son identité reste inconnue.")
	ui.button("Quitter la consultation","play",true)

func _report() -> void:
	_menu_mode("report")
	ui.panel("Bilan du palier","OPÉRATION ORPHÉE     /     COMPTE RENDU",420)
	ui.paragraph(mission.report())
	if embedded: ui.button("Descendre au refuge médical du 15","level_15",true)
	ui.button("Retour au bilan du 17" if embedded else "Terminer le chapitre","return",not embedded)
	ui.button("Revenir sur le palier","play")

func _action(chosen:String) -> void:
	match chosen:
		"play":
			mode="play"; ui.playing()
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			if sound_enabled:
				ambient.stream_paused=false
				if not ambient.playing: ambient.play()
			_refresh()
		"map": _plan()
		"start":
			if "transferred" in mission: mission.transferred = false
			mission.restore_checkpoint(record.initial())
			_save_checkpoint()
			_action("play")
		"resume_save":
			if mission.restore_checkpoint(checkpoint):
				_action("play")
		"level_14", "level_15", "level_16": level_requested.emit(chosen.get_slice("_", 1).to_int())
		"confirm_new": _confirm_new()
		"brief": _brief()
		"settings": _settings()
		"pause": _pause()
		"close_map":
			if map_origin == "pause": _pause()
			else: _action("play")
		"return":
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			if embedded: return_requested.emit()
			else: get_tree().quit()

func _notice(message:String) -> void:
	ui.message_label.text = message
	notice_time = clampf(message.length() * 0.069,4.0,17.0)
	var line := Voix.of(message)
	if line and sound_enabled:
		speech.stream = line
		speech.play()
		Voix.give_face(speech, message)
		notice_time = maxf(notice_time, line.get_length() + 1.5)
	elif sound_enabled: cue.play()

func _physics_process(delta:float) -> void:
	if mode!="play": return
	architecture.advance_weather(delta,bool(comfort.reduced_motion))
	if coastal_scope.visible:
		if _on_promenade() and is_instance_valid(architecture.weather):
			coastal_scope.update_scope(str(architecture.weather.snapshot().weather_label))
		else:
			coastal_scope.close_scope()
	var before := player.position
	if not mission.is_traversing(): player.walk(delta)
	mission.tick(delta)
	if mode!="play": return
	if player.position.y < architecture.lowest: player.position=architecture.arrival; player.velocity=Vector3.ZERO
	# Le ressac prend de la présence à l'approche de la façade ouverte.
	var exposure := smoothstep(-4.0,18.0,player.position.x)
	var wind := float(architecture.weather.wind_level()) if is_instance_valid(architecture.weather) else 0.5
	ambient.volume_db = lerpf(-27.0,-16.0 + 4.0 * wind,exposure)
	if player.is_on_floor() and not mission.is_traversing():
		step_distance += Vector2(before.x-player.position.x,before.z-player.position.z).length()
		if step_distance>1.75:
			step_distance=0.0
			if sound_enabled:
				right_step = not right_step
				var tiled: bool = architecture.is_tiled(player.position)
				step_sound.pitch_scale = (1.24 if tiled else 0.91) + (0.035 if right_step else -0.035)
				step_sound.play()
	notice_time=maxf(0,notice_time-delta)
	if notice_time <= 0: ui.message_label.text=""
	_refresh()

func _on_promenade() -> bool:
	return player.position.x >= 9.1 and absf(player.position.z) >= 3.0 and not mission.is_traversing()

func _refresh() -> void:
	ui.objective_label.text = mission.objective()
	var current:String = mission.prompt()
	ui.prompt_label.text = (("A     " if ui.pad_active else "E     ") + current) if not current.is_empty() else ""
	ui.prompt_label.visible = not current.is_empty()
	if current.is_empty() and _on_promenade() and not coastal_scope.visible:
		ui.prompt_label.text = "Stick droit   Jumelles" if ui.pad_active else "B   Jumelles"
		ui.prompt_label.show()

func _input(event: InputEvent) -> void:
	if not is_node_ready(): return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.25):
		if not ui.pad_active: ui.show_controls(true)
	elif event is InputEventKey or (event is InputEventMouseMotion and event.relative.length() > 1.0):
		if ui.pad_active: ui.show_controls(false)
	if mode=="play" and event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		player.look(event.relative); get_viewport().set_input_as_handled(); return
	var key:Key=KEY_NONE
	var pad := -1
	if event is InputEventKey and event.pressed and not event.echo: key=event.keycode
	elif event is InputEventJoypadButton and event.pressed: pad=event.button_index
	else: return
	if mode=="play":
		if coastal_scope.visible and (key in [KEY_ESCAPE,KEY_B] or pad in [JOY_BUTTON_B,JOY_BUTTON_RIGHT_STICK]):
			coastal_scope.close_scope()
		elif key==KEY_ESCAPE or pad==JOY_BUTTON_START: _pause()
		elif key==KEY_B or pad==JOY_BUTTON_RIGHT_STICK:
			if _on_promenade():
				coastal_scope.open_scope(player.camera,architecture.exterior,player)
		elif coastal_scope.visible: return
		elif key==KEY_M or pad==JOY_BUTTON_Y: _plan()
		elif key==KEY_E or pad==JOY_BUTTON_A: mission.interact()
		elif key==KEY_F or pad==JOY_BUTTON_X: player.lamp.visible=not player.lamp.visible
		else: return
	elif mode=="settings" and (key==KEY_ESCAPE or pad==JOY_BUTTON_B):
		_pause()
	elif mode=="confirm_new" and (key==KEY_ESCAPE or pad==JOY_BUTTON_B):
		_brief()
	elif (mode=="pause" or mode=="map" or mode=="recording" or mode=="choice") and (key==KEY_ESCAPE or pad==JOY_BUTTON_B or pad==JOY_BUTTON_START or (mode=="map" and (key==KEY_M or pad==JOY_BUTTON_Y))):
		_action("close_map" if mode=="map" else "play")
	else: return
	get_viewport().set_input_as_handled()

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and mode=="play": _pause()
