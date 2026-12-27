extends Node3D
## A named person looks at Alex when Alex is near, blinks, and moves their lips
## with a recorded line. Presentation only: cinematic cameras are ignored and nothing here is saved.
const EYE_GROUP := &"player_eye"
const REACH := 7.0
const TURN := 1.05
## A shape pushed to exactly one leaves vertices without a normal: black holes.
const FULL := 0.94
var face: MeshInstance3D
var shut := false
var clock := 0.0
var identity := ""
## 0 silent, 1 in full voice; the body follows it with a hand.
var talk := 0.0
## What the face shows when it says nothing: a shape of the model, and how much.
var _mood := &""
var _much := 0.0
var _voice: AudioStreamPlayer
var _track := ""
var _said := 0.0
var _mouth := Vector2.ZERO

func say(voice: AudioStreamPlayer, track: String) -> void:
	_voice = voice
	_track = track
	_said = 0.0
	set_process(true)

const MOODS: Array[StringName] = [&"Peur", &"Douleur", &"Soulagement"]

func feel(mood: StringName, much := 1.0) -> void:
	_mood = mood
	_much = much * FULL
	if not is_processing():
		_show_mood(1.0)

## A face changes in half a second, and softens while it speaks.
func _show_mood(ease_in: float) -> void:
	if face == null:
		return
	for mood in MOODS:
		var shape := face.find_blend_shape_by_name(mood)
		if shape < 0:
			return
		var goal := _much * (1.0 - 0.35 * talk) if mood == _mood else 0.0
		face.set_blend_shape_value(shape, lerpf(face.get_blend_shape_value(shape), goal, ease_in))

func _speak(delta: float) -> void:
	var goal := Vector2.ZERO
	if not _track.is_empty():
		if is_instance_valid(_voice) and (_voice.playing or _voice.stream_paused):
			_said += 0.0 if _voice.stream_paused else delta
			var at := clampi(int(_said * 12.0), 0, _track.length() / 2 - 1) * 2
			goal = Vector2(_track[at].hex_to_int(), _track[at + 1].hex_to_int()) / 15.0
		else:
			_track = ""
	_mouth = _mouth.lerp(goal, 1.0 - exp(-22.0 * delta))
	talk = lerpf(talk, 0.0 if _track.is_empty() else 0.35 + 0.65 * goal.x, 1.0 - exp(-3.0 * delta))
	if face != null:
		face.set_blend_shape_value(face.find_blend_shape_by_name(&"Ouvre"), _mouth.x * (1.0 - 0.55 * _mouth.y) * 0.62)
		face.set_blend_shape_value(face.find_blend_shape_by_name(&"Rond"), _mouth.x * _mouth.y * 0.62)

func _ready() -> void:
	# Two people side by side never blink together.
	clock = fposmod(global_position.x * 1.7 + global_position.z * 2.3, 4.0)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	clock = fmod(clock + delta, 7.4)
	_speak(delta)
	_show_mood(1.0 - exp(-4.0 * delta))
	# Lids fall in a tenth of a second and rise a little slower.
	var closing := 0.0
	for start: float in [0.0, 4.1]:
		closing = maxf(closing, smoothstep(0.0, 0.06, clock - start) * (1.0 - smoothstep(0.09, 0.20, clock - start)))
	shut = closing > 0.5
	if face != null:
		face.set_blend_shape_value(face.find_blend_shape_by_name(&"Clin"), closing * FULL)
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
	rotation.x = lerp_angle(rotation.x, goal.y - 0.07 * _mouth.x, ease_in)
