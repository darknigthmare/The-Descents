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
	{"at": 0.65, "end": 5.4, "speaker": "VEILLE MARITIME", "text": "Le typhon est sur Nacre. Les rafales ont arraché l’antenne du port."},
	{"at": 5.4, "end": 9.0, "speaker": "VARGA", "text": "Gardez les équipages à la base."},
	{"at": 9.65, "end": 16.6, "speaker": "VEILLE MARITIME", "text": "Alerte tsunami. La bouée du large confirme une vague en direction de Nacre."},
	{"at": 17.65, "end": 21.9, "speaker": "VIGIE DU PORT", "text": "Ici la vigie. Une ligne blanche, plein sud."},
	{"at": 22.45, "end": 25.4, "speaker": "VIGIE DU PORT", "text": "Elle passe la digue ! Le quai…"},
	{"at": 29.55, "end": 36.6, "speaker": "VARGA", "text": "Alpha, harnais et trousses de secours. Bravo, prenez le second appareil."},
	{"at": 37.8, "end": 43.5, "speaker": "HÉLIX 2", "text": "Alex, à bord ! Accrochez votre longe au rail, près de la porte."},
	{"at": 44.8, "end": 49.7, "speaker": "HÉLIX 2  /  INTERCOM", "text": "On a décollé. Je garde la côte sur ma gauche."},
	{"at": 49.7, "end": 55.96, "speaker": "VARGA  /  INTERCOM", "text": "Une fois sur les toits, on sera seuls. Les pilotes devront repartir."},
	{"at": 57.1, "end": 62.9, "speaker": "HÉLIX 2  /  RADIO", "text": "Base, ici Hélix deux. On prend la passe sud. Prochain appel à la verticale."}
]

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
	return {
		"shot": shot.id, "shot_index": shot_index, "seconds": seconds,
		"local": age / (end - start), "progress": seconds / DURATION,
		"wave": clampf((seconds - WAVE_START) / (WAVE_END - WAVE_START), 0.0, 1.0),
		"storm": 1.0, "card": "prologue", "alpha": alpha,
		"eyebrow": "", "title": shot.get("location", ""), "subtitle": shot.get("detail", ""),
		"speaker": speaker, "message": message
	}
