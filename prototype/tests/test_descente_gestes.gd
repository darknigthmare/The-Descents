extends SceneTree
## The blow of each threat: drawn back in plain sight, thrown at the very end of
## the announcement, then paid for, and nothing of it left when it walks again.
const Rooms = preload("res://content/descente/architecture.gd")
const Menace = preload("res://content/descente/menace.gd")
const DT := 1.0 / 60.0
const PARTS := ["Body", "Body/Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "BackLeg", "Jaw"]
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL ", message)

func _pose(foe: Menace) -> Dictionary:
	var out := {}
	for title: String in PARTS:
		var part := foe._part(title)
		if part: out[title] = part.rotation
	return out

func _gap(a: Dictionary, b: Dictionary) -> float:
	var most := 0.0
	for title: String in a: most = maxf(most, (a[title] - b[title]).length())
	return most

func _play(foe: Menace, until: float) -> void:
	while foe.clock < until - 0.0001:
		foe.clock = minf(until, foe.clock + DT)
		foe._animate(DT, 0.0)

func _run() -> void:
	var place := {"theme": "clinique", "floor": 0, "tall": 6.0, "points": {"S": {"kind": "path"}}, "map": ["#########", "#.......#", "#...S...#", "#.......#", "#########"]}
	var rooms := Rooms.new("ESSAI", place, [])
	root.add_child(rooms)
	var landed := {}
	for kind: String in Menace.SHEET:
		if not Menace.SHEET[kind].has("windup"):
			continue
		_check(Menace.BLOWS.get(kind, []).size() == 3, kind + " : aucun geste écrit.")
		for patience: float in [0.9, 1.4]:
			var foe := Menace.new()
			foe.setup({"id": kind, "path": "S", "person": "marc", "turn": 0.0}, rooms.carte, rooms)
			root.add_child(foe)
			foe.patience = patience
			foe.state = Menace.State.HUNT
			for i in 60: foe._animate(DT, 0.0)
			var rest := _pose(foe)
			foe._enter(Menace.State.WINDUP)
			var end: float = maxf(1.0, foe.sheet.windup * patience)
			_play(foe, end * 0.6)
			var drawn := _pose(foe)
			_check(_gap(rest, drawn) > 0.45, "%s : annonce trop discrète (%.2f)." % [kind, _gap(rest, drawn)])
			_check(foe.figure.position.z > 0.0, kind + " : pas de recul avant le coup.")
			_play(foe, end - Menace.SWING - DT)
			_check(_gap(drawn, _pose(foe)) < 0.25, kind + " : le bras part avant la fin de l’annonce.")
			_play(foe, end)
			var blow := _pose(foe)
			_check(_gap(drawn, blow) > 0.3 or foe.figure.position.z < -0.1, kind + " : aucun coup ne part.")
			_check(foe.figure.position.z < -0.1 and foe.figure.position.length() < 0.7, "%s : élan de %.2f m." % [kind, foe.figure.position.length()])
			foe._enter(Menace.State.RECOVER)
			foe._animate(DT, 0.0)
			_check(_gap(blow, _pose(foe)) < 0.08, kind + " : saut d’image à l’impact.")
			_play(foe, foe.sheet.recover * 0.5)
			_check(_gap(rest, _pose(foe)) > 0.12, kind + " : la récupération ne se voit pas.")
			_play(foe, foe.sheet.recover)
			foe._enter(Menace.State.RETURN)
			for i in 60: foe._animate(DT, 0.0)
			_check(foe.figure.position.length() < 0.01 and foe._part("Body").rotation.length() < 0.01, kind + " : garde une trace du coup.")
			for other: String in landed:
				if other != kind and landed[other].keys() == blow.keys():
					_check(_gap(landed[other], blow) > 0.2, "%s frappe comme %s." % [kind, other])
			landed[kind] = blow
			_check(kind != "E08" or foe.figure.find_child("Cle", true, false) != null, "E08 lève une clé absente.")
			foe.free()
	rooms.free()
	for i in 4: await process_frame
	print("PASS descente gestes: %d checks" % checks if failures.is_empty() else "%d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)
