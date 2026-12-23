extends SceneTree
## Every quoted line of the human threats, the refuge and the descent has its
## recording. With "-- <file.json>", writes the list tools/build_voices.py reads.
const Voix = preload("res://scripts/voix.gd")
const Places = preload("res://content/descente/catalogue.gd")
const Keeper = preload("res://scripts/retranche.gd")
const Flusher = preload("res://scripts/debusqueur.gd")
const Refuge = preload("res://content/a15/refuge.gd")
const Course = preload("res://content/descente/parcours.gd")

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
	return result

func _add(result: Array[Dictionary], who: String, message: String, radio: bool) -> void:
	if not "«" in message and who not in ["MAGASINIER", "DÉBUSQUEUR"]:
		return
	if "\n" in message:
		who = message.get_slice("\n", 0)
	result.append({"who": who, "message": message, "said": Voix.spoken(message), "file": Voix.path(message).get_file(), "radio": radio or "RADIO" in who})
