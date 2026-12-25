extends "res://content/a16/explorateur.gd"
## Alex below the 15: crouching, running, a radio that can betray, and wounds.
const RUN := 5.8
const CREEP := 1.7
const STAND := 1.72
const LOW := 0.95
var health := 100.0
var radio := true
var crouched := false
## 0 silent, 0.5 creeping, 1 walking, 1.6 running. What the burrowers feel.
var noise := 0.0
var wading := false
## 0 still, 1 thrown down: what a rope bridge makes of each step.
var sway := 0.0
## Set by the tests, which have no keyboard.
var force_low := false
var _shape: CollisionShape3D
var _descender: Node3D

func _ready() -> void:
	super()
	_shape = get_child(0)
	# Out of the walls' layer: lines of sight must not stop on Alex himself.
	collision_layer = 4
	collision_mask = 3
	lamp.spot_range = 22.0
	lamp.light_energy = 3.2

## Hands on the strand: `at` metres down it, `speed` metres a second.
func hang(active: bool, at := 0.0, speed := 0.0) -> void:
	on_line = active
	if active and _descender == null:
		_descender = preload("res://scripts/rope_presentation.gd").new()
		camera.add_child(_descender)
	if _descender:
		_descender.sample({"active": active, "deployed": at, "speed": speed}, hands.reduced)

func walk(delta: float) -> void:
	var pads := Input.get_connected_joypads()
	var wants: bool = force_low or _key([KEY_CTRL, KEY_C]) > 0.0 or (not pads.is_empty() and Input.is_joy_button_pressed(pads[0], JOY_BUTTON_B))
	var running: bool = not wants and (_key([KEY_SHIFT]) > 0.0 or (not pads.is_empty() and Input.is_joy_button_pressed(pads[0], JOY_BUTTON_LEFT_STICK)))
	if wants != crouched and (wants or _room_to_stand()):
		crouched = wants
		_shape.shape.height = LOW if crouched else STAND
		_shape.position.y = _shape.shape.height * 0.5 + 0.025
	camera.position.y = move_toward(camera.position.y, 0.78 if crouched else 1.58, delta * 4.5)
	pace = CREEP if crouched else (RUN if running else WALK_SPEED)
	if wading:
		pace *= 0.62
	var before := position
	super(delta)
	var speed := Vector2(position.x - before.x, position.z - before.z).length() / maxf(delta, 0.001)
	noise = 0.0 if speed < 0.3 else (0.5 if speed < 2.0 else (1.0 if speed < 4.6 else 1.6))
	if wading and noise > 0.0:
		noise = minf(1.6, noise + 0.3)

func _room_to_stand() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.30
	body.height = STAND
	query.shape = body
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (STAND * 0.5 + 0.06))
	query.collision_mask = 1
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
