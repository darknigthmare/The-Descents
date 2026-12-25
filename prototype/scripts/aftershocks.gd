extends Node3D
## Aftershocks in the collapsed tower. Tremors shake dust out of the ceilings,
## and four cracked crawls come down once the crew is through. The warning is
## seen and heard first, nothing lands on a body, and the shock always frees
## another way (Ruins.FALLS).
signal warned(id: String)
signal fell(id: String, struck: bool)
signal trembled

const WARNING := 2.4
const CLEAR := 2.2 # The slabs wait for a body to be out of their reach.
const SPLASH := 3.4 # Flying blocks still sting inside this radius.
const CALM := [31, 27, 25, 20]
const INTERVAL := Vector2(50, 85)
var pending := ""
var countdown := 0.0
var shake := 0.0
var _ruins: Node3D
var _side := 0.0
var _inside := ""
var _wait := 60.0
var _rng := RandomNumberGenerator.new()
var _trickles := {}
var _clouds: Array[CPUParticles3D] = []
var _next_cloud := 0

func build(ruins: Node3D) -> void:
	name = "Aftershocks"
	_ruins = ruins
	_rng.seed = 5150
	for id: String in ruins.falls:
		var trickle := _dust(18, 1.7, Vector3(0.7, 0.05, 1.2), 0.22)
		trickle.position = ruins.falls[id].at + Vector3.UP * 2.4
		trickle.emitting = false
		_trickles[id] = trickle
	for i in 4:
		var cloud := _dust(46, 3.2, Vector3(1.2, 0.3, 1.2), 1.1)
		cloud.one_shot = true
		cloud.emitting = false
		_clouds.append(cloud)

## One step of mission time. `quiet` holds the tremors back during a dialogue or
## another hazard; a fall that has been announced always finishes.
func advance(delta: float, at: Vector3, floor_number: int, quiet: bool) -> void:
	shake = move_toward(shake, 0.0, delta * 0.45)
	for id: String in _trickles:
		var near: bool = _ruins.active and not _ruins.has_fallen(id) and _ruins.falls[id].at.distance_to(at) < 14.0
		if _trickles[id].emitting != near:
			_trickles[id].emitting = near
	if not _ruins.active:
		pending = ""
		return
	if not pending.is_empty():
		_process_fall(delta, at)
		return
	_watch(at, floor_number)
	if quiet or floor_number in CALM or not _ruins.CUTS.has(floor_number):
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = _rng.randf_range(INTERVAL.x, INTERVAL.y)
		shake = 0.35
		for i in 3:
			_puff(at + Vector3(_rng.randf_range(-3.5, 3.5), 4.6, _rng.randf_range(-3.5, 3.5)))
		trembled.emit()

## Going in by one mouth and out by the other arms the fall. Turning back does not.
func _watch(at: Vector3, floor_number: int) -> void:
	var id := "fall_%d" % floor_number
	if not _ruins.falls.has(id) or _ruins.has_fallen(id):
		_inside = ""
		return
	var fall: Dictionary = _ruins.falls[id]
	var offset := Vector2(at.x - fall.at.x, at.z - fall.at.z)
	var through: float = offset.dot(fall.across)
	if absf(offset.dot(fall.along)) > 1.4 or absf(at.y - fall.at.y) > 2.0:
		_inside = ""
	elif absf(through) < 1.3:
		if _inside != id:
			_inside = id
			_side = signf(through)
	elif _inside == id:
		_inside = ""
		if signf(through) != _side:
			pending = id
			countdown = WARNING
			shake = 0.25
			warned.emit(id)

func _process_fall(delta: float, at: Vector3) -> void:
	var fall: Dictionary = _ruins.falls[pending]
	var distance := Vector2(at.x - fall.at.x, at.z - fall.at.z).length() if absf(at.y - fall.at.y) < 4.0 else INF
	countdown -= delta
	shake = maxf(shake, 0.2)
	if countdown > 0.0 or distance < CLEAR:
		return
	var id := pending
	pending = ""
	shake = 0.9
	for side: float in [-1.0, 1.0]:
		_puff(fall.at + Vector3(fall.across.x, 0, fall.across.y) * side * 1.6 + Vector3.UP * 0.8)
	fell.emit(id, distance < SPLASH)

func _puff(at: Vector3) -> void:
	var cloud := _clouds[_next_cloud]
	_next_cloud = (_next_cloud + 1) % _clouds.size()
	cloud.position = at
	cloud.restart()

func _dust(amount: int, life: float, extents: Vector3, grain: float) -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.amount = amount
	dust.lifetime = life
	dust.explosiveness = 0.75 if grain > 0.5 else 0.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = extents
	dust.direction = Vector3.DOWN
	dust.spread = 65.0
	dust.initial_velocity_min = 0.1
	dust.initial_velocity_max = 0.9
	dust.gravity = Vector3(0, -1.6 if grain < 0.5 else -0.7, 0)
	dust.damping_min = 0.4
	dust.damping_max = 0.9
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.3
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.15, 1.0]
	fade.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0)]
	dust.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * grain
	var soft := GradientTexture2D.new()
	soft.width = 64
	soft.height = 64
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0)]
	var haze := StandardMaterial3D.new()
	haze.albedo_color = Color("b3a896")
	haze.albedo_texture = soft
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.vertex_color_use_as_albedo = true
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	haze.billboard_keep_scale = true
	haze.roughness = 1.0
	quad.material = haze
	dust.mesh = quad
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	return dust
