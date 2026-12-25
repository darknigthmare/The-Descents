extends RefCounted
## Rendering budget for the assembled world. It hides what a camera cannot
## resolve or see; nodes, collisions, interactions and saves are untouched.

# An object leaves the view near three pixels tall at 1080p. The floor keeps
# every prop on the roofs and storeys available to the 4x binoculars.
const DISTANCE_PER_METRE := 250.0
# Furniture, stairs and fittings behind the tower glazing can go sooner.
const INDOOR_DISTANCE_PER_METRE := 80.0
const NEAREST_CUTOFF := 150.0
const FARTHEST_CUTOFF := 1500.0
const OCCLUDER_SPAN := 4.0

static func apply(world: Node3D) -> Dictionary:
	var result := {"ranged": 0, "occluders": 0}
	for node: GeometryInstance3D in world.find_children("*", "GeometryInstance3D", true, false):
		# Room furniture is batched: no piece of it reads through the glazing from afar.
		if node is MultiMeshInstance3D and world.get_path_to(node).get_name(0).begins_with("Floor") and node.visibility_range_end == 0.0:
			node.visibility_range_end = NEAREST_CUTOFF
			node.visibility_range_end_margin = 4.0
			result.ranged += 1
		if node is MeshInstance3D and node.mesh != null:
			var branch := world.get_path_to(node).get_name(0)
			var indoors := branch.begins_with("Floor") or branch == &"TraversalNetwork"
			if node.visibility_range_end == 0.0 and _set_range(node, INDOOR_DISTANCE_PER_METRE if indoors else DISTANCE_PER_METRE):
				result.ranged += 1
			if _add_occluder(world, node):
				result.occluders += 1
	return result

## Things smaller than this throw no sun shadow worth a draw call.
const SHADOW_FROM := 0.5
## Below this size a piece leaves the picture with its storey.
const PIECE := 3.0

## Rails, treads, skirtings: hundreds of anonymous boxes, one draw call each and
## as many again in the shadow map. They are drawn together, by material. The
## boxes themselves stay for their collisions, on no layer. Slabs are left alone:
## the tide leaves its residue on each of them.
static func batch(world: Node3D) -> int:
	var cube := BoxMesh.new()
	var saved := 0
	var groups: Array[Node] = world.get_children().filter(func(n: Node) -> bool: return str(n.name).begins_with("Floor"))
	var network := world.get_node_or_null("TraversalNetwork")
	if network:
		groups.append_array(network.get_children())
	for group: Node in groups:
		var lots := {}
		for box: Node in group.get_children():
			if not box is MeshInstance3D or not str(box.name).begins_with("@") or not box.mesh is BoxMesh or not box.is_visible_in_tree() or box.layers != 1 or box.material_overlay != null:
				continue
			var size: Vector3 = box.mesh.size * box.scale
			var wide := size[size.max_axis_index()]
			var key := [box.material_override, box.gi_mode, box.cast_shadow if wide >= SHADOW_FROM else 0, wide < PIECE]
			lots.get_or_add(key, []).append(box)
		for key: Array in lots:
			if lots[key].size() < 3 or key[0] == null:
				continue
			var lot := MultiMesh.new()
			lot.transform_format = MultiMesh.TRANSFORM_3D
			lot.mesh = cube
			lot.instance_count = lots[key].size()
			for i in lots[key].size():
				var box: MeshInstance3D = lots[key][i]
				lot.set_instance_transform(i, box.transform * Transform3D(Basis.from_scale(box.mesh.size), Vector3.ZERO))
				box.layers = 0
				saved += 1
			var node := MultiMeshInstance3D.new()
			node.name = "LotPetit" if key[3] else "Lot"
			node.multimesh = lot
			node.material_override = key[0]
			node.gi_mode = key[1]
			node.cast_shadow = key[2]
			group.add_child(node)
	return saved

static func _set_range(node: MeshInstance3D, per_metre: float) -> bool:
	var size := (node.global_transform * node.get_aabb()).size
	var limit := maxf(NEAREST_CUTOFF, size[size.max_axis_index()] * per_metre)
	if limit >= FARTHEST_CUTOFF:
		return false
	node.visibility_range_end = limit
	node.visibility_range_end_margin = 4.0
	return true

# A solid box is its own exact occluder: openings in the slabs stay open.
static func _add_occluder(world: Node3D, node: MeshInstance3D) -> bool:
	if OS.has_feature("web") or not node.mesh is BoxMesh:
		return false
	var fixed_facade := node.name.begins_with("CurtainWall") and node.get_parent().get_parent() == world
	if node.gi_mode != GeometryInstance3D.GI_MODE_STATIC and not fixed_facade:
		return false
	var size: Vector3 = (node.mesh as BoxMesh).size
	if int(size.x >= OCCLUDER_SPAN) + int(size.y >= OCCLUDER_SPAN) + int(size.z >= OCCLUDER_SPAN) < 2:
		return false
	var shape := BoxOccluder3D.new()
	# Stay inside the visible faces so a slab never culls its own finishes.
	shape.size = (size - Vector3.ONE * 0.06).max(Vector3.ONE * 0.02)
	var occluder := OccluderInstance3D.new()
	occluder.name = "Occulteur"
	occluder.occluder = shape
	node.add_child(occluder)
	return true
