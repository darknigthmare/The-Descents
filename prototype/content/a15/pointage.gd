extends RefCounted
## Passage au refuge médical. Un fichier par campagne, distinct de celui du 16.
const Files = preload("res://content/a16/pointage.gd")
const PREFIX := "user://a15_campagne_"

static func path_for(campaign_key: String = "") -> String:
	return PREFIX + (campaign_key.sha256_text() if not campaign_key.is_empty() else "autonome") + "_v1.json"

static func initial() -> Dictionary:
	return {"chapter": "A15", "version": 1, "briefed": false, "rested": false, "read": false, "route": ""}

static func normalize(value: Variant) -> Dictionary:
	var model := initial()
	if not value is Dictionary or value.size() != model.size() or value.get("chapter") != "A15":
		return {}
	if typeof(value.get("version")) not in [TYPE_INT, TYPE_FLOAT] or value.version != 1:
		return {}
	for key: String in ["briefed", "rested", "read"]:
		if typeof(value.get(key)) != TYPE_BOOL:
			return {}
		model[key] = value[key]
	if typeof(value.get("route")) != TYPE_STRING or value.route not in ["", "direct", "service"]:
		return {}
	model.route = value.route
	return model

static func load_checkpoint(path: String) -> Dictionary:
	return normalize(Files.read_json(path)) if path.begins_with(PREFIX) else {}

static func save_checkpoint(path: String, snapshot: Dictionary) -> Error:
	if not path.begins_with(PREFIX):
		return ERR_INVALID_PARAMETER
	var checked := normalize(snapshot)
	return ERR_INVALID_DATA if checked.is_empty() else Files.write_json(path, checked)
