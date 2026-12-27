extends Node3D
## Alex's hands: what they hold, and how it answers to walking, looking, landing
## and working. Child of the camera. It only reads movement; it decides nothing.
signal impact
const SOUNDS := {
	"fire_axe": preload("res://assets/audio/gestes/hache.ogg"), "halligan": preload("res://assets/audio/gestes/levier.ogg"),
	"bolt_cutter": preload("res://assets/audio/gestes/coupe.ogg"), "extinguisher": preload("res://assets/audio/gestes/jet.ogg"),
	"draw": preload("res://assets/audio/gestes/sortie.ogg"), "torch": preload("res://assets/audio/gestes/torche.ogg")}
const LEVELS := {"fire_axe": -7.0, "halligan": -10.0, "bolt_cutter": -9.0, "draw": -21.0, "torch": -20.0}
const JET := -14.0
const Loadout = preload("res://scripts/loadout.gd")
const Surfaces = preload("res://scripts/surface_materials.gd")
const Assets = preload("res://scripts/rescue_asset_catalog.gd")
const MODEL := preload("res://content/descente/formes/mains.glb")
## The hands keep their size whatever field of view the player chose.
const VIEW_FOV := 62.0
## Drawn over walls they would otherwise sink into.
const NEARER := 0.12
const WRIST := Vector3(0.036, 0.007, 0.111)
const ELBOW := Vector3(0.36, -0.62, 0.06)
const RADIANS := PI / 180.0
## at: the hand. lean: the handle, in degrees. spin: the model about its handle.
## palm: the hand about the handle. grip: metres up the handle. second: the other hand. close: how far the fingers wrap.
const HELD := {
	"fire_axe": {"at": Vector3(0.25, -0.27, -0.50), "lean": Vector3(-38, 10, 2), "spin": -90.0, "palm": Vector3(18, 12, 0), "grip": Vector3(0.0, 0.26, 0.0), "second": -0.16, "close": 1.15},
	"halligan": {"at": Vector3(0.25, -0.26, -0.50), "lean": Vector3(-40, 10, 4), "spin": 180.0, "palm": Vector3(18, 12, 0), "grip": Vector3(0.0, 0.34, 0.0), "second": -0.20, "close": 1.15},
	"extinguisher": {"at": Vector3(0.23, -0.13, -0.52), "lean": Vector3(-6, 10, 4), "spin": 180.0, "palm": Vector3(80, 0, 0), "grip": Vector3(-0.005, 0.55, 0.0), "second": -0.30, "close": 0.82},
	"bolt_cutter": {"at": Vector3(0.22, -0.27, -0.48), "lean": Vector3(-42, 12, 14), "spin": 0.0, "palm": Vector3(18, 12, 0), "grip": Vector3(-0.09, 0.16, 0.0), "second": -0.10, "close": 1.15},
}
const TORCH := {"at": Vector3(-0.25, -0.24, -0.47), "lean": Vector3(-84, -4, 0), "palm": Vector3(20, -58, 0), "grip": Vector3(0.0, 0.10, 0.0)}
## Fingers, from straight to closed around a handle: how far each phalanx has
## turned, in degrees, and how the straight fingers fan out (see tools/build_hands.py). The last bone is the fingertip.
const CLOSED: Array[float] = [60.0, 145.0, 190.0, 190.0]
const FAN: Array[float] = [7.0, 2.0, -3.0, -9.0]
const THUMB_OPEN: Array[Vector3] = [Vector3(-0.012, 0.023, -0.027), Vector3(-0.010, 0.016, -0.039), Vector3(-0.007, 0.006, -0.032)]
const THUMB_CLOSED: Array[Vector3] = [Vector3(-0.50, 0.25, -0.83), Vector3(-0.80, -0.35, -0.48), Vector3(-0.25, -0.45, -0.86)]
## Where a thin handle runs through a tight fist.
const SEAT := Vector3(0.008, 0.0, -0.006)
## The same hand turned palm down, fingers ahead.
const FLAT := Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(0.048, -0.072, 0.012))
## One blow of the axe, seconds.
const BLOW := 0.62
const LANDS := 0.62

var reduced := false
## The torch hand is busy elsewhere: on the rope, or carrying.
var free_left := true
## The free hand stays on what it works at, bare of any tool.
var reaching := false
## Steps taken, in radians: the camera breathes on the same count.
var phase := 0.0
## Camera pitch of a blow or a landing. The owner applies it.
var kick := 0.0
var rig := Node3D.new()
var right := Node3D.new()
var left := Node3D.new()
var _item := Node3D.new()
var _torch := Node3D.new()
var _fists: Array[Node3D] = []
var _open: Node3D
var _tool := ""
## Its place in the hand: HELD, less what an alternative tool changes.
var _spec := {}
var _worn := Loadout.revision
var _next := ""
var _work := {}
var _raise := 0.0
var _torch_up := 0.0
var _both := 0.0
var _reach := 0.0
var _touch := 0.0
var _thrust := 0.0
var _pace := 0.0
var _run := 0.0
var _lag := Vector2.ZERO
var _lag_speed := Vector2.ZERO
var _dip := 0.0
var _dip_speed := 0.0
var _fall := 0.0
var _clock := 0.0
var _last := Transform3D.IDENTITY
var _seen := false
var _struck := false
var _skins := {}
var _glow := OmniLight3D.new()
var _hits := AudioStreamPlayer.new()
var _jet := AudioStreamPlayer.new()
## The thumb on the torch switch.
var _click := 0.0
var _lit := false
var _squeeze := 0.0

func _ready() -> void:
	name = "Mains"
	add_child(rig)
	for hand: Node3D in [right, left]:
		rig.add_child(hand)
	right.add_child(_item)
	left.add_child(_torch)
	for side: float in [1.0, -1.0]:
		var fist := glove(side)
		(right if side > 0.0 else left).add_child(fist)
		_fists.append(fist)
	_open = Node3D.new()
	_open.add_child(glove(1.0))
	_open.get_child(0).transform = FLAT
	rig.add_child(_open)
	_jet.stream = SOUNDS.extinguisher
	_jet.volume_db = -60.0
	add_child(_hits)
	add_child(_jet)
	var lamp := Assets.instantiate("rescue_flashlight")
	if lamp:
		_torch.add_child(lamp)
		lamp.position = -TORCH.grip
	_dress(self)
	# The beam starts ahead of the hands; what bounces back lights them.
	_glow.light_cull_mask = 4
	_glow.omni_range = 1.6
	_glow.light_specular = 0.2
	_glow.position = Vector3(-0.05, 0.22, -0.12)
	add_child(_glow)
	right.hide()
	_open.hide()
	_pose(0.0)

func _exit_tree() -> void:
	_hits.stop()
	_jet.stop()

func _sound(id: String) -> void:
	_hits.stream = SOUNDS[id]
	_hits.volume_db = LEVELS[id]
	_hits.pitch_scale = randf_range(0.93, 1.07)
	_hits.play()

## A glove around an upright handle at its origin, and the forearm behind it.
static func glove(side: float) -> Node3D:
	var hand: Node3D = MODEL.instantiate()
	for part: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		part.layers = 4
		part.material_override = _cloth()
	hand.scale.x = side
	hand.get_node("Arm").position = WRIST
	curl(hand, [1.0, 1.0, 1.0, 1.0], 1.0)
	return hand

static func _cloth() -> Material:
	var chosen := Loadout.gloves()
	if chosen:
		return chosen
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 0.82
	Surfaces.add_grain(skin, false)
	skin.uv1_scale = Vector3.ONE / 0.045
	skin.normal_scale = 0.5
	return skin

## Another tool, finish or pair of gloves was picked in the locker.
func _change() -> void:
	_worn = Loadout.revision
	for hand: Node3D in [_fists[0], _fists[1], _open]:
		for part: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
			part.material_override = _skin(_cloth())
	_take(_tool)

## Bends the fingers of a glove, index first, then the thumb: 0 straight, 1 closed.
static func curl(hand: Node3D, fingers: Array[float], thumb: float) -> void:
	var bones: Skeleton3D = hand.get_node("Skeleton3D")
	for i in 4:
		var fan := FAN[i] * RADIANS
		var axis := Vector3(0.0, cos(fan), sin(fan))
		var before := 0.0
		for j in 4:
			var angle := CLOSED[j] * RADIANS * fingers[i]
			var turn := Quaternion(axis, angle - before) if j > 0 else Quaternion(Vector3.UP, angle) * Quaternion(Vector3.RIGHT, -fan * clampf(fingers[i], 0.0, 1.0))
			bones.set_bone_pose_rotation(1 + i * 4 + j, turn)
			before = angle
	var held := Quaternion.IDENTITY
	for j in 3:
		var open := THUMB_OPEN[j].normalized()
		var turn := Quaternion(open, open.slerp(THUMB_CLOSED[j].normalized(), thumb))
		bones.set_bone_pose_rotation(17 + j, held.inverse() * turn)
		held = turn

## Points the forearm at an elbow given in the space of `body`.
static func bend(hand: Node3D, body: Node3D, elbow: Vector3) -> void:
	var arm: Node3D = hand.get_node("Arm")
	var toward := (hand.global_transform.affine_inverse() * (body.global_transform * elbow) - WRIST).normalized()
	arm.basis = Basis(Quaternion(Vector3.BACK, toward))

func hold(id: String) -> void:
	_next = id

## What the tool is doing: share done, whole duration. Nothing when idle.
func work(id: String, ratio := 0.0, duration := 1.0) -> void:
	_work = {} if id.is_empty() else {"ratio": ratio, "blows": maxi(1, roundi(duration / BLOW)), "duration": duration}

## The free hand goes to what Alex picks up or presses, and comes back.
func touch() -> void:
	_touch = 0.42

## Keeps the beam off the hands and lights them by its return.
func lit_by(lamp: SpotLight3D) -> void:
	lamp.light_cull_mask &= ~4
	if lamp.visible != _lit:
		_lit = lamp.visible
		_click = 0.24
		if _seen: _sound("torch")
	_glow.light_color = lamp.light_color
	_glow.light_energy = 0.42 if lamp.visible else 0.07

func dip() -> float:
	return _dip

func thrust() -> void:
	_thrust = 1.0
	if LEVELS.has(_tool): _sound(_tool)

func _process(delta: float) -> void:
	if _worn != Loadout.revision:
		_change()
	if delta <= 0.0 or not is_inside_tree():
		return
	_clock += delta
	_measure(delta)
	_pose(delta)

func _measure(delta: float) -> void:
	var now := (get_parent() as Node3D).global_transform.orthonormalized()
	if not _seen or now.origin.distance_to(_last.origin) > 1.5:
		_last = now
		_seen = true
		return
	var moved := now.origin - _last.origin
	var turn := (_last.basis.inverse() * now.basis).get_euler()
	_last = now
	var flat := Vector2(moved.x, moved.z).length() / delta
	_pace = lerpf(_pace, minf(flat, 7.0), 1.0 - exp(-10.0 * delta))
	_run = move_toward(_run, 1.0 if _pace > 4.9 else 0.0, delta * 4.0)
	phase = fmod(phase + minf(flat, 7.0) * delta * 1.35, TAU * 8.0)
	# Hands trail the look, then catch up with a little overshoot.
	var pull := (Vector2(turn.y, turn.x) / delta * -0.016).limit_length(0.075)
	_lag_speed += ((pull - _lag) * 170.0 - _lag_speed * 17.0) * minf(delta, 0.033)
	_lag += _lag_speed * minf(delta, 0.033)
	# A fall that stops drives the hands down.
	var drop := moved.y / delta
	if _fall < -2.2 and drop > -0.6:
		_dip_speed += clampf(_fall * 0.16, -1.3, 0.0)
		_fall = 0.0
	_fall = minf(drop, lerpf(_fall, drop, 1.0 - exp(-14.0 * delta))) if drop < 0.0 else lerpf(_fall, 0.0, 1.0 - exp(-14.0 * delta))
	_dip_speed += (-_dip * 150.0 - _dip_speed * 15.0) * minf(delta, 0.033)
	_dip += _dip_speed * minf(delta, 0.033)

func _pose(delta: float) -> void:
	var calm := 0.0 if reduced else 1.0
	# Out with one tool before the next.
	var busy := reaching or _touch > 0.0
	var wants: bool = _next == _tool and not _tool.is_empty() and not busy
	_raise = move_toward(_raise, 1.0 if wants else 0.0, delta * (3.4 if wants else 7.0))
	if _raise <= 0.0 and _next != _tool:
		_take(_next)
	var idle := Vector3(sin(_clock * 0.9) * 0.0022, sin(_clock * 1.7) * 0.0035, 0.0)
	var amount := clampf(_pace / 3.7, 0.0, 1.5)
	var step := Vector3(sin(phase) * 0.011, -absf(cos(phase)) * 0.013 + 0.006, 0.0) * amount
	rig.position = (idle + step + Vector3(_lag.x, _lag.y, 0.0) * 0.55 + Vector3(0.0, _dip, 0.0)) * calm
	rig.rotation = Vector3(_lag.y * 0.9 + _dip * 0.8, _lag.x * 1.1, -_lag.x * 0.8 + sin(phase) * 0.012 * amount) * calm
	kick = move_toward(lerpf(kick, 0.0, 1.0 - exp(-9.0 * delta)), 0.0, delta * 0.002)

	var working := not _work.is_empty() and _raise > 0.5
	_both = move_toward(_both, 1.0 if working else 0.0, delta * 6.0)
	_thrust = move_toward(_thrust, 0.0, delta * 3.2)
	if not _tool.is_empty():
		var spec := _spec
		var rest := Transform3D(Basis.from_euler(spec.lean * RADIANS), spec.at)
		var act := _gesture(working)
		var shove := sin(_thrust * PI) * (0.4 if reduced else 1.0)
		act.push += Vector3(-0.10, 0.09, -0.24) * shove
		act.turn += Vector3(0.0, 0.0, 0.7) * shove
		# Running, the tool crosses the chest and points down.
		var run := _run * calm * (1.0 - _both)
		act.push += Vector3(0.02, 0.0, 0.02) * run
		act.turn += Vector3(-0.42, 0.10, 0.16) * run
		var shoulder := Vector3(0.22, -0.30, 0.10)
		var swing := Transform3D(Basis.from_euler(act.turn), shoulder) * Transform3D(Basis.IDENTITY, -shoulder)
		var drawn := 1.0 - pow(1.0 - _raise, 3.0)
		right.transform = Transform3D(Basis.from_euler(Vector3(-0.9, 0.2, -0.3) * (1.0 - drawn)), Vector3(0.08, -0.46, 0.12) * (1.0 - drawn) + act.push) * swing * rest

	# The torch goes down, then the same hand comes up on the handle.
	_torch_up = move_toward(_torch_up, 1.0 if free_left else 0.0, delta * 4.5)
	left.visible = _torch_up > 0.0
	var second: bool = _both > 0.5 and not _tool.is_empty()
	_torch.visible = not second
	if second:
		var hold_at := right.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, _spec.second, 0.0))
		left.transform = Transform3D(Basis.IDENTITY, Vector3(-0.12, -0.34, 0.10) * (1.0 - _ease(_both * 2.0 - 1.0))) * hold_at
		_fists[1].transform = _in_hand(-1.0, _spec.palm, _spec.close)
	else:
		var away := maxf(_ease(_both * 2.0), 1.0 - _ease(_torch_up))
		var sprint := _run * calm
		left.transform = Transform3D(Basis.from_euler(Vector3(-0.5 * away + 0.10 * sprint, 0.0, 0.0)), Vector3(-0.06, -0.42, 0.10) * away + Vector3(0.02, -0.04 + sin(phase + 1.0) * 0.012, 0.03) * sprint) * Transform3D(Basis.from_euler(TORCH.lean * RADIANS), TORCH.at)
		_fists[1].transform = _in_hand(-1.0, TORCH.palm)

	_touch = maxf(0.0, _touch - delta)
	_reach = move_toward(_reach, 1.0 if busy else 0.0, delta * 5.0)
	right.visible = _raise > 0.0 and not _tool.is_empty()
	_open.visible = _reach > 0.02
	if _open.visible:
		var out := _ease(_reach)
		var press := sin(_clock * 6.0) * 0.006 * calm if reaching else 0.0
		_open.transform = Transform3D(Basis.from_euler(Vector3(0.35 - 0.10 * out, 0.22, 0.10)), Vector3(0.24, -0.62, -0.22).lerp(Vector3(0.13, -0.17, -0.50 + press), out))
		bend(_open.get_child(0), rig, ELBOW)
	_close(delta, working, second)
	bend(_fists[0], rig, ELBOW)
	bend(_fists[1], rig, ELBOW * Vector3(-1, 1, 1))

## What the fingers do: they close on what arrives, loosen as a blow is drawn
## back, tighten as it lands, and never stay quite still.
func _close(delta: float, working: bool, second: bool) -> void:
	_squeeze = move_toward(_squeeze, 0.0, delta * 4.0)
	_click = maxf(0.0, _click - delta)
	var alive := 0.0 if reduced else 1.0
	var close: float = _spec.close if not _tool.is_empty() else 1.0
	var grip := lerpf(0.55, close, _ease(_raise * 2.0 - 0.9)) + _squeeze * 0.05
	var index := grip
	if working and _tool == "fire_axe":
		grip -= 0.10 * alive * maxf(0.0, sin(fposmod(_work.ratio * _work.blows, 1.0) / 0.46 * PI)) if fposmod(_work.ratio * _work.blows, 1.0) < 0.46 else 0.0
		index = grip
	elif _tool == "extinguisher":
		grip += 0.16 if working else 0.0
		index = grip
	elif not working:
		index -= 0.22 * alive * pow(maxf(0.0, sin(_clock * 0.83)), 24.0)
	curl(_fists[0], [index, grip, grip, grip - 0.03], minf(grip, 1.0))
	if second:
		var arrived := lerpf(0.35, close, _ease((_both - 0.55) / 0.40))
		curl(_fists[1], [arrived, arrived, arrived, arrived], minf(arrived, 1.0))
	else:
		var let_go := 0.40 * _ease(_both * 2.0)
		var beat := 0.12 * alive * pow(maxf(0.0, sin(_clock * 0.61 + 2.0)), 24.0)
		curl(_fists[1], [0.94 - let_go - beat, 0.94 - let_go, 0.94 - let_go, 0.92 - let_go], 0.70 - let_go + 0.30 * sin(_click / 0.24 * PI))
	if _open.visible:
		# Straight on the way out, closing on the thing once there.
		var take := 0.10 + 0.55 * _ease((0.30 - _touch) / 0.20) if _touch > 0.0 else 0.16
		var each: Array[float] = []
		for i in 4:
			each.append(take + (0.10 * alive * sin(_clock * 7.0 + i * 1.3) if reaching else 0.0) + 0.03 * i)
		curl(_open.get_child(0), each, take + 0.1)
	var spraying := working and _tool == "extinguisher"
	if spraying and not _jet.playing: _jet.play()
	_jet.volume_db = move_toward(_jet.volume_db, JET if spraying else -60.0, delta * (400.0 if spraying else 160.0))
	if _jet.playing and _jet.volume_db <= -59.0: _jet.stop()

## How each tool works, as a push and a turn about the shoulder.
func _gesture(working: bool) -> Dictionary:
	var push := Vector3.ZERO
	var turn := Vector3.ZERO
	if working:
		var ratio: float = _work.ratio
		var much := 0.35 if reduced else 1.0
		match _tool:
			"fire_axe":
				var beat := fposmod(ratio * _work.blows, 1.0)
				var swing := 0.0
				if beat < 0.46:
					swing = _ease(beat / 0.46) * 0.70
				elif beat < LANDS:
					swing = lerpf(0.70, -0.46, pow((beat - 0.46) / (LANDS - 0.46), 2.0))
				else:
					swing = -0.46 * (1.0 - _ease((beat - LANDS - 0.10) / (0.90 - LANDS)))
				turn = Vector3(swing, -swing * 0.22, swing * 0.30) * much
				push = Vector3(-0.06, 0.03 - minf(swing, 0.0) * 0.34, minf(swing, 0.0) * 0.20) * much
				_land(beat >= LANDS and beat < 0.9)
			"halligan":
				# Drive the fork in, then lean on it until something gives.
				var bite := _ease(ratio / 0.22)
				var lean := _ease((ratio - 0.22) / 0.78)
				var heave := sin(maxf(ratio - 0.22, 0.0) * _work.duration * 5.2)
				push = Vector3(-0.07, 0.13 - lean * 0.04, -0.12 * bite) * much
				turn = Vector3(-0.30 * bite + lean * 0.16, 0.10 * lean, -0.34 * lean - heave * 0.09) * much
				_land(heave > 0.92)
			"bolt_cutter":
				var close := _ease(ratio * 1.1)
				push = Vector3(-0.08, 0.13, -0.10 + 0.03 * close) * much
				turn = Vector3(-0.22, 0.0, sin(_clock * 31.0) * 0.016 * close - 0.12 * close) * much
				_land(ratio > 0.93)
			"extinguisher":
				push = Vector3(-0.08, 0.05 + sin(_clock * 43.0) * 0.0025, 0.02 + sin(_clock * 57.0) * 0.003) * much
				turn = Vector3(-0.12 + sin(_clock * 2.3) * 0.03, sin(_clock * 1.6) * 0.10, 0.0) * much
	else:
		_struck = false
	return {"push": push, "turn": turn}

func _land(now: bool) -> void:
	if now and not _struck:
		impact.emit()
		_squeeze = 1.0
		_sound(_tool)
		if not reduced:
			kick = -0.022
	_struck = now

func _take(id: String) -> void:
	_tool = id
	for old in _item.get_children():
		old.free()
	if id.is_empty():
		return
	var model := Loadout.instantiate(id)
	if model == null:
		return
	_sound("draw")
	var other := Loadout.tool(id)
	_spec = HELD[id].merged(other, true)
	var spec := _spec
	var offset := Vector3.ZERO if other.has("model") else Assets.grip_offset(id) * Vector3(1, 0, 1)
	var around := Basis(Vector3.UP, spec.spin * RADIANS)
	_item.add_child(model)
	model.transform = Transform3D(around, -(around * (spec.grip + (offset if spec.grip.x == 0.0 else Vector3.ZERO))))
	_fists[0].transform = _in_hand(1.0, spec.palm, spec.close)
	_dress(_item)

func _in_hand(side: float, palm: Vector3, close := 1.0) -> Transform3D:
	var turn := Basis.from_euler(palm * RADIANS) * Basis.from_scale(Vector3(side, 1, 1))
	return Transform3D(turn, turn * -SEAT if close > 1.0 else Vector3.ZERO)

static func _ease(t: float) -> float:
	return smoothstep(0.0, 1.0, t)

## Every surface in hand gets its own near range and field of view.
func _dress(node: Node) -> void:
	if node is MeshInstance3D:
		node.layers = 4
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if node.material_override:
			node.material_override = _skin(node.material_override)
		else:
			for surface in node.mesh.get_surface_count():
				node.set_surface_override_material(surface, _skin(node.get_active_material(surface)))
	for child in node.get_children():
		_dress(child)

func _skin(from: Material) -> Material:
	if from is ShaderMaterial and from.shader == Loadout.FINISH:
		from.set_shader_parameter("lens", VIEW_FOV)
		from.set_shader_parameter("nearer", NEARER)
		from.set_shader_parameter("pace", 0.0 if reduced else 1.0)
	if not from is BaseMaterial3D:
		return from
	if not _skins.has(from):
		var worn: BaseMaterial3D = from.duplicate()
		worn.use_z_clip_scale = true
		worn.z_clip_scale = NEARER
		worn.use_fov_override = true
		worn.fov_override = VIEW_FOV
		_skins[from] = worn
	return _skins[from]
