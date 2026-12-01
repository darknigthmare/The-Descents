extends SceneTree
## Isolate the outer decoration. The campaign suites also test the glazed
## apertures, displaced gallery, impact sequence and real paths independently.
const Facade = preload("res://scripts/tower_exterior.gd")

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
	twin.position = Vector3(46,-144,-6)
	var aube := Facade.add_aube(world,17)
	var hesperie := Facade.add_hesperie(twin)
	var core: MeshInstance3D = hesperie.get_node("CurtainWall")
	var volume := core.mesh as BoxMesh
	_check(volume != null and volume.size == Vector3(23.8,186.0,23.8), "Le volume vitré d’Hespérie doit conserver sa hauteur et son emprise.")
	_check(is_equal_approx(core.global_position.y + volume.size.y*0.5,42.0), "Le haut du vitrage doit coïncider avec le toit de Bravo.")
	_check(core.material_override is ShaderMaterial, "Le matériau de mur-rideau manque.")
	_check(aube.get_node("NomAube").text == "A U B E", "Le couronnement sud doit porter le nom d’Aube.")
	# The headless renderer discards instance transforms after upload. Inspect
	# the exact poses that the production builders pass to MultiMesh.
	var survey := Facade.new()
	survey._build_aube(17)
	var aube_bands := _check_batches(aube,survey._batches)
	survey._batches.clear()
	survey._build_hesperie()
	var hesperie_bands := _check_batches(hesperie,survey._batches)
	var sample_local: Vector3 = survey._batches["ceramic"][40].origin
	survey.free()
	_check(aube_bands.size() >= 200, "Le relief d’Aube doit courir sur toute la hauteur de la tour.")
	_check(hesperie_bands.size() >= 150, "Le mur-rideau doit comporter des éléments physiques en relief.")
	var box := AABB(Vector3.ONE * -0.5,Vector3.ONE)
	var safe_observation := true
	var safe_gallery := true
	var safe_pad := true
	for pose: Transform3D in aube_bands:
		var bounds: AABB = pose * box
		# All six impacted panels are on this side. Each starts at y+1.075.
		for y: float in [24.0,30.0]:
			safe_observation = safe_observation and not bounds.intersects(AABB(Vector3(11.7,y+1.06,-11.86),Vector3(2.35,4.22,23.72)))
	for pose: Transform3D in hesperie_bands:
		var bounds: AABB = pose * box
		safe_gallery = safe_gallery and not bounds.intersects(AABB(Vector3(-14.15,174.3,-1.46),Vector3(2.33,2.80,6.9)))
		safe_pad = safe_pad and not bounds.intersects(AABB(Vector3(-9.2,186.47,-3.0),Vector3(8.6,8.0,10.0)))
	_check(safe_observation, "Une pièce de décor obstrue les ouvertures endommagées d’Aube.")
	_check(safe_gallery, "Une pièce de façade recouvre le balcon ou la porte de repli de Bravo.")
	_check(safe_pad, "Une pièce de couronnement déborde au-dessus de l’aire hélico.")
	var curtain: MultiMeshInstance3D = hesperie.get_node("Fittings_ceramic")
	var intact := curtain.to_global(sample_local)
	twin.rotation.z = deg_to_rad(7.2)
	twin.position += Vector3(-0.8,-1.8,0.2)
	_check(curtain.to_global(sample_local).is_equal_approx(twin.to_global(sample_local)), "Les bandeaux doivent suivre le pivot de la tour.")
	_check(curtain.to_global(sample_local).distance_to(intact)>2.0, "Le changement de pose de l’Hespérie doit être visible.")
	var lowest_only := Node3D.new()
	world.add_child(lowest_only)
	var first_slice := Facade.add_aube(lowest_only,25)
	_check(first_slice.get_node("Fittings_rooms").multimesh.instance_count > aube.get_node("Fittings_rooms").multimesh.instance_count, "Les fenêtres simulées doivent s’arrêter au pied du premier étage jouable.")
	world.free()
	for message in failures:
		push_error(message)
	print(("PASS" if failures.is_empty() else "FAIL") + " hotel exteriors: %d checks; %d Aube and %d Hesperie fittings, observation bays, Bravo retreat, roof and collapse." % [checks,aube_bands.size(),hesperie_bands.size()])
	quit(0 if failures.is_empty() else 1)

func _check_batches(exterior: Node3D, source: Dictionary) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var groups := exterior.find_children("Fittings_*","MultiMeshInstance3D",true,false)
	_check(groups.size()>0 and groups.size()<=8, "Le nombre de lots par tour dépasse le budget.")
	_check(exterior.find_children("*","CollisionObject3D",true,false).is_empty(), "Le décor extérieur ne doit créer aucun obstacle physique.")
	for node in groups:
		var mm: MultiMesh = node.multimesh
		_check(mm.mesh is BoxMesh and mm.instance_count>0 and node.material_override != null, "Lot vide ou matériau absent.")
		var style := str(node.name).trim_prefix("Fittings_")
		var poses: Array = source[style]
		_check(poses.size() == mm.instance_count, "Des pièces du projet de façade manquent dans le lot rendu.")
		transforms.append_array(poses)
	return transforms
