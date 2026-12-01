extends SceneTree
const Scope = preload("res://scripts/coastal_scope.gd")
const Island = preload("res://scripts/nacre_island.gd")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures.append(reason)

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var chart := Node3D.new()
	stage.add_child(chart)
	chart.position = Vector3(11,29,12)
	chart.rotation.y = 0.42
	var camera := Camera3D.new()
	stage.add_child(camera)
	var player := StaticBody3D.new()
	stage.add_child(player)
	var own := CollisionShape3D.new()
	player.add_child(own)
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2,3.0,2.2)
	own.shape = shape
	player.position = Vector3(800,30,0)
	var scope := Scope.new()
	root.add_child(scope)
	scope.close_scope()
	_check(not scope.active and not scope.visible,"L’optique est rangée au chargement.")
	camera.fov = 91.5
	camera.cull_mask = 0x1F
	var original := camera.fov
	var mask := camera.cull_mask
	scope.open_scope(camera,chart,player)
	var first_zoom := camera.fov
	_check(scope.visible and scope.active,"Ouverture de l’optique.")
	_check(is_equal_approx(tan(deg_to_rad(original)*0.5)/tan(deg_to_rad(first_zoom)*0.5),4.0),"Facteur d’agrandissement réel.")
	_check(camera.cull_mask == 0x19,"Les outils et libellés sont masqués, les autres couches préservées.")
	scope.open_scope(camera,chart,player)
	_check(is_equal_approx(camera.fov,first_zoom),"Une ouverture répétée ne cumule pas le zoom.")
	var landmarks := Island.landmarks()
	for key: String in landmarks:
		var point: Vector3 = landmarks[key]
		camera.global_position = chart.to_global(point+Vector3(0,34,18))
		camera.look_at(chart.to_global(point))
		await physics_frame
		scope.update_scope("Grain au large")
		_check(String(scope.landmark_id)==key,"Relevé du repère " + key)
		_check(absf(scope.range_metres-Vector2(34,18).length())<0.05,"Distance physique de " + key)
		_check(absf(angle_difference(deg_to_rad(scope.azimuth_degrees),0.0))<0.01,"Nord de la carte " + key)
	var marker: Vector3 = chart.to_global(landmarks.phare)
	camera.global_position = chart.to_global(landmarks.phare + Vector3(0,34,18))
	camera.look_at(marker)
	var between := camera.global_position.lerp(marker,0.33)
	player.global_position = between
	await physics_frame
	await physics_frame
	scope.update_scope("")
	_check(scope.landmark_id == &"phare","La capsule du joueur est exclue du rayon optique.")
	var wall := StaticBody3D.new()
	stage.add_child(wall)
	var obstacle := CollisionShape3D.new()
	obstacle.shape = shape
	wall.add_child(obstacle)
	wall.global_position = between
	await physics_frame
	await physics_frame
	scope.update_scope("")
	_check(scope.landmark_id.is_empty() and scope.range_metres==0,"Un mur réellement rencontré masque le nom et la distance.")
	wall.free()
	await physics_frame
	camera.look_at(camera.global_position+chart.global_basis.x*10)
	scope.update_scope("")
	_check(scope.landmark_id.is_empty() and absf(scope.azimuth_degrees-90.0)<0.01,"Détourner le regard vide le repérage et indique l’est.")
	scope.close_scope()
	_check(camera.cull_mask==mask and is_equal_approx(camera.fov,original),"Le rangement restaure le champ choisi et le masque exact.")
	var shell := MeshInstance3D.new()
	var masonry := BoxMesh.new()
	masonry.size = Vector3(5,8,5)
	shell.mesh = masonry
	shell.position = between
	shell.rotation.z = 0.3
	stage.add_child(shell)
	shell.add_to_group(&"nacre_optical_obstacles")
	camera.look_at(marker)
	scope.open_scope(camera,chart,player)
	scope.update_scope("")
	_check(scope.landmark_id.is_empty(),"Une coque visuelle inclinée et sans collider masque un repère.")
	shell.position += Vector3(30,0,0)
	scope.update_scope("")
	_check(scope.landmark_id == &"phare","La visibilité suit la pose de la coque.")
	# From the flooded north shore the massif is between this point and the lantern.
	camera.global_position = chart.to_global(Vector3(-75,Island.SEA_Y + 3,-178))
	camera.look_at(marker)
	scope.update_scope("")
	_check(scope.landmark_id.is_empty(),"La crête masque le phare depuis le rivage nord.")
	scope.free()
	_check(camera.cull_mask==mask and is_equal_approx(camera.fov,original),"Quitter la scène restaure l’optique.")
	stage.free()
	for failure in failures:
		push_error(failure)
	print(("PASS" if failures.is_empty() else "FAIL") + " coastal scope: %d checks; actual sights, bearings, ranges, body, wall, moving shell, terrain and restoration." % checks)
	quit(0 if failures.is_empty() else 1)
