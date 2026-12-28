extends Node3D
## What happens in a place: documents, people, work, ropes, dangers, threats.
## The place is data; the only thing kept between two visits is the record.
const Places = preload("res://content/descente/catalogue.gd")
const Menace = preload("res://content/descente/menace.gd")
const Presence = preload("res://content/descente/presences.gd")
const Geometry = preload("res://scripts/presentation_geometry.gd")
signal notice(message: String)
signal completed
@warning_ignore("unused_signal")
signal recording_requested
signal checkpoint_reached
## A page to read or a decision to take: the letter of the point.
signal page_requested(mark: String)
signal travel_requested(to: String)
signal shaken(strength: float)
const REACH := 1.9
const CLIMB := 1.5
## A hold: time to test it, time spent leaning on it untested, cost of a fall.
const PROVE := 1.0
const FORCE := 0.9
const SLIP := 9.0
## damage, announce time. Accompanied, reference, pressure.
## What someone brought to a relay says when nothing else is written.
const STAYS := "« Je reste ici. Je ne bouge plus. »"
const PROFILES := [[0.65, 1.4], [1.0, 1.0], [1.2, 0.9]]
var id := ""
var place: Dictionary
var record: Dictionary
var architecture: Node3D
var carte: RefCounted
var profile := 1
var foes: Array[Menace] = []
var presences: Array[Presence] = []
var props := {}
var figures := {}
## Voice of the last message, if one was recorded.
var holding := ""
var _hung := 0.0
var held := 0.0
var force_hold := false
var rope := {}
var lure := {}
var beams: Array[Vector3] = []
var measures := {}
var shifts := 0
var by_service := false
var _player: CharacterBody3D
var _line := {}
var _unseen := 0.0
var _hazards: Array[Dictionary] = []
var _follow := {}
var _spoken := {}
var _breath := 0.0
var _wounded := false
var _proved := {}
## Someone leaving on the camp's cable: still in sight for a moment.
var _hoisted := ""

func setup(place_id: String, model: Dictionary, rooms: Node3D, difficulty: int) -> void:
	id = place_id
	place = Places.get_place(id)
	record = model
	architecture = rooms
	carte = rooms.carte
	profile = clampi(difficulty, 0, 2)
	name = "Parcours" + id

# --- record ----------------------------------------------------------------

func has_fact(fact: String) -> bool:
	return Places.fact(id, fact) in record.facts

func learn(fact: String) -> bool:
	var full := Places.fact(id, fact)
	if full in record.facts:
		return false
	record.facts.append(full)
	for mark: String in place.get("gates", {}):
		if place.gates[mark].fact == fact:
			architecture.move_gate(mark, not place.gates[mark].get("shut", false))
	for foe in foes:
		if fact in foe.data.get("stop", []):
			foe.settle()
	_refresh_points()
	record.health = _player.health
	checkpoint_reached.emit()
	return true

func snapshot() -> Dictionary:
	if is_instance_valid(_player):
		record.health = _player.health
	return record.duplicate(true)

func restore_checkpoint(_data: Dictionary) -> bool:
	return is_instance_valid(_player)

# --- start -----------------------------------------------------------------

func start(player: CharacterBody3D) -> void:
	_player = player
	_player.health = record.health
	for mark: String in place.points:
		if carte.anchors.has(mark):
			_dress(mark)
	for threat: Dictionary in place.get("foes", []):
		var foe := Menace.new()
		foe.setup(threat, carte, architecture)
		foe.harm = PROFILES[profile][0]
		foe.patience = PROFILES[profile][1]
		add_child(foe)
		foes.append(foe)
		if (threat.has("fact") and has_fact(threat.fact)) or threat.get("stop", []).any(has_fact):
			foe.settle()
	for data: Dictionary in place.get("presences", []):
		var presence := Presence.new()
		add_child(presence)
		presence.setup(data, self)
		presences.append(presence)
	for danger: Dictionary in place.get("hazards", []):
		_hazards.append({"data": danger, "clock": 0.0, "phase": 0, "struck": false})
	_refresh_points()
	enter(record.from)

## Put Alex at the door he came through, facing the room.
func enter(from: String) -> void:
	var mark: String = place.service_entry if by_service and from.is_empty() and place.has("service_entry") else "S"
	for candidate: String in place.points:
		if place.points[candidate].kind == "exit" and place.points[candidate].to == from and carte.anchors.has(candidate):
			mark = candidate
	var at: Vector3 = carte.anchors[mark]
	var side: Vector2i = architecture.outward(carte.cells[mark][0])
	_player.global_position = at - Vector3(side.x, 0, side.y) * 0.35 + Vector3.UP * 0.07
	_player.velocity = Vector3.ZERO
	_player.rotation.y = place.get("facing", atan2(side.x, side.y) if side != Vector2i.ZERO else 0.0)
	_player.pitch = 0.0
	_player.camera.rotation.x = 0.0
	architecture.arrival = _player.global_position

func _dress(mark: String) -> void:
	var point: Dictionary = place.points[mark]
	var cell: Vector3i = carte.cells[mark][0]
	var side: Vector2i = carte.leaning(cell)
	var out := Vector3(side.x, 0, side.y)
	var at: Vector3 = carte.anchors[mark]
	var yaw := atan2(out.x, out.z) if side != Vector2i.ZERO else 0.0
	var node := Node3D.new()
	node.name = "Point" + mark
	add_child(node)
	node.position = at + out * 0.22
	node.rotation.y = yaw
	props[mark] = node
	if point.has("look"):
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color(point.get("cloth", "5a7078"))
		var person: Node3D = Geometry.human(architecture, node, Vector3.ZERO, cloth, false, point.look)
		person.scale = Vector3.ONE * float(point.get("size", 1.0))
		if point.get("pose", "") == "assis":
			person.position.y = 0.52 - person.get_node("LeftLeg").position.y
			person.knees = PI * 0.5
			for limb: String in ["LeftLeg", "RightLeg"]:
				person.get_node(limb).rotation.x = PI * 0.5
			_piece(node, Vector3(0, 0.22, 0.05), Vector3(0.6, 0.44, 0.5), "bois")
		if not point.get("still", false):
			figures[mark] = person
			_mood(mark)
		return
	var model: String = point.get("prop", "")
	if not model.is_empty():
		var item: Node3D = architecture.stand(model, Vector3.ZERO, 0.0)
		if item:
			item.reparent(node, false)
			item.position = Vector3(0, float(point.get("high", 0.0)), 0)
			if point.get("high", 0.0) > 0.3:
				_piece(node, Vector3(0, point.high * 0.5, 0), Vector3(0.6, point.high, 0.5), "bois")
		return
	match point.kind:
		"read":
			_piece(node, Vector3(0, 0.5, 0), Vector3(0.10, 1.0, 0.10), "acier")
			_piece(node, Vector3(0, 1.02, 0), Vector3(0.56, 0.03, 0.42), "bois", 0.35)
			for i in 3:
				_piece(node, Vector3(-0.1 + 0.1 * i, 1.05 + 0.006 * i, 0.01 * i), Vector3(0.21, 0.006, 0.29), "papier", 0.35)
		"act", "choice", "light", "lure", "call":
			_piece(node, Vector3(0, 0.55, 0), Vector3(0.46, 1.1, 0.34), "accent")
			_piece(node, Vector3(0, 1.14, 0.0), Vector3(0.54, 0.08, 0.42), "acier")
			_piece(node, Vector3(-0.1, 0.86, -0.18), Vector3(0.18, 0.18, 0.02), "noir")
			var light := _piece(node, Vector3(0.12, 0.90, -0.18), Vector3(0.09, 0.09, 0.03), "ambre")
			light.name = "Temoin"
			if point.kind == "light":
				_piece(node, Vector3(0, 1.45, 0), Vector3(0.05, 0.6, 0.05), "acier")
				_piece(node, Vector3(0, 1.75, -0.05), Vector3(0.36, 0.26, 0.16), "acier").name = "Lampe"
		"mark":
			var beacon: Node3D = architecture.stand("emergency_beacon", Vector3.ZERO, 0.0)
			if beacon: beacon.reparent(node, false)
		"measure":
			_piece(node, Vector3(0, 1.2, 0.12), Vector3(0.4, 0.4, 0.03), "ambre")
			_piece(node, Vector3(0, 1.2, 0.10), Vector3(0.24, 0.05, 0.03), "ombre")
			_piece(node, Vector3(0, 1.2, 0.10), Vector3(0.05, 0.24, 0.03), "ombre")
		"rope":
			_piece(node, Vector3(0, 0.55, 0), Vector3(0.14, 1.1, 0.14), "trim")
			_piece(node, Vector3(0, 1.08, 0), Vector3(0.3, 0.1, 0.3), "acier")
			_hang(mark)
			_stud(mark)
		"rest":
			for item: Array in [["folding_cot", Vector3.ZERO], ["trauma_bag", Vector3(0, 0, 0)]]:
				var piece: Node3D = architecture.stand(item[0], Vector3.ZERO, 0.0)
				if piece:
					piece.reparent(node, false)
					piece.position = item[1] + (Vector3(0, 0.5, 0) if item[0] == "trauma_bag" else Vector3.ZERO)

func _piece(parent: Node3D, at: Vector3, size: Vector3, finish: String, tilt := 0.0) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = architecture._meshes["box"]
	piece.scale = size
	piece.position = at
	piece.rotation.x = tilt
	piece.material_override = architecture._materials[finish]
	parent.add_child(piece)
	return piece

## Upper post, over the pit, down to the lower deck, foot of the line.
func rope_way(mark: String) -> PackedVector3Array:
	var top: Vector3 = carte.anchors[mark]
	var foot: Vector3 = carte.anchors[place.points[mark].to]
	if foot.y > top.y:
		return rope_way(place.points[mark].to)
	var best := Vector3.INF
	for cell: Vector3i in carte.cells.get("|", []):
		var at: Vector3 = carte.world(cell)
		if absf(at.y - top.y) < 0.1 and at.distance_to(top) < best.distance_to(top):
			best = at
	if best == Vector3.INF:
		best = foot
	return PackedVector3Array([top + Vector3.UP * 0.07, Vector3(best.x, top.y + 0.5, best.z), Vector3(best.x, foot.y + 0.35, best.z), foot + Vector3.UP * 0.07])

func _hang(mark: String) -> void:
	var way := rope_way(mark)
	if place.points[mark].to in _line:
		return
	_line[mark] = way
	var points: Array[Vector3] = [way[0] + Vector3.UP * 1.0, Vector3(way[1].x, way[0].y + 1.06, way[1].z), way[2] + Vector3.DOWN * 0.3]
	for i in 2:
		var cord := MeshInstance3D.new()
		cord.mesh = CylinderMesh.new()
		cord.mesh.top_radius = 0.014
		cord.mesh.bottom_radius = 0.014
		cord.mesh.height = points[i].distance_to(points[i + 1])
		cord.mesh.radial_segments = 6
		cord.material_override = architecture._materials["ambre" if i == 1 else "trim"]
		add_child(cord)
		cord.position = (points[i] + points[i + 1]) * 0.5
		var axis := (points[i + 1] - points[i]).normalized()
		cord.basis = Basis(Quaternion(Vector3.UP, axis)) if axis.dot(Vector3.UP) > -0.999 else Basis(Vector3.RIGHT, PI)

## The holds of a face, seen from below: a loose one is pale, cracked, and has
## already let some of itself fall.
func _stud(mark: String) -> void:
	if not place.points[mark].has("holds") or not _line.has(mark):
		return
	var way: PackedVector3Array = _line[mark]
	for hold: Array in place.points[mark].holds:
		var left: float = hold[0] * _length(way)
		var at := way[0]
		for i in way.size() - 1:
			var part := way[i].distance_to(way[i + 1])
			if left <= part or i == way.size() - 2:
				at = way[i].lerp(way[i + 1], clampf(left / part, 0.0, 1.0))
				break
			left -= part
		var stone := _piece(self, at + Vector3(0.32, 1.15, -0.30), Vector3(0.34, 0.20, 0.26), "papier" if hold[1] else "pierre", 0.25 if hold[1] else 0.0)
		stone.rotation.y = 0.6
		if hold[1]:
			for i in 3:
				_piece(self, at + Vector3(0.26 + 0.07 * i, 0.98 - 0.12 * i, -0.28), Vector3(0.05, 0.05, 0.05), "papier", i * 0.8)
			_piece(self, at + Vector3(0.33, 1.16, -0.165), Vector3(0.02, 0.19, 0.02), "ombre", 0.25)

func open_to(point: Dictionary) -> bool:
	return point.get("needs", []).all(has_fact) and (not point.has("needs_any") or point.needs_any.any(has_fact))

func offered(mark: String) -> bool:
	var point: Dictionary = place.points[mark]
	if point.kind == "path" or (point.has("after") and not has_fact(point.after)):
		return false
	if point.has("unless") and has_fact(point.unless):
		return false
	match point.kind:
		"act", "light": return not has_fact(point.fact) or point.get("again", false)
		"mark": return not has_fact(point.fact)
		"choice", "call": return not point.options.any(func(option: Dictionary) -> bool: return option.has("fact") and has_fact(option.fact))
		"escort": return not has_fact(point.fact) and mark != _follow.get("mark", "")
	return true

func _refresh_points() -> void:
	beams.clear()
	for mark: String in props:
		var point: Dictionary = place.points[mark]
		var node: Node3D = props[mark]
		var done: bool = point.has("fact") and has_fact(point.fact)
		node.visible = not ((point.has("after") and not has_fact(point.after)) or (point.has("unless") and has_fact(point.unless)) or (point.kind == "mark" and not done) or (point.get("saved", false) and done and mark != _hoisted))
		var light := node.get_node_or_null("Temoin") as MeshInstance3D
		if light:
			light.material_override = architecture._materials["vert" if done else "ambre"]
		if point.kind == "light" and done:
			beams.append(node.global_position)
			node.get_node("Lampe").material_override = architecture._materials["tube"]
			if not node.has_node("Projecteur"):
				var spot := OmniLight3D.new()
				spot.name = "Projecteur"
				spot.omni_range = 9.0
				spot.light_energy = 2.6
				spot.light_color = Color("fff3d6")
				spot.position = Vector3(0, 1.8, -0.4)
				node.add_child(spot)
		if point.kind == "mark" and done and not node.has_node("Balise"):
			var glow := OmniLight3D.new()
			glow.name = "Balise"
			glow.omni_range = 5.0
			glow.light_color = Color("76e8b0")
			glow.light_energy = 1.2
			glow.position.y = 0.6
			node.add_child(glow)
		if point.kind == "escort" and done and figures.has(mark) and _follow.get("mark", "") != mark:
			var spot: Vector3 = carte.anchors[point.to]
			figures[mark].global_position = spot + Vector3(0.7, 0, 0.3)
			_mood(mark)

## Afraid until someone comes, less so on the way, relieved at the relay; and
## afraid again as soon as something hunts close by.
func _mood(mark: String) -> void:
	var point: Dictionary = place.points[mark]
	if foes.any(func(foe: Menace) -> bool: return foe.state in [Menace.State.HUNT, Menace.State.WINDUP] and foe.global_position.distance_to(figures[mark].global_position) < 14.0):
		figures[mark].feel(&"Peur")
	elif point.kind == "escort":
		if has_fact(point.fact): figures[mark].feel(&"Soulagement")
		else: figures[mark].feel(&"Peur", 0.45 if mark == _follow.get("mark", "") else 0.8)
	else:
		figures[mark].feel(StringName(point.get("mood", "")))

# --- reading the scene -------------------------------------------------------

func client_position() -> Vector3:
	var goal := current_goal()
	for mark: String in place.points:
		if not goal.is_empty() and carte.anchors.has(mark) and goal[0] in Places.facts_of(place.points[mark]):
			return carte.anchors[mark]
	return carte.anchors["S"]

func is_traversing() -> bool:
	return not rope.is_empty()

func current_goal() -> Array:
	for goal: Array in place.get("goals", []):
		var any: Array = goal[0] if goal[0] is Array else [goal[0]]
		if not any.any(has_fact):
			return [any[0], goal[1]]
	return []

func objective() -> String:
	if not _follow.is_empty():
		return "Conduire %s au relais. Restez à portée de voix." % place.points[_follow.mark].who
	var goal := current_goal()
	return goal[1] if not goal.is_empty() else place.get("onward", "Poursuivre vers la sortie indiquée.")

func danger() -> String:
	var worst := ""
	for foe in foes:
		if foe.state == Menace.State.WINDUP:
			return Menace.ANNOUNCE[foe.kind]
		if foe.state == Menace.State.WARN:
			worst = foe.data.get("warning", "On vous a repéré.")
		elif foe.state == Menace.State.HUNT and worst.is_empty():
			worst = Menace.NAMES[foe.kind] + " approche."
	for danger_entry in _hazards:
		if danger_entry.phase == 1:
			return danger_entry.data.text
	return worst

func _target() -> String:
	if not is_instance_valid(_player):
		return ""
	var best := ""
	var nearest := INF
	for mark: String in place.points:
		if not carte.anchors.has(mark) or not offered(mark):
			continue
		var at: Vector3 = carte.anchors[mark]
		if absf(at.y - _player.global_position.y) > 1.4:
			continue
		var distance := Vector2(at.x - _player.global_position.x, at.z - _player.global_position.z).length()
		if distance < place.points[mark].get("reach", REACH) and distance < nearest and _reaches(at):
			best = mark
			nearest = distance
	return best

func _reaches(at: Vector3) -> bool:
	var eye: Vector3 = _player.global_position + Vector3.UP * 0.8
	var target := Vector3(at.x, eye.y, at.z)
	if eye.distance_to(target) < 0.5:
		return true
	var ray := PhysicsRayQueryParameters3D.create(eye, target.move_toward(eye, 0.45), 1, [_player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _nearby(filter: Callable) -> Menace:
	for foe in foes:
		if foe.state != Menace.State.DONE and filter.call(foe):
			return foe
	return null

func _answerable() -> Menace:
	return _nearby(func(foe: Menace) -> bool: return foe.data.has("appease") and foe.flat_to(_player.global_position) < 6.0 and foe.clear_to(_player.global_position) and foe.data.appease.all(has_fact) and foe.state != Menace.State.STUNNED)

func prompt() -> String:
	if not rope.is_empty():
		var point: Dictionary = place.points[rope.mark]
		if rope.blocked:
			return "Maintenir : %s%s" % [point.block.title, _percent(point.block.get("time", 3.0))]
		if rope.get("grip", -1) >= 0:
			return "Maintenir : Éprouver la prise%s     Forcer : continuer sans vérifier" % _percent(PROVE)
		return "Descendre : S     Remonter : Z     Bloquer : relâcher"
	if _nearby(func(foe: Menace) -> bool: return foe.can_push(_player.global_position)):
		return "Repousser, ou reculer"
	var person := _answerable()
	if person:
		return "Maintenir : %s%s" % [person.data.words, _percent(2.5)] if not _player.lamp.visible else "Baisser la lampe pour lui parler"
	var mark := _target()
	if mark.is_empty():
		return ""
	var point: Dictionary = place.points[mark]
	if not open_to(point):
		return point.get("locked", "Il manque quelque chose ici.")
	if point.get("liaison", false) and wave() > 0.0:
		return "La liaison est sous tension. Attendez l’accalmie."
	match point.kind:
		"read": return point.title
		"talk", "escort": return "%s %s" % ["Emmener" if point.kind == "escort" else "Parler à", point.who]
		"act", "light", "mark", "lure": return ("Maintenir : %s%s" % [point.title, _percent(point.time)]) if point.get("time", 0.0) > 0.0 else point.title
		"measure": return "Mesurer jusqu’à « %s »" % place.points[point.to].get("title", "repère")
		"rope": return "S’accrocher à la ligne"
		"exit": return point.get("title", "Poursuivre")
		"rest": return "Se reposer ici"
		"choice", "call": return point.title
	return ""

func _percent(time: float) -> String:
	return "   %d %%" % roundi(held / time * 100.0) if held > 0.0 else ""

# --- acting -------------------------------------------------------------------

func interact() -> void:
	if not rope.is_empty():
		return
	var foe := _nearby(func(candidate: Menace) -> bool: return candidate.can_push(_player.global_position))
	if foe:
		foe.push()
		shaken.emit(0.4)
		return
	var mark := _target()
	if mark.is_empty():
		return
	var point: Dictionary = place.points[mark]
	if not open_to(point):
		_say(point.get("locked", "Il manque quelque chose ici."))
		return
	match point.kind:
		"read":
			page_requested.emit(mark)
			learn(point.fact)
		"choice", "call": page_requested.emit(mark)
		"talk": _speak(mark)
		"escort":
			_speak(mark)
			_follow = {"mark": mark, "way": PackedVector3Array(), "clock": 0.0, "stride": 0.0}
		"act", "light", "mark", "lure":
			if point.get("time", 0.0) <= 0.0:
				_do(mark)
		"measure": _measure(mark)
		"rope":
			var way := rope_way(mark)
			rope = {"mark": mark, "way": way, "at": 0.0 if carte.anchors[mark].y > carte.anchors[point.to].y else _length(way), "length": _length(way), "blocked": false}
			_player.velocity = Vector3.ZERO
		"exit": travel_requested.emit(point.to)
		"rest":
			_player.health = 100.0
			_say(point.get("text", "Vous soufflez un moment. Tout tient encore."))
			if point.has("fact"): learn(point.fact)
			checkpoint_reached.emit()

func _speak(mark: String) -> void:
	var point: Dictionary = place.points[mark]
	var index: int = _spoken.get(mark, 0) % point.text.size()
	_spoken[mark] = index + 1
	_say("%s\n%s" % [point.who.to_upper(), point.text[index]])
	if point.kind == "talk" and point.has("fact"):
		learn(point.fact)

func _do(mark: String) -> void:
	var point: Dictionary = place.points[mark]
	if point.kind in ["act", "read", "exit", "door"]:
		_player.hands.touch()
	if point.has("guard"):
		var keeper := _nearby(func(foe: Menace) -> bool: return foe.kind == point.guard and foe.flat_to(carte.anchors[mark]) < 4.0)
		if keeper:
			_say("Il est trop près du poste. Attendez qu’il reprenne sa ronde.")
			return
	if point.has("pin"):
		var caught := _nearby(func(foe: Menace) -> bool: return foe.kind == point.pin and foe.flat_to(carte.anchors[mark]) < 5.0)
		if caught:
			caught.hold_back(6.0)
		elif point.get("again", false):
			_say("Rien à bloquer pour l’instant : sa chaîne n’est pas engagée ici.")
			return
	if point.has("starve"):
		for foe in foes:
			if foe.kind == point.starve: foe.hold_back(10.0)
	if point.kind == "lure":
		lure = {"at": carte.anchors[mark], "time": 9.0}
	if point.has("text"):
		_say(point.text)
	if point.get("saved", false):
		_hoist(mark)
	if point.has("fact"):
		learn(point.fact)
	if point.has("calm"):
		for foe in foes:
			foe.grace = maxf(foe.grace, point.calm)
			if foe.hostile(): foe._enter(Menace.State.RETURN)

## Up the shaft when there is one above, else straight onto the stretcher.
func _hoist(mark: String) -> void:
	var cell: Vector3i = carte.cells[mark][0]
	if cell.z == 0 or carte.at(cell + Vector3i(0, 0, -1)) not in ",|-":
		return
	_hoisted = mark
	var lift := create_tween()
	lift.tween_property(props[mark], "position:y", props[mark].position.y + 14.0, 7.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	lift.tween_callback(func() -> void:
		_hoisted = ""
		_refresh_points())

func _measure(mark: String) -> void:
	var point: Dictionary = place.points[mark]
	var way: PackedVector3Array = carte.path(carte.anchors[mark], carte.anchors[point.to])
	var metres := _length(way)
	var before: float = measures.get(mark, 0.0)
	measures[mark] = metres
	var text := "Télémètre : %s m à pied jusqu’à %s." % [String.num(metres, 1), place.points[point.to].get("title", "l’autre repère")]
	learn(point.fact)
	if before > 0.0 and absf(before - metres) > 0.5:
		text += " Tout à l’heure : %s m. Rien n’a bougé sous vos yeux." % String.num(before, 1)
		learn(point.fact + "_ecart")
	_say(text)

## Applies one answer of a decision.
func choose(mark: String, index: int) -> void:
	var option: Dictionary = place.points[mark].options[index]
	if option.has("harm"):
		_player.health = maxf(1.0, _player.health - option.harm)
	if option.has("text"):
		_say(option.text)
	if option.has("fact"):
		learn(option.fact)
	if option.has("to"):
		travel_requested.emit(option.to)
	if option.get("end", false):
		completed.emit()

func _say(message: String) -> void:
	notice.emit(message)

static func _length(way: PackedVector3Array) -> float:
	var total := 0.0
	for i in way.size() - 1:
		total += way[i].distance_to(way[i + 1])
	return total

# --- time ----------------------------------------------------------------------

func _pressing() -> bool:
	if force_hold or Input.is_key_pressed(KEY_E):
		return true
	var pads := Input.get_connected_joypads()
	return not pads.is_empty() and Input.is_joy_button_pressed(pads[0], JOY_BUTTON_A)

func tick(delta: float) -> void:
	_player.wading = carte.mark_at(_player.global_position) == "~"
	_sway(delta)
	if not rope.is_empty():
		_climb(delta)
	var at: float = rope.get("at", 0.0)
	_player.hang(not rope.is_empty(), at, absf(at - _hung) / delta)
	_hung = at
	_hold(delta)
	_player.hands.reaching = held > 0.0 and rope.is_empty() and holding != "person"
	_listen(delta)
	_dangers(delta)
	_threats(delta)
	for presence in presences:
		presence.tick(delta, _player)
	if not _follow.is_empty():
		_lead(delta)
	if not lure.is_empty():
		lure.time -= delta
		if lure.time <= 0.0: lure = {}
	_breath += delta
	for mark: String in figures:
		_mood(mark)
		if mark != _follow.get("mark", "") and figures[mark].is_visible_in_tree() and figures[mark].global_position.distance_to(_player.global_position) < 5.0:
			var to: Vector3 = _player.global_position - figures[mark].global_position
			figures[mark].global_rotation.y = lerp_angle(figures[mark].global_rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 2.5))

## A rope bridge answers to the way it is crossed: walk and it breathes, run
## and it throws you down.
func _sway(delta: float) -> void:
	var on_it: bool = carte.mark_at(_player.global_position) == "-" and rope.is_empty()
	var before: float = _player.sway
	_player.sway = clampf(before + delta * ((0.75 if _player.noise > 1.2 else (-0.15 if _player.noise > 0.0 else -0.5)) if on_it else -1.5), 0.0, 1.0)
	if on_it and before < 0.5 and _player.sway >= 0.5:
		_say("La passerelle prend votre pas et le rend plus fort. Ralentissez.")
	if _player.sway >= 1.0:
		_player.sway = 0.0
		_player.velocity = Vector3.ZERO
		_hurt(10.0, "La passerelle vous jette contre les cordes. Au pas, elle vous aurait porté.")

func _hold(delta: float) -> void:
	var key := ""
	var time := 0.0
	if not rope.is_empty():
		if rope.blocked:
			key = "rope"
			time = place.points[rope.mark].block.get("time", 3.0)
		elif rope.get("grip", -1) >= 0:
			key = "grip"
			time = PROVE
	elif _answerable() and not _player.lamp.visible:
		key = "person"
		time = 2.5
	else:
		var mark := _target()
		if not mark.is_empty() and place.points[mark].get("time", 0.0) > 0.0 and open_to(place.points[mark]) and not (place.points[mark].get("liaison", false) and wave() > 0.0):
			key = mark
			time = place.points[mark].time
	if key.is_empty() or not _pressing() or key != holding:
		held = 0.0
		holding = key
		return
	held += delta
	if held < time:
		return
	held = 0.0
	holding = ""
	match key:
		"rope":
			_say(place.points[rope.mark].block.get("text", "La voie est libre."))
			learn(place.points[rope.mark].fact)
			rope.blocked = false
		"grip":
			_proved[_hold_key(rope.grip)] = true
			_say("Elle bouge. Vous la laissez, et vous trouvez une fissure franche à côté." if place.points[rope.mark].holds[rope.grip][1] else "Elle tient. Vous chargez dessus.")
			rope.grip = -1
		"person":
			var person := _answerable()
			person.settle()
			_say(person.data.answer)
			learn(person.data.fact)
		_: _do(key)

func _climb(delta: float) -> void:
	var point: Dictionary = place.points[rope.mark]
	var pads := Input.get_connected_joypads()
	var move := 0.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move += 1.0
	if Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move -= 1.0
	if not pads.is_empty():
		var stick := Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_Y)
		if absf(stick) > 0.25: move = stick
	climb(move * delta * CLIMB * (1.7 if Input.is_key_pressed(KEY_SHIFT) else 1.0))
	if rope.is_empty() or not point.has("block"):
		return
	rope.blocked = not has_fact(point.fact) and absf(rope.at / rope.length - point.block.at) < 0.02

## Slides along the line. The step onto the deck at either end is automatic.
func climb(step: float) -> void:
	var point: Dictionary = place.points[rope.mark]
	var before: float = rope.at
	var next: float = rope.at + step
	if point.has("block") and not has_fact(point.fact):
		var bar: float = point.block.at * rope.length
		if (before - bar) * (next - bar) <= 0.0 and absf(step) > 0.0:
			next = bar
	if point.has("holds"):
		next = _against_hold(point.holds, before, next)
		if rope.is_empty():
			return
	var way: PackedVector3Array = rope.way
	var first := way[0].distance_to(way[1])
	var last: float = rope.length - way[2].distance_to(way[3])
	# The two short crossings happen by themselves, in the last wanted direction.
	if step != 0.0:
		rope.way_out = signf(step)
	elif next < first or next > last:
		next += rope.get("way_out", 1.0 if next < first else -1.0) * get_physics_process_delta_time() * CLIMB
	rope.at = clampf(next, 0.0, rope.length)
	var left: float = rope.at
	for i in way.size() - 1:
		var part := way[i].distance_to(way[i + 1])
		if left <= part or i == way.size() - 2:
			_player.global_position = way[i].lerp(way[i + 1], clampf(left / maxf(part, 0.001), 0.0, 1.0))
			break
		left -= part
	_player.velocity = Vector3.ZERO
	if (rope.at <= 0.0 and step <= 0.0 and before < first) or (rope.at >= rope.length and step >= 0.0):
		if before != rope.at or step != 0.0:
			rope = {}

func _hold_key(index: int) -> String:
	var mark: String = rope.mark
	var other: String = place.points[mark].to
	return "%s%d" % [mark if carte.anchors[mark].y > carte.anchors[other].y else other, index]

## A rock face is climbed hold by hold: each untested one stops the hand. Lean
## on it anyway and a sound one passes; a loose one comes away.
func _against_hold(holds: Array, before: float, next: float) -> float:
	for i in holds.size():
		var bar: float = holds[i][0] * rope.length
		if _proved.has(_hold_key(i)) or before == next or (before - bar) * (next - bar) > 0.0:
			continue
		var way := signf(next - before)
		if rope.get("grip", -1) != i:
			rope.merge({"grip": i, "came": way, "push": 0.0}, true)
			return bar
		if way != rope.came:
			rope.grip = -1
			return next
		rope.push += get_physics_process_delta_time()
		if rope.push < FORCE:
			return bar
		rope.grip = -1
		_proved[_hold_key(i)] = true
		if not holds[i][1]:
			return next
		_proved.erase(_hold_key(i))
		_hurt(SLIP, "La prise part avec votre main. La corde vous rattrape deux mètres plus bas.")
		return minf(before + 2.0, rope.length * 0.9) if not rope.is_empty() else before
	return next

func _lead(delta: float) -> void:
	var mark: String = _follow.mark
	var figure: Node3D = figures[mark]
	var goal: Vector3 = carte.anchors[place.points[mark].to]
	var here := figure.global_position
	var arriving := Vector2(goal.x - here.x, goal.z - here.z).length() < 4.0 and _player.global_position.distance_to(goal) < 5.0
	var aim := goal if arriving else _player.global_position
	_follow.clock -= delta
	if _follow.clock <= 0.0:
		_follow.clock = 0.4
		_follow.way = carte.path(here, aim)
		if _follow.way.size() > 1: _follow.way.remove_at(0)
	var speed := 0.0
	if Vector2(aim.x - here.x, aim.z - here.z).length() > (0.7 if arriving else 1.7) and not _follow.way.is_empty():
		var next: Vector3 = _follow.way[0]
		var offset := Vector3(next.x - here.x, 0, next.z - here.z)
		if offset.length() < 0.2:
			_follow.way.remove_at(0)
		else:
			speed = 3.4 if offset.length() > 6.0 else 2.6
			figure.global_position += offset.normalized() * minf(speed * delta, offset.length())
			figure.global_rotation.y = lerp_angle(figure.global_rotation.y, atan2(-offset.x, -offset.z), minf(1.0, delta * 6.0))
	_follow.stride += speed * delta * 4.4
	for side: Array in [["Left", 1.0], ["Right", -1.0]]:
		figure.get_node(side[0] + "Leg").rotation.x = sin(_follow.stride) * 0.42 * side[1] * minf(speed, 1.0)
		figure.get_node(side[0] + "Arm").rotation.x = -sin(_follow.stride) * 0.3 * side[1] * minf(speed, 1.0)
	if arriving and Vector2(goal.x - figure.global_position.x, goal.z - figure.global_position.z).length() < 0.9:
		var point: Dictionary = place.points[mark]
		_follow = {}
		_say("%s\n%s" % [point.who.to_upper(), point.get("thanks", STAYS)])
		learn(point.fact)

## The room that listens: partitions change only behind the visitor's back.
func _listen(delta: float) -> void:
	if not place.has("listen") or not carte.cells.has("["):
		return
	var rule: Dictionary = place.listen
	if rule.anchors.all(has_fact):
		if carte.shift != 0 and not _watched():
			architecture.set_shift(0)
		return
	# It only moves for someone it hears: radio cut and slow steps leave it still.
	_unseen = 0.0 if _watched() else _unseen + (delta if Presence.heard(_player) else 0.0)
	if _unseen < rule.get("delay", 3.0) or shifts >= rule.get("most", 3):
		return
	_unseen = 0.0
	shifts += 1
	architecture.set_shift(1 - carte.shift)
	_say(rule.get("text", "Un souffle d’air, puis plus rien. La cloison derrière vous était-elle là ?"))

func _watched() -> bool:
	for mark: String in ["[", "]"]:
		for cell: Vector3i in carte.cells.get(mark, []):
			var at: Vector3 = carte.world(cell) + Vector3.UP * 1.4
			var distance := at.distance_to(_player.camera.global_position)
			if distance < 2.6:
				return true
			if distance < 24.0 and _player.camera.is_position_in_frustum(at):
				var toward: Vector3 = _player.camera.global_position
				var ray := PhysicsRayQueryParameters3D.create(toward, at.move_toward(toward, 0.5), 1, [_player.get_rid()])
				if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					return true
	return false

## Announced cycles: calm, warning, live. A fact can stop them for good.
func _dangers(delta: float) -> void:
	for entry in _hazards:
		var data: Dictionary = entry.data
		if (data.has("stop") and has_fact(data.stop)) or (data.has("starts") and not has_fact(data.starts)):
			if entry.phase != 0:
				entry.phase = 0
				architecture.veil(data.cells, data.look, 0, 0.0)
			continue
		entry.clock += delta
		var warning: float = maxf(1.0, data.get("announce", 3.0) * PROFILES[profile][1])
		var limits := [data.get("calm", 8.0), warning, data.get("live", 2.5)]
		if entry.clock >= limits[entry.phase]:
			entry.clock = 0.0
			entry.phase = (entry.phase + 1) % 3
			entry.struck = false
			if entry.phase == 2: shaken.emit(0.25)
		architecture.veil(data.cells, data.look, entry.phase, sin(entry.clock / limits[entry.phase] * PI) if entry.phase == 2 else 0.5 + 0.5 * sin(entry.clock * 7.0))
		if entry.phase == 2 and not entry.struck and entry.clock > 0.25 and carte.mark_at(_player.global_position) == data.cells and rope.is_empty():
			if (data.has("shelter") and _sheltered(data.shelter)) or (data.get("crouch", false) and _player.crouched):
				continue
			entry.struck = true
			_hurt(data.get("damage", 12.0), data.get("hit", "Le souffle vous renverse."))

## How hard the Choir pushes: 0 at rest, up to 0.5 while it draws breath, 1 live.
func wave() -> float:
	for entry in _hazards:
		if entry.data.look == "pression" and entry.phase > 0:
			return 1.0 if entry.phase == 2 else 0.2 + 0.3 * minf(1.0, entry.clock)
	return 0.0

## The wind across a bridge: 0 still, 1 rising, 2 blowing.
func gust() -> int:
	for entry in _hazards:
		if entry.data.look == "rafale": return entry.phase
	return 0

func _sheltered(from: String) -> bool:
	var eye: Vector3 = _player.global_position + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(carte.anchors[from] + Vector3.UP * 2.2, eye, 1, [_player.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _threats(delta: float) -> void:
	if foes.is_empty():
		return
	var at := _player.global_position
	var scene := {
		"at": at, "eye": _player.camera.global_position, "aim": -_player.camera.global_basis.z, "lamp": _player.lamp.visible, "radio": _player.radio,
		"noise": _player.noise, "low": _player.crouched, "high": carte.mark_at(at) == "=", "calm": rope.is_empty() and _follow.is_empty(),
		"lure": lure.get("at", Vector3.INF), "beams": beams, "machine": false}
	# Only one of them may close in at a time; the others keep their distance.
	var engaged := _nearby(func(foe: Menace) -> bool: return foe.state in [Menace.State.HUNT, Menace.State.WINDUP])
	for foe in foes:
		scene.machine = foe.data.has("cover") and not has_fact(foe.data.cover)
		var mine := scene.duplicate()
		if engaged and engaged != foe:
			mine.calm = false
		match foe.advance(delta, mine):
			"warned":
				if foe.data.has("warning"):
					_say(foe.data.warning)
			"hit":
				_hurt(foe.sheet.damage * foe.harm, foe.data.get("strike", "Vous êtes touché. Reprenez de la distance."))
				var away := at - foe.global_position
				_player.velocity += Vector3(away.x, 0, away.z).normalized() * 6.0
		if foe.kind == "E01" and foe.data.has("fact") and not has_fact(foe.data.fact):
			# A corner hides it for a moment: only losing it starts the count again.
			foe.unseen = foe.unseen + delta if foe.flat_to(at) > 16.0 or not foe.clear_to(at) else 0.0
			if foe.unseen > 5.0:
				foe.rounds = 0
			elif foe.rounds >= 2:
				_say(foe.data.answer)
				learn(foe.data.fact)

func _hurt(points: float, message: String) -> void:
	_player.health -= points
	shaken.emit(1.0)
	if _player.health > 0.0:
		_say(message)
		return
	_player.health = 60.0
	rope = {}
	_follow = {}
	for foe in foes:
		foe.reset()
	enter(record.from)
	_wounded = true
	_say("Vous reprenez conscience à l’entrée, traîné hors de portée. Ce qui était acquis le reste.")
	checkpoint_reached.emit()
