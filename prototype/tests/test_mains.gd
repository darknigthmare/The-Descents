extends SceneTree
## Alex's hands: tools drawn and put away, both hands on a job, blows that land
## once each, the body's movement answered then forgotten, and reduced motion.
const Hands = preload("res://scripts/mains.gd")
const Equipment = preload("res://scripts/equipment_director.gd")
var checks := 0
var failures := 0
var blows := 0
var camera: Camera3D
var hands: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", message)

func _wait(seconds: float, step := Vector3.ZERO, turn := 0.0) -> void:
	for i in roundi(seconds * 60.0):
		camera.position += step / 60.0
		camera.rotate_y(turn / 60.0)
		hands._process(1.0 / 60.0)

## Nothing the hands hold may leave the space in front of the eye.
func _in_view(at: Vector3) -> bool:
	return at.is_finite() and at.z < -0.15 and at.length() < 1.2

## How far a fingertip is from the handle.
func _tip(hand: Node3D, finger: int) -> float:
	var bones: Skeleton3D = hand.get_node("Skeleton3D")
	# The fourth bone of a finger is its tip.
	var at := bones.get_bone_global_pose(4 + finger * 4).origin
	return Vector2(at.x, at.z).length()

func _run() -> void:
	camera = Camera3D.new()
	root.add_child(camera)
	hands = Hands.new()
	camera.add_child(hands)
	hands.set_process(false)
	hands.impact.connect(func() -> void: blows += 1)
	await process_frame
	_wait(1.0)
	_check(not hands.right.visible and hands.left.visible and hands._torch.visible, "Au repos : torche seule.")
	for id: String in Equipment.TOOLS:
		_check(Hands.HELD.has(id), id + " n’a pas de tenue en main.")
		hands.hold(id)
		_wait(0.8)
		_check(hands._tool == id and hands._raise == 1.0 and hands.right.visible and hands._item.get_child_count() == 1, id + " n’est pas sorti.")
		_check(_in_view(hands.right.position), "%s hors champ : %s" % [id, hands.right.position])
		var rest: Transform3D = hands.right.transform
		blows = 0
		var duration := 1.8
		for i in 108:
			hands.work("chantier", i / 108.0, duration)
			hands._process(1.0 / 60.0)
			if i == 54:
				_check(hands._both == 1.0 and not hands._torch.visible and hands.left.visible, id + " : la seconde main n’aide pas.")
				_check(not hands.right.transform.is_equal_approx(rest), id + " ne bouge pas au travail.")
				_check(maxf(_tip(hands._fists[0], 1), _tip(hands._fists[1], 1)) < (0.07 if id == "extinguisher" else 0.045), id + " : les doigts ne tiennent pas le manche.")
				_check(hands._jet.playing == (id == "extinguisher"), id + " : le jet.")
			_check(hands.right.transform.is_finite(), id + " : pose invalide.") if i % 27 == 0 else null
		_check(blows == {"fire_axe": 3, "halligan": 1, "bolt_cutter": 1, "extinguisher": 0}[id], "%s : %d chocs." % [id, blows])
		_check(id == "extinguisher" or hands._hits.stream == Hands.SOUNDS[id], id + " frappe avec le son d’un autre.")
		hands.work("")
		_wait(1.0)
		_check(not hands._jet.playing, "Le jet continue seul.")
		_check(hands._torch.visible and hands.right.position.distance_to(rest.origin) < 0.01, id + " ne revient pas au repos.")
	hands.hold("")
	_wait(0.6)
	_check(not hands.right.visible, "L’outil n’est pas rangé.")
	hands.hold("fire_axe")
	hands.touch()
	_wait(0.1)
	var reach := _tip(hands._open.get_child(0), 1)
	_wait(0.2)
	_check(hands._open.visible and not hands.right.visible, "La main libre ne va pas à l’objet.")
	_check(reach > 0.10 and _tip(hands._open.get_child(0), 1) < reach - 0.02, "Les doigts ne se referment pas sur l’objet.")
	_wait(1.2)
	_check(not hands._open.visible and hands.right.visible, "La main libre reste tendue.")
	var bones: Skeleton3D = hands._fists[1].get_node("Skeleton3D")
	_check(bones.get_bone_count() == 20 and bones.get_bone_name(1) == "Finger00" and bones.get_bone_name(17) == "Thumb0", "Le squelette du gant a changé d’ordre.")
	var lamp := SpotLight3D.new()
	camera.add_child(lamp)
	hands.lit_by(lamp)
	_wait(0.1)
	var pressing := bones.get_bone_pose_rotation(17)
	_wait(0.5)
	_check(not pressing.is_equal_approx(bones.get_bone_pose_rotation(17)) and hands._hits.stream == Hands.SOUNDS.torch, "Le pouce n’actionne pas la torche.")
	# Walking swings the hands; stopping settles them.
	_wait(1.0, Vector3(0, 0, -3.7))
	_check(hands.phase > 3.0 and hands.rig.position.length() > 0.002 and hands.rig.position.length() < 0.05, "Marche : %s" % hands.rig.position)
	_wait(0.3, Vector3.ZERO, 3.0)
	_check(absf(hands._lag.x) > 0.01 and absf(hands._lag.x) < 0.1, "Le regard n’entraîne pas les mains : %.3f" % hands._lag.x)
	_wait(1.5)
	_check(absf(hands._lag.x) < 0.001 and hands.rig.position.length() < 0.006, "Les mains ne se posent pas.")
	_wait(0.6, Vector3(0, -5.0, 0))
	_wait(0.08)
	_check(hands.dip() < -0.01 and hands.dip() > -0.15, "Réception : %.3f" % hands.dip())
	_wait(1.5)
	_check(absf(hands.dip()) < 0.002, "Les genoux restent pliés.")
	camera.position += Vector3(40, 60, 0)
	_wait(0.05)
	_check(absf(hands.dip()) < 0.002 and hands._pace < 0.1, "Une téléportation secoue les mains.")
	hands.reduced = true
	_wait(0.5, Vector3(0, 0, -6.0), 2.0)
	_check(hands.rig.position == Vector3.ZERO and hands.rig.rotation == Vector3.ZERO, "Mouvements réduits : les mains balancent encore.")
	hands.free_left = false
	_wait(0.5)
	_check(not hands.left.visible, "La torche reste en main sur la corde.")
	camera.free()
	for i in 4: # The mixer lets go of the last sounds.
		OS.delay_msec(40)
		await process_frame
	print("PASS mains: %d checks" % checks if failures == 0 else "%d failures" % failures)
	quit(mini(failures, 1))
