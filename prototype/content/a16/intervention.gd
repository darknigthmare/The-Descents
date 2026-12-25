extends Node3D
## A16 uses the caller's physics clock so that the pause menu also stops the escort.
const Presentation = preload("mission_props.gd")
const Pointage = preload("pointage.gd")

signal notice(message: String)
signal completed
signal recording_requested
signal checkpoint_reached

const SOUTH_ANCHOR := Vector3(14.0, 0.0, 5.3)
const NORTH_ANCHOR := Vector3(14.0, 0.0, -5.3)
const COACH := Vector3(11.0, 0.0, -15.4)
const CLIENT_START := Vector3(12.0, 0.0, -13.0)
const REFUGE := Vector3(-13.0, 0.0, 16.0)
const CAMERA_STATION := Vector3(-6.0, 0.0, -12.0)
## Round the collapses: court, north changing room, hole in the partition,
## south changing room, court again.
const WALK_ROUTE := [
	Vector3(-6.7, 0.0, -13.0), Vector3(-6.7, 0.0, -3.2), Vector3(-2.6, 0.0, -4.25),
	Vector3(2.3, 0.0, -4.25), Vector3(2.3, 0.0, 4.25), Vector3(-2.6, 0.0, 4.25),
	Vector3(-6.7, 0.0, 3.2), Vector3(-6.7, 0.0, 16.0), Vector3(-12.45, 0.0, 16.95)
]
## Next waypoint for each entry of Pointage.ESCORT_MARKERS.
const STOPS := [0, 3, 5, 6]
const PASSAGE := Vector3(2.3, 0.0, 0.0)
const CLEARING_TIME := 3.5
const GUIDING_DISTANCE := 5.8
const WALK_SPEED := 1.75
const CROSSING_TIME := 6.0

enum Rescue { WAITING, WALKING, RESTING, RECEIVED }

var _player: CharacterBody3D
var _client: CharacterBody3D
var _props: Node3D
var _rescue := Rescue.WAITING
var _waypoint := 0
var _lost_contact := false
var _film_read := false
var _search_marker := "repli"
var _on_line := false
var _line_progress := 0.0
var _returning := false
var _line_source := Vector3.ZERO
var _line_start := Vector3.ZERO
var _line_end := Vector3.ZERO
var _walk_phase := 0.0
var _passage_open := false
## Set once the medical refuge below has taken them in.
var transferred := false
var _clearing := 0.0

func start(player: CharacterBody3D) -> void:
	_player = player
	if is_instance_valid(_client):
		return
	_client = CharacterBody3D.new()
	_client.name = "RemiLacoste"
	_client.position = CLIENT_START + Vector3.UP * 0.035
	_client.floor_snap_length = 0.18
	_client.collision_layer = 2
	_client.collision_mask = 1
	_client.add_collision_exception_with(player)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.72
	collision.shape = capsule
	collision.position.y = 0.86
	_client.add_child(collision)
	add_child(_client)
	_props = Presentation.new()
	_props.name = "InterventionEquipment"
	add_child(_props)
	_props.build(_client, REFUGE, SOUTH_ANCHOR, NORTH_ANCHOR, COACH)
	_props.build_passage(PASSAGE)
	visibility_changed.connect(_apply_passage)
	_apply_passage()

func _apply_passage() -> void:
	_props.set_passage(_passage_open, visible)

func snapshot() -> Dictionary:
	var state := Pointage.initial()
	state.film_read = _film_read
	state.passage = _passage_open
	match _rescue:
		Rescue.WAITING:
			state.marker = _search_marker
		Rescue.WALKING, Rescue.RESTING:
			state.phase = "escort"
			for i in STOPS.size():
				if _waypoint >= STOPS[i]:
					state.marker = Pointage.ESCORT_MARKERS[i]
		Rescue.RECEIVED:
			state.phase = "received"
	return state

func restore_checkpoint(snapshot_data: Dictionary) -> bool:
	var state := Pointage.normalize(snapshot_data)
	if state.is_empty() or not is_instance_valid(_player) or not is_instance_valid(_client):
		return false
	_film_read = state.film_read
	_passage_open = state.passage
	_clearing = 0.0
	_apply_passage()
	_search_marker = "repli"
	_waypoint = 0
	_lost_contact = false
	_on_line = false
	_returning = false
	_line_progress = 0.0
	_walk_phase = 0.0
	var alex := REFUGE
	var remi := CLIENT_START
	var facing := 0.28
	match state.phase:
		"search":
			_rescue = Rescue.WAITING
			_search_marker = state.marker
			match _search_marker:
				"ancrage_nord": alex = NORTH_ANCHOR
				"ancrage_sud": alex = SOUTH_ANCHOR
				"camera":
					alex = CAMERA_STATION
					facing = PI / 2.0
		"escort":
			# On reprend côte à côte, à la dernière étape réellement atteinte.
			_rescue = Rescue.RESTING
			_waypoint = STOPS[Pointage.ESCORT_MARKERS.find(state.marker)]
			if _waypoint > 0:
				remi = WALK_ROUTE[_waypoint - 1]
			alex = remi + Vector3(0.0, 0.0, 1.25)
			facing = 0.0
		"received":
			_rescue = Rescue.RECEIVED
			_waypoint = WALK_ROUTE.size() - 1
			remi = WALK_ROUTE.back()
	_player.global_position = alex + Vector3.UP * 0.07
	_player.rotation.y = facing
	_player.velocity = Vector3.ZERO
	_client.global_position = remi + Vector3.UP * 0.035
	_client.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_client.reset_physics_interpolation()
	_props.set_refuge_received(_rescue == Rescue.RECEIVED)
	var gone := transferred and _rescue == Rescue.RECEIVED
	_props.set_present(not gone, not gone)
	_client.collision_layer = 0 if gone else 2
	_props.pose(0.0, false, _rescue == Rescue.WAITING)
	return true

func tick(delta: float) -> void:
	if not is_instance_valid(_player) or not is_finite(delta) or delta <= 0.0:
		return
	if _on_line:
		_advance_crossing(delta)
	if _clearing > 0.0:
		_advance_clearing(delta)
	_advance_client(delta)

## The lockers come away as long as Alex stays at the hole.
func _advance_clearing(delta: float) -> void:
	if _target() != "passage":
		_clearing = 0.0
		return
	_clearing += delta
	if _clearing < CLEARING_TIME:
		return
	_clearing = 0.0
	_passage_open = true
	_apply_passage()
	checkpoint_reached.emit()
	notice.emit("Casiers écartés. On passe d’un vestiaire à l’autre à pied.")

func client_position() -> Vector3:
	return _client.global_position if is_instance_valid(_client) else CLIENT_START

func is_traversing() -> bool:
	return _on_line

func prompt() -> String:
	match _target():
		"client":
			match _rescue:
				Rescue.WAITING: return "Parler au client"
				Rescue.WALKING: return "Demander au client d’attendre"
				Rescue.RESTING: return "Reprendre l’escorte"
		"passage": return "Écarter les casiers · %d %%" % roundi(_clearing / CLEARING_TIME * 100.0) if _clearing > 0.0 else "Écarter les casiers tombés"
		"coach": return "Écouter la monitrice"
		"camera": return "Revoir l’enregistrement" if _film_read else "Lire l’enregistrement"
		"refuge":
			if _rescue == Rescue.RECEIVED:
				return "Consulter le bilan du 16"
			return "Lire le pointage du repli"
		"south", "north":
			if _rescue == Rescue.WALKING or _rescue == Rescue.RESTING:
				return "Escorte en cours · passer par les vestiaires"
			return "S’attacher et traverser en solitaire"
	return ""

func objective() -> String:
	if _on_line:
		return "Retour à l’ancrage de départ." if _returning else "Transfert sur la ligne de façade."
	match _rescue:
		Rescue.WAITING:
			if not _passage_open:
				return "Le plancher est coupé en deux. Dégager la cloison entre les vestiaires, ou passer seul par le câble."
			return "Rejoindre Rémi et la monitrice au nord-est, par les deux vestiaires."
		Rescue.WALKING:
			if _lost_contact:
				return "Le client attend. Revenez à moins de six mètres de lui."
			if _horizontal_distance(_client.global_position, WALK_ROUTE.back()) < 0.2:
				return "Rémi est arrivé. Rejoignez-le au tableau du repli."
			return "Accompagner Rémi par les vestiaires jusqu’au point de repli sud."
		Rescue.RESTING: return "Rémi attend sur place. Parlez-lui pour repartir."
	return "Consulter le bilan au point de repli sud."

func report() -> String:
	var rescue_text := "Rémi Lacoste · arrivé à pied au point de repli." if _rescue == Rescue.RECEIVED else "Rémi Lacoste · réception au point de repli en attente."
	if transferred and _rescue == Rescue.RECEIVED:
		rescue_text = "Rémi Lacoste et Maëlle · descendus au refuge médical du 15."
	var film_text := "A16 · caméra 04 · 04 h 12. Une silhouette traverse une fenêtre éclairée d’Hespérie. Identité inconnue." if _film_read else "A16 · caméra 04 · enregistrement non consulté."
	return rescue_text + "\n\n" + film_text

func interact() -> void:
	match _target():
		"client": _talk_to_client()
		"passage": _clearing = maxf(_clearing, 0.001)
		"coach":
			notice.emit("MAËLLE · MONITRICE\n« Je garde la salle fermée. Les portes marquées VESTIAIRES ramènent au repli. Rémi peut faire tout le trajet à pied. »")
		"camera":
			var save_reading := not _film_read or (_rescue == Rescue.WAITING and _search_marker != "camera")
			_film_read = true
			if _rescue == Rescue.WAITING:
				_search_marker = "camera"
			if save_reading:
				checkpoint_reached.emit()
			notice.emit("A16 · CAMÉRA 04 · 04 h 12\nUne fenêtre s’éclaire sur Hespérie. Une silhouette passe, puis l’image saute. Le visage reste hors champ.")
			recording_requested.emit()
		"refuge":
			if _rescue == Rescue.RECEIVED:
				completed.emit()
			else:
				notice.emit("POINTAGE DU REPLI\nClient attendu au nord de la salle. La salle est coupée par les gravats. On la traverse à pied par les deux vestiaires, une fois les casiers écartés.")
		"south": _request_crossing(SOUTH_ANCHOR, NORTH_ANCHOR)
		"north": _request_crossing(NORTH_ANCHOR, SOUTH_ANCHOR)

func _talk_to_client() -> void:
	match _rescue:
		Rescue.WAITING:
			if not _passage_open:
				notice.emit("RÉMI LACOSTE\n« Le câble, je ne peux pas. Il y a un trou entre les vestiaires, mais des casiers sont tombés dedans. »")
				return
			_rescue = Rescue.WALKING
			_client.velocity = Vector3.ZERO
			checkpoint_reached.emit()
			notice.emit("RÉMI LACOSTE\n« Là, je vois la mer entre mes chaussures. Par les vestiaires, je peux marcher. Restez près de moi. »")
		Rescue.WALKING:
			_rescue = Rescue.RESTING
			notice.emit("RÉMI\n« Je vous attends ici. »")
		Rescue.RESTING:
			_rescue = Rescue.WALKING
			_lost_contact = false
			notice.emit("RÉMI\n« D’accord. Je vous suis. »")

func _target() -> String:
	if not is_instance_valid(_player) or not is_instance_valid(_client) or _on_line:
		return ""
	if not (transferred and _rescue == Rescue.RECEIVED) and _in_reach(COACH, 1.80) and (_rescue == Rescue.RECEIVED or _horizontal_distance(_player.global_position, COACH) + 0.08 < _horizontal_distance(_player.global_position, _client.global_position)):
		return "coach"
	if _rescue != Rescue.RECEIVED and _in_reach(_client.global_position, 2.45):
		return "client"
	var near_side := PASSAGE + Vector3.BACK * (0.75 if _player.global_position.z > 0.0 else -0.75)
	if not _passage_open and visible and _in_reach(near_side, 1.7):
		return "passage"
	if _in_reach(CAMERA_STATION, 2.0):
		return "camera"
	if _in_reach(REFUGE, 2.3):
		return "refuge"
	if _in_reach(SOUTH_ANCHOR, 1.85):
		return "south"
	if _in_reach(NORTH_ANCHOR, 1.85):
		return "north"
	return ""

func _in_reach(point: Vector3, radius: float) -> bool:
	var from := _player.global_position
	if absf(from.y - point.y) > 0.55 or _horizontal_distance(from, point) > radius:
		return false
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.40, point + Vector3.UP * 1.34, 1, [_player.get_rid(), _client.get_rid()])
	return _player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _advance_client(delta: float) -> void:
	var moving := false
	var waypoint: Vector3 = WALK_ROUTE[_waypoint]
	if _rescue == Rescue.WALKING:
		var separation := _player.global_position.distance_to(_client.global_position)
		var too_far := separation > GUIDING_DISTANCE
		if too_far != _lost_contact:
			_lost_contact = too_far
			if too_far:
				notice.emit("RÉMI\n« Je ne vous vois plus ! » Revenez près de lui pour reprendre.")
		moving = not too_far
	_client.velocity.x = 0.0
	_client.velocity.z = 0.0
	if moving:
		var to_waypoint := waypoint - _client.global_position
		to_waypoint.y = 0.0
		var distance := to_waypoint.length()
		if distance > 0.025:
			var direction := to_waypoint / distance
			var speed := minf(WALK_SPEED, distance / delta)
			_client.velocity.x = direction.x * speed
			_client.velocity.z = direction.z * speed
			_props.face_direction(direction, delta)
	_client.velocity.y = -0.50 if _client.is_on_floor() else maxf(-8.0, _client.velocity.y - delta * 17.0)
	var before := _client.global_position
	_client.move_and_slide()
	var stride := _horizontal_distance(before, _client.global_position)
	if stride > 0.0001:
		_walk_phase += stride * 4.5
	_props.pose(_walk_phase, stride > 0.0001, _rescue == Rescue.WAITING)
	if not moving or not _client.is_on_floor() or absf(_client.global_position.y - waypoint.y) > 0.25:
		return
	if _horizontal_distance(_client.global_position, waypoint) > 0.17:
		return
	if _waypoint < WALK_ROUTE.size() - 1:
		_waypoint += 1
		if _waypoint in STOPS:
			checkpoint_reached.emit()
		return
	if not _in_reach(REFUGE, 2.3):
		return
	_rescue = Rescue.RECEIVED
	_props.set_refuge_received(true)
	checkpoint_reached.emit()
	notice.emit("POINT DE REPLI\nRémi a rejoint l’abri à pied. Son arrivée est confirmée. Le bilan est disponible ici.")

func _request_crossing(origin: Vector3, destination: Vector3) -> void:
	if _rescue == Rescue.WALKING or _rescue == Rescue.RESTING:
		notice.emit("Rémi reste sur le trajet au sol. Accompagnez-le par les vestiaires.")
		return
	if not _has_support(_player.global_position) or not _has_support(destination):
		notice.emit("Appui indisponible. Utilisez le passage intérieur.")
		return
	_line_source = _player.global_position
	_line_start = origin + Vector3.UP * 0.04
	_line_end = destination + Vector3.UP * 0.04
	_player.velocity = Vector3.ZERO
	_line_progress = 0.0
	_returning = false
	_on_line = true
	notice.emit("Longe engagée. La balise opposée marque la réception.")

func _has_support(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.24, at - Vector3.UP * 0.25, 1, [_player.get_rid(), _client.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and (hit.normal as Vector3).dot(Vector3.UP) > 0.72

func _advance_crossing(delta: float) -> void:
	var direction := -1.0 if _returning else 1.0
	var next := clampf(_line_progress + delta * direction / CROSSING_TIME, 0.0, 1.0)
	var target := _crossing_position(next)
	var movement := target - _player.global_position
	if movement.length_squared() > 0.00000001:
		var collision := _player.move_and_collide(movement)
		if collision != null and (_player.global_position - target).length() > 0.035:
			if not _returning:
				_returning = true
				notice.emit("Passage obstrué. La longe vous ramène à l’ancrage.")
			return
	_line_progress = next
	if not _returning and next >= 0.98 and not _has_support(_line_end):
		_returning = true
		notice.emit("Réception inaccessible. Retour sur la ligne.")
		return
	if (_returning and next <= 0.0) or (not _returning and next >= 1.0):
		_on_line = false
		_player.velocity = Vector3.ZERO
		if not _returning:
			notice.emit("Réception sur le palier. Longe dégagée.")
			if _rescue == Rescue.WAITING:
				_search_marker = "ancrage_nord" if _line_end.z < 0.0 else "ancrage_sud"
				checkpoint_reached.emit()
		_returning = false

func _crossing_position(t: float) -> Vector3:
	# First centre the capsule on the landing, then lift clear of the guard rails.
	if t < 0.12:
		return _line_source.lerp(_line_start, smoothstep(0.0, 0.12, t))
	var lift := Vector3.UP * 2.18
	if t < 0.29:
		return _line_start + lift * smoothstep(0.12, 0.29, t)
	if t < 0.77:
		var across := smoothstep(0.29, 0.77, t)
		return _line_start.lerp(_line_end, across) + lift - Vector3.UP * sin(PI * across) * 0.18
	return _line_end + lift * (1.0 - smoothstep(0.77, 1.0, t))

func _horizontal_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
