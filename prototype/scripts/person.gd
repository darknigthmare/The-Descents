extends Node3D
## One person: a sculpted body on a skeleton (tools/build_people.py), moved by
## plain pivots. Whoever animates a figure turns `Body`, `LeftArm`, `RightLeg`…
## as before; the bones follow, with elbows, knees and shoulders of their own.
const Tones := preload("res://scripts/people_tones.gd")
const FOLDER := "res://assets/models/personnes/"
const SKIN := preload("res://shaders/person_skin.gdshader")
const CLOTH := preload("res://shaders/person_cloth.gdshader")
const HIDE := preload("res://shaders/creature_skin.gdshader")
const HAIR := preload("res://shaders/person_hair.gdshader")
const KIT := preload("res://shaders/person_kit.gdshader")
const STRANGERS := ["anonyme_1", "anonyme_2", "anonyme_3", "anonyme_4"]
const CREW := ["secours_1", "secours_2", "secours_3", "secours_4"]
const NEAR := 24.0
# pivot, bone it turns, share of the turn
const DRIVEN := [["Body", "spine_01", 0.45], ["Body", "spine_02", 0.30], ["Body", "spine_03", 0.25],
	["Head", "neck_01", 0.40], ["Head", "head", 0.60],
	["LeftArm", "upperarm_l", 1.0], ["RightArm", "upperarm_r", 1.0], ["LeftLeg", "thigh_l", 1.0], ["RightLeg", "thigh_r", 1.0]]
static var _shared := {}

var identity := ""
## Bend of both knees when the thighs are raised: a seated person's is a right angle.
var knees := 0.0:
	set(value):
		knees = value
		_last = []
var skeleton: Skeleton3D
## Webbing a casualty wears once lifted.
var sling: MeshInstance3D
var _face: MeshInstance3D
var _pivots := {}
var _joints: Array = []
var _last: Array = []
var _clock := 0.0

static func who(person: String, helmet: bool, at: Vector3, shade: Color) -> String:
	if Tones.PEOPLE.has(person) or Tones.CREATURES.has(person):
		return person
	var pool: Array = CREW if helmet else STRANGERS
	return pool[absi(hash([snappedf(at.x, 0.1), snappedf(at.z, 0.1), shade.to_html()])) % pool.size()]

func build(id: String, cloth: Color, watches: bool) -> void:
	identity = id
	var model: Node3D = (load(FOLDER + id + ".glb") as PackedScene).instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, surface(mesh.mesh.surface_get_material(i).resource_name, id, cloth))
		if mesh.name == &"Harnais":
			sling = mesh
			sling.hide()
		if mesh.get_blend_shape_count() > 0:
			_face = mesh
	for part: String in ["Body", "LeftLeg", "RightLeg", "LeftArm", "RightArm"]:
		var pivot := Node3D.new()
		pivot.name = part
		add_child(pivot)
		_pivots[part] = pivot
	var head := preload("res://scripts/figure_gaze.gd").new()
	head.name = "Head"
	_pivots.Body.add_child(head)
	head.face = _face
	head.identity = id
	if _face != null:
		head.add_to_group(&"visages")
	head.set_process(watches)
	_pivots.Head = head
	for entry: Array in DRIVEN:
		var bone := skeleton.find_bone(entry[1])
		var rest := skeleton.get_bone_global_rest(bone)
		if entry[1] in ["neck_01", "upperarm_l", "upperarm_r", "thigh_l", "thigh_r"]:
			_pivots[entry[0]].position = rest.origin
		if entry[0].ends_with("Arm"):
			_pivots[entry[0]].set_meta("rest_rotation", Vector3.ZERO)
		_joints.append([_pivots[entry[0]], bone, entry[2], _above(bone), rest.basis.orthonormalized()])
	for side: String in ["l", "r"]:
		var prefix := "Left" if side == "l" else "Right"
		for pair: Array in [["calf_", prefix + "Leg"], ["lowerarm_", prefix + "Arm"], ["clavicle_", prefix + "Arm"], ["foot_", prefix + "Leg"]]:
			var bone := skeleton.find_bone(pair[0] + side)
			_joints.append([_pivots[pair[1]], bone, pair[0], _above(bone), skeleton.get_bone_global_rest(bone).basis.orthonormalized()])
	_clock = fposmod(position.x * 1.7 + position.z * 2.3, 6.0)
	_pose()

## Fear, pain or relief on the face: "Peur", "Douleur", "Soulagement", or nothing.
func feel(mood: StringName, much := 1.0) -> void:
	_pivots.Head.feel(mood, much)

func _above(bone: int) -> Basis:
	var parent := skeleton.get_bone_parent(bone)
	return skeleton.get_bone_global_rest(parent).basis.orthonormalized().inverse() if parent >= 0 else Basis()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var eye := get_viewport().get_camera_3d()
	var close := eye != null and eye.global_position.distance_squared_to(global_position) < NEAR * NEAR
	if close:
		_clock = fmod(_clock + delta, 600.0)
	var now := [close, _pivots.Body.rotation, _pivots.Head.rotation, _pivots.LeftArm.rotation, _pivots.RightArm.rotation, _pivots.LeftLeg.rotation, _pivots.RightLeg.rotation]
	if close or now != _last:
		_last = now
		_pose()

func _pose() -> void:
	skeleton.position = _pivots.Body.position
	# A chest that breathes, seventeen times a minute.
	var breath := sin(_clock * 1.78) * 0.012
	# Nobody stands still: weight goes from one foot to the other, each at their own pace.
	var pace := 0.8 + 0.4 * absf(sin(hash(identity)))
	var sway := Vector3(0.0, 0.055 * sin(_clock * 0.37 * pace) + 0.025 * sin(_clock * 0.83 * pace), 0.022 * sin(_clock * 0.29 * pace + 1.0))
	# The right hand helps a sentence along, when it is free.
	var hand: float = _pivots.Head.talk * (0.6 + 0.4 * sin(_clock * 2.3)) if _pivots.RightArm.get_child_count() == 0 and knees == 0.0 else 0.0
	for joint: Array in _joints:
		var turn: Vector3 = joint[0].rotation
		var way := Basis()
		if joint[2] is float:
			way = Basis.from_euler(turn) if joint[2] == 1.0 else Basis.from_euler(turn * float(joint[2]) + (Vector3(breath, 0, 0) + sway if joint[0].name == &"Body" else Vector3(-breath, 0, 0) - sway * 0.8))
			if joint[0].name == &"RightArm":
				way *= Basis(Vector3.RIGHT, 0.22 * hand)
		else:
			var side := -1.0 if String(joint[0].name).begins_with("Left") else 1.0
			match joint[2]:
				"calf_":
					# The heel lifts behind a striding leg; a seated knee folds.
					way = Basis(Vector3.RIGHT, -maxf(knees * smoothstep(0.6, 1.4, turn.x), 0.95 * maxf(-turn.x, 0.0) + 0.22 * clampf(turn.x, 0.0, 0.6)))
				"foot_":
					way = Basis(Vector3.RIGHT, 0.35 * maxf(-turn.x, 0.0))
				"lowerarm_":
					# An elbow gives as the arm rises, unless the hand holds something in line.
					way = Basis(Vector3.RIGHT, 0.0 if joint[0].get_child_count() > 0 else 0.34 * clampf(turn.x, 0.0, 1.6) + (0.75 * hand if side > 0.0 else 0.0))
				"clavicle_":
					way = Basis(Vector3.BACK, side * 0.30 * smoothstep(1.1, 2.6, turn.x))
		skeleton.set_bone_pose_rotation(joint[1], (joint[3] * way * joint[4]).get_rotation_quaternion())

## A creature wears a person's skin, and a hood is cut from its robe: one picture each.
static func _sheet(name_value: String) -> String:
	return name_value.trim_suffix("_hood").replace("cuir_", "peau_")

## Pictures and colours are shared: one material per person, cloth and dye.
static func surface(name_value: String, id: String, cloth: Color) -> Material:
	var kind := name_value.get_slice("_", 0)
	var key := name_value + (id if kind in ["peau", "cuir", "cheveux", "sourcils"] or Tones.CREATURES.has(id) else "") + (cloth.to_html() if kind == "habit" else "")
	if _shared.has(key):
		return _shared[key]
	var picture: Texture2D = null
	if kind != "equipement":
		picture = load(FOLDER + "textures/" + _sheet(name_value) + ".webp")
	var look: Dictionary = Tones.PEOPLE.get(id, Tones.CREATURES.get(id, {}))
	var material: Material
	match kind:
		"peau", "cuir", "cils", "sourcils", "cheveux", "habit":
			material = ShaderMaterial.new()
			material.shader = SKIN if kind == "peau" else HIDE if kind == "cuir" else CLOTH if kind == "habit" else HAIR
			material.set_shader_parameter("picture", picture)
			if look.has("crust") and kind in ["cuir", "habit"]:
				material.set_shader_parameter("crust", Color(look.crust))
				material.set_shader_parameter("share", look.share)
				material.set_shader_parameter("ember", look.ember)
			if kind in ["peau", "cuir"]:
				material.set_shader_parameter("tone", Color(look.tone))
			elif kind == "habit":
				var relief := FOLDER + "textures/" + _sheet(name_value) + "_relief.webp"
				if ResourceLoader.exists(relief):
					material.set_shader_parameter("relief", load(relief))
				material.set_shader_parameter("dye", cloth)
				material.set_shader_parameter("light", Tones.LIGHT.get(name_value, 0.3))
			else:
				material.set_shader_parameter("dye", Color("14100e") if kind == "cils" else Color(look.dye if look.dye != "None" else "2a201a").darkened(0.25 if kind == "sourcils" else 0.0))
				material.set_shader_parameter("light", Tones.LIGHT.get(name_value, 0.25))
		"equipement":
			material = ShaderMaterial.new()
			material.shader = KIT
		_:
			material = StandardMaterial3D.new()
			material.albedo_texture = picture
			material.roughness = 0.06
	_shared[key] = material
	return material
