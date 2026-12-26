extends Node3D
## Water of a basin: depth, caustics and Fresnel come from its shader; this
## adds the light it throws on the ceiling and the room mirrored in it.
##
## The mirror camera stands under the surface and looks straight up through a
## frustum cut to the basin, so its near plane is the water itself: nothing
## below the surface can hide the room, and only what is reflected is drawn.
const WATER := preload("res://shaders/pool_water.gdshader")
const CAUSTICS := preload("res://shaders/caustics.gdshader")
const SWELL := preload("res://assets/weather/houle_nacre.png")
const TILES := preload("res://assets/materials/v011/porcelain_tile.png")
const Lighting := preload("res://scripts/cinematic_lighting.gd")

var water := ShaderMaterial.new()
var _basin: Vector2
var _glow := ShaderMaterial.new()
var _surface := MeshInstance3D.new()
var _seen := VisibleOnScreenNotifier3D.new()
var _view: SubViewport
var _lens: Camera3D
var _native: bool = Lighting.runtime_capabilities().native_forward_plus

## `ceiling`: metres from the water to what it lights above. 0: open air.
func _init(basin: Vector2, bed: float, ceiling: float) -> void:
	name = "Bassin"
	_basin = basin
	water.shader = WATER
	water.set_shader_parameter("swell", SWELL)
	water.set_shader_parameter("tiles", TILES)
	water.set_shader_parameter("basin", basin)
	water.set_shader_parameter("bed", bed)
	water.set_shader_parameter("level", 0.55 if _native else 1.0)
	_surface.name = "Eau"
	_surface.mesh = PlaneMesh.new()
	_surface.mesh.size = basin
	_surface.material_override = water
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surface)
	_seen.aabb = AABB(Vector3(-basin.x * 0.5, -0.1, -basin.y * 0.5), Vector3(basin.x, 0.2, basin.y))
	add_child(_seen)
	if ceiling > 0.0:
		_glow.shader = CAUSTICS
		_glow.set_shader_parameter("swell", SWELL)
		var above := MeshInstance3D.new()
		above.name = "Reflets"
		above.mesh = PlaneMesh.new()
		above.mesh.size = basin * 1.7
		above.material_override = _glow
		above.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		above.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		above.position.y = ceiling
		add_child(above)

func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var at := to_local(eye.global_position) if eye else Vector3.ZERO
	var near: bool = eye != null and _seen.is_on_screen() and at.y > 0.05 and at.y < 5.0 and maxf(absf(at.x) - _basin.x * 0.5, absf(at.z) - _basin.y * 0.5) < (12.0 if _native else 7.0)
	if near and _view == null:
		_open_mirror()
	if _view == null:
		return
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if near else SubViewport.UPDATE_DISABLED
	water.set_shader_parameter("mirrored", 1.0 if near else 0.0)
	if near:
		_lens.global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(at.x, -at.y, at.z))
		_lens.set_frustum(_basin.y, Vector2(-at.x, -at.z), at.y, 45.0)

func still(reduced: bool) -> void:
	for material: ShaderMaterial in [water, _glow]:
		material.set_shader_parameter("pace", 0.0 if reduced else 1.0)

func _open_mirror() -> void:
	var wide := 512 if _native else 256
	_view = SubViewport.new()
	_view.name = "Miroir"
	_view.size = Vector2i(wide, maxi(2, roundi(wide * _basin.y / _basin.x)))
	_view.positional_shadow_atlas_size = 0
	add_child(_view)
	_lens = Camera3D.new()
	# The room only: no floating labels, no hands.
	_lens.cull_mask = 1
	_lens.doppler_tracking = Camera3D.DOPPLER_TRACKING_DISABLED
	var world := get_viewport().find_world_3d()
	if world.environment:
		var plain: Environment = world.environment.duplicate()
		plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		for effect: String in ["glow", "ssao", "ssil", "ssr", "sdfgi", "volumetric_fog", "fog"]:
			plain.set(effect + "_enabled", false)
		_lens.environment = plain
	_view.add_child(_lens)
	_lens.current = true
	water.set_shader_parameter("mirror", _view.get_texture())
