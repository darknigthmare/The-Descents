extends RefCounted
class_name DescentCinematicDirector

## A sampled timeline. No Tween owns mission state or saves a transient camera.
const BOOT_DURATION: float = 15.0
const ARRIVAL_DURATION: float = 28.0
const ALPHA_MARK := Vector3(-6,43.35,-6)
const SEAT := Vector3(0.44,1.22,-1.18)
const DOORWAY := Vector3(0.70,1.22,0.38)
const STEP := Vector3(3.1,0.42,0.42)
const FACADE := Vector3(-5,32,30)
const STUDIO: String = "Darknigthmare Kingdoms Games Productions"
const ARRIVAL_CUES: Array = [
	{"at": 0.6, "speaker": "HÉLIX 2  /  APPROCHE NACRE", "message": "Nacre en vue. Le phare émerge au nord-ouest. La marina est inondée. Les deux tours sont toujours debout.", "duration": 6.4},
	{"at": 7.2, "speaker": "VARGA  /  OPÉRATION ORPHÉE", "message": "Alpha sur Aube, Bravo sur Hespérie. On vérifie chaque signal. Aucun étage n’est déclaré sûr.", "duration": 6.4},
	{"at": 14.2, "speaker": "BRAVO  /  ÉQUIPE HESPÉRIE", "message": "Bravo posé. Nous voyons votre équipe de l’autre côté. On reste en contact.", "duration": 6.0},
	{"at": 21.0, "speaker": "VARGA  /  POSTE D’AUBE", "message": "Alex, le repère bleu à l’ouest engage le rappel vers le 30. Ana Rios vous attend au restaurant.", "duration": 7.0}
]

var mode: String = ""
var elapsed: float = 0.0
var active: bool = false
var cue_cursor: int = 0

func start(sequence: String) -> void:
	mode = sequence if sequence in ["boot", "arrival"] else ""
	elapsed = 0.0
	cue_cursor = 0
	active = not mode.is_empty()

func duration() -> float:
	return BOOT_DURATION if mode == "boot" else ARRIVAL_DURATION if mode == "arrival" else 0.0

func advance(delta: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if not active:
		return events
	elapsed = minf(duration(), elapsed + maxf(0.0, delta))
	if mode == "arrival":
		while cue_cursor < ARRIVAL_CUES.size() and float(ARRIVAL_CUES[cue_cursor]["at"]) <= elapsed:
			events.append(ARRIVAL_CUES[cue_cursor].duplicate(true))
			cue_cursor += 1
	active = elapsed < duration()
	return events

func finish() -> void:
	elapsed = duration()
	active = false
	cue_cursor = ARRIVAL_CUES.size()

static func _card_alpha(time: float, begin: float, end: float) -> float:
	return clampf(minf((time - begin) / 0.65, (end - time) / 0.65), 0.0, 1.0)

func presentation() -> Dictionary:
	if mode == "boot":
		return _boot_card()
	var shot: int = mini(3, int(elapsed / 7.0))
	var titles: Array[String] = ["ÎLE DE NACRE", "LES TOURS ORPHÉE", "DEUX ÉQUIPES", "VOTRE LIGNE TIENT"]
	var subtitles: Array[String] = ["04:17  /  Première rotation de secours", "Aube  /  Hespérie", "Alpha sur Aube  /  Bravo sur Hespérie", "Aube  /  Poste de commandement"]
	# Titles leave early so the picture and the radio finish the shot alone.
	return {"card": "arrival", "eyebrow": "", "title": titles[shot], "subtitle": subtitles[shot],
		"alpha": _card_alpha(elapsed, shot * 7.0 + 0.2, shot * 7.0 + 4.2), "progress": elapsed / ARRIVAL_DURATION, "shot": shot,
		"look": "dawn", "sway": 0.8 * (1.0 - smoothstep(23.0, 27.0, elapsed)), "seconds": elapsed}

## Studio on black, credits over the bright island, then the towers and the title.
func _boot_card() -> Dictionary:
	var row: Array = ["title", "", "THE TOWER\nDESCENT", "Chaque vie compte. Chaque étage vous éloigne du ciel.", 8.0, BOOT_DURATION]
	if elapsed < 3.6:
		row = ["studio", "DARKNIGTHMARE", "KINGDOMS GAMES", "PRODUCTIONS", 0.0, 3.6]
	elif elapsed < 5.6:
		row = ["presents", "", "présente", "", 3.6, 5.6]
	elif elapsed < 8.0:
		row = ["author", "UN JEU DE", "DARKNIGTHMARE", "", 5.6, 8.0]
	var black := 1.0 - smoothstep(3.5, 4.9, elapsed)
	var ending := smoothstep(BOOT_DURATION - 0.8, BOOT_DURATION, elapsed)
	return {"card": row[0], "eyebrow": row[1], "title": row[2], "subtitle": row[3], "alpha": _card_alpha(elapsed, row[4], row[5]),
		"settle": (elapsed - float(row[4])) / (float(row[5]) - float(row[4])), "progress": elapsed / BOOT_DURATION,
		"shade": maxf(black, 0.08), "fade": ending, "look": "sun", "sway": 0.4, "seconds": elapsed}

func camera_sample(reduced_motion: bool = false, landing: Vector3 = Vector3(7,43.85,7), facing: Vector3 = Vector3(-0.6816,0,-0.7317), gameplay_fov: float = 76.0) -> Dictionary:
	if mode == "boot":
		if reduced_motion:
			return {"position": Vector3(-600,-240,810), "target": Vector3(-290,-262,-215), "fov": 52.0}
		if elapsed < 8.0:
			var skim := elapsed / 8.0
			return {"position": Vector3(-900,-488,1010).lerp(Vector3(-600,-482,760), skim), "target": Vector3(-270,-338,-225), "fov": 46.0}
		var rise := smoothstep(-0.35, 1.0, (elapsed - 8.0) / 7.0)
		return {"position": Vector3(-520,-440,720).lerp(Vector3(-600,-240,810), rise), "target": Vector3(-290,-285,-215).lerp(Vector3(-290,-262,-215), rise), "fov": 52.0}
	return _alex_view(landing, facing, gameplay_fov, reduced_motion)

## Alex rides in the right front seat, leaves through the starboard door and walks to
## the command post. Reduced motion keeps two fixed places for the same period.
func _alex_view(landing: Vector3, facing: Vector3, gameplay_fov: float, reduced_motion: bool) -> Dictionary:
	var lens: float = clampf(gameplay_fov, 65.0, 100.0) if is_finite(gameplay_fov) else 76.0
	if reduced_motion:
		if elapsed < 14.0:
			return {"position": Vector3(10,58,84), "target": Vector3(-6,30,30), "fov": 62.0}
		return {"position": landing, "target": landing + facing * 10.0, "fov": lens}
	var pose: Dictionary = staging_sample(elapsed)["aircraft"][0]
	var cabin := Transform3D(Basis.from_euler(pose["rotation"]), ALPHA_MARK + (pose["offset"] as Vector3))
	var eye: Vector3 = cabin * SEAT.lerp(DOORWAY, smoothstep(14.2, 15.8, elapsed))
	eye = eye.lerp(cabin * STEP, smoothstep(15.7, 17.2, elapsed)).lerp(landing, smoothstep(16.6, 25.6, elapsed))
	# South face, then the pad, then Bravo across the gap, then the post.
	var gaze := (FACADE - eye).normalized()
	gaze = gaze.slerp(Vector3(0.12, -0.20, -1.0).normalized(), smoothstep(7.8, 11.0, elapsed))
	gaze = gaze.slerp(Vector3(1.0, -0.04, 0.10).normalized(), smoothstep(13.6, 16.4, elapsed))
	gaze = gaze.slerp(facing, smoothstep(20.4, 26.0, elapsed)).normalized()
	return {"position": eye, "target": eye + gaze * 10.0, "fov": lerpf(66.0, lens, smoothstep(21.0, 27.0, elapsed))}

static func staging_sample(time: float) -> Dictionary:
	# Absolute poses make pausing, large frames and skipping converge on one state.
	# Flights remain above the roof until the final vertical descent; Bravo lands first.
	var t: float = clampf(time, 0.0, ARRIVAL_DURATION)
	var aircraft: Array[Dictionary] = []
	for index in range(2):
		var touchdown: float = 13.4 if index == 0 else 10.8
		var approach_end: float = 11.0 if index == 0 else 6.5
		var start: Vector3 = Vector3(-34,28,110) if index == 0 else Vector3(65,36,130)
		var hover: Vector3 = Vector3(0,5.6,8.0)
		var cruise: float = smoothstep(0.0, approach_end, t)
		var descent: float = smoothstep(approach_end, touchdown, t)
		var offset: Vector3 = start.lerp(hover, cruise) if t < approach_end else hover.lerp(Vector3.ZERO, descent)
		if index == 0:
			# Alpha slows along the south face so that its signals can be read,
			# then crosses the parapet and settles on the pad.
			offset = start.lerp(Vector3(-2,9,74), smoothstep(0.0, 7.4, t))
			var inbound: float = smoothstep(7.4, 12.4, t)
			offset = Vector3(offset.x * (1.0 - inbound), offset.y * (1.0 - smoothstep(7.4, touchdown, t)), offset.z * (1.0 - inbound))
		var banking: float = sin(cruise * PI) * (1.0 - descent)
		var rotation: Vector3 = Vector3(-0.075 * (1.0 - descent), 0.12 * banking * (-1.0 if index == 0 else 1.0), 0.06 * banking)
		var door_open: float = smoothstep(touchdown + 0.4, touchdown + 2.6, t)
		var door_close: float = smoothstep(24.0, 26.0, t)
		var wash: float = smoothstep(approach_end - 1.0, touchdown, t) * (1.0 - smoothstep(23.0, 28.0, t))
		aircraft.append({"offset":offset, "rotation":rotation, "door":door_open * (1.0 - door_close), "wash":wash})
	return {"aircraft":aircraft, "crew":smoothstep(16.0,23.0,t), "time":t}

static func menu_context(data: Dictionary) -> Dictionary:
	if data.is_empty():
		return {"id":"approach", "floor":31, "title":"LA VEILLE", "detail":"Nacre, avant le passage du typhon.", "incident":"intact", "rescued":0, "elapsed":0.0}
	var floor_number: int = int(data.get("floor",31))
	var after: bool = str(data.get("incident_state","intact")) == "aftermath"
	var complete: bool = bool(data.get("completed",false))
	var names: Dictionary = {31:"POSTE DU TOIT",30:"RESTAURANT PANORAMIQUE",29:"SUITES DE NACRE",28:"ARCHIVES D’AUBE",27:"JARDIN DES ENFANTS",26:"SPA DE NACRE",25:"REFUGE TECHNIQUE",24:"CENTRE DE CONGRÈS",23:"HISTOIRE DE NACRE"}
	var continuation: Dictionary = data.get("continuation", {})
	var commerce: Dictionary = data.get("commerce", {})
	var residential: Dictionary = data.get("residential", {})
	if residential.get("phase", "dormant") != "dormant":
		var received: int = 0
		for state: Variant in residential.get("people", {}).values():
			if state == "received": received += 1
		return {"id": "residential_debrief" if complete else "residential", "floor": floor_number,
			"title": "LA DESTINATION DU SIGNAL" if complete else {19: "RÉSIDENCES HAUTES", 18: "DUPLEX ET SERVICES", 17: "TÉLÉCOMMUNICATIONS", 20: "REFUGE DES ÉQUIPES"}.get(floor_number, names.get(floor_number, "POINT SÛR")),
			"detail": "Onze personnes à l’abri. Le relais local est vérifié." if complete else "Retrouver les proches. Vérifier le signal avant d’émettre.",
			"incident": "aftermath", "rescued": 8 + received, "elapsed": float(data.get("elapsed", 0.0))}
	if commerce.get("phase", "dormant") != "dormant":
		var received: int = 0
		for state: Variant in commerce.get("people", {}).values():
			if state == "received": received += 1
		return {"id": "commerce_debrief" if complete else "commerce", "floor": floor_number,
			"title": "LE REFUGE DES ÉQUIPES" if complete else {22: "GALERIE DES ALIZÉS", 21: "CUISINES DE SERVICE", 20: "REFUGE DES ÉQUIPES"}.get(floor_number, names.get(floor_number, "POINT SÛR")),
			"detail": "Huit personnes à l’abri. Les anomalies précédaient la catastrophe." if complete else "Une nouvelle poche de secours, trois personnes à accompagner.",
			"incident": "aftermath", "rescued": 5 + received, "elapsed": float(data.get("elapsed", 0.0))}
	if continuation.get("phase", "dormant") != "dormant":
		return {"id": "recon_debrief" if complete else "recon", "floor": floor_number,
			"title": "RECONNAISSANCE TERMINÉE" if complete else names.get(floor_number, "POINT SÛR"),
			"detail": "Deux personnes reçues au refuge. Les volumes enfouis restent à explorer." if complete else "Le secours du congrès et les traces de l’ancien Nacre.",
			"incident": "aftermath", "rescued": 3 + (2 if continuation.get("escort_state") == "received" else 0), "elapsed": float(data.get("elapsed", 0.0))}
	return {"id":"refuge" if complete else "roof" if floor_number == 31 else "floor", "floor":floor_number, "title": "INTERVENTION TERMINÉE" if complete else names.get(floor_number,"POINT SÛR"), "detail":"Le relais tient. La suite vous attend." if complete else "Signal dégradé. Les secours continuent." if after else "Alpha et Bravo sont en liaison.", "incident":"aftermath" if after else "intact", "rescued":data.get("rescued",[]).size(), "elapsed":float(data.get("elapsed",0.0))}

static func menu_camera(context: Dictionary, time: float, reduced_motion: bool) -> Dictionary:
	var position: Vector3 = Vector3(75,65,804)
	var target: Vector3 = Vector3(-115,-222,-12)
	var fov: float = 46.0
	var floor_number: int = int(context.get("floor",31))
	match str(context.get("id","approach")):
		"roof":
			position = Vector3(21,52,21)
			target = Vector3(1,43.5,-5)
			fov = 59.0
		"floor", "refuge", "recon", "recon_debrief", "commerce", "commerce_debrief", "residential", "residential_debrief":
			var y: float = float(floor_number - 24) * 6.0
			position = Vector3(10.2,y+2.3,8.9)
			target = Vector3(-5.0,y+1.8,-4.5)
			fov = 68.0
			if floor_number == 17:
				position = Vector3(4.6, y + 1.9, -4.0)
				target = Vector3(8.2, y + 1.5, -8.0)
				fov = 65.0
			if floor_number == 20:
				position = Vector3(10.4, y + 2.1, 1.4)
				target = Vector3(5.8, y + 1.1, 7.4)
				fov = 66.0
			if floor_number == 29 and context.get("incident") == "aftermath":
				position = Vector3(7.4,y+2.0,3.1)
				target = Vector3(42,31,-6)
				fov = 64.0
	if not reduced_motion:
		position += Vector3(sin(time * 0.075) * 0.75, sin(time * 0.045) * 0.18, cos(time * 0.075) * 0.35)
	return {"position":position, "target":target, "fov":fov}
