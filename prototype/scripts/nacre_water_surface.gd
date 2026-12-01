extends RefCounted

const Island = preload("res://scripts/nacre_island.gd")
## The ocean shares a chart datum, mesh density and shader across both viewports.

static func add_to(chart: Node3D) -> MeshInstance3D:
	var grid := PlaneMesh.new()
	grid.size = Vector2(6400,6400)
	grid.subdivide_width = 100
	grid.subdivide_depth = 100
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/water.gdshader")
	var sea := MeshInstance3D.new()
	sea.name = "water"
	sea.position.y = Island.SEA_Y
	sea.mesh = grid
	sea.material_override = surface
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chart.add_child(sea)
	return sea
