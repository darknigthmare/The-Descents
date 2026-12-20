extends SceneTree
## Entrées reçues par le viewport Godot, y compris la navigation native du focus.

const CHAPTER = preload("res://content/a16/chapitre.tscn")
const CHECKPOINT = preload("res://content/a16/pointage.gd")

var chapter: Node
var assertions := 0
var failures := 0
var test_path := ""
var watchdog := Timer.new()

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
	print(("OK  " if ok else "ÉCHEC  ") + message)

func _settle() -> void:
	await process_frame
	await process_frame
	await physics_frame

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)
		await process_frame
	await _settle()

func _button(code: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = pressed
		root.push_input(event)
		await process_frame
	await _settle()

func _finish() -> void:
	watchdog.stop()
	watchdog.queue_free()
	if not test_path.is_empty() and FileAccess.file_exists(test_path):
		var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
		if err != OK:
			failures += 1
			push_error("Impossible de supprimer le pointage temporaire du test.")
	print("%s A16 controls: %d checks, %d échec(s)." % ["FAIL" if failures else "PASS", assertions, failures])
	quit(1 if failures else 0)

func _run() -> void:
	root.add_child(watchdog)
	watchdog.one_shot = true
	watchdog.start(30.0)
	watchdog.timeout.connect(func():
		failures += 1
		push_error("Délai dépassé pendant la traversée des menus.")
		_finish())
	chapter = CHAPTER.instantiate()
	# Le chapitre conserve son interface autonome. Seul son pointage reçoit une
	# identité de test aléatoire. La suite n’écrit aucun réglage de préférence.
	chapter.campaign_key = "qa-controls-%d-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec(), ResourceUID.create_id()]
	var candidate := CHECKPOINT.path_for(chapter.campaign_key)
	if FileAccess.file_exists(candidate) or candidate == CHECKPOINT.STANDALONE_PATH:
		_check(false, "Impossible de réserver un pointage de test unique.")
		chapter.free()
		_finish()
		return
	test_path = candidate
	root.add_child(chapter)
	await _settle()
	_check(chapter.mode == "brief", "Le briefing s’ouvre.")
	var focus := root.gui_get_focus_owner()
	_check(focus is Button and focus.text == "Entrer dans la salle", "Le focus initial atteint le bouton d’entrée.")
	await _key(KEY_ENTER)
	_check(chapter.mode == "play", "Entrée lance la visite depuis le briefing.")
	await _key(KEY_M)
	_check(chapter.mode == "map", "M ouvre le plan depuis l’exploration.")
	await _key(KEY_M)
	_check(chapter.mode == "play", "M referme le plan et rend le contrôle.")
	await _key(KEY_ESCAPE)
	_check(chapter.mode == "pause", "Échap ouvre la pause.")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(chapter.mode == "map", "Le plan s’ouvre depuis le menu au clavier.")
	await _key(KEY_ESCAPE)
	_check(chapter.mode == "pause", "Le plan ouvert depuis la pause y revient.")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(chapter.mode == "settings", "Les réglages sont accessibles avec les flèches et Entrée.")
	await _key(KEY_ESCAPE)
	_check(chapter.mode == "pause", "Échap quitte les réglages.")
	await _key(KEY_ENTER)
	_check(chapter.mode == "play", "Le bouton sélectionné reprend l’exploration.")
	await _button(JOY_BUTTON_Y)
	_check(chapter.mode == "map" and chapter.ui.pad_active, "Y ouvre le plan et active les indications de manette.")
	await _button(JOY_BUTTON_B)
	_check(chapter.mode == "play", "B rend le contrôle au joueur.")
	chapter.queue_free()
	await _settle()
	# The fixed simulation clock can run faster than the audio mixer thread.
	# Wait for two real mixer buffers after releasing the scene before quitting.
	var mix_ms := int(ceil(1000.0 * (AudioServer.get_output_latency()+AudioServer.get_time_to_next_mix())))
	OS.delay_msec(maxi(65,2*mix_ms))
	await _settle()
	_finish()
