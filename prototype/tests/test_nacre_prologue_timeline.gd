extends SceneTree

const Prologue = preload("res://scripts/nacre_prologue_director.gd")
const Overlay = preload("res://scripts/cinematic_overlay.gd")
var checks := 0
var errors: Array[String] = []

func _check(holds: bool, detail: String) -> void:
	checks += 1
	if not holds:
		errors.append(detail)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var shot_names := ["briefing", "alert", "approach_wave", "impact", "gear", "boarding", "cabin", "pullback"]
	var marks := [0.0, 9.0, 17.0, 22.0, 29.0, 37.0, 44.0, 56.0]
	for i in shot_names.size():
		var now := float(marks[i])
		var start := Prologue.sample(now)
		_check(start.shot == shot_names[i] and start.shot_index == i and start.local == 0.0,
			"Le début du plan %s est décalé." % shot_names[i])
		if i > 0:
			_check(Prologue.sample(now - 0.0001).shot == shot_names[i - 1], "Un plan se termine trop tôt.")
	for t: float in [-INF, -10.0, 0.0, 17.5, 22.0, 28.0, 40.0, 62.9, 68.0, 900.0, INF, NAN]:
		var data := Prologue.sample(t)
		for k: String in ["progress", "local", "wave", "alpha"]:
			_check(is_finite(data[k]) and data[k] >= 0.0 and data[k] <= 1.0,
				"Le champ %s sort de la plage pour le temps %s." % [k, t])
	var front := Prologue.sample(22.0).wave as float
	_check(Prologue.sample(17.0).wave == 0.0 and front > 0.0 and front < 1.0 and Prologue.sample(29.0).wave == 1.0,
		"Le mouvement de la vague doit franchir la coupe d’impact.")
	_check(Prologue.sample(67.0).message == "" and Prologue.sample(68.0).progress == 1.0,
		"Le plan large final doit céder la place à la rotation d’Hélix.")
	var last_end := 0.0
	for line: Dictionary in Prologue.LINES:
		var at := float(line.at)
		var until := float(line.end)
		var label := Prologue.sample(at)
		_check(last_end <= at and until <= Prologue.DURATION, "Des transmissions se recouvrent.")
		_check(label.speaker == line.speaker and label.message == line.text, "La transmission est décalée.")
		_check(Prologue.sample(until).message != line.text, "Une transmission se maintient après sa fin.")
		_check(float(str(line.text).length()) / (until - at) <= 18.0, "La réplique défile trop vite à la lecture.")
		last_end = until

	var track := load("res://assets/audio/nacre_prologue_fr.ogg") as AudioStreamOggVorbis
	_check(track != null and not track.loop and absf(track.get_length() - Prologue.DURATION) < 0.12,
		"La bande française doit durer aussi longtemps que la séquence.")
	for sequence: Array in [["nacre_ouverture", 15.0], ["nacre_arrivee_fr", 28.0]]:
		var music := load("res://assets/audio/%s.ogg" % sequence[0]) as AudioStreamOggVorbis
		_check(music != null and not music.loop and absf(music.get_length() - sequence[1]) < 0.12, "La bande %s ne suit pas sa séquence." % sequence[0])
	# Chaque plan s’ouvre sur une coupe, et aucun angle n’est trop bref pour être lu.
	for shot: Dictionary in Prologue.SHOTS:
		_check(Prologue.ANGLES.any(func(cut: Dictionary) -> bool: return cut.at == shot.at) or shot.id == "cabin", "Le plan %s commence au milieu d’un angle." % shot.id)
	for i in Prologue.ANGLES.size():
		var cut_end := float(Prologue.ANGLES[i + 1].at) if i + 1 < Prologue.ANGLES.size() else Prologue.DURATION
		_check(cut_end - float(Prologue.ANGLES[i].at) >= 1.8 and Overlay.LOOKS.has(Prologue.ANGLES[i].look), "Angle trop bref ou étalonnage inconnu : %s." % Prologue.ANGLES[i].id)
	var layer := Overlay.new()
	root.add_child(layer)
	layer.set_frame(Prologue.sample(10.0), "prologue")
	layer.sample_soundtrack(10.0, false)
	_check(layer.radio_text.text.begins_with("Alerte tsunami") and layer.radio_text.global_position.y >= layer.bands[1].global_position.y,
		"Les sous-titres de l’alerte doivent rester lisibles lorsque le son est coupé.")
	layer.set_frame(Prologue.sample(66.0), "prologue")
	_check(layer.radio_text.text.is_empty(), "La légende reste sur le plan large silencieux.")
	layer.set_frame(Prologue.sample(10.0), "prologue")
	layer.set_frame({"card": "arrival", "title": "ÎLE DE NACRE"}, "arrival")
	_check(layer.radio_text.text.is_empty(), "Une réplique fuit vers la dépose.")
	layer.queue_free()
	await process_frame
	for detail in errors:
		push_error(detail)
	print(("PASS" if errors.is_empty() else "FAIL") + " prologue timeline: %d checks." % checks)
	quit(0 if errors.is_empty() else 1)
