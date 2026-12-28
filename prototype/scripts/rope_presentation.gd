extends Node3D
class_name DescentRopePresentation
## Camera-space descender and gloved hands. Sampling has no gameplay effects.

const Hands = preload("res://scripts/mains.gd")
const Catalog := preload("res://scripts/rescue_asset_catalog.gd")
const SLIDE := preload("res://assets/audio/gestes/corde.ogg")
var _rope := AudioStreamPlayer.new()
## How fast the strand runs, forgotten as soon as nobody says so any more.
var _running := 0.0
var lever: Node3D
var left_hand: Node3D
var right_hand: Node3D
var indicator: MeshInstance3D
var metal: StandardMaterial3D
var orange: StandardMaterial3D
var safe: StandardMaterial3D
var strand: ShaderMaterial

func _ready() -> void:
	name = "RopeHandsAndDescender"
	metal = _material(Color("8b979a"), 0.85)
	metal.roughness = 0.34
	orange = _material(Color("e1a15d"), 0.0)
	safe = _material(Color("65d1ba"), 0.15)
	strand = ShaderMaterial.new()
	strand.shader = preload("res://shaders/rope_sheath.gdshader")
	# The descending strand crosses the device, separate from the rescue hoist.
	_strand(Vector3(0.08, 1.6, -0.51), Vector3(0.08, -1.4, -0.51), 0.0095)
	# The strand goes round the sheave: it leaves a visible loop on the near side.
	for turn: Array in [[Vector3(0.080, -0.255, -0.505), Vector3(0.105, -0.300, -0.488)], [Vector3(0.105, -0.300, -0.488), Vector3(0.080, -0.345, -0.488)], [Vector3(0.080, -0.345, -0.488), Vector3(0.052, -0.375, -0.505)]]:
		_strand(turn[0], turn[1], 0.0085)
	_model("descender", Vector3(0.08, -0.405, -0.498))
	_model("carabiner", Vector3(0.08, -0.500, -0.506))
	# A brake handle that swings on its axle: flat steel, then a rubber grip.
	lever = Node3D.new()
	lever.position = Vector3(0.115, -0.31, -0.476)
	add_child(lever)
	_round(lever, Vector3(0, 0, -0.010), Vector3(0, 0, 0.012), 0.013, metal)
	_round(lever, Vector3(0.0, 0.002, 0.003), Vector3(0.044, 0.018, 0.005), 0.0055, metal)
	_round(lever, Vector3(0.038, 0.016, 0.005), Vector3(0.108, 0.030, 0.008), 0.0095, orange)
	indicator = _round(self, Vector3(0.065, -0.285, -0.484), Vector3(0.065, -0.285, -0.478), 0.0085, safe)
	# One hand guides the strand above, the other brakes it below.
	left_hand = _hand(Vector3(0.08, -0.13, -0.51), -1.0, Vector3(0.25, -0.35, 0.0))
	right_hand = _hand(Vector3(0.085, -0.44, -0.50), 1.0, Vector3(0.45, 0.40, 0.0))
	position.y = 0.09
	_rope.stream = SLIDE
	add_child(_rope)
	hide()

func _process(delta: float) -> void:
	_running = move_toward(_running, 0.0, delta * 12.0)
	if _running < 0.05:
		_rope.stop()
		return
	_rope.volume_db = -30.0 + 12.0 * minf(1.0, _running / 2.5)
	_rope.pitch_scale = 0.75 + 0.14 * _running
	if not _rope.playing: _rope.play()

func _exit_tree() -> void:
	_rope.stop()

func _material(color: Color, metallic_value: float) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.metallic = metallic_value
	result.roughness = 0.72
	return result

func _hand(point: Vector3, side: float, palm: Vector3) -> Node3D:
	var hand := Node3D.new()
	hand.position = point
	add_child(hand)
	var worn := Hands.glove(side)
	worn.basis = Basis.from_euler(palm) * Basis.from_scale(Vector3(side, 1, 1))
	worn.position = worn.basis * Vector3(-0.010, 0.0, 0.003)
	hand.add_child(worn)
	return hand

func _model(id: String, at: Vector3) -> void:
	var item := Catalog.instantiate(id)
	item.position = at
	add_child(item)
	for part: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A bar with rounded ends.
func _round(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var shape := CapsuleMesh.new()
	shape.radius = radius
	shape.height = maxf(a.distance_to(b) + radius, radius * 2.0)
	shape.radial_segments = 20
	shape.rings = 6
	instance.mesh = shape
	instance.material_override = material
	instance.position = (a + b) * 0.5
	instance.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

## A woven sheath: its plait runs past the hands with the rope.
func _strand(a: Vector3, b: Vector3, radius: float) -> void:
	_round(self, a, b, radius, strand)

func sample(state: Dictionary, reduced_motion: bool) -> void:
	visible = bool(state.get("active", false))
	if not visible or not is_instance_valid(lever):
		return
	var locked: bool = bool(state.get("locked", false))
	var speed_value: float = clampf(float(state.get("speed", 0.0)), 0.0, 4.2)
	lever.rotation.z = 0.0 if locked else speed_value * 0.10
	indicator.material_override = safe if locked or speed_value < 0.08 else orange
	var motion: float = 0.0 if reduced_motion else sin(float(state.get("deployed", 0.0)) * 5.0) * 0.012 * minf(speed_value, 1.0)
	strand.set_shader_parameter("paid_out", float(state.get("deployed", 0.0)))
	left_hand.position.y = -0.13 + motion
	right_hand.position.y = -0.44 - motion * 0.5
	_running = maxf(_running, speed_value)
	# The guide hand lets the strand run; the brake hand tightens to stop it.
	var loose := 0.0 if locked else minf(1.0, speed_value)
	var guide := 1.30 - 0.14 * loose
	var brake := 1.32 - 0.12 * loose
	Hands.curl(left_hand.get_child(0), [guide, guide, guide, guide], minf(guide, 1.0))
	Hands.curl(right_hand.get_child(0), [brake, brake, brake, brake], minf(brake, 1.0))
	Hands.bend(left_hand.get_child(0), self, Vector3(-0.30, -0.55, 0.05))
	Hands.bend(right_hand.get_child(0), self, Vector3(0.38, -0.85, 0.02))
