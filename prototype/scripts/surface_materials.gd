extends RefCounted
class_name DescentSurfaceMaterials

## Authored albedo PNGs, with relief, occlusion and roughness read from them.
## These maps are approximations, not scanned PBR data.
## World-space triplanar UVs keep walls, slabs and furniture at metre scale.
## Movers get object-space variants so surfaces do not swim as they move.

const ASSET_ROOT: String = "res://assets/materials/v011/"
const CATALOG: Dictionary = {
	"salt_concrete": {"repeat_m": 2.0, "roughness": 0.92, "metallic": 0.0, "normal": 0.55, "fallback": Color("697275")},
	"smoked_oak": {"repeat_m": 1.4, "roughness": 0.73, "metallic": 0.0, "normal": 0.60, "fallback": Color("675449")},
	"dark_stone": {"repeat_m": 1.8, "roughness": 0.47, "metallic": 0.0, "normal": 0.50, "fallback": Color("3b444a")},
	"brushed_steel": {"repeat_m": 0.8, "roughness": 0.44, "metallic": 0.78, "normal": 0.35, "fallback": Color("9ba5a8")},
	"rescue_red_paint": {"repeat_m": 0.8, "roughness": 0.57, "metallic": 0.15, "normal": 0.35, "fallback": Color("a84336")},
	"black_rubber": {"repeat_m": 0.5, "roughness": 0.88, "metallic": 0.0, "normal": 0.60, "fallback": Color("283034")},
	"teal_carpet": {"repeat_m": 1.0, "roughness": 0.96, "metallic": 0.0, "normal": 0.80, "fallback": Color("42656c")},
	"porcelain_tile": {"repeat_m": 1.2, "roughness": 0.34, "metallic": 0.0, "normal": 0.70, "fallback": Color("c0c4bd")},
	"ivory_terrazzo": {"repeat_m": 2.0, "roughness": 0.64, "metallic": 0.0, "normal": 0.35, "fallback": Color("b9b7a8"), "root": "res://assets/materials/v012/"},
	"kitchen_sage_tile": {"repeat_m": 2.0, "roughness": 0.88, "metallic": 0.0, "normal": 0.70, "fallback": Color("829187"), "root": "res://assets/materials/v012/"},
	"linen_wallpaper": {"repeat_m": 1.2, "roughness": 0.94, "metallic": 0.0, "normal": 0.70, "fallback": Color("bcb3a2"), "root": "res://assets/materials/v013/"},
	"antistatic_floor": {"repeat_m": 1.8, "roughness": 0.78, "metallic": 0.0, "normal": 0.45, "fallback": Color("424f56"), "root": "res://assets/materials/v013/"}
}

var _materials: Dictionary = {}
var _detail_maps: Dictionary = {}
var _local_variants: Dictionary = {}

func get_surface(id: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	if not CATALOG.has(id):
		return _plain_fallback(tint)
	var key: String = id + ":" + tint.to_html()
	if _materials.has(key):
		return _materials[key]
	var spec: Dictionary = CATALOG[id]
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "v011_" + id
	var asset: String = asset_path(id)
	var texture: Texture2D = load(asset) as Texture2D if ResourceLoader.exists(asset) else null
	material.albedo_texture = texture
	material.albedo_color = tint if texture != null else (spec["fallback"] as Color) * tint
	material.roughness = float(spec["roughness"])
	material.metallic = float(spec["metallic"])
	material.metallic_specular = 0.5
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.texture_repeat = true
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_triplanar_sharpness = 6.0
	material.uv1_scale = Vector3.ONE / float(spec["repeat_m"])
	var detail: Dictionary = _get_detail_maps(id)
	material.normal_enabled = true
	material.normal_texture = detail["normal"]
	material.normal_scale = float(spec["normal"])
	material.roughness_texture = detail["orm"]
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	material.ao_enabled = true
	material.ao_texture = detail["orm"]
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	# A little of the hollow survives under a direct lamp.
	material.ao_light_affect = 0.4
	material.set_meta("v011_surface", id)
	material.set_meta("albedo_asset", asset)
	material.set_meta("asset_loaded", texture != null)
	material.set_meta("metres_per_repeat", float(spec["repeat_m"]))
	material.set_meta("microdetail_source", "derived from the authored albedo")
	_materials[key] = material
	return material

func local_variant(material: Material) -> Material:
	if not material is StandardMaterial3D or not material.uv1_world_triplanar:
		return material
	var key: int = material.get_instance_id()
	if _local_variants.has(key):
		return _local_variants[key]
	var variant: StandardMaterial3D = material.duplicate()
	variant.resource_name = material.resource_name + "_local"
	variant.uv1_world_triplanar = false
	_local_variants[key] = variant
	return variant

static var _grain: Dictionary = {}

## Paint, plaster and cloth in one plain colour still carry wear and a fine grain.
static func add_grain(material: StandardMaterial3D, in_world := true) -> void:
	if _grain.is_empty():
		var noise := FastNoiseLite.new()
		noise.seed = 1103
		noise.frequency = 0.05
		noise.fractal_octaves = 5
		noise.fractal_gain = 0.72
		var height := noise.get_seamless_image(256, 256)
		height.convert(Image.FORMAT_RGB8)
		# Between 90 and 100 % of the plain colour: seen as wear, never as a pattern.
		var tones := height.get_data()
		for i in tones.size():
			tones[i] = 230 + tones[i] / 10
		var wear := Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, tones)
		wear.generate_mipmaps()
		height.bump_map_to_normal_map(1.0)
		height.generate_mipmaps(true)
		_grain = {"wear": ImageTexture.create_from_image(wear), "relief": ImageTexture.create_from_image(height)}
	material.albedo_texture = _grain.wear
	material.normal_enabled = true
	material.normal_texture = _grain.relief
	material.normal_scale = 0.22
	material.uv1_triplanar = true
	material.uv1_world_triplanar = in_world
	material.uv1_triplanar_sharpness = 6.0
	material.uv1_scale = Vector3.ONE / (0.9 if in_world else 0.35)

func localize_moving_branch(branch: Node) -> void:
	if branch is MeshInstance3D and branch.material_override != null:
		branch.material_override = local_variant(branch.material_override)
	for child: Node in branch.get_children():
		localize_moving_branch(child)

func snapshot() -> Dictionary:
	var assets: Array[Dictionary] = []
	for id: String in CATALOG:
		var path: String = asset_path(id)
		assets.append({"id": id, "file": path, "loaded": ResourceLoader.exists(path), "repeat_m": CATALOG[id]["repeat_m"]})
	return {"assets": assets, "albedo_source": "authored PNG assets", "microdetail_source": "derived from the authored albedo", "projection": "world-space triplanar; local-space for movers"}

static func asset_path(id: String) -> String:
	return str(CATALOG.get(id, {}).get("root", ASSET_ROOT)) + id + ".png"

## Written by tools/build_surface_maps.py beside the albedo. Occlusion is red,
## roughness green, height blue.
func _get_detail_maps(id: String) -> Dictionary:
	if not _detail_maps.has(id):
		var base := asset_path(id).trim_suffix(".png")
		_detail_maps[id] = {"normal": load(base + "_normal.png"), "orm": load(base + "_orm.png")}
	return _detail_maps[id]

static func _plain_fallback(tint: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.8
	material.set_meta("asset_loaded", false)
	return material
