extends RefCounted
## One file per campaign for everything below the 15. A fact is "PLACE.name";
## only facts that the catalogue can produce are accepted.
const Files = preload("res://content/a16/pointage.gd")
const Places = preload("res://content/descente/catalogue.gd")
const PREFIX := "user://descente_campagne_"
const LIMIT := 32768

static func path_for(campaign_key: String = "") -> String:
	return PREFIX + (campaign_key.sha256_text() if not campaign_key.is_empty() else "autonome") + "_v1.json"

static func initial(start := "A14") -> Dictionary:
	return {"chapter": "DESCENTE", "version": 1, "place": start, "from": "", "visited": [], "facts": [], "health": 100.0, "ending": ""}

static func normalize(value: Variant) -> Dictionary:
	var model := initial()
	if not value is Dictionary or value.size() != model.size() or value.get("chapter") != "DESCENTE":
		return {}
	if typeof(value.get("version")) not in [TYPE_INT, TYPE_FLOAT] or value.version != 1:
		return {}
	if typeof(value.get("health")) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value.health):
		return {}
	for key: String in ["place", "from", "ending"]:
		if typeof(value.get(key)) != TYPE_STRING:
			return {}
	if not Places.has(value.place) or not (value.from.is_empty() or Places.has(value.from)):
		return {}
	if not (value.ending.is_empty() or Places.ENDINGS.has(value.ending)):
		return {}
	var known := Places.all_facts()
	for key: String in ["visited", "facts"]:
		if not value.get(key) is Array:
			return {}
		for entry: Variant in value[key]:
			if typeof(entry) != TYPE_STRING or entry in model[key] or not (Places.has(entry) if key == "visited" else known.has(entry)):
				return {}
			# Two campaigns, two records: never a fact of one in the other.
			if Places.on_mountain(entry) != Places.on_mountain(value.place):
				return {}
			model[key].append(entry)
	model.merge({"place": value.place, "from": value.from, "ending": value.ending, "health": clampf(value.health, 1.0, 100.0)}, true)
	return model

static func load_checkpoint(path: String) -> Dictionary:
	return normalize(Files.read_json(path, LIMIT)) if path.begins_with(PREFIX) else {}

static func save_checkpoint(path: String, snapshot: Dictionary) -> Error:
	if not path.begins_with(PREFIX):
		return ERR_INVALID_PARAMETER
	var checked := normalize(snapshot)
	return ERR_INVALID_DATA if checked.is_empty() else Files.write_json(path, checked)
