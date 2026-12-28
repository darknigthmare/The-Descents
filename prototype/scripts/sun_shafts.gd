extends MeshInstance3D
## Screen-wide beams of one directional light. It costs nothing while the sun is
## behind the camera or masked by `strength`.

## Mirrors leave this layer out: a beam belongs to one eye.
const LAYER := 1 << 18
const SHADER := preload("res://shaders/sun_shafts.gdshader")
const Lighting := preload("res://scripts/cinematic_lighting.gd")

var strength := 0.0
var sun: DirectionalLight3D
## The desktop picture is brighter: the same beam would turn it to milk.
var _native: bool = Lighting.runtime_capabilities().native_forward_plus
var _paint := ShaderMaterial.new()

func _init(light: DirectionalLight3D, amount: float) -> void:
	name = "RayonsDuSoleil"
	sun = light
	strength = amount
	var screen := QuadMesh.new()
	screen.size = Vector2(2, 2)
	mesh = screen
	_paint.shader = SHADER
	_paint.render_priority = 100
	_paint.set_shader_parameter("steps", 28 if _native else 14)
	material_override = _paint
	layers = LAYER
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	gi_mode = GI_MODE_DISABLED
	custom_aabb = AABB(Vector3.ONE * -10000, Vector3.ONE * 20000)

func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	visible = strength > 0.0 and eye != null and is_instance_valid(sun) and sun.is_visible_in_tree() and eye.global_basis.z.dot(sun.global_basis.z) < -0.15
	if visible:
		# The rendering budget hides small meshes left far behind.
		global_position = eye.global_position
		# With MSAA the desktop depth image can come back empty, which reads as
		# open sky: the beams then stay behind whatever is solid.
		_paint.set_shader_parameter("layer_depth", 0.0 if _native and get_viewport().msaa_3d != Viewport.MSAA_DISABLED else 0.9999)
		_paint.set_shader_parameter("sun_direction", sun.global_basis.z.normalized())
		_paint.set_shader_parameter("tint", sun.light_color)
		_paint.set_shader_parameter("strength", strength * sun.light_energy * (0.6 if _native else 1.0))
