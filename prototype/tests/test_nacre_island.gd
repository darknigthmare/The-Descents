extends SceneTree
const Island = preload("res://scripts/nacre_island.gd")
var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, title: String) -> void:
	assertions += 1
	if not value:
		failures.append(title)
		push_error(title)

func _run() -> void:
	var island := Island.new()
	root.add_child(island)
	island.build()
	var terrain := island.get_node("ReliefDeNacre") as MeshInstance3D
	var landmarks := island.get_node("CoastalLandmarks")
	var bounds := terrain.mesh.get_aabb()
	_check(bounds.size.x == 590.0 and bounds.size.z == 420.0,"Survey grid spans 590 m × 420 m.")
	_check(bounds.position.y < Island.SEA_Y-8 and bounds.end.y > Island.SEA_Y+72,"Soundings and northern ridge straddle flood datum.")
	for point in [Vector2(-295,-218),Vector2(276,185),Vector2(276,-223),Vector2(-299,184)]:
		_check(Island.ground_height(point) < Island.SEA_Y-8,"Perimeter submerged: "+str(point))
	var chart := Island.landmarks()
	for key in ["phare","marina","palace","crete","promenade"]:
		var point: Vector3 = chart[key]
		_check(point.is_finite() and point.y > Island.SEA_Y,"Landmark visible above flood datum: "+key)
	_check(Island.ground_height(Island.MARINA) < Island.SEA_Y-2,"Marina hulls sit over water.")
	_check(Island.ground_height(Island.LIGHTHOUSE) > Island.SEA_Y+8,"Beacon stands on a real headland.")
	_check(island.building_count==29,"Twenty-nine fixed residential or hotel buildings precede the palace, yacht club and beacon.")
	_check(island.vegetation_count>20,"Headland and waterfront have distinct ground-anchored vegetation.")
	_check(island.find_children("*","CollisionObject3D",true,false).is_empty(),"Island set dressing must never change rescue physics.")
	var paving := island.get_node("RuesInondees") as MeshInstance3D
	_check(island.street_length>1500 and paving.mesh.get_aabb().position.y < Island.SEA_Y and paving.mesh.get_aabb().end.y > Island.SEA_Y+10,"Continuous street ribbons enter and emerge from the floodwater.")
	var vertices: PackedVector3Array = terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	_check(vertices.size()==(Island.GRID_X+1)*(Island.GRID_Z+1),"Indexed terrain is continuous across the survey.")
	for i in range(0,vertices.size(),421):
		var p := vertices[i]
		_check(is_equal_approx(p.y,Island.ground_height(Vector2(p.x,p.z))) and normals[i].y>0.0,
			"Grounded silhouette and normals at vertex "+str(i))
	_check(landmarks.get_child_count()==11,"All repeated district geometry batches into eleven material/mesh groups.")
	for batch: MultiMeshInstance3D in landmarks.get_children():
		_check(batch.multimesh.instance_count>0 and batch.gi_mode==GeometryInstance3D.GI_MODE_DISABLED,
			"Offshore batch stays populated without enlarging the playable GI volume: "+str(batch.name))
	# Walk the network from the west cape: no district may be an island of its own.
	var reached: Array[Array] = [[Island.CHAPEL, Island.CHAPEL + Vector2(9, 1)]]
	var pending := island.walks.duplicate()
	var grew := true
	while grew:
		grew = false
		for walk: Array in pending.duplicate():
			for known: Array in reached:
				var ends := Geometry2D.get_closest_points_between_segments(walk[0], walk[1], known[0], known[1])
				if ends[0].distance_to(ends[1]) < 6.0:
					reached.append(walk)
					pending.erase(walk)
					grew = true
					break
	_check(pending.is_empty(), "Every street, stair and quay joins one network: %s" % [pending])
	for place: Vector2 in [Island.LIGHTHOUSE, Island.SEMAPHORE, Island.KIOSK, Island.PALACE + Vector2(-34, 0), Vector2(-103, 38)]:
		var near := INF
		for walk: Array in reached:
			near = minf(near, place.distance_to(Geometry2D.get_closest_point_to_segment(place, walk[0], walk[1])))
		_check(near < 12.0, "Landmark reached on foot: %s, %.1f m" % [place, near])
	var node_count := island.get_child_count()
	island.build()
	_check(island.get_child_count()==node_count and island.building_count==29,"Repeated build retains a single island.")
	var report := "%d checks, %d resort buildings, %d vegetation clusters, %d static render groups, elevation %.1f to %.1f m above chart datum." % [assertions,island.building_count,island.vegetation_count,landmarks.get_child_count()+2,bounds.position.y-Island.SEA_Y,bounds.end.y-Island.SEA_Y]
	island.free()
	print(("PASS" if failures.is_empty() else "FAIL")+" Nacre island: "+report)
	quit(0 if failures.is_empty() else 1)
