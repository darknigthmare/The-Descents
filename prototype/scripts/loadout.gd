extends RefCounted
## What Alex carries: another tool for the same job, the finish of each tool,
## and the gloves. Chosen in the locker, saved with the comfort settings.
##
## A choice never opens or closes a way: the job, its key and its place in the
## mission ledger stay those of the original tool. `work` is how fast the job
## goes, `walk` how fast Alex walks with it in hand.
const Assets := preload("res://scripts/rescue_asset_catalog.gd")
const Surfaces := preload("res://scripts/surface_materials.gd")
const FINISH := preload("res://shaders/finish.gdshader")
const MODELS := "res://assets/models/outils/"
const SLOTS: Array[String] = ["fire_axe", "extinguisher", "halligan", "bolt_cutter"]
const SLOT_TITLES := {"fire_axe": "Dégager", "extinguisher": "Éteindre", "halligan": "Forcer", "bolt_cutter": "Couper"}
## An empty model is the original one. grip and second as in Mains.HELD.
const TOOLS := {
	"fire_axe": [
		{"title": "Hache de secours", "note": "L’outil de dotation.", "work": 1.0, "walk": 1.0},
		{"title": "Masse", "model": "masse", "paint": "dca514", "note": "Cogne plus fort, pèse plus lourd.", "work": 1.30, "walk": 0.90, "grip": Vector3(0, 0.18, 0), "tall": 0.84},
		{"title": "Pioche", "model": "pioche", "paint": "a52a1d", "note": "Ouvre vite les gravats ; un peu encombrante.", "work": 1.15, "walk": 0.95, "grip": Vector3(0, 0.24, 0), "tall": 0.84}],
	"extinguisher": [
		{"title": "Extincteur", "note": "L’outil de dotation.", "work": 1.0, "walk": 1.0},
		{"title": "Extincteur au CO₂", "model": "co2", "paint": "98190f", "note": "Étouffe vite ; sa bouteille d’acier ralentit la marche.", "work": 1.30, "walk": 0.90, "tall": 0.58},
		{"title": "Brouillard d’eau", "model": "brouillard", "paint": "d6d2c2", "note": "Léger, plus lent à éteindre.", "work": 0.85, "walk": 1.06, "tall": 0.58}],
	"halligan": [
		{"title": "Outil Halligan", "note": "L’outil de dotation.", "work": 1.0, "walk": 1.0},
		{"title": "Pied-de-biche", "model": "pied_de_biche", "paint": "1d4d78", "note": "Court et léger, moins de levier.", "work": 0.85, "walk": 1.06, "grip": Vector3(0, 0.33, 0), "tall": 0.80},
		{"title": "Barre à mine", "model": "barre_mine", "paint": "c9531a", "note": "Un grand bras de levier, lourd à porter.", "work": 1.30, "walk": 0.90, "grip": Vector3(0, 0.36, 0), "tall": 0.97}],
	"bolt_cutter": [
		{"title": "Coupe-boulon", "note": "L’outil de dotation.", "work": 1.0, "walk": 1.0},
		{"title": "Cisaille hydraulique", "model": "cisaille", "paint": "b3261a", "note": "Coupe sans effort ; sa batterie pèse.", "work": 1.40, "walk": 0.88, "grip": Vector3(0, 0.16, 0), "second": 0.13, "tall": 0.63},
		{"title": "Disqueuse", "model": "disqueuse", "paint": "1b6a73", "note": "Rapide et équilibrée, un peu lourde.", "work": 1.20, "walk": 0.94, "grip": Vector3(0, 0.16, 0), "second": 0.13, "tall": 0.60}]}
## pattern 0..12: see finish.gdshader. The first entry is the factory paint.
const FINISHES: Array[Dictionary] = [
	{"title": "Dotation"},
	{"title": "Marée", "pattern": 1, "ground": "06323f", "mark": "1f8f97"},
	{"title": "Braise", "pattern": 2, "ground": "15110f", "mark": "ffc26a", "glow": "ff4a12"},
	{"title": "Nacre", "pattern": 3, "ground": "d9d6cf", "mark": "ffffff"},
	{"title": "Damas", "pattern": 4, "ground": "2a2f33", "mark": "b9c1c4"},
	{"title": "Signal", "pattern": 5, "ground": "14171a", "mark": "f0b81c", "gloss": 0.55},
	{"title": "Givre", "pattern": 6, "ground": "2f6f93", "mark": "eaf6fb", "glow": "8fd8ff"},
	{"title": "Kintsugi", "pattern": 7, "ground": "0b0b0e", "mark": "e0a83a"},
	{"title": "Carbone", "pattern": 8, "ground": "0b0c0e", "mark": "3a4046"},
	{"title": "Aurore", "pattern": 9, "ground": "060a18", "mark": "8a4dff", "glow": "22f0a0"},
	{"title": "Épave", "pattern": 10, "ground": "1c5f66", "mark": "c7d2c4"},
	{"title": "Relevé de l’île", "pattern": 11, "ground": "1b2a30", "mark": "d2b582", "gloss": 0.35},
	{"title": "Abysses", "pattern": 12, "ground": "03080f", "mark": "0c3346", "glow": "29d6e8"}]
const GLOVES: Array[Dictionary] = [
	{"title": "Secours"},
	{"title": "Cuir noir", "pattern": 0, "ground": "17181a", "mark": "7a2b20", "gloss": 0.45},
	{"title": "Haute visibilité", "pattern": 5, "ground": "1c2023", "mark": "d6ee2a", "gloss": 0.35},
	{"title": "Haute montagne", "pattern": 6, "ground": "284a63", "mark": "e4eef2", "glow": "7fc4ee"},
	{"title": "Plongée", "pattern": 1, "ground": "072c38", "mark": "e07a2c"},
	{"title": "Carbone", "pattern": 8, "ground": "0c0d0f", "mark": "59636b"},
	{"title": "Braise", "pattern": 2, "ground": "1a1412", "mark": "ff9a3c", "glow": "ff4a12"},
	{"title": "Kintsugi", "pattern": 7, "ground": "101014", "mark": "d9a441"},
	{"title": "Relevé de l’île", "pattern": 11, "ground": "22343b", "mark": "d2b582", "gloss": 0.3}]

## Setting key to index. Replaced whole by apply().
static var chosen := {}
## Counts the changes, so the hands know when to look again.
static var revision := 0
static var _library: RefCounted
static var _plain := {}

static func settings() -> Dictionary:
	var result := {"gloves": GLOVES.size() - 1}
	for slot: String in SLOTS:
		result["tool_" + slot] = TOOLS[slot].size() - 1
		result["finish_" + slot] = FINISHES.size() - 1
	return result

static func apply(preferences: Dictionary) -> void:
	var before := chosen
	chosen = {}
	for key: String in settings():
		chosen[key] = int(preferences.get(key, 0))
	if chosen != before:
		revision += 1

static func tool(slot: String) -> Dictionary:
	return TOOLS[slot][chosen.get("tool_" + slot, 0)]

static func title(slot: String) -> String:
	return tool(slot).title

static func pace(slot: String) -> float:
	return tool(slot).work if TOOLS.has(slot) else 1.0

static func stride(slot: String) -> float:
	return tool(slot).walk if TOOLS.has(slot) else 1.0

## The chosen model wearing its finish. Metres, handle upright, as the originals.
static func instantiate(slot: String) -> Node3D:
	var entry := tool(slot)
	var model: Node3D
	if entry.has("model"):
		model = (load(MODELS + entry.model + ".glb") as PackedScene).instantiate()
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			part.material_override = _raw(str(part.name), entry.paint)
	else:
		model = Assets.instantiate(slot)
	var finish: Dictionary = FINISHES[chosen.get("finish_" + slot, 0)]
	if model and finish.has("pattern"):
		_paint(model, finish)
	return model

static func _paint(model: Node3D, finish: Dictionary) -> void:
	var paint := coat(finish)
	var steel := coat(finish)
	steel.set_shader_parameter("steel", 1.0)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.material_override:
			match str(part.name):
				"Peinture", "Bois": part.material_override = paint
				"Acier": part.material_override = steel
			continue
		for surface in part.mesh.get_surface_count():
			var original := part.get_active_material(surface).resource_name
			if original.begins_with("paint_"):
				part.set_surface_override_material(surface, paint)
			elif original in ["steel_brushed", "steel_dark"]:
				part.set_surface_override_material(surface, steel)

static func coat(finish: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FINISH
	material.set_shader_parameter("pattern", finish.pattern)
	material.set_shader_parameter("ground", Color(finish.ground))
	material.set_shader_parameter("mark", Color(finish.mark))
	material.set_shader_parameter("glow", Color(finish.get("glow", "000000")))
	material.set_shader_parameter("gloss", finish.get("gloss", 0.6))
	return material

## Null for the issued pair, whose colours are painted in the model.
static func gloves() -> ShaderMaterial:
	var pair: Dictionary = GLOVES[chosen.get("gloves", 0)]
	if not pair.has("pattern"):
		return null
	var material := coat(pair)
	material.set_shader_parameter("glove", 1.0)
	material.set_shader_parameter("grain_size", 1.4)
	return material

static func _raw(part: String, paint: String) -> Material:
	var key := part + paint if part == "Peinture" else part
	if _plain.has(key):
		return _plain[key]
	if _library == null:
		_library = Surfaces.new()
	if part == "Peinture":
		var enamel := StandardMaterial3D.new()
		enamel.albedo_color = Color(paint)
		enamel.roughness = 0.42
		Surfaces.add_grain(enamel, false)
		enamel.clearcoat_enabled = true
		enamel.clearcoat = 0.5
		_plain[key] = enamel
		return enamel
	var source := {"Acier": "brushed_steel", "Laiton": "brushed_steel", "Caoutchouc": "black_rubber", "Bois": "smoked_oak"}
	var tint := {"Laiton": Color("d9a650"), "Bois": Color("e0b98a")}
	var material: StandardMaterial3D = _library.get_surface(source[part], tint.get(part, Color.WHITE)).duplicate()
	material.uv1_world_triplanar = false
	material.uv1_scale = Vector3.ONE * (3.0 if part == "Bois" else 6.0)
	_plain[key] = material
	return material
