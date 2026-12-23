extends "res://scripts/retranche.gd"
## E12, the flusher of A18: a former security man who waits round a corner for
## someone alone. He uses corners and furniture, never walls or teleporting.
## Light the corner before passing, keep your distance, shove him, or outlast
## his four seconds of running. Figures: docs/ENNEMIS_STATISTIQUES.md, sheet E12.
## The parent's states are read here as: WATCH in cover, WARN stepping out,
## APPROACH running, HOLD searching, RETURN going back to cover.
const EXPOSED := "debusqueur_18_expose"
const BEATEN := "debusqueur_18_repousse"
const SAID := {
	"warned": "Je vous entends respirer.",
	"found": "Baissez ça. Vous allez les attirer.",
	"exposed": "Vous éclairez les angles… Eux ne font jamais ça. Passez. J’ai fermé derrière moi trop de fois.",
	"beaten": "Arrêtez. Je croyais que vous étiez l’un d’eux. Passez."}
const STALK := 1.1
const SPRINT := 3.1
const BREATH := 4.0
const VIEW := 11.0
const VIEW_CONE := deg_to_rad(45.0)
const NOISE := 10.0
const STEP_OUT := 1.2
const RAISE := 0.8
const REACHES := 1.4
const HARM := 14.0
const PUFFED := 4.0
const SEARCH := 8.0
const TERRITORY := 16.0
const LEVEL := -36.0 + 0.03
## Covers on both sides of the passage at z 15, each with its mouth on the way.
const COVERS := [Vector3(-35.7, LEVEL, 18.6), Vector3(-36.2, LEVEL, 12.6), Vector3(-33.6, LEVEL, 20.0)]
const MOUTHS := [Vector3(-35.7, LEVEL, 15.0), Vector3(-36.2, LEVEL, 15.0), Vector3(-33.6, LEVEL, 15.0)]
## The fire door of the passage. It parts his two hunting grounds: shut, he sees
## nothing through it and needs six seconds to force it. He tires of it first
## if whoever closed it does not wait behind.
const DOOR := "porte_18"
const FIRE_DOOR := Vector3(-35, -36.0, 15.0)
const FORCE := 6.0
const HEART := Vector3(-35, LEVEL, 15.0)

var _cover := 0
var _path: Array[Vector3] = []
var _last_seen := Vector3.INF
var _lit := 0.0
var _found := 0
var _rounds := 0
var _force := 0.0

func build(world: Node3D) -> void:
	name = "Debusqueur"
	_embody(world, COVERS[0], "blue", "debusqueur")
	target = world._interaction(self, Vector3.ZERO, "debusqueur", "debusqueur_18", 18, "L’homme de la sécurité", "Il attend derrière un angle.")
	stamina = 80
	_face(MOUTHS[0] - COVERS[0], 1.0)
	passage = Passage.new()
	passage.build(world, FIRE_DOOR, 2.8, 2.5, DOOR, 18, "Porte coupe-feu")
	var m: Dictionary = world.materials
	var leaf := Node3D.new()
	passage.add_child(leaf)
	world._box(leaf, Vector3(0, 1.25, 0), Vector3(0.10, 2.5, 2.8), m["orange"])
	for y: float in [0.5, 1.25, 2.0]:
		world._box(leaf, Vector3(0, y, 0), Vector3(0.14, 0.07, 2.8), m["black_metal"])
	for side: float in [-1.0, 1.0]:
		world._box(leaf, Vector3(side * 0.10, 1.05, -1.05), Vector3(0.05, 0.34, 0.06), m["black_metal"])
		var text: Label3D = world._label(leaf, Vector3(side * 0.075, 1.62, 0), "PORTE COUPE-FEU\nNE PAS BLOQUER", 40, Color("fff0d8"), 0.0042, false)
		text.rotation.y = side * PI * 0.5
	world._box(passage, Vector3(0.0, 2.58, 1.4), Vector3(0.09, 0.08, 5.6), m["black_metal"])
	# It slides along the wall on its rail.
	passage.piece(leaf, Transform3D(Basis.IDENTITY, Vector3(0.24, 0, 2.72)))
	passage.set_closed(false, true)

func restore(ledger: Array) -> void:
	passage.set_closed(false, true)
	for id: String in [EXPOSED, BEATEN]:
		if id in ledger:
			settle(id)
			_path.clear()
			global_position = COVERS[2]
			_face(Vector3.BACK, 1.0)
	_show_state(0.0)

func hostile() -> bool:
	return state in [State.WARN, State.APPROACH, State.WINDUP, State.RECOVER, State.STAGGER, State.HOLD]

## Same contract as the storekeeper's, less the talk: he has nothing to say.
func advance(delta: float, person: CharacterBody3D, lamp: bool, _talking: bool, calm: bool, _knows: bool) -> String:
	if delta <= 0.0:
		return ""
	_listener = person.get_rid()
	delta = minf(delta, 0.05)
	var at := person.global_position
	var distance := distance_to(at)
	var event := ""
	var move := Vector3.ZERO
	clock += delta
	_grace = maxf(0.0, _grace - delta) if distance < 60.0 else GRACE
	if not calm and hostile():
		_withdraw()
	var seen := distance < VIEW + 2.0 and sees(at, PI, VIEW + 2.0)
	if seen:
		_last_seen = at
	_unseen = 0.0 if seen else _unseen + delta
	# A beam on the corner tells him he has been found, wherever he hides.
	_lit = _lit + delta if lamp and seen and distance < VIEW and _lit_by(person) else 0.0
	if state in [State.WARN, State.APPROACH, State.WINDUP] and seen:
		_face(at - global_position, minf(1.0, delta * 7.0))
	if state in [State.APPROACH, State.WARN] and _last_seen.is_finite() and passage.parts(global_position, _last_seen):
		_enter(State.HOLD)
	if state != State.HOLD:
		_force = 0.0
	match state:
		State.WATCH:
			var steps: bool = distance < NOISE and not person.is_low() and Vector2(person.velocity.x, person.velocity.z).length() > 2.2
			_face(MOUTHS[_cover] - global_position, minf(1.0, delta * 3.0))
			if calm and _lit > 0.9:
				_found += 1
				if _found >= COVERS.size():
					settle(EXPOSED)
					_go_to(2)
					event = EXPOSED
				else:
					_go_to((_cover + 1) % COVERS.size())
					_enter(State.RETURN)
					event = "found"
			elif calm and _grace <= 0.0 and distance < NOISE and (sees(at, VIEW_CONE, VIEW) or steps and distance < 5.0):
				_enter(State.WARN)
				event = "warned"
		State.WARN:
			# He is heard and seen leaving cover before he can run.
			move = _toward(MOUTHS[_cover], STALK, delta)
			if clock >= STEP_OUT:
				_enter(State.APPROACH)
		State.APPROACH:
			if distance <= REACHES and seen:
				_enter(State.WINDUP)
			elif clock > BREATH:
				_enter(State.RECOVER)
			elif not _inside(global_position) or _unseen > 1.2 or _stuck > 0.8:
				_enter(State.HOLD)
			else:
				move = _toward(at if seen else _last_seen, SPRINT, delta)
		State.WINDUP:
			if clock >= RAISE:
				if distance <= REACHES + 0.35 and seen:
					event = "hit"
				_enter(State.RECOVER)
		State.RECOVER:
			if clock >= PUFFED:
				_enter(State.HOLD)
		State.HOLD:
			var shut: bool = _last_seen.is_finite() and passage.parts(global_position, _last_seen)
			var handle := FIRE_DOOR + Vector3(signf(global_position.x - FIRE_DOOR.x) * 0.75, 0.03, 0)
			if shut and distance < TERRITORY and clock < SEARCH:
				# He knows where you went: at the door, then against it.
				if distance_to(handle) > 0.3 and _stuck < 0.6:
					move = _toward(handle, STALK, delta)
				else:
					clock -= delta
					_force += delta
					_face(FIRE_DOOR - global_position, minf(1.0, delta * 6.0))
					if int(_force / 1.5) > int((_force - delta) / 1.5):
						event = "ram"
					if _force >= FORCE:
						passage.set_closed(false)
						_force = 0.0
						event = "forced"
			elif clock >= SEARCH:
				_rounds += 1
				_withdraw()
				# One fresh start after giving up, not an endless game.
				if _rounds > 1:
					settle(EXPOSED)
					_go_to(2)
					event = EXPOSED
			elif seen and clock > 1.0 and distance < VIEW and _inside(at) and _rounds == 0:
				_enter(State.WARN)
				event = "warned"
			elif _last_seen.is_finite() and distance_to(_last_seen) > 0.5 and _inside(_last_seen) and _stuck < 0.6:
				move = _toward(_last_seen, STALK, delta)
			else:
				_figure.rotation.y += sin(clock * 1.6) * delta * 1.4
		State.STAGGER:
			move = -_heading3() * 1.9 * clampf(1.0 - clock * 1.6, 0.0, 1.0)
			if clock >= STAGGERED:
				if stamina <= 0:
					settle(BEATEN)
					_go_to(2)
					event = BEATEN
				else:
					_enter(State.HOLD)
		State.RETURN, State.SETTLED:
			if not _path.is_empty() and passage.parts(global_position, _path[0]) and absf(global_position.x - FIRE_DOOR.x) < 1.0 and distance > 3.0:
				# Going home he simply opens it.
				passage.set_closed(false)
			if not _path.is_empty():
				move = _toward(_path[0], STALK, delta)
				if distance_to(_path[0]) < 0.14:
					_path.remove_at(0)
				elif _stuck > 1.5:
					# Behind furniture after a run: back through the passage first.
					if _path[0] == HEART:
						_path.remove_at(0)
					else:
						_path.push_front(HEART)
					_stuck = 0.0
			elif state == State.RETURN:
				_enter(State.WATCH)
	_move(move, delta)
	_show_state(distance)
	return event

static func _inside(at: Vector3) -> bool:
	return Vector2(at.x - HEART.x, at.z - HEART.z).length() <= TERRITORY

func _withdraw() -> void:
	_go_to(_cover)
	_enter(State.RETURN)

## Through the mouth of the present cover, then into the chosen one.
func _go_to(cover: int) -> void:
	_path.assign([MOUTHS[_cover], MOUTHS[cover], COVERS[cover]])
	_cover = cover

func can_push(at: Vector3) -> bool:
	return state in [State.APPROACH, State.WINDUP] and distance_to(at) <= 2.2

func prompt(at: Vector3, _lamp: bool, _knows: bool) -> String:
	if can_push(at):
		return "E · Repousser avec l’outil, ou reculer"
	match state:
		State.WARN: return "Il sort de son angle · Prenez de la distance"
		State.APPROACH, State.WINDUP: return "Il court peu de temps · Reculez"
		State.RECOVER, State.STAGGER: return "Il est à bout de souffle · Passez"
		State.HOLD: return "Il force la porte · Éloignez-vous" if _force > 0.0 else "Il vous cherche · Restez hors de sa vue"
	return ""

func _show_state(_distance: float) -> void:
	var right: Node3D = _figure.get_node("RightArm")
	var body: Node3D = _figure.get_node("Body")
	body.rotation.x = 0.0
	match state:
		State.WATCH:
			right.rotation.x = 0.5
			body.rotation.x = -0.10
		State.WARN, State.APPROACH: right.rotation.x = 1.0
		State.WINDUP: right.rotation.x = lerpf(1.0, 2.6, smoothstep(0.0, 0.7, clock / RAISE))
		State.RECOVER: body.rotation.x = -0.22
		State.STAGGER: body.rotation.x = 0.2
		State.HOLD:
			if _force > 0.0:
				body.rotation.x = -0.25 * pow(maxf(0.0, sin(_force * TAU / 1.5)), 3.0)
				right.rotation.x = 1.5
	_caption.text = {
		State.WARN: "IL SORT DE SON ANGLE", State.APPROACH: "« RESTEZ LÀ ! »", State.WINDUP: "IL LÈVE LA BARRE",
		State.RECOVER: "IL EST À BOUT DE SOUFFLE", State.HOLD: "IL FORCE LA PORTE" if _force > 0.0 else "« JE SAIS QUE VOUS ÊTES LÀ. »", State.STAGGER: "« … »",
		State.SETTLED: "« C’est bon. Passez. Vous n’êtes pas eux. »"}.get(state, "")
