extends Node3D
## A named person looks at Alex when Alex is near, and blinks. Presentation
## only: cinematic cameras are ignored and nothing here is saved.
const EYE_GROUP := &"player_eye"
const REACH := 7.0
const TURN := 1.05
var face: MeshInstance3D
var shut := false
var clock := 0.0

func _ready() -> void:
	# Two people side by side never blink together.
	clock = fposmod(global_position.x * 1.7 + global_position.z * 2.3, 4.0)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	clock = fmod(clock + delta, 7.4)
	# Lids fall in a tenth of a second and rise a little slower.
	var closing := 0.0
	for start: float in [0.0, 4.1]:
		closing = maxf(closing, smoothstep(0.0, 0.06, clock - start) * (1.0 - smoothstep(0.09, 0.20, clock - start)))
	shut = closing > 0.5
	if face != null:
		face.set_blend_shape_value(face.find_blend_shape_by_name(&"Clin"), closing)
	var goal := Vector2.ZERO
	var eye := get_viewport().get_camera_3d()
	if eye != null and eye.is_in_group(EYE_GROUP):
		var way: Vector3 = (get_parent() as Node3D).to_local(eye.global_position) - position - Vector3(0, 0.14, 0)
		var turn := atan2(-way.x, -way.z)
		# Behind the shoulder, a neck gives up and rests.
		if way.length() < REACH and absf(turn) < 1.9:
			goal = Vector2(clampf(turn, -TURN, TURN), clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.45, 0.40))
	var ease_in := 1.0 - exp(-5.0 * delta)
	rotation.y = lerp_angle(rotation.y, goal.x, ease_in)
	rotation.x = lerp_angle(rotation.x, goal.y, ease_in)
