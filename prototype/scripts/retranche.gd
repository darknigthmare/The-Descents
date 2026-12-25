extends CharacterBody3D
## E11, the entrenched storekeeper of A21. A real person guarding a store room,
## not a creature: he warns, announces each blow, tires, and goes back to his
## post. Talking, pushing him back, the side aisle and the rappel all get past.
## Every figure below comes from docs/ENNEMIS_STATISTIQUES.md, sheet E11.
const Passage = preload("res://scripts/passage.gd")
enum State { WATCH, WARN, HOLD, APPROACH, WINDUP, RECOVER, STAGGER, RETURN, SETTLED }

const TALKED := "retranche_21_parole"
const YIELDED := "retranche_21_repousse"
## His daughter's portrait, dropped at the 22: he listens to whoever brings it back.
const PORTRAIT := "portrait_22"
## Once disturbed he shuts the main aisle of his reserve. The side aisle and the
## rappel stay open: the axe or an agreement clears it.
const BARRED := "barricade_21"
const CLEARED := "barricade_21_ouverte"
const DOORWAY := Vector3(-48.5, DECK, 0)
const BUILD := 4.0
const BLOWS := 3
const LINES := {
	"barred": "J’ai bloqué l’allée. Il y a l’autre côté, si vous tenez à passer. Laissez-moi tranquille.",
	"warned": "Reculez ! C’est tout ce qui reste à manger ici. Baissez cette lampe, et ne venez pas plus près.",
	"talked": "Vous êtes vraiment des secours ? Passez. La porte de la galerie est ouverte. Moi, je reste jusqu’à ce qu’on m’appelle.",
	"register": "Le registre… C’est ma signature. Ces caisses n’étaient pas pour nous. Passez, la porte de la galerie est ouverte.",
	"portrait": "C’est Lina. Je l’avais perdue en montant les caisses. Passez. Et prenez à manger, il y en a assez pour vous.",
	"yielded": "Assez… Prenez votre passage. Laissez-moi ce coin."}
const WALK := 0.8
const RUSH := 2.4
const SIGHT := 9.0
const HALF_CONE := deg_to_rad(50.0)
const HEARING := 7.0
const WARNING := 2.0
const WINDUP := 1.4
const REACH := 1.3
const DAMAGE := 10.0
const RECOVERY := 3.5
const STAGGERED := 1.8
const LEASH := 7.0
const STAMINA := 90
const IMPACT := 30
const GRACE := 5.0
## Distances that make the rule readable: stay behind the first, talk inside the second.
const TOO_CLOSE := 4.5
const EARSHOT := 6.5
const TALK := 3.0
const DECK := -18.0
const RESERVE := Rect2(-60, -10, 37, 20)
const POST := Vector3(-45.5, DECK + 0.03, 0)
const ASIDE := [Vector3(-47.7, DECK + 0.03, 0), Vector3(-47.7, DECK + 0.03, 2.5)]

var state := State.WATCH
var clock := 0.0
var stamina := STAMINA
var talk := 0.0
var target: Node3D
var _grace := GRACE
var _unseen := 0.0
var _dazzled := 0.0
var _stuck := 0.0
var _step := 0
var _stride := 0.0
var _outcome := ""
var _world: Node3D
var _figure: Node3D
var _caption: Label3D

func build(world: Node3D) -> void:
	name = "Magasinier"
	_embody(world, POST, "orange", "magasinier")
	target = world._interaction(self, Vector3.ZERO, "retranche", "retranche_21", 21, "Le magasinier", "Il garde la réserve du 21.")
	_face(Vector3.LEFT, 1.0)
	_camp()

	_barricade()

## What he had at hand: a bed base, crates and planks, wedged in the doorway.
func _barricade() -> void:
	passage = Passage.new()
	passage.build(_world, DOORWAY, 2.7, 1.9, BARRED, 21, "Barricade de la réserve")
	var m: Dictionary = _world.materials
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for entry: Array in [[Vector3(0, 0.95, -0.55), Vector3(0.09, 1.9, 1.05), "wood", 0.10], [Vector3(-0.04, 0.42, 0.62), Vector3(0.5, 0.84, 0.95), "orange", 0.0], [Vector3(0.02, 1.16, 0.66), Vector3(0.44, 0.62, 0.8), "wood", 0.08], [Vector3(0.1, 1.66, 0.6), Vector3(0.36, 0.34, 0.9), "cream", -0.06]]:
		_wedge(entry[0], entry[1], m[entry[2]], entry[3], rng)
	for i in 4:
		_wedge(Vector3(-0.3 if i % 2 else 0.3, 0.38 + i * 0.44, 0), Vector3(0.045, 0.17, 2.66), m["wood"], [0.10, -0.13, 0.07, -0.05][i], rng)
	passage.set_closed(false, true)

func _wedge(at: Vector3, size: Vector3, finish: Material, lean: float, rng: RandomNumberGenerator) -> void:
	var node: MeshInstance3D = _world._box(passage, at, size, finish)
	node.rotation.x = lean
	# Open, everything lies stacked flat against the inner wall.
	passage.piece(node, Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)), Vector3(1.0 + rng.randf() * 0.5, 0.12 + 0.09 * passage._pieces.size(), 2.6 + rng.randf() * 0.5)))

## One stroke of the axe. Noise carries: he comes back to look.
func strike() -> bool:
	_blows += 1
	if state == State.WATCH:
		_grace = 0.0
	if _blows < BLOWS:
		return false
	passage.set_closed(false)
	return true

func _embody(world: Node3D, post: Vector3, cloth: String, person: String) -> void:
	_world = world
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.25
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.30
	shape.shape.height = 1.72
	shape.position.y = 0.87
	add_child(shape)
	global_position = post
	_figure = world._human(self, Vector3.ZERO, world.materials[cloth], false, person)
	world._box(_figure.get_node("RightArm"), Vector3(0, -0.60, -0.26), Vector3(0.035, 0.035, 0.78), world.materials["black_metal"])
	_caption = world._label(self, Vector3(0, 2.15, 0), "", 23, Color("e5bd8c"), 0.0048, true)

## A blanket, a lantern and a hand-painted board: someone lives here.
func _camp() -> void:
	var camp := Node3D.new()
	camp.name = "ReserveGardee"
	_world.get_node("Floor21").add_child(camp)
	var m: Dictionary = _world.materials
	_world._box(camp, Vector3(-47.7, DECK + 0.05, -2.9), Vector3(1.0, 0.1, 2.0), m["blue"])
	_world._box(camp, Vector3(-47.7, DECK + 0.14, -3.7), Vector3(0.6, 0.13, 0.36), m["cream"])
	_world._box(camp, Vector3(-47.4, DECK + 0.2, -1.75), Vector3(0.42, 0.4, 0.42), m["wood"])
	_world._cylinder(camp, Vector3(-47.4, DECK + 0.52, -1.75), 0.08, 0.22, m["lit_amber"])
	_world._light(camp, Vector3(-47.4, DECK + 0.95, -1.75), Color("ffbb74"), 0.9, 6.5)
	for side: float in [-1.0, 1.0]:
		var board: MeshInstance3D = _world._box(camp, Vector3(-48.6 + side * 0.24, DECK + 2.72, 0), Vector3(0.04, 0.46, 2.5), m["wood"])
		var text: Label3D = _world._label(camp, board.position + Vector3(side * 0.03, 0, 0), "RÉSERVE GARDÉE\nN’APPROCHEZ PAS", 40, Color("f0dcb4"), 0.0045, false)
		text.rotation.y = side * PI * 0.5

func settle(outcome: String) -> void:
	_outcome = outcome
	state = State.SETTLED
	clock = 0.0
	talk = 0.0
	target.set_meta("used", true)
	passage.set_closed(false)

## Already settled in the checkpoint: he waits beside the way, not on it.
func restore(ledger: Array) -> void:
	_disturbed = BARRED in ledger
	_blows = 0
	passage.set_closed(BARRED in ledger and CLEARED not in ledger, true)
	for id: String in [TALKED, YIELDED]:
		if id in ledger:
			settle(id)
			passage.set_closed(false, true)
			_step = ASIDE.size()
			global_position = ASIDE.back()
			_face(Vector3.FORWARD, 1.0)
	_show_state(0.0)

func hostile() -> bool:
	return state not in [State.WATCH, State.RETURN, State.SETTLED]

func distance_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() if absf(point.y - global_position.y) < 2.5 else INF

func sees(point: Vector3, cone := HALF_CONE, reach := SIGHT) -> bool:
	var distance := distance_to(point)
	if distance > reach or (distance > 0.6 and absf(_heading().angle_to(_flat(point - global_position))) > cone):
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.55, point + Vector3.UP * 0.95, 1)
	query.exclude = [get_rid(), _listener]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

var _listener: RID
var passage: Passage
var _disturbed := false
var _work := 0.0
var _blows := 0

## `calm` means nothing else asks for the player's attention: no work in hand,
## no casualty, no follower. Returns "warned", "hit", or a settled outcome.
func advance(delta: float, person: CharacterBody3D, lamp: bool, talking: bool, calm: bool, knows_register: bool) -> String:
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
	if not calm and state not in [State.WATCH, State.SETTLED]:
		_enter(State.RETURN)
	var visible_now := hostile() and sees(at, PI, SIGHT + 2.0)
	_unseen = 0.0 if visible_now else _unseen + delta
	if hostile() and state != State.STAGGER:
		_face(at - global_position, minf(1.0, delta * 6.0))
	match state:
		State.WATCH, State.RETURN:
			var noise: bool = distance < HEARING and not person.is_low() and Vector2(person.velocity.x, person.velocity.z).length() > 2.2
			if calm and _grace <= 0.0 and (sees(at) or noise):
				_enter(State.WARN)
				event = "warned"
			elif state == State.RETURN and not _disturbed and calm and distance > 3.5:
				# He shuts the doorway first, in full sight of whoever watches.
				var spot := DOORWAY + Vector3(1.0, 0.03, 0)
				move = _toward(spot, WALK, delta)
				if distance_to(spot) < 0.15 or _stuck > 3.0:
					move = Vector3.ZERO
					_face(Vector3.LEFT, minf(1.0, delta * 5.0))
					_work += delta
					if _work >= BUILD and not passage.occupied([person, self]):
						_disturbed = true
						passage.set_closed(true)
						event = BARRED
			elif state == State.RETURN:
				move = _toward(POST, WALK, delta)
				if distance_to(POST) < 0.15 or _stuck > 3.0:
					if _stuck > 3.0 and distance > 12.0:
						global_position = POST
					_enter(State.WATCH)
			else:
				_face(Vector3.LEFT.rotated(Vector3.UP, sin(clock * 0.45) * 0.5), minf(1.0, delta * 2.0))
		State.WARN:
			if clock >= WARNING:
				_enter(State.HOLD)
		State.HOLD:
			_dazzled = _dazzled + delta if lamp and visible_now and distance < EARSHOT and _lit_by(person) else 0.0
			if _unseen > 3.0:
				_enter(State.RETURN)
			elif visible_now and (distance < TOO_CLOSE - (1.7 if talk > 0.0 else 0.0) or _dazzled > 2.5):
				_enter(State.APPROACH)
			elif talking and can_talk(at, lamp):
				talk += delta
				if talk >= (TALK * 0.5 if knows_register else TALK):
					settle(TALKED)
					event = TALKED
			else:
				talk = 0.0
		State.APPROACH:
			if _unseen > 4.0 or not RESERVE.grow(LEASH).has_point(Vector2(at.x, at.z)) or _stuck > 1.2:
				_enter(State.RETURN)
			elif distance <= REACH and visible_now:
				_enter(State.WINDUP)
			elif distance > EARSHOT:
				_enter(State.HOLD)
			else:
				move = _toward(at, RUSH, delta)
		State.WINDUP:
			if clock >= WINDUP:
				if distance <= REACH + 0.35 and visible_now:
					event = "hit"
				_enter(State.RECOVER)
		State.RECOVER:
			if clock >= RECOVERY:
				_enter(State.HOLD)
		State.STAGGER:
			move = -_heading3() * 1.6 * clampf(1.0 - clock * 1.6, 0.0, 1.0)
			if clock >= STAGGERED:
				if stamina <= 0:
					settle(YIELDED)
					event = YIELDED
				else:
					_enter(State.HOLD)
		State.SETTLED:
			if _step < ASIDE.size():
				move = _toward(ASIDE[_step], WALK, delta)
				if distance_to(ASIDE[_step]) < 0.12 or _stuck > 3.0:
					_step += 1
					_stuck = 0.0
			elif distance < 6.0:
				_face(at - global_position, minf(1.0, delta * 3.0))
	_move(move, delta)
	_show_state(distance)
	return event

func _move(move: Vector3, delta: float) -> void:
	velocity = Vector3(move.x, 0.0 if is_on_floor() else velocity.y - 16.0 * delta, move.z)
	var before := global_position
	move_and_slide()
	var walked := _flat(global_position - before).length()
	_stuck = _stuck + delta if move.length() > 0.1 and walked < move.length() * delta * 0.3 else 0.0
	_stride += walked * 5.2
	_world._pose_human_walk(_figure, _stride, clampf(walked / delta / 1.2, 0.0, 1.0))

func can_talk(at: Vector3, lamp: bool) -> bool:
	return state == State.HOLD and not lamp and distance_to(at) <= EARSHOT and sees(at, PI, EARSHOT + 0.5)

func can_push(at: Vector3) -> bool:
	return state in [State.APPROACH, State.WINDUP] and distance_to(at) <= 2.2

## A shove with the flat of the tool. He loses ground and breath, never his life.
func push() -> void:
	stamina -= IMPACT
	_enter(State.STAGGER)

func prompt(at: Vector3, lamp: bool, knows_register: bool) -> String:
	if can_push(at):
		return "E · Repousser avec l’outil, ou reculer"
	match state:
		State.RECOVER, State.STAGGER: return "Il reprend son souffle · Reculez"
		State.APPROACH, State.WINDUP: return "Reculez · Il ne quitte pas sa réserve"
		State.WARN: return "Il vous a vu · Gardez vos distances"
	if lamp:
		return "F · Abaisser la lampe pour lui parler"
	if distance_to(at) > EARSHOT:
		return ""
	return "Maintenir E · %s%s" % ["Montrer le registre des livraisons" if knows_register else "Parler calmement", " · %d %%" % roundi(talk / (TALK * 0.5 if knows_register else TALK) * 100.0) if talk > 0.0 else ""]

func _enter(next: State) -> void:
	state = next
	clock = 0.0
	talk = 0.0
	_stuck = 0.0
	_dazzled = 0.0
	_work = 0.0
	if next == State.RETURN or next == State.WATCH:
		_unseen = 0.0

func _lit_by(person: CharacterBody3D) -> bool:
	var aim: Vector3 = -person.camera.global_basis.z
	return aim.angle_to(global_position + Vector3.UP * 1.3 - person.camera.global_position) < deg_to_rad(22.0)

func _toward(point: Vector3, speed: float, delta: float) -> Vector3:
	var offset := point - global_position
	offset.y = 0.0
	if state != State.APPROACH and offset.length() > 0.05:
		_face(offset, minf(1.0, delta * 5.0))
	return offset.normalized() * minf(speed, offset.length() / delta)

static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func _heading3() -> Vector3:
	return -_figure.global_basis.z

func _heading() -> Vector2:
	return _flat(_heading3())

func _face(direction: Vector3, weight: float) -> void:
	if _flat(direction).length() > 0.05:
		_figure.rotation.y = lerp_angle(_figure.rotation.y, atan2(-direction.x, -direction.z), weight)

func _show_state(_distance: float) -> void:
	var right: Node3D = _figure.get_node("RightArm")
	var left: Node3D = _figure.get_node("LeftArm")
	var body: Node3D = _figure.get_node("Body")
	body.rotation.x = 0.0
	match state:
		State.WARN, State.HOLD:
			left.rotation.x = 1.45
			right.rotation.x = 0.35
		State.APPROACH:
			right.rotation.x = 0.9
		State.WINDUP:
			# The bar goes up for the whole announced time.
			right.rotation.x = lerpf(0.9, 2.75, smoothstep(0.0, 0.7, clock / WINDUP))
		State.RECOVER:
			right.rotation.x = lerpf(0.55, 0.1, clampf(clock * 2.0, 0.0, 1.0))
			body.rotation.x = -0.16
		State.STAGGER:
			body.rotation.x = 0.2
			left.rotation.x = 0.8
	_caption.text = {
		State.WARN: "« RECULEZ. C’EST MA RÉSERVE. »", State.HOLD: "« PAS UN PAS DE PLUS. »",
		State.APPROACH: "« JE VOUS AVAIS PRÉVENU ! »", State.WINDUP: "IL LÈVE LA BARRE", State.RECOVER: "IL REPREND SON SOUFFLE",
		State.STAGGER: "« ARRÊTEZ… »", State.RETURN: "IL BARRICADE L’ALLÉE" if _work > 0.0 and not _disturbed else "",
		State.SETTLED: "« Passez. Je garde seulement ce qui reste. »" if _outcome == TALKED else "« Passez. Laissez-moi. »"}.get(state, "")
