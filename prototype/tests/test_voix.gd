extends SceneTree
## Every quoted line of the human threats, the refuge and the descent, and every
## radio line and spoken finding of floors 30 to 16, has its recording. With "-- <file.json>", writes the list tools/build_voices.py reads.
const Voix = preload("res://scripts/voix.gd")
const Places = preload("res://content/descente/catalogue.gd")
const Keeper = preload("res://scripts/retranche.gd")
const Flusher = preload("res://scripts/debusqueur.gd")
const Refuge = preload("res://content/a15/refuge.gd")
const Course = preload("res://content/descente/parcours.gd")
const Commerce = preload("res://scripts/commerce_director.gd")
const Residential = preload("res://scripts/residential_director.gd")
const Dossier = preload("res://scripts/mission_dossier.gd")
const Lookout = preload("res://scripts/arrival_lookout.gd")
const EscortWords = preload("res://scripts/escort_words.gd")
const VARGA := "VARGA  /  POSTE DU TOIT"

func _initialize() -> void:
	var lines := _lines()
	var target := OS.get_cmdline_user_args()
	if not target.is_empty():
		var file := FileAccess.open(target[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(lines))
		quit()
		return
	var missing := 0
	for line: Dictionary in lines:
		var stream := Voix.of(line.message)
		if stream == null or stream.get_length() < 0.4 or stream.get_length() > 25.0:
			missing += 1
			printerr("FAIL ", line.who, " : ", line.message)
	print("%s voix: %d checks" % ["PASS" if missing == 0 else "FAIL", lines.size()])
	quit(mini(missing, 1))

func _lines() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for text: String in Keeper.LINES.values(): _add(result, "MAGASINIER", text, false)
	for text: String in Flusher.SAID.values(): _add(result, "DÉBUSQUEUR", text, false)
	for id: String in Refuge.WORDS:
		_add(result, {"remi": "RÉMI", "maelle": "MAËLLE"}.get(id, "SALOMÉ"), Refuge.WORDS[id], false)
	for id: String in Places.places():
		var place := Places.get_place(id)
		for point: Dictionary in place.points.values():
			if point.kind in ["talk", "escort"]:
				for text: String in point.text: _add(result, point.who.to_upper(), text, not point.has("look"))
				if point.kind == "escort": _add(result, point.who.to_upper(), point.get("thanks", Course.STAYS), false)
			elif point.kind != "read" and point.get("text") is String:
				_add(result, "", point.text, false)
			for option: Dictionary in point.get("options", []):
				_add(result, "", option.get("text", ""), point.kind == "call")
		for foe: Dictionary in place.get("foes", []):
			for key in ["warning", "answer"]: _add(result, foe.id, foe.get(key, ""), false)
	_tower(result)
	return result

## The radio of the upper floors is read from its source, so that a line added
## there cannot be forgotten. Written notes stay silent.
func _tower(result: Array[Dictionary]) -> void:
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var waiting: Array[String] = []
	var suffixes: Array[String] = []
	for row in FileAccess.get_file_as_string("res://scripts/main.gd").split("\n"):
		if not ("_say(\"" in row or "var message: String = {" in row or "var words: String = \"" in row):
			continue
		var who := ""
		for found in literal.search_all(row):
			var text := found.get_string(1)
			if "  /  " in text: who = text
			elif text.begins_with(" ") and "objective()" in row: suffixes.append(text)
			elif text.length() > 20 and not "%" in text: waiting.append(text)
		if not who.is_empty():
			for text in waiting: _file(result, who, text)
			waiting.clear()
	_file(result, VARGA, "") if suffixes.size() != 3 else null
	for i in suffixes.size():
		var file: String = ["residential", "commerce", "continuation"][i]
		var before := ""
		for row in FileAccess.get_file_as_string("res://scripts/%s_director.gd" % file).get_slice("func objective()", 1).get_slice("\n\n", 0).split("\n"):
			var found := literal.search(row.get_slice("return ", 1)) if "return " in row else null
			if found and not "phase" in row + before:
				for count in (3 if "%d" in row else 1):
					_file(result, VARGA, (found.get_string(1) % count if "%d" in row else found.get_string(1)) + suffixes[i])
			before = "" if found else row
	for clue: Dictionary in Dossier.CONTINUATION_CLUES.values() + Commerce.CLUES.values() + Residential.CLUES.values():
		_file(result, "ALEX  /  CONSTAT CONSIGNÉ", clue.text)
	for action: Dictionary in Commerce.ACTIONS.values() + Residential.ACTIONS.values():
		_file(result, "ALEX  /  INTERVENTION", action.message)
	for person: Dictionary in EscortWords.WORDS.values():
		for kind in ["gate", "left", "fear", "dark"]:
			if person.has(kind): _file(result, person.who, person[kind])
	for count in [1, 2, 3]:
		for person: String in ["Ana Rios", "Samuel Breton", "Nora Haddad"]:
			_file(result, VARGA, "%s : réception confirmée au poste de secours. %d sur 3 à l’abri." % [person, count])
		for person: Dictionary in Commerce.PEOPLE.values():
			_file(result, VARGA, "%s est au refuge 20. %d sur 3 nouvelles personnes à l’abri." % [person.name, count])
		for person: Dictionary in Residential.PEOPLE.values():
			_file(result, VARGA, "%s a rejoint son repère. %d sur 3 nouvelles personnes à l’abri." % [person.name, count])
	# What was seen from the cabin is reported once, whatever the choice of signals.
	var lookout := Lookout.new()
	for seen in range(1, 1 << lookout.SIGNALS.size()):
		lookout.spotted.clear()
		for i in lookout.SIGNALS.size():
			if seen & (1 << i): lookout.spotted.append(lookout.SIGNALS[i].id)
		_file(result, "VARGA  /  POSTE D’AUBE", lookout.report())
	lookout.free()

func _file(result: Array[Dictionary], who: String, message: String) -> void:
	var near := ["ALEX", "ANA RIOS", "SAMUEL", "NORA", "LÉA"].any(func(name: String) -> bool: return who.begins_with(name))
	near = near or EscortWords.WORDS.values().any(func(person: Dictionary) -> bool: return person.who == who)
	result.append({"who": who, "message": message, "said": Voix.spoken(message), "file": Voix.path(message).get_file(), "radio": not near})

func _add(result: Array[Dictionary], who: String, message: String, radio: bool) -> void:
	if not "«" in message and who not in ["MAGASINIER", "DÉBUSQUEUR"]:
		return
	if "\n" in message:
		who = message.get_slice("\n", 0)
	result.append({"who": who, "message": message, "said": Voix.spoken(message), "file": Voix.path(message).get_file(), "radio": radio or "RADIO" in who})
