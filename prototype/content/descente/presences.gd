extends Node3D
## The three presences that have no body to fight: the Answerer (E02), the room
## that listens (E09) and the low Choir (E10). None is a menace.gd threat: they
## never chase and never strike. Each shows, all the time, the rule that beats it.
## Values: docs/ENNEMIS_STATISTIQUES.md.
const Geometry = preload("res://scripts/presentation_geometry.gd")
const NAMES := {"E02": "LE RÉPONDANT", "E09": "LA CHAMBRE QUI ÉCOUTE", "E10": "LE CHŒUR BAS"}
## E02: length of a call, silence between two, distance at which it is not there.
const CALL := 8.0
const BETWEEN := 90.0
const NEAR := 3.4
const FAR := 24.0
const EXPOSED := 0.8
## E09: what it hears. A lit radio, or steps above a creep.
const HEARS := 0.7
var kind := ""
var data: Dictionary
## E02
var calls := 0
var calling := 0.0
var showing := false
## Told once, when the voice goes on after the radio has been cut.
var unmasked := false
## E09, from 0 deaf to 1 all ears.
var attention := 0.0
## E10: links still feeding it.
var links := 0
var _course: Node3D
var _figure: Node3D
var _wait := 4.0
var _lit := 0.0
var _hidden := 0.0
var _behind := 0.0
var _clock := 0.0
var _ears: Array[Node3D] = []
var _cords := {}
var _flesh: Array[StandardMaterial3D] = []

func setup(presence: Dictionary, course: Node3D) -> void:
	kind = presence.id
	data = presence
	_course = course
	name = kind
	match kind:
		"E02": _voice()
		"E09": _handsets()
		"E10": _choir()

func tick(delta: float, player: CharacterBody3D) -> void:
	_clock += delta
	match kind:
		"E02": _answer(delta, player)
		"E09": _listen(delta, player)
		"E10": _sing(delta)

# --- E02 ------------------------------------------------------------------------

## Someone stands where the voice comes from, always with his back turned.
func _voice() -> void:
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(data.get("cloth", "e0b13c"))
	_figure = Geometry.human(_course.architecture, self, Vector3.ZERO, cloth, false, data.look)
	_figure.scale = Vector3.ONE * float(data.get("size", 1.0))
	position = _course.carte.anchors[data.at] + Vector3(data.offset[0], 0, data.offset[1])
	_figure.rotation.y = float(data.get("turn", 0.0))
	_figure.visible = false

func resolved() -> bool:
	return not _course.offered(data.at)

func _answer(delta: float, player: CharacterBody3D) -> void:
	var fooled: bool = _course.has_fact(data.fooled)
	if resolved():
		# Followed, it shows itself once more, close behind, then never again.
		if fooled and _behind >= 0.0 and calls > 0:
			if _behind == 0.0:
				var back := player.global_basis.z
				back.y = 0.0
				global_position = player.global_position + back.normalized() * 1.9
				_figure.rotation.y = player.rotation.y
			_behind += delta
			showing = _behind < 6.0 and not _in_view(player)
			if not showing: _behind = -1.0
		else:
			showing = false
		_figure.visible = showing
		return
	var distance := player.global_position.distance_to(global_position)
	_hidden = maxf(0.0, _hidden - delta)
	# The same gesture, to the tenth of a second: nobody waves like that.
	var beat := fmod(_clock, 4.0)
	_figure.get_node("RightArm").rotation.x = 2.4 * smoothstep(0.0, 0.5, beat) * (1.0 - smoothstep(1.6, 2.1, beat))
	_lit = _lit + delta if showing and player.lamp.visible and distance < 14.0 and _aimed(player) else 0.0
	if _lit > EXPOSED or (showing and distance < NEAR):
		_hidden = 12.0
		_lit = 0.0
	showing = _hidden <= 0.0 and distance > NEAR and distance < FAR
	_figure.visible = showing
	_wait -= delta
	if calling > 0.0:
		calling -= delta
		if not player.radio and not unmasked:
			unmasked = true
			_course.notice.emit("Radio coupée. La voix continue. Elle ne vient pas du canal.")
	elif _wait <= 0.0 and player.radio and distance < FAR:
		_wait = BETWEEN
		calling = CALL
		calls += 1
		_course.notice.emit(data.call)

func _aimed(player: CharacterBody3D) -> bool:
	var to: Vector3 = global_position + Vector3.UP * 1.2 - player.camera.global_position
	return (-player.camera.global_basis.z).angle_to(to) < deg_to_rad(20.0)

func _in_view(player: CharacterBody3D) -> bool:
	return player.camera.is_position_in_frustum(global_position + Vector3.UP * 1.2)

# --- E09 ------------------------------------------------------------------------

## Handsets off the hook hang from every ceiling of the place.
func _handsets() -> void:
	var carte: RefCounted = _course.carte
	var free: Array = carte.cells.get(".", [])
	var count: int = mini(data.get("ears", 14), free.size())
	for i in count:
		var cell: Vector3i = free[(i * free.size()) / count]
		var ear: Node3D = _course.architecture.stand("combine", Vector3.ZERO, 0.0)
		ear.reparent(self, false)
		var side: Vector2i = carte.leaning(cell)
		ear.position = carte.world(cell) + Vector3(side.x * 0.35 + 0.2, _course.architecture.height_of(cell.z) - 0.02, side.y * 0.35 + 0.2)
		ear.scale = Vector3(1.6, maxf(1.0, (_course.architecture.height_of(cell.z) - 2.15) / 1.6), 1.6)
		ear.set_meta("phase", i * 2.4)
		_ears.append(ear)

## True while the room hears someone; a cut radio and slow steps starve it.
static func heard(player: CharacterBody3D) -> bool:
	return player.radio or player.noise > HEARS

func _listen(delta: float, player: CharacterBody3D) -> void:
	attention = move_toward(attention, 1.0 if heard(player) and not _course.place.listen.anchors.all(_course.has_fact) else 0.0, delta * 0.6)
	for ear in _ears:
		var to: Vector3 = player.global_position - ear.global_position
		var far := Vector2(to.x, to.z).length()
		if far > 16.0:
			continue
		var pull := attention * clampf(1.0 - far / 16.0, 0.0, 1.0)
		ear.rotation.y = lerp_angle(ear.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 3.0 * attention))
		# They lean towards the sound, and hum when they have found it.
		ear.rotation.x = lerpf(sin(_clock * 0.7 + ear.get_meta("phase")) * 0.03, 0.34 * pull + sin(_clock * 23.0 + ear.get_meta("phase")) * 0.012 * attention, attention)

# --- E10 ------------------------------------------------------------------------

## The tower of faces, tied to its stations by cords that carry what feeds it.
func _choir() -> void:
	var mouth: Node3D = _course.architecture.get_node("Repere_e10")
	for part: MeshInstance3D in mouth.find_children("*", "MeshInstance3D", true, false):
		var flesh: StandardMaterial3D = part.material_override
		flesh.albedo_color = Color(2.0, 2.0, 2.0)
		flesh.emission_enabled = true
		flesh.emission = Color("ff5a2a")
		flesh.emission_energy_multiplier = 0.05
		_flesh.append(flesh)
	_figure = mouth
	for mark: String in data.links.split(""):
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color("3a1c16")
		glow.emission_enabled = true
		glow.emission = Color("ff6a32")
		glow.emission_energy_multiplier = 1.4
		var from: Vector3 = _course.carte.anchors[mark] + Vector3.UP * 1.5
		for i in 3:
			var to: Vector3 = mouth.position + Vector3((i - 1) * 0.7, 3.4 + i * 0.9, 0)
			var last := from
			for k in range(1, 13):
				var t := k / 12.0
				var next := from.lerp(to, t) + Vector3(sin(t * PI) * (i - 1) * 0.5, -sin(t * PI) * (0.3 + 0.35 * i), 0)
				var bit := MeshInstance3D.new()
				bit.mesh = _course.architecture._meshes["tube"]
				bit.material_override = glow
				bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(bit)
				var axis := (next - last).normalized()
				bit.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis)).scaled_local(Vector3(0.07 - i * 0.015, last.distance_to(next) * 1.04, 0.07 - i * 0.015)), (last + next) * 0.5)
				last = next
		_cords[mark] = glow

func _sing(delta: float) -> void:
	links = 0
	for mark: String in _cords:
		var cut: bool = not _course.offered(mark)
		links += int(not cut)
		_cords[mark].emission_energy_multiplier = move_toward(_cords[mark].emission_energy_multiplier, 0.0 if cut else 1.3 + sin(_clock * 3.0) * 0.5 + 1.5 * _course.wave(), delta * 3.0)
	var over: bool = _course.current_goal().is_empty()
	var force: float = 0.0 if over else (0.05 + 0.45 * _course.wave()) * (0.4 + 0.3 * links)
	for flesh in _flesh:
		flesh.emission_energy_multiplier = lerpf(flesh.emission_energy_multiplier, force, minf(1.0, delta * 4.0))
	# It draws breath before it pushes: the announcement can be seen from anywhere.
	var breath: float = 1.0 + (0.06 * _course.wave() + 0.012 * sin(_clock * 1.3)) * (0.0 if over else 1.0)
	_figure.scale = Vector3(breath, 2.0 - breath, breath)
