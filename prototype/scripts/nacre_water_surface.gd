extends RefCounted

const Island = preload("res://scripts/nacre_island.gd")
const Dimensions = Island.Dimensions
## The ocean shares a chart datum, mesh density and shader across both viewports.

static func add_to(chart: Node3D) -> MeshInstance3D:
	var grid := PlaneMesh.new()
	grid.size = Vector2(6400,6400)
	grid.subdivide_width = 160
	grid.subdivide_depth = 160
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/water.gdshader")
	# The shallows are transparent: draw them after the clouds, before rain and glass.
	surface.render_priority = -10
	surface.set_shader_parameter("swell", preload("res://assets/weather/houle_nacre.png"))
	var centres := PackedVector3Array()
	var halves := PackedVector3Array()
	var upper: Array[AABB] = []
	for tower: StringName in [&"aube", &"hesperie"]:
		for tier in Dimensions.TIER_STARTS.size():
			var first := Dimensions.TIER_STARTS[tier]
			var top := Dimensions.ROOF_Y if tier == Dimensions.TIER_STARTS.size() - 1 else Dimensions.floor_y(Dimensions.TIER_STARTS[tier + 1])
			var plate := Dimensions.footprint(tower, first)
			var low := Dimensions.floor_y(first)
			var hinge := Dimensions.HESPERIE_HINGE
			if tower == &"hesperie" and top > hinge.y:
				var foot := maxf(low, hinge.y)
				upper.append(AABB(Vector3(plate.position.x, foot, plate.position.y) - hinge, Vector3(plate.size.x, top - foot, plate.size.y)))
				top = foot
			if top > low:
				centres.append(Vector3(plate.get_center().x, (low + top) * 0.5, plate.get_center().y))
				halves.append(Vector3(plate.size.x, top - low, plate.size.y) * 0.5)
	surface.set_shader_parameter("leaning_from", centres.size())
	surface.set_shader_parameter("twin_pose", Transform3D(Basis.IDENTITY, Dimensions.HESPERIE_HINGE).affine_inverse())
	for part in upper:
		centres.append(part.get_center())
		halves.append(part.size * 0.5)
	surface.set_shader_parameter("tower_centre", centres)
	surface.set_shader_parameter("tower_half", halves)
	var sea := MeshInstance3D.new()
	sea.name = "water"
	sea.position.y = Island.SEA_Y
	sea.mesh = grid
	sea.material_override = surface
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chart.add_child(sea)
	return sea
