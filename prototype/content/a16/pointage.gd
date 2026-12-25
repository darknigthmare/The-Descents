extends RefCounted
## Pointages du 16. Le fichier de campagne et le pointage autonome ont des noms distincts.

const STANDALONE_PATH := "user://a16_autonome_v1.json"
const CAMPAIGN_PREFIX := "user://a16_campagne_"
const CAMPAIGN_SUFFIX := "_v1.json"
const MAX_BYTES := 2048
const ESCORT_MARKERS := ["client", "vestiaires_nord", "vestiaires_centre", "vestiaires_sud"]
const SEARCH_MARKERS := ["repli", "ancrage_nord", "ancrage_sud", "camera"]

static func path_for(campaign_key: String = "") -> String:
	if campaign_key.is_empty():
		return STANDALONE_PATH
	return CAMPAIGN_PREFIX + campaign_key.sha256_text() + CAMPAIGN_SUFFIX

static func _owns_path(path: String) -> bool:
	if path == STANDALONE_PATH:
		return true
	if not path.begins_with(CAMPAIGN_PREFIX) or not path.ends_with(CAMPAIGN_SUFFIX):
		return false
	var digest := path.trim_prefix(CAMPAIGN_PREFIX).trim_suffix(CAMPAIGN_SUFFIX)
	return digest.length() == 64 and digest.is_valid_hex_number(false)

static func initial() -> Dictionary:
	return {"chapter": "A16", "version": 1, "phase": "search", "marker": "repli", "film_read": false, "passage": false}

static func normalize(value: Variant) -> Dictionary:
	# Older files have no "passage". Their escorts had already crossed the floor.
	if not value is Dictionary or value.size() != (6 if value.has("passage") else 5):
		return {}
	var passage: Variant = value.get("passage", value.get("phase") != "search")
	if typeof(passage) != TYPE_BOOL or (not passage and value.get("phase") != "search"):
		return {}
	var version: Variant = value.get("version")
	if typeof(version) not in [TYPE_INT, TYPE_FLOAT] or version != 1:
		return {}
	if value.get("chapter") != "A16" or typeof(value.get("film_read")) != TYPE_BOOL:
		return {}
	var marker: Variant = value.get("marker")
	if typeof(marker) != TYPE_STRING:
		return {}
	match value.get("phase"):
		"search":
			if marker not in SEARCH_MARKERS or (marker == "camera" and not value.film_read):
				return {}
		"escort":
			if marker not in ESCORT_MARKERS:
				return {}
		"received":
			if marker != "repli":
				return {}
		_:
			return {}
	return {"chapter": "A16", "version": 1, "phase": value.phase, "marker": marker, "film_read": value.film_read, "passage": passage}

static func load_checkpoint(path: String) -> Dictionary:
	return normalize(read_json(path)) if _owns_path(path) else {}

static func save_checkpoint(path: String, snapshot: Dictionary) -> Error:
	if not _owns_path(path):
		return ERR_INVALID_PARAMETER
	var checked := normalize(snapshot)
	return ERR_INVALID_DATA if checked.is_empty() else write_json(path, checked)

static func read_json(path: String, limit := MAX_BYTES) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var size := file.get_length()
	if size <= 0 or size > limit:
		file.close()
		return null
	var bytes := file.get_buffer(size)
	var read_error := file.get_error()
	file.close()
	if bytes.size() != size or read_error not in [OK, ERR_FILE_EOF]:
		return null
	var parser := JSON.new()
	return parser.data if parser.parse(bytes.get_string_from_utf8()) == OK else null

## Write beside the file, then swap: a failure keeps the previous checkpoint.
static func write_json(path: String, checked: Dictionary) -> Error:
	var bytes := JSON.stringify(checked).to_utf8_buffer()
	var destination := ProjectSettings.globalize_path(path)
	var temporary := "%s.tmp.%s.%s.%s" % [destination, OS.get_process_id(), OS.get_thread_caller_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	if error == OK and file.get_length() != bytes.size():
		error = ERR_FILE_CANT_WRITE
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temporary, destination)
	if error != OK:
		DirAccess.remove_absolute(temporary)
	return error
