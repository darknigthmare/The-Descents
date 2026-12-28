extends AnimatableBody3D
## The threats of the campaign. One shared rhythm: notice, warn, close in,
## announce, strike, tire, give up. Every archetype has its own way out.
## Values come from docs/ENNEMIS_STATISTIQUES.md; only the comments differ.
enum State { ROUND, WARN, HUNT, WINDUP, RECOVER, SEARCH, RETURN, STUNNED, DONE }
const Geometry = preload("res://scripts/presentation_geometry.gd")
const SHAPES := "res://content/descente/formes/"
## walk, rush, sight, cone (degrees), warn, windup, reach, damage, recover, leash, search, body radius
const SHEET := {
	"E01": {"look": "human", "walk": 1.3},
	"E03": {"look": "human", "body": "noye", "cloth": "8a8f88", "walk": 0.35, "rush": 1.25, "sight": 12.0, "cone": 100.0, "windup": 1.4, "reach": 1.5, "damage": 15.0, "recover": 4.0, "leash": 12.0, "search": 5.0, "tall": 1.85},
	"E04": {"look": "human", "body": "porteur", "cloth": "4a4238", "walk": 1.1, "rush": 2.5, "sight": 10.0, "cone": 90.0, "windup": 2.2, "reach": 1.8, "damage": 24.0, "recover": 6.0, "leash": 8.0, "search": 4.0, "wide": true, "tall": 2.3},
	"E05": {"look": "human", "body": "sillage", "cloth": "23282c", "walk": 0.8, "rush": 1.8, "sight": 11.0, "cone": 70.0, "notice": 1.0, "windup": 1.2, "reach": 1.4, "damage": 18.0, "recover": 4.5, "leash": 16.0, "search": 6.0, "push": true, "tall": 2.0},
	"E06": {"look": "e06", "walk": 1.0, "rush": 2.8, "sight": 0.0, "cone": 0.0, "warn": 1.2, "windup": 1.0, "reach": 1.3, "damage": 10.0, "recover": 3.0, "leash": 8.0, "search": 4.0, "push": true, "tall": 0.6},
	"E07": {"look": "human", "walk": 0.5, "rush": 1.7, "sight": 5.0, "cone": 120.0, "windup": 1.5, "reach": 1.2, "damage": 8.0, "recover": 5.0, "leash": 6.0, "search": 3.0},
	"E08": {"look": "human", "walk": 0.85, "rush": 2.0, "sight": 10.0, "cone": 100.0, "windup": 2.0, "reach": 1.6, "damage": 20.0, "recover": 5.0, "leash": 14.0, "search": 9.0, "dwell": 6.0},
	"E13": {"look": "human", "walk": 0.9, "rush": 2.2, "sight": 10.0, "cone": 110.0, "warn": 2.5, "windup": 1.8, "reach": 1.6, "damage": 18.0, "recover": 5.0, "leash": 14.0, "search": 10.0, "dwell": 4.0, "push": true},
	"E14": {"look": "human", "body": "penitent", "cloth": "2a1d19", "walk": 1.0, "rush": 2.7, "sight": 12.0, "cone": 130.0, "windup": 2.0, "reach": 2.1, "damage": 20.0, "recover": 5.5, "leash": 8.0, "search": 4.0, "tall": 2.4},
	"E15": {"look": "e15", "walk": 0.0, "sight": 12.0, "cone": 60.0, "windup": 2.6, "reach": 8.0, "damage": 16.0, "recover": 7.0, "leash": 99.0, "tall": 2.6},
	"E16": {"look": "e16", "walk": 0.7, "rush": 2.0, "sight": 9.0, "cone": 200.0, "windup": 2.8, "reach": 2.4, "damage": 26.0, "recover": 8.0, "leash": 7.0, "search": 4.0, "wide": true, "tall": 3.6}}
const NAMES := {"E01": "LA RÉMANENCE", "E03": "LE NOYÉ SEC", "E04": "LE PORTEUR", "E05": "UN VEILLEUR", "E06": "UN CREUSEUR", "E07": "UNE PERSONNE DÉLIÉE", "E08": "LE CONTREMAÎTRE", "E13": "LE FIDÈLE DU PROTOCOLE", "E14": "LE PÉNITENT", "E15": "LE SOUFFLEUR", "E16": "LE GARDIEN"}
const ANNOUNCE := {"E03": "Des pas secs, tout près. Reculez.", "E04": "Il se ramasse. Écartez-vous de son élan.", "E05": "Il vous a trouvé. Un pas en arrière.", "E06": "Il va bondir. Reculez.",
	"E07": "Agitation. Laissez de l’espace.", "E08": "« Hors séquence ! » Il lève sa clé.", "E13": "Il arme son geste.", "E14": "Les chaînes se tendent.", "E15": "La cavité s’ouvre. À couvert.", "E16": "Un appui se soulève."}
var kind := ""
var data: Dictionary
var sheet: Dictionary
var state := State.ROUND
var clock := 0.0
var home := Vector3.ZERO
var stops: Array[Vector3] = []
var stop := 0
var grace := 5.0
## Times the round came back to its first stop, for those only to be watched.
var rounds := 0
var carte: RefCounted
var harm := 1.0
var patience := 1.0
var figure: Node3D
var _glow: MeshInstance3D
## Seconds a watched routine has been out of sight.
var unseen := 0.0
var _way := PackedVector3Array()
var _aim := Vector3.INF
var _replan := 0.0
var _doubt := 0.0
var _lit := 0.0
var _stun := 0.0
var _stride := 0.0
var _last := Vector3.ZERO
var _calm := 0.0
var _pushed := 0
var _turned_to := 0.0
var _player_rid: RID

func setup(threat: Dictionary, map: RefCounted, workshop: Node3D) -> void:
	kind = threat.id
	data = threat
	sheet = SHEET[kind]
	carte = map
	name = kind
	collision_layer = 2
	collision_mask = 0
	sync_to_physics = false
	for mark: String in threat.path:
		stops.append(map.anchors[mark])
	home = stops[0]
	position = home
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = {"E04": 0.5, "E15": 1.1, "E16": 0.9, "E06": 0.25}.get(kind, 0.32)
	shape.shape.height = maxf(sheet.get("tall", 1.75), shape.shape.radius * 2.0)
	shape.position.y = shape.shape.height * 0.5
	shape.disabled = kind == "E01"
	add_child(shape)
	if sheet.look == "human":
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color(threat.get("cloth", sheet.get("cloth", "5a625c")))
		figure = Geometry.human(workshop, self, Vector3.ZERO, cloth, false, sheet.get("body", threat.get("person", "")))
		_light(figure.find_child("Glow", true, false), threat)
		if kind == "E08":
			var wrench: Node3D = load(SHAPES + "cle.glb").instantiate()
			var steel: StandardMaterial3D = load("res://content/descente/architecture.gd")._skin((wrench.get_child(0) as MeshInstance3D).mesh)
			steel.metallic = 0.45
			steel.roughness = 0.45
			wrench.get_child(0).material_override = steel
			# In the hand itself: a chest that turns takes the hand further than the arm's pivot.
			var bones: Skeleton3D = figure.skeleton
			var fist := BoneAttachment3D.new()
			bones.add_child(fist)
			fist.bone_name = "hand_r"
			var hand: Transform3D = figure.transform * bones.transform * bones.get_bone_global_rest(bones.find_bone("hand_r"))
			fist.add_child(wrench)
			wrench.transform = hand.affine_inverse() * Transform3D(Basis(), hand.origin + Vector3(0.0, -0.085, -0.02))
	else:
		figure = load(SHAPES + sheet.look + ".glb").instantiate()
		add_child(figure)
		for part: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
			part.material_override = hide_of(part.mesh, kind)
			if part.name == "Glow":
				_light(part, threat)
	if threat.has("carry"):
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color("e0b13c")
		var child: Node3D = Geometry.human(workshop, figure, Vector3(0.52, 1.50, -0.66), cloth, false, threat.carry)
		# On her back across both forearms.
		child.basis = Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN).scaled(Vector3.ONE * 0.72)
	if stops.size() > 1:
		face(stops[1] - stops[0], 1.0)
	elif threat.has("turn"):
		figure.rotation.y = threat.turn

## Painted vertices under one relief of folds and plates, seen from three sides.
## The beasts of the breach burn in the seams.
static func hide_of(mesh: Mesh, kind: String) -> StandardMaterial3D:
	const HIDE := "res://assets/materials/betes/cuir"
	var skin: StandardMaterial3D = load("res://content/descente/architecture.gd")._skin(mesh)
	skin.albedo_color = Color(2.3, 2.3, 2.3)
	skin.albedo_texture = load(HIDE + ".png")
	skin.normal_enabled = true
	skin.normal_texture = load(HIDE + "_normal.png")
	skin.normal_scale = 0.7 if kind == "E06" else 1.0
	skin.ao_enabled = true
	skin.ao_texture = load(HIDE + "_orm.png")
	skin.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	skin.roughness_texture = load(HIDE + "_orm.png")
	skin.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	skin.roughness = 0.85
	skin.uv1_triplanar = true
	skin.uv1_scale = Vector3.ONE * {"E06": 4.0, "E10": 0.6}.get(kind, 0.9)
	if mesh.get_blend_shape_count() > 0:
		# The faces of the Choir keep their features: the hide only gives them pores.
		skin.normal_scale = 0.35
		skin.uv1_scale = Vector3.ONE * 1.6
		skin.roughness = 1.0
		skin.albedo_color = Color(1.9, 1.9, 1.9)
	if kind in ["E15", "E16"]:
		skin.emission_enabled = true
		skin.emission_texture = load(HIDE + "_braise.png")
		skin.emission = Color("ff4a12")
		skin.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		skin.emission_energy_multiplier = 1.1
	else:
		skin.subsurf_scatter_enabled = true
		skin.subsurf_scatter_strength = 0.2
	return skin

func _light(part: MeshInstance3D, threat: Dictionary) -> void:
	if part == null:
		return
	_glow = part
	var fire := StandardMaterial3D.new()
	fire.emission_enabled = true
	fire.emission = Color(threat.get("glow", "ff8a3a" if kind in ["E15", "E16"] else "ffd9a0"))
	fire.emission_energy_multiplier = 1.6
	fire.albedo_color = fire.emission.darkened(0.5)
	if kind in ["E15", "E16"]:
		# A furnace, not a lamp: a dark skin splitting over the melt.
		var melt := NoiseTexture2D.new()
		melt.width = 256
		melt.height = 256
		melt.seamless = true
		melt.noise = FastNoiseLite.new()
		melt.noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		melt.noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		melt.noise.frequency = 0.03
		melt.color_ramp = Gradient.new()
		melt.color_ramp.offsets = PackedFloat32Array([0.0, 0.35, 0.8])
		melt.color_ramp.colors = PackedColorArray([Color("ffd27a"), Color("e0440c"), Color("2a0602")])
		fire.albedo_color = Color("140604")
		fire.emission = Color.WHITE
		fire.emission_texture = melt
		fire.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		fire.uv1_triplanar = true
		fire.uv1_scale = Vector3.ONE * 1.6
	part.material_override = fire

func reset() -> void:
	if state == State.DONE:
		return
	position = home
	stop = 0
	grace = 5.0
	_enter(State.ROUND)

func settle() -> void:
	_enter(State.DONE)
	_stand_aside()

## Settled in a passage one square wide: its back to the wall, room to get by.
func _stand_aside() -> void:
	var cell: Vector3i = carte.cell_at(position)
	if kind == "E01" or cell.z < 0:
		return
	for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var step := Vector3i(side.x, side.y, 0)
		if carte.walkable(carte.at(cell + step)) or carte.walkable(carte.at(cell - step)):
			continue
		var wall := Vector3(side.x, 0, side.y)
		position = carte.world(cell) + wall * 0.46
		figure.rotation.y = atan2(wall.x, wall.z)
		(get_child(0) as CollisionShape3D).shape.radius = 0.1
		return

func hostile() -> bool:
	return state in [State.WARN, State.HUNT, State.WINDUP, State.SEARCH]

func flat_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() if absf(point.y - global_position.y) < 2.2 else INF

func heading() -> Vector3:
	return -figure.global_basis.z

## Real sight: distance, cone, then a ray that walls stop.
func sees(point: Vector3, reach := -1.0, cone := -1.0) -> bool:
	var distance := flat_to(point)
	if distance > (sheet.get("sight", 0.0) if reach < 0.0 else reach):
		return false
	var to := point - global_position
	if distance > 0.7 and absf(Vector2(heading().x, heading().z).angle_to(Vector2(to.x, to.z))) > deg_to_rad((sheet.get("cone", 0.0) if cone < 0.0 else cone) * 0.5):
		return false
	return clear_to(point)

func clear_to(point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * minf(sheet.get("tall", 1.75) * 0.75, 1.6), point + Vector3.UP * 0.8, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## `p` describes the player and the room: at, noise, lamp, aim, radio, low, high,
## calm, machine (E03), lure, beams, facts. Returns "warned", "announced", "hit" or "".
func advance(delta: float, p: Dictionary) -> String:
	delta = minf(delta, 0.05)
	clock += delta
	if state == State.DONE:
		_animate(delta, 0.0)
		return ""
	if kind == "E01":
		_rehearse(delta, p)
		return ""
	var distance := flat_to(p.at)
	grace = maxf(0.0, grace - delta)
	if not p.calm and hostile():
		_enter(State.RETURN)
	var event := ""
	var speed := 0.0
	var before := position
	var stunned := _way_out(delta, p, distance)
	if stunned > 0.0 and state != State.STUNNED:
		_stun = stunned
		_enter(State.STUNNED)
	match state:
		State.ROUND:
			speed = _patrol(delta)
			_doubt = _doubt + delta if _notices(p, distance) and p.calm and grace <= 0.0 else maxf(0.0, _doubt - delta)
			if _doubt > sheet.get("notice", 0.15) * patience:
				event = "warned"
				_last = p.at
				_enter(State.WARN if sheet.has("warn") else (State.WINDUP if kind == "E15" else State.HUNT))
		State.WARN:
			face(p.at - global_position, delta * 5.0)
			if clock >= sheet.warn * patience:
				_enter(State.HUNT if _notices(p, distance) else State.RETURN)
		State.HUNT:
			if _notices(p, distance) or (clear_to(p.at) and distance < 5.0):
				_last = p.at
			if flat_to(home) > sheet.leash + _territory() or (kind == "E04" and clock > 9.0):
				_enter(State.RETURN)
			elif distance <= sheet.reach and clear_to(p.at):
				event = "announced"
				_enter(State.WINDUP)
			elif flat_to(_last) < 0.5 and distance > sheet.reach:
				_enter(State.SEARCH)
			else:
				speed = _go(_last, _hunt_speed(p), delta)
				if _way.is_empty() and flat_to(_last) > 0.6:
					# No road to where the player stands: watch from here.
					face(p.at - global_position, delta * 4.0)
					_doubt += delta
					if _doubt > 4.0: _enter(State.RETURN)
		State.WINDUP:
			if kind != "E15" or clock < sheet.windup * 0.75:
				face(p.at - global_position, delta * (0.9 if kind == "E15" else 2.5))
			if kind == "E14" and clock > sheet.windup * patience - 0.35 and distance > 1.4:
				speed = _go(p.at, 2.7, delta)
			if clock >= maxf(1.0, sheet.windup * patience):
				if distance <= sheet.reach + 0.35 and clear_to(p.at) and (kind != "E15" or sees(p.at, 8.0, 30.0)):
					event = "hit"
				_enter(State.RECOVER)
		State.RECOVER:
			if clock >= sheet.recover:
				_enter(State.HUNT if _notices(p, distance) and kind != "E15" else State.RETURN)
		State.SEARCH:
			figure.rotation.y += sin(clock * 1.4) * delta * 1.2
			if _notices(p, distance):
				_enter(State.HUNT)
			elif clock >= sheet.get("search", 4.0) * (0.7 if harm < 1.0 else (1.2 if harm > 1.0 else 1.0)):
				_enter(State.RETURN)
		State.STUNNED:
			if clock < 0.8 and kind in ["E04", "E05", "E06", "E13"]:
				var back := position - heading() * delta * (3.6 if kind == "E04" else 1.8)
				if carte.walkable(carte.mark_at(back)): position = back
			if clock >= _stun:
				grace = maxf(grace, 2.0)
				_enter(State.RETURN)
		State.RETURN:
			speed = _go(stops[stop], sheet.walk, delta)
			if flat_to(stops[stop]) < 0.4 or _way.is_empty():
				_enter(State.ROUND)
			elif _notices(p, distance) and p.calm and grace <= 0.0 and clock > 2.5:
				_enter(State.HUNT)
				event = "warned"
	_animate(delta, Vector2(position.x - before.x, position.z - before.z).length() / maxf(delta, 0.0001))
	return event

func _territory() -> float:
	var far := 0.0
	for point in stops:
		far = maxf(far, Vector2(point.x - home.x, point.z - home.z).length())
	return far

## What draws this archetype, and nothing else.
func _notices(p: Dictionary, distance: float) -> bool:
	match kind:
		"E05":
			var heard: Vector3 = p.lure if p.lure != Vector3.INF else (p.at if p.radio and distance < 14.0 else Vector3.INF)
			if heard != Vector3.INF and flat_to(heard) < 14.0:
				_last = heard
				return true
			return sees(p.at)
		"E06":
			if p.lure != Vector3.INF and flat_to(p.lure) < 14.0:
				_last = p.lure
				return true
			var reach: float = 0.0 if p.noise <= 0.0 else (13.0 if p.noise > 1.2 else (8.0 if p.noise > 0.7 else 3.0))
			return distance < reach * (0.5 if p.high else 1.0)
		"E07":
			return distance < 6.0 and clear_to(p.at) and (p.noise > 0.7 or p.lamp)
		"E15":
			return sees(p.at, 12.0, 60.0)
		"E08", "E13", "E03", "E04", "E14", "E16":
			return sees(p.at, sheet.sight * (0.55 if p.low else 1.0)) or (kind == "E13" and p.noise > 1.2 and distance < 7.0 and clear_to(p.at))
	return false

func _hunt_speed(p: Dictionary) -> float:
	match kind:
		"E03": return sheet.rush if p.machine else sheet.walk
		"E04": return sheet.rush if clock < 3.0 else sheet.walk
	return sheet.get("rush", sheet.walk)

## The answer to each of them. Returns how long it holds them back.
func _way_out(delta: float, p: Dictionary, distance: float) -> float:
	var aimed: bool = p.lamp and distance < 14.0 and p.aim.angle_to(global_position + Vector3.UP * 1.2 - p.eye) < deg_to_rad(16.0) and clear_to(p.at)
	match kind:
		"E03":
			_lit = _lit + delta if aimed else maxf(0.0, _lit - delta)
			if _lit > 1.5:
				_lit = 0.0
				return 3.0
		"E04":
			var crossed := false
			for beam: Vector3 in p.beams:
				crossed = crossed or (flat_to(beam) < 7.0 and clear_to(beam))
			_lit = _lit + delta if aimed and crossed else maxf(0.0, _lit - delta)
			if _lit > 2.0:
				_lit = 0.0
				return 7.0
		"E06":
			_calm = _calm + delta if p.noise <= 0.0 else 0.0
			if state == State.HUNT and _calm > 4.0:
				_calm = 0.0
				_enter(State.RETURN)
	return 0.0

func can_push(at: Vector3) -> bool:
	return sheet.get("push", false) and state in [State.HUNT, State.WINDUP] and flat_to(at) < 2.2

func push() -> void:
	_pushed += 1
	_stun = 1.8 if kind == "E13" else 3.0
	_enter(State.STUNNED)
	if kind == "E06" and _pushed >= 2:
		_enter(State.RETURN)
		grace = 14.0

func hold_back(seconds: float) -> void:
	_stun = seconds
	_enter(State.STUNNED)

func _enter(next: State) -> void:
	state = next
	clock = 0.0
	_doubt = 0.0
	_way = PackedVector3Array()
	_aim = Vector3.INF

func _patrol(delta: float) -> float:
	if stops.size() < 2:
		if kind in ["E15", "E16"]:
			figure.rotation.y += sin(clock * 0.5) * delta * 0.25
		return 0.0
	if flat_to(stops[stop]) < 0.35:
		if clock < sheet.get("dwell", 1.5):
			return 0.0
		stop = (stop + 1) % stops.size()
		rounds += int(stop == 0)
		if stop == 0 and data.get("once", false):
			_enter(State.DONE)
			visible = false
			return 0.0
		_way = PackedVector3Array()
	var speed := _go(stops[stop], sheet.walk, delta)
	if speed > 0.0:
		clock = 0.0
	elif _way.is_empty() and flat_to(stops[stop]) > 0.35:
		stop = (stop + 1) % stops.size()
	return speed

func _go(to: Vector3, speed: float, delta: float) -> float:
	_replan -= delta
	if _way.is_empty() or _aim.distance_to(to) > 0.7 or _replan <= 0.0:
		_replan = 0.6
		_aim = to
		_way = carte.path(global_position, to, sheet.get("wide", false))
		# On its round it squeezes through a doorway; after someone, it stops there.
		if sheet.get("wide", false) and (_way.is_empty() or (state in [State.ROUND, State.RETURN] and Vector2(_way[-1].x - to.x, _way[-1].z - to.z).length() > 1.0)):
			_way = carte.path(global_position, to)
		# The first square is the one underfoot: walking back to it would stutter.
		if _way.size() > 1:
			_way.remove_at(0)
	if _way.is_empty():
		return 0.0
	var next := _way[0]
	if _way.size() == 1 and flat_to(to) < 2.0 and clear_to(to):
		next = Vector3(to.x, position.y, to.z)
	var offset := Vector3(next.x - position.x, 0, next.z - position.z)
	if offset.length() < 0.18:
		_way.remove_at(0)
		return speed
	face(offset, delta * 6.0)
	position += offset.normalized() * minf(speed * delta, offset.length())
	return speed

## A routine to be watched: same steps, same length, no interest in anyone.
func _rehearse(delta: float, p: Dictionary) -> void:
	var before := position
	_patrol(delta)
	var near := flat_to(p.at)
	figure.visible = near > 1.6
	_animate(delta, before.distance_to(position) / maxf(delta, 0.0001))

func face(direction: Vector3, weight: float) -> void:
	if Vector2(direction.x, direction.z).length() > 0.05:
		figure.rotation.y = lerp_angle(figure.rotation.y, atan2(-direction.x, -direction.z), clampf(weight, 0.0, 1.0))

func _part(title: String) -> Node3D:
	return figure.get_node_or_null(title)

## One blow in three poses: gathered, landed, spent. Turns in radians: Body (forward is
## negative), arms and legs (forward is positive), `at` moves the whole figure.
const BLOWS := {
	# Two dry hands that fall together, then the whole body with them.
	"E03": [{"Body": Vector3(0.24, 0.10, 0), "Head": Vector3(0.30, 0, 0.16), "LeftArm": Vector3(2.35, 0, -0.30), "RightArm": Vector3(2.65, 0, 0.30), "LeftLeg": Vector3(0.18, 0, 0), "RightLeg": Vector3(-0.22, 0, 0), "at": Vector3(0, 0, 0.12)},
		{"Body": Vector3(-0.50, -0.06, 0), "Head": Vector3(0.36, 0, 0), "LeftArm": Vector3(0.95, 0, 0.10), "RightArm": Vector3(0.85, 0, -0.10), "LeftLeg": Vector3(-0.30, 0, 0), "RightLeg": Vector3(0.42, 0, 0), "at": Vector3(0, -0.05, -0.30)},
		{"Body": Vector3(-0.42, 0, 0.05), "Head": Vector3(-0.35, 0, 0.12), "LeftArm": Vector3(0.45, 0, 0), "RightArm": Vector3(0.38, 0, 0), "LeftLeg": Vector3(-0.10, 0, 0), "RightLeg": Vector3(0.14, 0, 0), "at": Vector3(0, -0.02, 0)}],
	# He crouches behind his load, then throws his weight with a shoulder.
	"E04": [{"Body": Vector3(-0.38, -0.50, 0), "Head": Vector3(0.42, 0.40, 0), "LeftArm": Vector3(-0.50, 0, -0.20), "RightArm": Vector3(-0.80, 0, 0.30), "LeftLeg": Vector3(0.46, 0, 0), "RightLeg": Vector3(-0.50, 0, 0), "at": Vector3(0, -0.14, 0.22)},
		{"Body": Vector3(-0.46, 0.55, 0), "Head": Vector3(0.30, -0.45, 0), "LeftArm": Vector3(0.60, 0, -0.35), "RightArm": Vector3(1.55, 0, -0.25), "LeftLeg": Vector3(-0.55, 0, 0), "RightLeg": Vector3(0.62, 0, 0), "at": Vector3(0, -0.12, -0.42)},
		{"Body": Vector3(-0.40, 0.12, 0), "Head": Vector3(-0.20, 0, 0), "LeftArm": Vector3(0.52, 0, 0), "RightArm": Vector3(0.60, 0, 0), "LeftLeg": Vector3(0.20, 0, 0), "RightLeg": Vector3(-0.24, 0, 0), "at": Vector3(0, -0.05, 0)}],
	# The lens stays level while the arm coils; a straight, exact jab.
	"E05": [{"Body": Vector3(0.04, -0.62, 0), "Head": Vector3(0.0, 0.60, 0), "LeftArm": Vector3(1.35, 0, 0), "RightArm": Vector3(-0.75, 0, 0.12), "LeftLeg": Vector3(0.30, 0, 0), "RightLeg": Vector3(-0.32, 0, 0), "at": Vector3(0, -0.04, 0.10)},
		{"Body": Vector3(-0.16, 0.62, 0), "Head": Vector3(0.12, -0.60, 0), "LeftArm": Vector3(-0.50, 0, -0.10), "RightArm": Vector3(1.18, 0, -0.08), "LeftLeg": Vector3(0.48, 0, 0), "RightLeg": Vector3(-0.45, 0, 0), "at": Vector3(0, -0.05, -0.28)},
		{"Body": Vector3(-0.06, 0.10, 0), "Head": Vector3(-0.30, 0, 0.22), "LeftArm": Vector3(0.10, 0, 0), "RightArm": Vector3(0.18, 0, 0), "at": Vector3.ZERO}],
	# Flat on its haunches, then all four off the ground.
	"E06": [{"Body": Vector3(0.34, 0, 0), "LeftArm": Vector3(0.95, 0, -0.20), "RightArm": Vector3(0.95, 0, 0.20), "LeftLeg": Vector3(0.55, 0, 0), "RightLeg": Vector3(0.55, 0, 0), "at": Vector3(0, -0.04, 0.22)},
		{"Body": Vector3(-0.22, 0, 0), "LeftArm": Vector3(1.35, 0, 0.10), "RightArm": Vector3(1.35, 0, -0.10), "LeftLeg": Vector3(-0.95, 0, 0), "RightLeg": Vector3(-0.95, 0, 0), "at": Vector3(0, 0.34, -0.55)},
		{"Body": Vector3(-0.14, 0, 0.06), "LeftArm": Vector3(-0.25, 0, -0.15), "RightArm": Vector3(-0.25, 0, 0.15), "LeftLeg": Vector3(0.20, 0, 0), "RightLeg": Vector3(0.20, 0, 0), "at": Vector3(0, -0.03, 0)}],
	# Not a blow: hands that ward off, and a push nobody meant.
	"E07": [{"Body": Vector3(0.20, 0.18, 0), "Head": Vector3(0.10, -0.30, 0), "LeftArm": Vector3(1.55, 0, 0.25), "RightArm": Vector3(1.75, 0, -0.25), "LeftLeg": Vector3(0.14, 0, 0), "RightLeg": Vector3(-0.20, 0, 0), "at": Vector3(0, 0, 0.10)},
		{"Body": Vector3(-0.24, -0.10, 0), "Head": Vector3(-0.15, 0, 0), "LeftArm": Vector3(1.40, 0, -0.05), "RightArm": Vector3(1.45, 0, 0.05), "LeftLeg": Vector3(-0.24, 0, 0), "RightLeg": Vector3(0.32, 0, 0), "at": Vector3(0, 0, -0.18)},
		{"Body": Vector3(-0.22, 0, 0), "Head": Vector3(-0.35, 0, 0), "LeftArm": Vector3(0.75, 0, 0.30), "RightArm": Vector3(0.80, 0, -0.30), "at": Vector3.ZERO}],
	# A spanner taken over the shoulder, brought down across.
	"E08": [{"Body": Vector3(0.14, -0.55, 0), "Head": Vector3(-0.08, 0.50, 0), "LeftArm": Vector3(1.10, 0, 0.10), "RightArm": Vector3(2.75, 0, 0.35), "LeftLeg": Vector3(0.34, 0, 0), "RightLeg": Vector3(-0.30, 0, 0), "at": Vector3(0, 0, 0.12)},
		{"Body": Vector3(-0.42, 0.55, 0), "Head": Vector3(0.25, -0.40, 0), "LeftArm": Vector3(-0.60, 0, -0.15), "RightArm": Vector3(0.62, 0, -0.45), "LeftLeg": Vector3(0.52, 0, 0), "RightLeg": Vector3(-0.50, 0, 0), "at": Vector3(0, -0.06, -0.26)},
		{"Body": Vector3(-0.30, 0.20, 0), "Head": Vector3(-0.10, 0, 0), "LeftArm": Vector3(0.40, 0, 0), "RightArm": Vector3(0.20, 0, 0), "LeftLeg": Vector3(0.16, 0, 0), "RightLeg": Vector3(-0.16, 0, 0), "at": Vector3(0, -0.02, 0)}],
	# As the manual shows it: upright, forearm across, one shove.
	"E13": [{"Body": Vector3(0.08, -0.40, 0), "Head": Vector3(0, 0.40, 0), "LeftArm": Vector3(0.90, 0, 0.45), "RightArm": Vector3(1.95, 0, 0.10), "LeftLeg": Vector3(0.22, 0, 0), "RightLeg": Vector3(-0.24, 0, 0), "at": Vector3(0, 0, 0.08)},
		{"Body": Vector3(-0.28, 0.42, 0), "Head": Vector3(0.16, -0.38, 0), "LeftArm": Vector3(0.10, 0, -0.10), "RightArm": Vector3(1.20, 0, -0.35), "LeftLeg": Vector3(0.45, 0, 0), "RightLeg": Vector3(-0.42, 0, 0), "at": Vector3(0, -0.04, -0.24)},
		{"Body": Vector3(-0.10, 0, 0), "Head": Vector3(-0.12, 0, 0), "LeftArm": Vector3(0.30, 0, 0.20), "RightArm": Vector3(0.30, 0, -0.20), "at": Vector3.ZERO}],
	# Both chains drawn back as far as they go, whipped round, and their weight bends him double.
	"E14": [{"Body": Vector3(0.30, -0.45, 0), "Head": Vector3(0.20, 0.35, 0), "LeftArm": Vector3(2.60, 0, -0.35), "RightArm": Vector3(2.90, 0, 0.45), "LeftLeg": Vector3(0.20, 0, 0), "RightLeg": Vector3(-0.20, 0, 0), "at": Vector3(0, 0, 0.18)},
		{"Body": Vector3(-0.62, 0.60, 0), "Head": Vector3(0.45, -0.40, 0), "LeftArm": Vector3(0.75, 0, 0.30), "RightArm": Vector3(0.90, 0, -0.55), "LeftLeg": Vector3(0.34, 0, 0), "RightLeg": Vector3(-0.32, 0, 0), "at": Vector3(0, -0.05, -0.36)},
		{"Body": Vector3(-0.55, 0, 0), "Head": Vector3(-0.30, 0, 0), "LeftArm": Vector3(0.62, 0, 0.15), "RightArm": Vector3(0.62, 0, -0.15), "LeftLeg": Vector3(0.26, 0, 0), "RightLeg": Vector3(-0.26, 0, 0), "at": Vector3(0, -0.04, 0)}],
	# Rooted: the bag fills and leans away, then empties forward and sags.
	"E15": [{"Body": Vector3(0.16, 0, 0), "Jaw": Vector3(-0.80, 0, 0), "swell": 0.09, "at": Vector3(0, 0, 0.16)},
		{"Body": Vector3(-0.20, 0, 0), "Jaw": Vector3(-0.95, 0, 0), "swell": -0.08, "at": Vector3(0, 0, -0.14)},
		{"Body": Vector3(-0.10, 0, 0), "Jaw": Vector3(-0.30, 0, 0), "swell": -0.05, "at": Vector3.ZERO}],
	# A limb leaves the floor, both hammers go up, everything comes down.
	"E16": [{"Body": Vector3(0.20, 0, 0), "LeftArm": Vector3(2.15, 0, -0.12), "RightArm": Vector3(2.35, 0, 0.12), "LeftLeg": Vector3(0.10, 0, 0), "RightLeg": Vector3(0.42, 0, 0), "BackLeg": Vector3(0.16, 0, 0), "at": Vector3(0, 0.05, 0.28)},
		{"Body": Vector3(-0.34, 0, 0), "LeftArm": Vector3(0.62, 0, 0.10), "RightArm": Vector3(0.55, 0, -0.10), "LeftLeg": Vector3(-0.12, 0, 0), "RightLeg": Vector3(-0.16, 0, 0), "BackLeg": Vector3(-0.22, 0, 0), "at": Vector3(0, -0.20, -0.34)},
		{"Body": Vector3(-0.24, 0, 0), "LeftArm": Vector3(0.45, 0, 0.05), "RightArm": Vector3(0.40, 0, -0.05), "at": Vector3(0, -0.12, 0)}]}
## The arm leaves this long before the blow lands, and stays there this long.
const SWING := 0.16
const HELD := 0.45

## What the blow asks of a part now, and how far it replaces the walk.
func _gesture() -> Array:
	var poses: Array = BLOWS.get(kind, [])
	if poses.is_empty() or data.has("carry"):
		return [{}, {}, 0.0, 0.0]
	if state == State.WINDUP:
		var end := maxf(1.0, sheet.windup * patience)
		if clock >= end - SWING:
			return [poses[0], poses[1], clampf((clock - end + SWING) / SWING, 0.0, 1.0) ** 2, 1.0]
		return [poses[0], poses[0], 0.0, smoothstep(0.0, minf(0.6 * end, 1.1), clock)]
	if state == State.RECOVER:
		return [poses[1], poses[2], smoothstep(HELD, HELD + 0.8, clock), 1.0 - smoothstep(sheet.recover - 0.9, float(sheet.recover), clock)]
	return [{}, {}, 0.0, 0.0]

func _animate(delta: float, speed: float) -> void:
	_stride += speed * delta * (9.0 if kind == "E06" else 4.4)
	var pace := clampf(speed, 0.0, 1.0)
	var swing := sin(_stride) * pace * (0.42 if kind != "E06" else 0.6)
	var goal := {"Body": Vector3.ZERO, "LeftLeg": Vector3(swing, 0, 0), "RightLeg": Vector3(-swing, 0, 0), "BackLeg": Vector3(swing * 0.5, 0, 0),
		"LeftArm": Vector3(-swing * 0.8, 0, 0), "RightArm": Vector3(swing * 0.8, 0, 0), "Jaw": Vector3.ZERO}
	if sheet.look == "human":
		goal["Body/Head"] = Vector3.ZERO
	match state:
		State.WARN:
			goal.LeftArm.x = 1.3
		State.HUNT:
			if kind in ["E03", "E05", "E07"]:
				goal.RightArm.x += 0.7
				goal.LeftArm.x += 0.7
			elif kind in ["E04", "E14", "E16"]:
				goal.Body.x = -0.14
		State.STUNNED:
			# Struck off balance, then held there.
			goal.Body = Vector3(0.18 + 0.22 * exp(-3.0 * clock) + 0.03 * sin(clock * 11.0), 0.0, 0.06 * sin(clock * 4.0))
			goal.LeftArm.x = 1.6
			goal.RightArm.x = 0.5 + 0.5 * exp(-2.0 * clock)
	var blow := _gesture()
	var share: float = blow[3]
	# Muscles held too long shake, a little more with every tenth of a second.
	var strain := 0.022 * sin(clock * 47.0) * smoothstep(0.3, 1.0, clock / maxf(1.0, sheet.get("windup", 1.0) * patience)) if state == State.WINDUP else 0.0
	# Out of breath afterwards.
	var spent := 0.035 * sin(clock * 5.2) * share if state == State.RECOVER and clock > HELD else 0.0
	for title: String in goal:
		var part := _part(title)
		if part == null:
			continue
		var key := title.get_file()
		var turn: Vector3 = goal[title].lerp((blow[0].get(key, Vector3.ZERO) as Vector3).lerp(blow[1].get(key, Vector3.ZERO), blow[2]), share)
		if key != "Jaw":
			turn.x += (strain if key != "Body" else 0.3 * strain) * share + (spent if key == "Body" else 0.0)
		# A blow is exact; everything else takes the time a body needs.
		part.rotation = turn if share >= 1.0 or key == "Jaw" else part.rotation.lerp(turn, 1.0 - exp(-14.0 * delta))
	var arm := _part("RightArm")
	var other := _part("LeftArm")
	if state != State.DONE:
		var from: Vector3 = blow[0].get("at", Vector3.ZERO)
		var move: Vector3 = from.lerp(blow[1].get("at", Vector3.ZERO), blow[2]) * share
		# Two feet leave the ground by turns: the body rises over each of them.
		move.y += absf(cos(_stride)) * pace * (0.03 if kind != "E06" else 0.05) * (1.0 - share)
		figure.position = figure.position.lerp(Basis(Vector3.UP, figure.rotation.y) * move, 1.0 if share >= 1.0 else 1.0 - exp(-14.0 * delta))
	if kind == "E15":
		var full: float = lerpf(blow[0].get("swell", 0.0), blow[1].get("swell", 0.0), blow[2]) * share + 0.012 * sin(Time.get_ticks_msec() * 0.0014)
		_part("Body").scale = Vector3(1.0 + full, 1.0 + full * 0.4, 1.0 + full)
	if data.has("carry"):
		arm.rotation = Vector3(0.85, 0.0, 0.0)
		other.rotation = Vector3(0.85, 0.0, 0.0)
	if _glow:
		var fire := 5.0 if state == State.WINDUP else (0.15 if state in [State.DONE, State.STUNNED] else 1.6)
		_glow.material_override.emission_energy_multiplier = lerpf(_glow.material_override.emission_energy_multiplier, fire, minf(1.0, delta * 3.0))
	if state == State.DONE and kind == "E16":
		figure.position.y = move_toward(figure.position.y, -1.5, delta * 0.8)
