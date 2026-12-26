extends SceneTree
## Alternative tools, finishes and gloves: each exists, fits the hand, is saved,
## and leaves the mission as it was.
const Loadout := preload("res://scripts/loadout.gd")
const Hands := preload("res://scripts/mains.gd")
const Preferences := preload("res://scripts/preferences_store.gd")
const Equipment := preload("res://scripts/equipment_director.gd")
const Pool := preload("res://scripts/pool.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _run() -> void:
	# Settings and lists cannot drift apart.
	for key: String in Loadout.settings():
		_check(Preferences.DEFAULTS.get(key) == 0.0 and Preferences.LIMITS[key] == Vector2(0, Loadout.settings()[key]), key + " is not a setting with the right range.")
	_check(Loadout.SLOTS == Equipment.TOOLS, "The slots are not the mission's tools.")
	Loadout.apply(Preferences.DEFAULTS)
	for slot: String in Loadout.SLOTS:
		_check(Loadout.title(slot) == Equipment.TITLES[slot] and Loadout.pace(slot) == 1.0 and Loadout.stride(slot) == 1.0, slot + " changed by default.")
	_check(Loadout.gloves() == null, "The issued gloves lost their paint.")
	# Every model loads, stands upright within reach, and nothing is best at all.
	for slot: String in Loadout.SLOTS:
		for index in Loadout.TOOLS[slot].size():
			Loadout.apply({"tool_" + slot: index})
			var entry := Loadout.tool(slot)
			var model := Loadout.instantiate(slot)
			_check(model != null, entry.title + " has no model.")
			if index > 0:
				_check((entry.work > 1.0) != (entry.walk > 1.0), entry.title + " has no price.")
				var box := AABB()
				for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
					box = box.merge(part.get_aabb())
					_check(part.material_override != null, entry.title + " has a bare part: " + part.name)
				_check(absf(box.position.y) < 0.03 and absf(box.end.y - entry.tall) < 0.05 and box.size.x < 0.45, "%s stands wrong: %s" % [entry.title, box])
			model.free()
	# Finishes reach the paint and the steel, never the rubber.
	for index in range(1, Loadout.FINISHES.size()):
		Loadout.apply({"tool_fire_axe": 1, "finish_fire_axe": index, "finish_halligan": index})
		var other := Loadout.instantiate("fire_axe")
		_check(other.get_node("Peinture").material_override.get_shader_parameter("pattern") == Loadout.FINISHES[index].pattern, "Finish %d is missing." % index)
		_check(other.get_node("Acier").material_override.shader == Loadout.FINISH and other.get_node("Caoutchouc").material_override is StandardMaterial3D, "Finish %d painted the wrong parts." % index)
		other.free()
		var issued := Loadout.instantiate("halligan")
		var painted := 0
		for part: MeshInstance3D in issued.find_children("*", "MeshInstance3D", true, false):
			for surface in part.mesh.get_surface_count():
				painted += 1 if part.get_active_material(surface) is ShaderMaterial else 0
		_check(painted >= 2, "Finish %d does not reach the issued tool." % index)
		issued.free()
	# The hands follow a change at once, and keep each tool in hand.
	var hands := Hands.new()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.add_child(hands)
	await process_frame
	for slot: String in Loadout.SLOTS:
		for index in 3:
			Loadout.apply({"tool_" + slot: index, "gloves": index * 4})
			hands.hold(slot)
			for i in 30:
				hands._process(0.05)
			_check(hands._tool == slot and hands._item.get_child_count() == 1 and hands.right.visible, "%s %d is not in hand." % [slot, index])
			_check((hands._fists[0].find_children("*", "MeshInstance3D", true, false)[0].material_override is ShaderMaterial) == (index > 0), "The gloves did not change.")
			hands.work("x", 0.5, 2.0)
			for i in 12:
				hands._process(0.05)
			hands._hits.stop()
			_check(not hands._torch.visible, "The second hand is not on " + Loadout.title(slot))
			hands.work("")
	camera.free()
	# A faster tool shortens the work and nothing else.
	var spent := []
	for index in [0, 1]:
		Loadout.apply({"tool_fire_axe": index})
		var job := Equipment.new()
		job.begin("equipment_boards_29")
		var time := 0.0
		while job.completed.is_empty() and time < 10.0:
			job.advance(0.02 * Loadout.pace("fire_axe"), true, true)
			time += 0.02
		spent.append(time)
		_check(job.completed == ["equipment_boards_29"], "The ledger depends on the tool.")
	_check(is_equal_approx(snappedf(spent[0] / spent[1], 0.05), 1.30), "The sledge does not work a third faster: %s" % [spent])
	Loadout.apply(Preferences.DEFAULTS)
	# The basin opens its mirror only for somebody standing over it.
	var pool := Pool.new(Vector2(6, 4), 1.5, 4.0)
	root.add_child(pool)
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.position = Vector3(60, 1.6, 0)
	eye.current = true
	pool._process(0.1)
	_check(pool._view == null, "A mirror nobody sees is drawn.")
	pool._open_mirror()
	_check(pool._lens.cull_mask == 1 and pool._view.size.x <= 512, "The mirror draws too much.")
	pool._process(0.1)
	_check(pool._view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "The mirror runs on unseen.")
	pool.still(true)
	_check(pool.water.get_shader_parameter("pace") == 0.0, "Reduced motion does not reach the basin.")
	pool.free()
	eye.free()
	for i in 6: # The mixer lets go of the last sounds.
		OS.delay_msec(40)
		await process_frame
	for failure in failures:
		push_error(failure)
	print("%s loadout: %d checks" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)
