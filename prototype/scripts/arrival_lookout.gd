extends Node3D
class_name DescentArrivalLookout

## The rooftop approach seen by Alex. The player turns the head freely and logs
## distress signals by keeping them in sight. The director still owns the clock.
const Dimensions = preload("res://scripts/tower_dimensions.gd")
const HOLD: float = 0.6
const WINDOW: float = 9.6
const REACH: float = 0.055
const SIGNALS: Array[Dictionary] = [
	{"id": "A30", "at": Vector3(3.0, 37.7, 30.5), "place": "A30  ·  Restaurant panoramique", "sign": "lampe agitée derrière la baie", "kind": "lamp"},
	{"id": "A28", "at": Vector3(-13.0, 26.2, 30.5), "place": "A28  ·  Archives Pelagos", "sign": "drap SOS suspendu à la façade", "kind": "sheet"},
	{"id": "A26", "at": Vector3(-31.0, 14.0, 30.5), "place": "A26  ·  Spa de Nacre", "sign": "feu rouge à main", "kind": "flare"},
	{"id": "HESPÉRIE", "at": Vector3(45.0, 25.6, 18.5), "place": "Hespérie  ·  niveau 28", "sign": "lueur fixe, origine inconnue", "kind": "glow"}
]

var yaw: float = 0.0
var pitch: float = 0.0
## False until the player moves the view: the authored gaze leads until then.
var steered: bool = false
var spotted: Array[String] = []
var focus: String = ""
var held: float = 0.0
var notice: String = ""
var notice_time: float = 0.0
var _lights: Array[ShaderMaterial] = []
var _tags: Array[Label3D] = []

func _ready() -> void:
	name = "ArrivalLookout"
	for signal_data: Dictionary in SIGNALS:
		var spot := Node3D.new()
		add_child(spot)
		spot.global_position = signal_data.at
		if signal_data.kind == "sheet":
			_sheet(spot)
		_light(spot, signal_data.kind)
		var tag := Label3D.new()
		tag.text = signal_data.id
		tag.font = preload("res://assets/fonts/OpenSans-CondBold.ttf")
		tag.font_size = 40
		tag.pixel_size = 0.0011
		tag.fixed_size = true
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.modulate = Color("e8b45c")
		tag.outline_modulate = Color("06131a")
		tag.outline_size = 10
		tag.offset = Vector2(0, 62)
		tag.hide()
		spot.add_child(tag)
		_tags.append(tag)

func _sheet(spot: Node3D) -> void:
	var cloth := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(6.4, 2.8)
	cloth.mesh = plane
	var linen := StandardMaterial3D.new()
	linen.albedo_color = Color("e9e3d3")
	linen.roughness = 1.0
	linen.emission_enabled = true
	linen.emission = Color("6c6656")
	cloth.material_override = linen
	spot.add_child(cloth)
	var letters := Label3D.new()
	letters.text = "SOS"
	letters.font = preload("res://assets/fonts/OpenSans-CondBold.ttf")
	letters.font_size = 200
	letters.pixel_size = 0.0125
	letters.modulate = Color("a3271c")
	letters.outline_size = 0
	letters.position.z = 0.06
	spot.add_child(letters)

func _light(spot: Node3D, kind: String) -> void:
	var tint: Color = {"lamp": Color("ffdf9e"), "sheet": Color("9fd4ff"), "flare": Color("ff4a2a"), "glow": Color("ffc27a")}[kind]
	var halo := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE * (2.2 if kind == "sheet" else 7.0 if kind == "flare" else 5.0)
	halo.mesh = plane
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/distress_light.gdshader")
	glow.set_shader_parameter("tint", tint)
	halo.material_override = glow
	spot.add_child(halo)
	halo.position = Vector3(3.6, 0, 0.5) if kind == "sheet" else Vector3(0, 0, 0.5)
	_lights.append(glow)

## Mouse deltas arrive in radians. Turning never leaves the seat or the visor.
func steer(turn: float, tilt: float) -> void:
	if is_zero_approx(turn) and is_zero_approx(tilt):
		return
	steered = true
	yaw = wrapf(yaw + turn, -PI, PI)
	pitch = clampf(pitch + tilt, -1.2, 1.2)

## Follow the authored gaze, or replace it with the player's own.
func aim(sample: Dictionary) -> Dictionary:
	var eye: Vector3 = sample["position"]
	if not steered:
		var ahead: Vector3 = (sample["target"] as Vector3) - eye
		yaw = atan2(-ahead.x, -ahead.z)
		pitch = atan2(ahead.y, Vector2(ahead.x, ahead.z).length())
		return sample
	var result := sample.duplicate()
	result["target"] = eye + Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3(0, 0, -10)
	return result

## Returns the signal logged during this step, or an empty dictionary.
func observe(eye: Vector3, forward: Vector3, seconds: float, delta: float) -> Dictionary:
	notice_time = maxf(0.0, notice_time - delta)
	var best := {}
	var nearest := REACH
	# Only a view chosen by the player counts, never the authored one.
	if steered and seconds < WINDOW:
		for signal_data: Dictionary in SIGNALS:
			var way: Vector3 = (signal_data.at as Vector3) - eye
			# Every signal hangs on a south face: from behind, the tower hides it.
			if signal_data.id in spotted or way.z > -2.0:
				continue
			var angle := forward.angle_to(way)
			if angle < nearest:
				nearest = angle
				best = signal_data
	if best.is_empty() or best.id != focus:
		held = 0.0
	focus = best.get("id", "")
	if best.is_empty():
		return {}
	held += delta
	if held < HOLD:
		return {}
	spotted.append(best.id)
	focus = ""
	held = 0.0
	notice = "%s  ·  %s" % [best.place, best.sign]
	notice_time = 3.0
	return best

func present(seconds: float, steady: bool) -> void:
	for i in SIGNALS.size():
		var kind: String = SIGNALS[i].kind
		# Slow swells, well under one per second: never a strobe.
		var swell := 0.85 if steady or kind in ["sheet", "glow"] else 0.72 + 0.28 * sin(seconds * TAU * (0.62 if kind == "lamp" else 0.45) + i)
		_lights[i].set_shader_parameter("strength", swell * (0.55 if kind == "glow" else 1.0))
		_tags[i].visible = SIGNALS[i].id in spotted and seconds < WINDOW + 1.5

func prompt(seconds: float) -> String:
	if notice_time > 0.0:
		return "SIGNAL RELEVÉ   " + notice
	if seconds < WINDOW:
		return "FIXEZ LES SIGNAUX DE DÉTRESSE   %d / %d%s" % [spotted.size(), SIGNALS.size(), "" if steered else "   ·   SOURIS OU FLÈCHES"]
	return "SIGNAUX RELEVÉS   %d / %d" % [spotted.size(), SIGNALS.size()] if seconds < 14.0 else ""

func report() -> String:
	if spotted.is_empty():
		return ""
	var ours: Array[String] = []
	for id: String in ["A30", "A28", "A26"]:
		if id in spotted:
			ours.append(id)
	var text := ""
	if not ours.is_empty():
		text = "Reçu, Alex. %s en façade Sud : %s." % ["Signal relevé" if ours.size() == 1 else "Signaux relevés", ", ".join(ours)]
	if "HESPÉRIE" in spotted:
		text += (" " if text else "") + "Lueur sur Hespérie transmise à Bravo ; origine non confirmée."
	if spotted.size() == SIGNALS.size():
		text += " Relevé complet : prenez une fusée de plus."
	return text
