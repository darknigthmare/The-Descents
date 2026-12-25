extends RefCounted

## The new mission's prelude is sampled at absolute time. Scrubbing or a long
## frame therefore selects one subtitle, one camera shot and one coastal state.
const DURATION := 68.0
const WAVE_START := 17.0
const LANDFALL := 22.0
const WAVE_END := 29.0

# Location titles appear briefly only when the story changes location.
const SHOTS := [
	{"at": 0.0, "id": "briefing", "location": "BASE DE SECOURS", "detail": "Salle de veille"},
	{"at": 9.0, "id": "alert"},
	{"at": WAVE_START, "id": "approach_wave", "location": "ÎLE DE NACRE", "detail": "La rade sud"},
	{"at": LANDFALL, "id": "impact"},
	{"at": WAVE_END, "id": "gear", "location": "BASE DE SECOURS", "detail": "Hangar des équipages"},
	{"at": 37.0, "id": "boarding"},
	{"at": 44.0, "id": "cabin"},
	{"at": 56.0, "id": "pullback"}
]
# End times give the action room to breathe and leave the picture clear
# between transmissions. The mastered French track uses the same cue times.
const LINES := [
	{"at": 0.9, "end": 5.4, "speaker": "VEILLE MARITIME", "text": "Le typhon est sur Nacre. Les rafales ont arraché l’antenne du port."},
	{"at": 6.1, "end": 9.0, "speaker": "VARGA", "text": "Gardez les équipages à la base."},
	{"at": 9.65, "end": 16.6, "speaker": "VEILLE MARITIME", "text": "Alerte tsunami. La bouée du large confirme une vague en direction de Nacre."},
	{"at": 17.65, "end": 21.9, "speaker": "VIGIE DU PORT", "text": "Ici la vigie. Une ligne blanche, plein sud."},
	{"at": 22.45, "end": 25.4, "speaker": "VIGIE DU PORT", "text": "Elle passe la digue ! Le quai…"},
	{"at": 30.0, "end": 36.6, "speaker": "VARGA", "text": "Alpha, harnais et trousses de secours. Bravo, prenez le second appareil."},
	{"at": 37.8, "end": 43.5, "speaker": "HÉLIX 2", "text": "Alex, à bord ! Accrochez votre longe au rail, près de la porte."},
	{"at": 44.8, "end": 49.7, "speaker": "HÉLIX 2  /  INTERCOM", "text": "On a décollé. Je garde la côte sur ma gauche."},
	{"at": 49.7, "end": 55.96, "speaker": "VARGA  /  INTERCOM", "text": "Une fois sur les toits, on sera seuls. Les pilotes devront repartir."},
	{"at": 57.1, "end": 62.9, "speaker": "HÉLIX 2  /  RADIO", "text": "Base, ici Hélix deux. On prend la passe sud. Prochain appel à la verticale."}
]

# Cuts inside a shot. The absolute time chooses the angle, its look and how the camera is held.
const ANGLES := [
	{"at": 0.0, "id": "base_night", "look": "night", "sway": 0.5},
	{"at": 3.4, "id": "watch_desk", "look": "watch", "sway": 0.45},
	{"at": 5.9, "id": "varga", "look": "watch", "sway": 0.45},
	{"at": 9.0, "id": "radar", "look": "alarm", "sway": 0.6},
	{"at": 11.7, "id": "varga_alert", "look": "alarm", "sway": 0.8},
	{"at": 14.4, "id": "buoy", "look": "spray", "sway": 1.0},
	{"at": WAVE_START, "id": "low_harbour", "look": "storm", "sway": 0.6},
	{"at": 19.6, "id": "wall", "look": "storm", "sway": 0.7},
	{"at": LANDFALL, "id": "quay", "look": "spray", "sway": 2.4},
	{"at": 24.0, "id": "landfall", "look": "storm", "sway": 1.6},
	{"at": 26.5, "id": "from_above", "look": "storm", "sway": 0.4},
	{"at": WAVE_END, "id": "kit", "look": "watch", "sway": 0.8},
	{"at": 31.5, "id": "locker", "look": "watch", "sway": 0.8},
	{"at": 34.0, "id": "walk_out", "look": "dawn", "sway": 1.4},
	{"at": 37.0, "id": "rotor", "look": "dawn", "sway": 1.1},
	{"at": 39.6, "id": "board", "look": "dawn", "sway": 0.9},
	{"at": 45.4, "id": "over_sea", "look": "dawn", "sway": 0.8},
	{"at": 49.7, "id": "board", "look": "dawn", "sway": 0.9},
	{"at": 56.0, "id": "departure", "look": "dawn", "sway": 0.7}
]
# Black between places: middle and half-width in seconds.
const DIPS := [Vector2(0.0, 1.3), Vector2(WAVE_START, 0.30), Vector2(WAVE_END, 0.55)]

static func angle_at(seconds: float) -> Dictionary:
	var index := 0
	while index + 1 < ANGLES.size() and float(ANGLES[index + 1].at) <= seconds:
		index += 1
	var angle: Dictionary = ANGLES[index].duplicate()
	var end := float(ANGLES[index + 1].at) if index + 1 < ANGLES.size() else DURATION
	angle.local = clampf((seconds - float(angle.at)) / (end - float(angle.at)), 0.0, 1.0)
	return angle

static func sample(time: float) -> Dictionary:
	var seconds := 0.0 if is_nan(time) else clampf(time, 0.0, DURATION)
	var shot_index := 0
	for i in range(1, SHOTS.size()):
		if seconds < float(SHOTS[i].at):
			break
		shot_index = i
	var shot: Dictionary = SHOTS[shot_index]
	var start := float(shot.at)
	var end := float(SHOTS[shot_index + 1].at) if shot_index + 1 < SHOTS.size() else DURATION
	var age := seconds - start
	var alpha := 0.0
	if shot.has("location"):
		alpha = smoothstep(0.0, 0.45, age) * (1.0 - smoothstep(2.75, 3.5, age))

	var speaker := ""
	var message := ""
	for line: Dictionary in LINES:
		if seconds < float(line.at):
			break
		if seconds < float(line.end):
			speaker = line.speaker
			message = line.text
			break
	var angle := angle_at(seconds)
	var black := 0.0
	for dip: Vector2 in DIPS:
		black = maxf(black, 1.0 - smoothstep(0.0, dip.y, absf(seconds - dip.x)))
	# The wave reaches the lens on the quay: the picture is lost until the next cut.
	if angle.id == "quay":
		black = maxf(black, smoothstep(22.95, 23.2, seconds))
	return {
		"angle": angle.id, "angle_local": angle.local, "look": angle.look, "sway": angle.sway, "fade": black,
		"shot": shot.id, "shot_index": shot_index, "seconds": seconds,
		"local": age / (end - start), "progress": seconds / DURATION,
		"wave": clampf((seconds - WAVE_START) / (WAVE_END - WAVE_START), 0.0, 1.0),
		"storm": 1.0, "card": "prologue", "alpha": alpha,
		"eyebrow": "", "title": shot.get("location", ""), "subtitle": shot.get("detail", ""),
		"speaker": speaker, "message": message
	}
