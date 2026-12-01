extends SceneTree
## Measure the actual curtain walls and the surveyed per-storey facade transforms.
const Facade = preload("res://scripts/tower_exterior.gd")
const Dimensions = preload("res://scripts/tower_dimensions.gd")
const Island = preload("res://scripts/nacre_island.gd")
const UNIT := AABB(Vector3(-0.5,-0.5,-0.5),Vector3.ONE)
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures.append(reason)

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var twin := Node3D.new()
	world.add_child(twin)
	twin.position = Dimensions.HESPERIE_HINGE
	var aube := Facade.add_aube(world,17)
	var lower_a := world.get_node("UnplayableLowerTowerFacade")
	var hesperie := Facade.add_hesperie(twin)
	var lower_h := world.get_node("HesperieLowerShaft")
	var head: MeshInstance3D = hesperie.get_node("CurtainWall")
	_check(is_equal_approx(head.global_position.y + head.mesh.size.y*0.5,Dimensions.ROOF_Y), "Vitrage absent sous le toit de Bravo.")
	_check(head.material_override is ShaderMaterial and aube.get_node("NomAube").text == "A U B E", "Le mur-rideau ou le couronnement nommé manque.")
	_check(is_equal_approx(head.mesh.size.x,63.32) and is_equal_approx(head.mesh.size.z,47.32), "Couronnement d’Hespérie mal dimensionné.")
	_check(aube.find_children("*","CollisionObject3D",true,false).is_empty(), "Le décor extérieur obstrue le secteur jouable.")
	for tower: StringName in [&"aube", &"hesperie"]:
		_test_survey(tower)
	var survey := Facade.new()
	survey._shaft(&"aube",Dimensions.BASE_Y,Dimensions.ROOF_Y,Vector3.ZERO,false)
	survey._aube_crown()
	var aube_bands := _check_batches(aube,survey._batches)
	_check_bounds(aube_bands, Dimensions.AUBE_GROUND, "Aube")
	survey._batches.clear()
	survey._shaft(&"hesperie",Dimensions.BASE_Y,Dimensions.HESPERIE_HINGE.y,Vector3.ZERO,false)
	var hesperie_bands := _check_batches(lower_h,survey._batches)
	survey._batches.clear()
	survey._shaft(&"hesperie",Dimensions.HESPERIE_HINGE.y,Dimensions.ROOF_Y,Dimensions.HESPERIE_HINGE,false)
	survey._hesperie_crown()
	var moving := _check_batches(hesperie,survey._batches)
	for piece in moving:
		hesperie_bands.append(Transform3D(Basis.IDENTITY,Dimensions.HESPERIE_HINGE) * piece)
	_check_bounds(hesperie_bands, Dimensions.HESPERIE_GROUND, "Hespérie")
	var safe_window := true
	var safe_gallery := true
	var safe_pad := true
	for piece: Transform3D in aube_bands:
		var bounds := piece * UNIT
		for y: float in [24.0,30.0]:
			safe_window = safe_window and not bounds.intersects(AABB(Vector3(11.7,y+1.06,-11.86),Vector3(2.35,4.22,23.72)))
	for piece: Transform3D in moving:
		var bounds := piece * UNIT
		safe_gallery = safe_gallery and not bounds.intersects(AABB(Vector3(-14.15,174.3,-1.46),Vector3(2.33,2.80,6.9)))
		safe_pad = safe_pad and not bounds.intersects(AABB(Vector3(-9.2,186.47,-3.0),Vector3(8.6,8.0,10.0)))
	_check(safe_window and safe_gallery and safe_pad, "Un raccord obstrue la baie de secours, la galerie de Bravo ou l’héliport.")
	var first_lower := _limits(lower_h)
	var first_active := head.global_position
	twin.rotation.z = deg_to_rad(7.2)
	twin.position += Vector3(-0.8,-1.8,0.2)
	_check(head.global_position.distance_to(first_active)>4.0 and _limits(lower_h) == first_lower, "Les fondations ont accompagné la partie qui bascule ou le sommet est immobile.")
	_check(is_equal_approx(_limits(lower_a).y,Dimensions.floor_y(117)), "Le vitrage coupe les résidences hautes ou laisse une brèche sous leur dalle.")
	var isolated := Facade.add_aube_shell(world,16,true)
	for part: MeshInstance3D in isolated.get_children():
		var open_floor := Dimensions.floor_y(116)
		_check(part.position.y+part.mesh.size.y*0.5 <= open_floor+0.0001 or part.position.y-part.mesh.size.y*0.5 >= open_floor+Dimensions.UPPER_PITCH-0.0001, "Enveloppe opaque devant la coursive sportive.")
	survey.free()
	world.free()
	for message in failures:
		push_error(message)
	print(("PASS" if failures.is_empty() else "FAIL") + " hotel exteriors: %d checks, 130 plates per tower, foundations, roof, collapse and open rescue bays." % checks)
	quit(0 if failures.is_empty() else 1)

func _limits(parent: Node3D) -> Vector2:
	var bounds := Vector2(INF,-INF)
	for child in parent.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			bounds.x = minf(bounds.x, child.global_position.y - child.mesh.size.y * 0.5)
			bounds.y = maxf(bounds.y, child.global_position.y + child.mesh.size.y * 0.5)
	return bounds

func _test_survey(tower: StringName) -> void:
	var base := Dimensions.footprint(tower,1)
	_check(base.size == Vector2(120,90) and base.get_area() == 10800, "Emprise au sol incorrecte.")
	for point: Vector2 in [base.position,base.end,Vector2(base.end.x,base.position.y),Vector2(base.position.x,base.end.y),base.get_center()]:
		_check(is_equal_approx(Island.ground_height(point),Dimensions.BASE_Y), "Le socle doit toucher le terrain aux quatre coins et au centre.")
	var surface := 0.0
	var prev_area := INF
	var regular := 0
	for level in range(1,131):
		var pitch := Dimensions.floor_y(level+1) - Dimensions.floor_y(level)
		var area := Dimensions.footprint(tower,level).get_area()
		_check(pitch >= 3.9 and pitch <= 6.01 and area <= prev_area, "Hauteur d’étage ou retrait incohérent au niveau %d." % level)
		if pitch < 4.1: regular += 1
		prev_area = area
		surface += area
	_check(regular == 115 and Dimensions.floor_y(131) == 42.0 and Dimensions.SUMMIT_Y-Dimensions.BASE_Y == 550.0, "Décompte ou altitude du sommet.")
	_check(surface == Dimensions.gross_area(tower) and surface == (1145208.0 if tower == &"aube" else 1126488.0), "La surface cumulée ne correspond pas à la surface des plateaux.")

func _check_batches(exterior: Node3D, records: Dictionary) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var groups := exterior.find_children("Fittings_*","MultiMeshInstance3D",true,false)
	_check(groups.size()>0 and groups.size()<=8, "Nombre de lots de façade hors budget.")
	for node in groups:
		var poses: Array = records[str(node.name).trim_prefix("Fittings_")]
		_check(poses.size() == node.multimesh.instance_count and node.material_override != null, "Pièces perdues au regroupement des matériaux.")
		transforms.append_array(poses)
	return transforms

func _check_bounds(poses: Array[Transform3D], footprint: Rect2, title: String) -> void:
	var bounds := poses[0] * UNIT
	for pose in poses:
		bounds = bounds.merge(pose * UNIT)
	_check(bounds.position.is_equal_approx(Vector3(footprint.position.x,Dimensions.BASE_Y,footprint.position.y)) and bounds.end.is_equal_approx(Vector3(footprint.end.x,Dimensions.SUMMIT_Y,footprint.end.y)), "Enveloppe mesurée erronée pour %s : %s" % [title,bounds])
