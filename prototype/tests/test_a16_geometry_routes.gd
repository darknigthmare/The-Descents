extends SceneTree
## Traverse the built collision world with a standing capsule, including both
## changing-room thresholds. Every route sample must be clear and supported.

const Stage = preload("res://content/a16/architecture.gd")
const Mission = preload("res://content/a16/intervention.gd")
const BODY_HEIGHT := 1.72
const RADIUS := 0.36

var _space: PhysicsDirectSpaceState3D
var _query := PhysicsShapeQueryParameters3D.new()
var _checks: int
var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var stage := Stage.new()
	root.add_child(stage)
	await physics_frame
	await physics_frame
	_space = stage.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = BODY_HEIGHT
	_query.shape = capsule
	_query.collision_mask = 1
	var escort := PackedVector2Array([Vector2(12,-13)])
	for stop: Vector3 in Mission.WALK_ROUTE:
		escort.append(Vector2(stop.x, stop.z))
	_path("trajet d’accompagnement", escort)
	# Hors du trou entre les vestiaires, rien ne relie plus les deux moitiés.
	for x in range(-23, 24):
		_check(x in [2] or not _clear(Vector2(x + 0.3, 0)) or not _has_ground(Vector2(x + 0.3, 0)), "La salle se traverse encore tout droit en x=%d." % x)
	var straight := Vector2(12,-13).distance_to(Vector2(-3,-13)) + 29.0 + 9.5
	var walked := 0.0
	for i in range(1, escort.size()): walked += escort[i].distance_to(escort[i - 1])
	_check(walked > straight * 1.3, "Le détour ne rallonge pas l’escorte (%.0f m)." % walked)
	_check(not _clear(Vector2(-3,-7.4)) and not _clear(Vector2(-3,7.4)), "Le couloir des vestiaires reste ouvert de bout en bout.")
	_path("repli vers ancrage sud", PackedVector2Array([Vector2(-13,16), Vector2(14,16), Vector2(14,5.3)]))
	_path("traversée nord vers accueil", PackedVector2Array([Vector2(14,-5.3), Vector2(14,-13), Vector2(12,-13)]))
	_path("approche de la monitrice", PackedVector2Array([Vector2(12,-13), Vector2(11,-15.4)]))
	_path("lecture vidéo", PackedVector2Array([Vector2(-6.7,-13), Vector2(-6,-12)]))
	for z in [-4.25,4.25]:
		_path("entrée vestiaire", PackedVector2Array([Vector2(-3,z), Vector2(1.8,z), Vector2(5.8,z)]))
	_path("accès terrain", PackedVector2Array([Vector2(-6.7,3.2), Vector2(-10,3.2), Vector2(-20,3.2)]))
	for edge in [Vector2(14,3.3),Vector2(14,-3.3),Vector2(8.87,0)]:
		_check(not _clear(edge), "Garde solide manquant en %s" % edge)
	for point in [Vector2(9.6,-2.6),Vector2(14,0),Vector2(23.4,2.2)]:
		_check(not _has_ground(point), "La brèche contient une dalle en %s" % point)
	for point in [Vector2(-23.2,-22.6),Vector2(23.1,-22.6),Vector2(-23.2,22.5),Vector2(23.1,22.5)]:
		_check(_has_ground(point), "Angle du plateau sans dalle %s" % point)
	for point in [Vector2(-24.1,-20),Vector2(24.1,-20),Vector2(-2,24.1),Vector2(-2,-24.1)]:
		_check(not _has_ground(point), "Sol hors de l’emprise de 48 m en %s" % point)
	var debris := stage.get_node("DegatsA16") as Node3D
	var court := stage.get_node("TerrainEtEscalade")
	_check(debris.visible and debris.get_child_count() > 0, "Les débris du palier manquent en mission.")
	_check(debris.find_children("*","CollisionObject3D",true,false).is_empty(), "Les débris ne doivent pas bloquer l’escorte.")
	stage.set_tsunami_damage(false)
	await physics_frame
	await physics_frame
	_check(not debris.visible and stage.get_node("CoursiveIntacte").visible, "Le palier intact conserve les débris.")
	_path("coursive intacte", PackedVector2Array([Vector2(14,6), Vector2(14,-6)]))
	_path("liaison transversale intacte", PackedVector2Array([Vector2(8.87,0), Vector2(23.1,0)]))
	_path("vestiaires intacts", PackedVector2Array([Vector2(-13,16), Vector2(-3,16), Vector2(-3,-13), Vector2(12,-13)]))
	_check(not _clear(Vector2(2.3,0)), "La cloison des vestiaires est trouée avant la vague.")
	_check(not _clear(Vector2(23.66,0)), "Le garde-corps extérieur de la coursive intacte manque.")
	stage.set_tsunami_damage(true)
	await physics_frame
	await physics_frame
	_check(stage.get_node("TerrainEtEscalade") == court and stage.get_node("DegatsA16") == debris and debris.visible, "Le changement d’état a reconstruit le palier.")
	_check(not _has_ground(Vector2(14,0)) and not _clear(Vector2(14,3.3)), "La brèche et son garde-corps ne sont pas rétablis.")
	if _failures.is_empty():
		print("PASS geometry routes: %d checks; full 48 m footprint, two changing-room thresholds, escort and anchor routes, six-metre open break and three closed edges." % _checks)
	else:
		for msg in _failures:
			printerr(msg)
	stage.free()
	quit(0 if _failures.is_empty() else 1)

func _path(description: String, points: PackedVector2Array) -> void:
	for i in range(1,points.size()):
		var a := points[i - 1]
		var b := points[i]
		var count := ceili(a.distance_to(b) / 0.24)
		for n in range(count+1):
			var point := a.lerp(b, float(n)/count)
			_check(_clear(point) and _has_ground(point), "%s : passage ou appui manquant en %s" % [description,point])

func _clear(point: Vector2) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, Vector3(point.x,BODY_HEIGHT/2.0+0.05,point.y))
	return _space.intersect_shape(_query,1).is_empty()

func _has_ground(point: Vector2) -> bool:
	var origin := Vector3(point.x,0.27,point.y)
	var result := _space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 0.74,1))
	return not result.is_empty() and result.normal.y > 0.85

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(message)
