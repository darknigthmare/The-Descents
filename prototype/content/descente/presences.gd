extends Node3D
## The three presences that have no body to fight: the Answerer (E02), the room
## that listens (E09) and the low Choir (E10). None is a menace.gd threat: they
## never chase and never strike. Each shows, all the time, the rule that beats it.
## Values: docs/ENNEMIS_STATISTIQUES.md.
const Geometry = preload("res://scripts/presentation_geometry.gd")
const NAMES := {"E02": "LE RÉPONDANT", "E09": "LA CHAMBRE QUI ÉCOUTE", "E10": "LE CHŒUR BAS", "F01": "LA COLONIE", "F02": "LA ROUE"}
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
## E10: the faces, in three groups that never quite sing together.
var _voices: Array[MeshInstance3D] = []
## F01: 0 asleep, 1 in the air. They warn at a third.
var stir := 0.0
var flying := 0.0
var _swarm: MultiMesh
var _warned := false
## F01 and F02 are heard before they are seen.
var _heard: Array[AudioStreamPlayer3D] = []

func setup(presence: Dictionary, course: Node3D) -> void:
	kind = presence.id
	data = presence
	_course = course
	name = kind
	match kind:
		"E02": _voice()
		"E09": _handsets()
		"E10": _choir()
		"F01": _colony()
		"F02": _wheel()

func tick(delta: float, player: CharacterBody3D) -> void:
	_clock += delta
	match kind:
		"E02": _answer(delta, player)
		"E09": _listen(delta, player)
		"E10": _sing(delta)
		"F01": _roost(delta, player)
		"F02": _spin(delta)

## A loop held in place. Its group is silenced with the menus (chapitre.gd).
func _loop(stream: AudioStream, at: Vector3, reach: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.unit_size = 4.0
	sound.max_distance = reach
	sound.volume_db = -60.0
	sound.position = at
	sound.autoplay = true
	sound.add_to_group("boucles")
	add_child(sound)
	_heard.append(sound)

func _exit_tree() -> void:
	for sound in _heard: sound.stop()

# --- E02 ------------------------------------------------------------------------

const ECHO := preload("res://shaders/answerer.gdshader")
var _echo: Array[ShaderMaterial] = []
var _here := 0.0

## Someone stands where the voice comes from, always with his back turned: a
## recording of him, with gaps, no eyes and no features.
func _voice() -> void:
	_stage(_course.architecture)
	position = _course.carte.anchors[data.at] + Vector3(data.offset[0], 0, data.offset[1])
	_figure.rotation.y = float(data.get("turn", 0.0))
	_figure.visible = false

func _stage(workshop: Node) -> void:
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(data.get("cloth", "e0b13c"))
	_figure = Geometry.human(workshop, self, Vector3.ZERO, cloth, false, data.look)
	_figure.scale = Vector3.ONE * float(data.get("size", 1.0))
	_figure.get_node("Body/Head").set_process(false)
	for mesh: MeshInstance3D in _figure.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, _recording(mesh.mesh.surface_get_material(i).resource_name, mesh.get_surface_override_material(i)))

func _recording(part: String, worn: Material) -> ShaderMaterial:
	var kind_of := part.get_slice("_", 0)
	var copy := ShaderMaterial.new()
	copy.shader = ECHO
	copy.set_shader_parameter("tall", 1.7 * _figure.scale.y)
	if kind_of in ["oeil", "cils", "sourcils"]:
		copy.set_shader_parameter("absent", 1.0)
	elif worn is ShaderMaterial and worn.get_shader_parameter("picture") != null:
		copy.set_shader_parameter("picture", worn.get_shader_parameter("picture"))
		var skin := kind_of == "peau"
		copy.set_shader_parameter("dye", worn.get_shader_parameter("tone" if skin else "dye"))
		copy.set_shader_parameter("light", 1.0 if skin else worn.get_shader_parameter("light"))
		copy.set_shader_parameter("tinted", 0.0 if skin else 1.0)
		copy.set_shader_parameter("painted", 1.0 if kind_of == "habit" else 0.0)
		copy.set_shader_parameter("cut_out", 1.0 if kind_of == "cheveux" else 0.0)
		copy.set_shader_parameter("blank", 1.0 if skin else 0.0)
	else:
		copy.set_shader_parameter("dye", Color("8a857a"))
	_echo.append(copy)
	return copy

## It comes and goes in bands; while it calls, the head turns further than a neck does.
func _flicker(delta: float) -> void:
	_here = move_toward(_here, 1.0 if showing else 0.0, delta * 2.2)
	var loud := clampf(calling, 0.0, 1.0) * (0.55 + 0.45 * sin(_clock * 13.0) * sin(_clock * 5.3))
	for copy in _echo:
		copy.set_shader_parameter("here", _here)
		copy.set_shader_parameter("voice", loud)
	var head: Node3D = _figure.get_node("Body/Head")
	head.rotation.y = move_toward(head.rotation.y, 2.3 if calling > 0.0 else 0.0, delta * 0.7)
	_figure.visible = _here > 0.0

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
		_flicker(delta)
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
	_flicker(delta)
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
		if part.get_blend_shape_count() > 0:
			_voices.append(part)
		flesh.emission_enabled = true
		# The light is in the cracks of the trunk; the faces only take a little of it.
		flesh.emission = Color("ff5a2a") if part.get_blend_shape_count() == 0 else Color("1a0804")
		if part.get_blend_shape_count() == 0:
			flesh.emission_texture = preload("res://assets/materials/betes/cuir_braise.png")
			flesh.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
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
	var force: float = 0.0 if over else (0.4 + 3.2 * _course.wave()) * (0.4 + 0.3 * links)
	for flesh in _flesh:
		flesh.emission_energy_multiplier = lerpf(flesh.emission_energy_multiplier, force, minf(1.0, delta * 4.0))
	for i in _voices.size():
		var open: float = 0.0 if over else clampf(0.22 + 0.16 * sin(_clock * (1.1 + 0.23 * i) + i * 2.1) + 0.62 * _course.wave(), 0.0, 0.94)
		_voices[i].set_blend_shape_value(0, lerpf(_voices[i].get_blend_shape_value(0), open * (0.4 + 0.2 * links), minf(1.0, delta * 5.0)))
	# It draws breath before it pushes: the announcement can be seen from anywhere.
	var breath: float = 1.0 + (0.06 * _course.wave() + 0.012 * sin(_clock * 1.3)) * (0.0 if over else 1.0)
	_figure.scale = Vector3(breath, 2.0 - breath, breath)

# --- F01, the colony ---------------------------------------------------------------

const BATS := 60
const FLIGHT := 9.0

## Animals, not a threat: they sleep, and leave when woken. Two folded wings each.
func _colony() -> void:
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for corner: Vector3 in [Vector3(0, 0, 0.09), Vector3(side * 0.24, 0.03, 0.05), Vector3(0, 0, -0.10), Vector3(side * 0.24, 0.03, 0.05), Vector3(side * 0.17, 0.0, -0.10), Vector3(0, 0, -0.10)]:
			skin.add_vertex(corner)
	skin.generate_normals()
	_swarm = MultiMesh.new()
	_swarm.transform_format = MultiMesh.TRANSFORM_3D
	_swarm.mesh = skin.commit()
	_swarm.instance_count = BATS
	var node := MultiMeshInstance3D.new()
	node.multimesh = _swarm
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color("2b211d")
	fur.roughness = 1.0
	fur.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = fur
	node.custom_aabb = AABB(Vector3(-9, -4, -9), Vector3(18, 9, 18))
	add_child(node)
	position = _course.carte.anchors[data.at] + Vector3.UP * (minf(_course.architecture.height_of(0), 3.6) - 0.35)
	_loop(preload("res://assets/audio/gestes/colonie.ogg"), Vector3.ZERO, 22.0)
	_loop(preload("res://assets/audio/gestes/ailes.ogg"), Vector3.ZERO, 40.0)
	_pose_colony()

func _roost(delta: float, player: CharacterBody3D) -> void:
	var to: Vector3 = global_position - player.camera.global_position
	var near := Vector2(to.x, to.z).length()
	if flying > 0.0:
		flying -= delta
		# In the middle of them nobody keeps a light on.
		if near < 6.0 and flying > FLIGHT - 5.0:
			player.lamp.visible = false
		if flying <= 0.0:
			stir = 0.0
			_warned = false
	else:
		var lit: bool = player.lamp.visible and near < 10.0 and (-player.camera.global_basis.z).angle_to(to) < deg_to_rad(30.0)
		var loud: bool = player.noise > 1.2 and near < 8.0
		stir = move_toward(stir, 1.0 if lit or loud else 0.0, delta * (0.55 if lit or loud else 0.3))
		if stir > 0.33 and not _warned:
			_warned = true
			_course.notice.emit("Au-dessus, le plafond bruisse. Baissez la lampe, marchez.")
		elif stir <= 0.0:
			_warned = false
		if stir >= 1.0:
			flying = FLIGHT
			if near < 7.0:
				_course._hurt(4.0, "Le plafond entier se décroche. Des ailes partout, puis plus de lumière.")
	# The rustle swells as they stir: it can be heard before the ceiling moves.
	_heard[0].volume_db = move_toward(_heard[0].volume_db, -60.0 if flying > 0.0 else lerpf(-24.0, -4.0, stir), delta * 60.0)
	_heard[1].volume_db = move_toward(_heard[1].volume_db, 2.0 - 5.0 * absf(flying / FLIGHT - 0.6) if flying > 0.6 else -60.0, delta * (240.0 if flying > 0.6 else 60.0))
	_pose_colony()

func _pose_colony() -> void:
	var out := sin(clampf(flying / FLIGHT, 0.0, 1.0) * PI)
	for i in BATS:
		var angle := i * 2.399
		var spread := 0.12 * sqrt(float(i)) * 1.6
		var hung := Vector3(cos(angle) * spread, sin(i * 1.7) * 0.06, sin(angle) * spread)
		var turn := _clock * (2.6 + 0.02 * i) + angle
		var loose := Vector3(cos(turn) * (2.0 + 0.07 * i), -0.9 + sin(_clock * 3.1 + i) * 0.7, sin(turn) * (2.0 + 0.05 * i))
		var asleep := Basis.from_euler(Vector3(-PI * 0.5, angle, 0)) * Basis.from_scale(Vector3(0.45, 1, 1))
		var beat := 1.0 - 0.6 * absf(sin(_clock * 21.0 + i))
		var awake := Basis(Vector3.UP, -turn) * Basis.from_scale(Vector3(beat, 1, 1))
		var shiver := Vector3(sin(_clock * 31.0 + i), 0, cos(_clock * 27.0 + i)) * 0.015 * stir
		_swarm.set_instance_transform(i, Transform3D(awake if out > 0.05 else asleep, hung.lerp(loose, minf(1.0, out * 1.6)) + shiver))

# --- F02, the wheel ----------------------------------------------------------------

## Six pushes, then six seconds of rest: what shook the mountain, in plain sight.
func _wheel() -> void:
	_figure = _course.architecture.get_node("Repere_rotor").find_child("Wheel", true, false)
	_loop(preload("res://assets/audio/gestes/roue.ogg"), to_local(_figure.global_position) + Vector3.UP * 1.7, 90.0)
	_heard[0].unit_size = 9.0

func _spin(delta: float) -> void:
	var push := 0.0
	for entry in _course._hazards:
		if entry.data.look == "secousse":
			push = [0.12, 0.45, 1.0][entry.phase]
	_lit = move_toward(_lit, 0.0 if _course.has_fact(data.stop) else push, delta * 0.5)
	_heard[0].volume_db = linear_to_db(maxf(_lit, 0.001)) + 2.0
	_heard[0].pitch_scale = 0.55 + 0.6 * _lit
	var hub := Vector3(0, 1.7, 0)
	_hidden += delta * _lit * 3.2
	_figure.transform = Transform3D(Basis(Vector3.BACK, _hidden), hub - Basis(Vector3.BACK, _hidden) * hub)
