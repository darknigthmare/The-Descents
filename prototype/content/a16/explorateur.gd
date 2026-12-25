extends CharacterBody3D

const WALK_SPEED := 4.15
const LOOK_SPEED := 0.00215
const ORIGIN := Vector3(-13.0, 0.07, 16.0)
const Hands = preload("res://scripts/mains.gd")
var camera := Camera3D.new()
var hands: Node3D = Hands.new()
var on_line := false
var lamp := SpotLight3D.new()
var pitch := 0.0
var pace := WALK_SPEED
var comfort_fov := 72.0
var sensitivity := 1.0
var invert_y := false

func _ready() -> void:
	name = "Alex"
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.72
	collision.shape = capsule
	collision.position.y = capsule.height / 2.0 + 0.025
	add_child(collision)
	camera.position.y = 1.58
	camera.fov = 72.0
	add_child(camera)
	camera.current = true
	lamp.spot_range = 17.0
	lamp.spot_angle = 27.0
	lamp.spot_attenuation = 0.78
	lamp.light_color = Color("f8edd2")
	lamp.light_energy = 2.0
	lamp.position = Vector3(-0.20, -0.14, -0.28)
	lamp.visible = false
	camera.add_child(lamp)
	hands.free_left = false
	camera.add_child(hands)
	floor_snap_length = 0.28
	floor_max_angle = deg_to_rad(46)
	position = ORIGIN
	rotation.y = 0.28

func apply_comfort(settings: Dictionary) -> void:
	sensitivity = settings.mouse_sensitivity
	invert_y = settings.invert_y
	comfort_fov = settings.field_of_view
	hands.reduced = settings.reduced_motion
	camera.fov = comfort_fov

func look(relative: Vector2) -> void:
	if not is_equal_approx(camera.fov,comfort_fov):
		relative *= tan(deg_to_rad(camera.fov*0.5))/tan(deg_to_rad(comfort_fov*0.5))
	rotate_y(-relative.x * LOOK_SPEED * sensitivity)
	var vertical := relative.y * LOOK_SPEED * sensitivity
	pitch = clampf(pitch + (vertical if invert_y else -vertical), -deg_to_rad(87.0), 1.30)
	camera.rotation.x = pitch

func _key(keys: Array) -> float:
	for key in keys:
		if Input.is_key_pressed(key) or Input.is_physical_key_pressed(key):
			return 1.0
	return 0.0

func _process(_delta: float) -> void:
	hands.free_left = lamp.visible and not on_line
	hands.lit_by(lamp)

func walk(delta: float) -> void:
	var axis := Vector2(_key([KEY_D]) - _key([KEY_Q, KEY_A]), _key([KEY_S]) - _key([KEY_Z, KEY_W]))
	var keys_look := Vector2(_key([KEY_RIGHT]) - _key([KEY_LEFT]), _key([KEY_DOWN]) - _key([KEY_UP]))
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var pad: int = pads[0]
		axis += _stick(pad, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		keys_look += _stick(pad, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	look(keys_look * delta * 1.9 / LOOK_SPEED)
	var direction := global_transform.basis * Vector3(axis.x, 0, axis.y).limit_length(1.0)
	velocity.x = direction.x * pace
	velocity.z = direction.z * pace
	if is_on_floor():
		velocity.y = -0.6
	else:
		velocity.y -= 18.0 * delta
	move_and_slide()

func _stick(pad: int, horizontal: JoyAxis, vertical: JoyAxis) -> Vector2:
	var sample := Vector2(Input.get_joy_axis(pad, horizontal), Input.get_joy_axis(pad, vertical)).limit_length(1.0)
	var magnitude := sample.length()
	return Vector2.ZERO if magnitude <= 0.20 else sample.normalized() * (magnitude - 0.20) / 0.80
