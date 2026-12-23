extends SceneTree
## The descent played through the real chapter, from the 14 to the four
## endings: every critical place, its gestures, ropes, escorts and records.
const Chapter = preload("res://content/descente/chapitre.gd")
const Record = preload("res://content/descente/pointage.gd")
const Menace = preload("res://content/descente/menace.gd")
const DT := 1.0 / 60.0
const HESPERIE := ["H_JONCTION", "H_SALON", "H_CHAMBRES", "H_ESCALIER", "H_OBSERVATION", "H_RETOUR"]
## Loaded, not preloaded: Godot leaves a catalogue imported twice open at exit.
var Places: GDScript = load("res://content/descente/catalogue.gd")
var checks := 0
var failures: Array[String] = []
var chapter: Node3D
var ended := false

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL ", message)

func _run() -> void:
	var key := "qa_descente_%d" % Time.get_ticks_usec()
	await _records(key)
	chapter = _open(key)
	await process_frame
	_check(chapter.mode == "brief" and chapter.state.place == "A14", "Le 14 ne s’ouvre pas sur son briefing.")
	chapter._action("enter")
	var order: Array = Places.campaign("A14").keys()
	for id: String in order:
		await _play(id, "" if id != "I04" else "Isoler")
		if id == "A06":
			_check(not Places.get_place("A06").points.H.get("needs", []).is_empty(), "Hespérie sans condition.")
	_check(ended and chapter.state.ending == "jour", "Fin attendue : le jour revient. Obtenue : " + chapter.state.ending)
	_check(Places.proofs(chapter.state.facts) == Places.proofs_total(), "Preuves : %d sur %d." % [Places.proofs(chapter.state.facts), Places.proofs_total()])
	_check(not chapter.can_climb_back(), "La remontée reste ouverte après la chute.")
	# Resume: a new chapter reads the same record.
	var kept: Array = chapter.state.facts.duplicate()
	await _close()
	chapter = _open(key)
	await process_frame
	_check(chapter.state.place == "SORTIE" and chapter.state.facts == kept, "La reprise ne retrouve pas le pointage.")
	await _close()
	DirAccess.remove_absolute(Record.path_for(key))
	# The other endings start from what a player holds when reaching the node.
	for ending: Array in [["remontent", "Isoler", ["H_", "B0", "A0", "S0"]], ["porte", "Tenir", []], ["voix", "Laisser", []]]:
		ended = false
		var facts: Array = []
		for f: String in kept:
			if f.get_slice(".", 0) not in ["I04", "SORTIE"] and f.left(2) not in ending[2]: facts.append(f)
		if ending[0] == "voix": facts.append("B06.livre")
		var state := Record.initial()
		state.merge({"place": "I04", "from": "I03", "visited": ["A14", "S01", "I04"], "facts": facts}, true)
		_check(Record.save_checkpoint(Record.path_for(key), state) == OK, "Pointage de départ refusé.")
		chapter = _open(key)
		await process_frame
		chapter._action("enter")
		await _play("I04", ending[1])
		if ending[0] != "porte": await _play("SORTIE")
		_check(ended and chapter.state.ending == ending[0], "Fin attendue : %s. Obtenue : %s" % [ending[0], chapter.state.ending])
		_check(Places.epilogue(ending[0], facts, {}).size() >= 3, "Épilogue trop court.")
		await _close()
		DirAccess.remove_absolute(Record.path_for(key))
	for i in 6:
		OS.delay_msec(50)
		await process_frame
	print("PASS descente partie: %d checks" % checks if failures.is_empty() else "%d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _open(key: String) -> Node3D:
	var made := Chapter.new()
	made.embedded = true
	made.campaign_key = key
	root.add_child(made)
	return made

func _close() -> void:
	chapter.free()
	await process_frame

func _records(key: String) -> void:
	var path := Record.path_for(key)
	_check(Record.load_checkpoint(path).is_empty(), "Pointage fantôme.")
	var state := Record.initial()
	state.facts = ["A14.mesure", "I04.isole"]
	_check(Record.save_checkpoint(path, state) == OK and Record.load_checkpoint(path).facts == state.facts, "Aller-retour du pointage.")
	for bad: Dictionary in [{"facts": ["A14.invente"]}, {"facts": ["A14.mesure", "A14.mesure"]}, {"place": "A99"}, {"health": NAN}, {"ending": "autre"}, {"version": 2}, {"visited": "A14"}, {"facts": ["M01.trace"]}, {"visited": ["M01"]}]:
		var wrong := Record.initial()
		wrong.merge(bad, true)
		_check(Record.save_checkpoint(path, wrong) != OK, "Pointage invalide accepté : %s" % bad)
	var everything := Record.initial()
	everything.facts.append_array(Places.facts_in("A14"))
	everything.visited.append_array(Places.campaign("A14").keys())
	_check(Record.save_checkpoint(path, everything) == OK and Record.load_checkpoint(path).facts.size() == Places.facts_in("A14").size(), "Une partie complète ne tient pas dans le fichier.")
	DirAccess.remove_absolute(path)

func _tick(frames: int) -> void:
	for i in frames:
		if chapter.mode == "play": chapter.mission.tick(DT)

func _settle() -> void:
	for i in 3: await process_frame

## Does all a place offers, then takes its forward exit.
func _play(id: String, last := "") -> void:
	if chapter.state.place != id:
		chapter._go(id)
	_check(chapter.state.place == id, "Passage refusé vers " + id)
	if chapter.mode == "brief": chapter._action("enter")
	_check(chapter.mode == "play" and id in chapter.state.visited, id + " ne démarre pas.")
	await _settle()
	var mission: Node3D = chapter.mission
	var player: CharacterBody3D = chapter.player
	_check(mission.carte.walkable(mission.carte.mark_at(player.global_position)), id + " : arrivée dans un mur.")
	_check(not mission.objective().is_empty(), id + " sans objectif affiché.")
	for foe: Menace in mission.foes: foe.grace = 1e9
	var points: Dictionary = mission.place.points
	for turn in 8:
		var before: int = chapter.state.facts.size()
		for mark: String in points:
			if chapter.state.place != id or ended: break
			var point: Dictionary = points[mark]
			if point.kind in ["path", "exit"] or not mission.offered(mark) or not mission.open_to(point): continue
			if point.has("fact") and mission.has_fact(point.fact) and point.kind != "measure": continue
			if point.has("guard"):
				for foe: Menace in mission.foes: foe.position = foe.home + Vector3(0, 0, 0) if foe.home.distance_to(mission.carte.anchors[mark]) > 4.0 else foe.stops[1]
			if point.has("pin"):
				for foe: Menace in mission.foes: foe.position = mission.carte.anchors[mark] + Vector3(1.2, 0, 0)
			await _use(mark, point, last)
			if chapter.state.place != id or ended: return
		for foe: Menace in mission.foes:
			if chapter.state.place == id and foe.data.has("appease") and foe.data.appease.all(mission.has_fact) and not mission.has_fact(foe.data.fact) and foe.state != Menace.State.DONE:
				await _appease(foe)
			elif chapter.state.place == id and foe.kind == "E01" and not mission.has_fact(foe.data.fact):
				await _watch(foe)
		if chapter.state.facts.size() == before: break
	if ended or chapter.state.place != id: return
	_check(mission.current_goal().is_empty(), "%s : objectif restant « %s »" % [id, mission.objective()])
	for foe: Menace in mission.foes:
		_check(foe.position.is_finite() and foe.position.y > -20.0, "%s : %s hors du monde." % [id, foe.kind])

func _stand(at: Vector3) -> void:
	chapter.player.global_position = at + Vector3.UP * 0.07
	chapter.player.velocity = Vector3.ZERO
	await physics_frame
	await physics_frame

func _use(mark: String, point: Dictionary, last: String) -> void:
	var mission: Node3D = chapter.mission
	var id: String = mission.id
	await _stand(mission.carte.anchors[mark])
	_check(mission._target() == mark, "%s %s ne se vise pas (visé : %s)." % [id, mark, mission._target()])
	if mission._target() != mark: return
	_check(not mission.prompt().is_empty(), "%s %s sans invite." % [id, mark])
	if point.get("time", 0.0) > 0.0:
		# The Choir only lets its stations be touched between two waves.
		for i in 900:
			if not point.get("liaison", false) or (mission.wave() == 0.0 and mission._hazards[0].clock < 1.0): break
			_tick(1)
		mission.force_hold = true
		_tick(int(point.time / DT) + 6)
		mission.force_hold = false
		_check(not point.has("fact") or mission.has_fact(point.fact), "%s %s : geste sans effet." % [id, mark])
		return
	mission.interact()
	match point.kind:
		"choice", "call":
			var pick := 0
			for i in point.options.size():
				if not last.is_empty() and point.options[i].label.begins_with(last): pick = i
			_check(chapter.mode == "choice", "%s %s n’ouvre pas sa décision." % [id, mark])
			if point.options[pick].get("end", false): ended = true
			chapter._action("option_%d" % pick)
			await process_frame
		"read":
			_check(chapter.mode == "recording", "%s %s ne s’ouvre pas." % [id, mark])
			chapter._action("play")
		"measure":
			_check(mission.measures.has(mark) and mission.measures[mark] > 2.0, "%s %s : mesure nulle." % [id, mark])
			mission.architecture.set_shift(1)
			mission.interact()
			mission.architecture.set_shift(0)
		"rope": await _rope(mark, point)
		"escort":
			var goal: Vector3 = mission.carte.anchors[point.to]
			await _stand(goal)
			for i in 40:
				_tick(60)
				if mission._follow.is_empty(): break
			_check(mission.has_fact(point.fact), "%s : %s n’arrive pas au relais." % [id, point.who])

func _rope(mark: String, point: Dictionary) -> void:
	var mission: Node3D = chapter.mission
	var down: bool = mission.carte.anchors[mark].y > mission.carte.anchors[point.to].y
	_check(mission.is_traversing(), mission.id + " : la ligne ne prend pas.")
	for i in 1500:
		if mission.rope.is_empty(): break
		mission.climb((1.0 if down else -1.0) * DT * 2.5)
		if not mission.rope.is_empty() and mission.place.points[mark].has("block") and not mission.has_fact(point.fact) and absf(mission.rope.at / mission.rope.length - point.block.at) < 0.02:
			mission.rope.blocked = true
			mission.force_hold = true
			for j in int(point.block.time / DT) + 8:
				mission._hold(DT)
			mission.force_hold = false
			_check(mission.has_fact(point.fact), mission.id + " : obstacle de ligne intact.")
		if mission.rope.get("grip", -1) >= 0:
			mission.force_hold = true
			for j in int(mission.PROVE / DT) + 8: mission._hold(DT)
			mission.force_hold = false
	_check(mission.rope.is_empty() and chapter.player.global_position.distance_to(mission.carte.anchors[point.to]) < 0.6, "%s : %s n’arrive pas en bas de la ligne." % [mission.id, mark])
	if point.has("fact"): mission.learn(point.fact)

func _appease(foe: Menace) -> void:
	var mission: Node3D = chapter.mission
	foe.position = foe.home
	await _stand(foe.home + _free_step(foe.home))
	chapter.player.lamp.visible = false
	mission.force_hold = true
	_tick(220)
	mission.force_hold = false
	_check(mission.has_fact(foe.data.fact) and foe.state == Menace.State.DONE, "%s : %s n’écoute pas." % [mission.id, foe.kind])

func _free_step(at: Vector3) -> Vector3:
	var carte: RefCounted = chapter.mission.carte
	for side in carte.SIDES:
		var step: Vector3 = Vector3(side.x, 0, side.y) * carte.CELL
		if carte.walkable(carte.mark_at(at + step)): return step
	return Vector3.ZERO

func _watch(foe: Menace) -> void:
	var mission: Node3D = chapter.mission
	# A patient observer: stays in the open, always in view of the figure.
	for i in 400:
		var spot: Vector3 = foe.position + _free_step(foe.position)
		chapter.player.global_position = spot + Vector3.UP * 0.07
		_tick(30)
		if mission.has_fact(foe.data.fact): break
	_check(mission.has_fact(foe.data.fact), mission.id + " : la ronde ne révèle rien.")
