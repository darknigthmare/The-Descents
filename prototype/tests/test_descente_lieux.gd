extends SceneTree
## Every place below the 15, played on paper: a solver walks the drawings,
## does what the points allow, opens the gates and must reach all of it.
const Places = preload("res://content/descente/catalogue.gd")
const Carte = preload("res://content/descente/carte.gd")
const Menace = preload("res://content/descente/menace.gd")
const Moods = preload("res://content/descente/ambiances.gd")
const People = preload("res://scripts/people_tones.gd").PEOPLE
const KINDS := ["read", "talk", "act", "rope", "exit", "rest", "escort", "mark", "measure", "choice", "call", "lure", "light", "path"]
var checks := 0
var failures: Array[String] = []
var facts := {}
var cartes := {}
var reached := {}

func _initialize() -> void:
	for id: String in Places.places():
		_drawing(id)
	if failures.is_empty():
		_campaign()
	for failure in failures:
		printerr("FAIL ", failure)
	print("PASS descente lieux: %d checks" % checks if failures.is_empty() else "%d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)

func _drawing(id: String) -> void:
	var place := Places.get_place(id)
	for drawing: Array in place.get("maps", [[0.0, place.get("map", [])]]):
		for r in drawing[1].size():
			_check(drawing[1][r].length() == drawing[1][0].length(), "%s niveau %s ligne %d : %d au lieu de %d" % [id, drawing[0], r, drawing[1][r].length(), drawing[1][0].length()])
	var carte := Carte.new(place)
	cartes[id] = carte
	_check(carte.anchors.has("S"), id + " sans arrivée S")
	_check(Moods.LIST.has(place.theme), id + " ambiance inconnue " + place.theme)
	for key: String in ["title", "group", "intro", "goals"]:
		_check(place.has(key), id + " sans " + key)
	for mark: String in carte.anchors:
		_check(place.points.has(mark), "%s : repère %s dessiné sans contenu" % [id, mark])
		_check(carte.cells[mark].size() == 1 or place.points.get(mark, {}).get("kind") == "exit", "%s : repère %s dessiné %d fois" % [id, mark, carte.cells[mark].size()])
	for mark: String in place.points:
		var point: Dictionary = place.points[mark]
		_check(carte.anchors.has(mark), "%s : point %s absent du dessin" % [id, mark])
		_check(point.kind in KINDS, "%s %s : nature inconnue %s" % [id, mark, point.kind])
		if point.kind in ["read", "mark", "measure", "escort", "act", "light"] and not point.get("again", false):
			_check(point.has("fact"), "%s %s sans fait" % [id, mark])
		if point.kind in ["read", "talk", "escort", "choice", "call"]:
			_check(point.has("text"), "%s %s sans texte" % [id, mark])
		if point.kind == "escort" or (point.kind == "talk" and not point.has("prop")):
			_check(People.has(point.get("look", "")), "%s %s visage inconnu %s" % [id, mark, point.get("look", "")])
		if point.kind in ["escort", "rope", "measure"]:
			_check(carte.anchors.has(point.to), "%s %s vers %s inconnu" % [id, mark, point.to])
		if point.kind == "exit":
			_check(point.to == "A15" or Places.has(point.to), "%s sortie vers %s inconnue" % [id, point.to])
			_check(point.has("sign"), "%s %s sortie sans panneau" % [id, mark])
			_check(Places.on_mountain(id) == Places.on_mountain(point.to), "%s mène d’une campagne à l’autre" % id)
			if Places.has(point.to) and not point.get("one_way", false):
				_check(Places.get_place(point.to).points.values().any(func(p: Dictionary) -> bool: return p.kind == "exit" and p.to == id), "%s vers %s sans retour" % [id, point.to])
		for need: String in point.get("needs", []) + ([point.after] if point.has("after") else []) + ([point.unless] if point.has("unless") else []):
			_check(Places.all_facts().has(Places.fact(id, need)), "%s %s attend %s, que rien ne donne" % [id, mark, need])
	for gate: String in place.get("gates", {}):
		_check(carte.cells.has(gate), "%s : passage %s absent" % [id, gate])
		_check(Places.all_facts().has(Places.fact(id, place.gates[gate].fact)), "%s passage %s sans fait" % [id, gate])
	for mark: String in "123456789":
		_check(not carte.cells.has(mark) or place.get("gates", {}).has(mark), "%s : passage %s sans règle" % [id, mark])
	for goal: Array in place.goals:
		for name: String in (goal[0] if goal[0] is Array else [goal[0]]):
			_check(Places.all_facts().has(Places.fact(id, name)), "%s objectif %s impossible" % [id, name])
	for danger: Dictionary in place.get("hazards", []):
		_check(carte.cells.has(danger.cells), "%s danger sans cases" % id)
		_check(not danger.has("stop") or Places.all_facts().has(Places.fact(id, danger.stop)), "%s danger sans arrêt" % id)
		_check(danger.get("announce", 3.0) >= 1.0, "%s danger sans annonce" % id)
	for foe: Dictionary in place.get("foes", []):
		_check(Menace.SHEET.has(foe.id), "%s menace %s inconnue" % [id, foe.id])
		for mark: String in foe.path:
			_check(carte.anchors.has(mark), "%s %s passe par %s, absent" % [id, foe.id, mark])
		if foe.path.length() > 1 and carte.anchors.has(foe.path[0]) and carte.anchors.has(foe.path[1]):
			_check(not carte.path(carte.anchors[foe.path[0]], carte.anchors[foe.path[1]]).is_empty(), "%s %s ronde coupée" % [id, foe.id])
	if place.get("refuge", false):
		_check(not place.has("foes") and not place.has("hazards"), id + " : un refuge n’est jamais attaqué")
		_check(place.points.values().any(func(p: Dictionary) -> bool: return p.kind == "rest"), id + " : refuge sans repos")

## Squares reachable on foot or by rope from the doors already used.
func _flood(id: String) -> Dictionary:
	var carte: Carte = cartes[id]
	var place := Places.get_place(id)
	for gate: String in place.get("gates", {}):
		var shut: bool = place.gates[gate].get("shut", false)
		if _has(id, place.gates[gate].fact) != shut: carte.open_gates[gate] = true
		else: carte.open_gates.erase(gate)
	var seen := {}
	var queue: Array[Vector3i] = []
	for mark: String in reached.get(id, []):
		queue.append(carte.cells[mark][0])
	while not queue.is_empty():
		var cell: Vector3i = queue.pop_back()
		var mark: String = carte.at(cell)
		if seen.has(cell) or not (carte.walkable(mark) or mark in "[]"):
			continue
		seen[cell] = true
		for side in Carte.SIDES:
			queue.append(cell + Vector3i(side.x, side.y, 0))
		if place.points.has(mark) and place.points[mark].kind == "rope" and place.points[mark].get("needs", []).all(func(n: String) -> bool: return _has(id, n)):
			queue.append(carte.cells[place.points[mark].to][0])
	return seen

func _has(id: String, name: String) -> bool:
	return facts.has(Places.fact(id, name))

func _campaign() -> void:
	reached["A14"] = ["S"]
	reached["M01"] = ["S"]
	var changed := true
	while changed:
		changed = false
		for id: String in reached.keys():
			var carte: Carte = cartes[id]
			var place := Places.get_place(id)
			var seen := _flood(id)
			for mark: String in place.points:
				var point: Dictionary = place.points[mark]
				var near := seen.has(carte.cells[mark][0])
				if not near or (point.has("after") and not _has(id, point.after)) or not point.get("needs", []).all(func(n: String) -> bool: return _has(id, n)) or (point.has("needs_any") and not point.needs_any.any(func(n: String) -> bool: return _has(id, n))):
					continue
				if point.kind in ["escort", "measure"] and carte.path(carte.anchors[mark], carte.anchors[point.to]).is_empty() and not seen.has(carte.cells[point.to][0]):
					continue
				for option: Dictionary in point.get("options", []):
					if option.has("to") and option.get("needs", []).all(func(n: String) -> bool: return _has(id, n)):
						changed = _reach(option.to, "S") or changed
				for name in Places.facts_of(point):
					if not _has(id, name):
						facts[Places.fact(id, name)] = true
						changed = true
				if point.kind == "exit" and Places.has(point.to):
					var door := "S"
					for other: String in Places.get_place(point.to).points:
						var candidate: Dictionary = Places.get_place(point.to).points[other]
						if candidate.kind == "exit" and candidate.to == id: door = other
					changed = _reach(point.to, door) or changed
			for foe: Dictionary in place.get("foes", []):
				if foe.has("fact") and not _has(id, foe.fact) and foe.get("appease", []).all(func(n: String) -> bool: return _has(id, n)):
					facts[Places.fact(id, foe.fact)] = true
					changed = true
	for id: String in Places.places():
		_check(reached.has(id), id + " jamais atteint")
		if not reached.has(id):
			continue
		var seen := _flood(id)
		for mark: String in Places.get_place(id).points:
			_check(seen.has(cartes[id].cells[mark][0]) != Places.get_place(id).points[mark].get("far", false), "%s : %s hors d’atteinte" % [id, mark])
	for fact: String in Places.all_facts():
		_check(facts.has(fact), fact + " jamais obtenu")
	print("%d lieux, %d faits, %d preuves" % [reached.size(), facts.size(), Places.proofs(facts.keys())])

func _reach(id: String, door: String) -> bool:
	if door in reached.get(id, []):
		return false
	reached.get_or_add(id, []).append(door)
	return true
