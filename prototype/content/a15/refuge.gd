extends Node3D
## Ce que l’on fait au refuge. Aucun danger, aucune étape obligatoire.
const Record = preload("res://content/a15/pointage.gd")
const Storekeeper = preload("res://scripts/retranche.gd")
const WORDS := {
	"first": "« Posez tout ça ici, je note. Vos blessés sont des gens fatigués et effrayés, rien d’autre. Ce qui rôde autour d’eux, c’est une autre question. »",
	"forms": "« SILLAGE, seuil, rémanence… Ces mots étaient sur des formulaires qu’on nous faisait signer pour des malaises sans cause. Je n’ai jamais su où partaient les copies. »",
	"papers": "« Si vous trouvez des papiers avec le mot SILLAGE, gardez-les. On nous en faisait signer, sans dire pourquoi. »",
	"remi": "« J’ai fait les deux vestiaires à pied. Je ne regarde plus par les fenêtres, et ça me va très bien. »",
	"maelle": "« J’ai fermé la salle derrière nous. La silhouette de la caméra, je l’ai vue aussi. Hespérie était évacuée depuis une heure. »"}
const Flusher = preload("res://scripts/debusqueur.gd")
const Geometry = preload("res://scripts/presentation_geometry.gd")
signal notice(message: String)
signal completed
@warning_ignore("unused_signal")
signal recording_requested
signal checkpoint_reached
## Points d’action : position, portée.
const POINTS := {
	"nurse": [Vector3(-1.0, 0, -3.5), 2.9], "stores": [Vector3(-2.5, 0, 7.2), 1.8], "register": [Vector3(-3.4, 0, -3.8), 1.7],
	"remi": [Vector3(7.9, 0, -2.2), 2.4], "maelle": [Vector3(6.4, 0, 0.9), 2.0],
	"direct": [Vector3(-9.0, 0, -1.9), 1.8], "service": [Vector3(-9.0, 0, 1.9), 1.8], "arrival": [Vector3(2.6, 0, 8.0), 1.5]}
const ROUTES := {
	"direct": "Accès direct au 14 : court, déblayé, sans abri en chemin.",
	"service": "Détour de service : plus long, à couvert, avec un local pour s’arrêter."}
var campaign_record: Dictionary = {}
## Rend les forces et le matériel dans la campagne. Vide hors campagne.
var resupply := Callable()
var _state := Record.initial()
var _player: CharacterBody3D
var _figures := {}

func start(player: CharacterBody3D) -> void:
	_player = player
	if not _figures.is_empty():
		return
	for person: Array in [["nurse", "salome", Vector3(-1.0, 0, -3.55), Color("5f8f86")], ["remi", "remi", Vector3(8.35, 0, -2.2), Color("47768a")], ["maelle", "maelle", Vector3(6.3, 0, 0.75), Color("ae673e")]]:
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = person[3]
		_figures[person[0]] = Geometry.human(self, self, person[2], cloth, false, person[1])
	_figures.remi.feel(&"Soulagement")
	_figures.nurse.rotation.y = PI
	_figures.maelle.rotation.y = PI * 0.8
	# Rémi sits up on the cot, legs along the blanket.
	_figures.remi.position.y = 0.66 - _figures.remi.get_node("LeftLeg").position.y
	_figures.remi.rotation.y = PI * 0.5
	for side: String in ["LeftLeg", "RightLeg"]:
		_figures.remi.get_node(side).rotation.x = PI * 0.5
	for side: String in ["LeftArm", "RightArm"]:
		_figures.remi.get_node(side).rotation.x = 0.7

func snapshot() -> Dictionary:
	return _state.duplicate()

func restore_checkpoint(data: Dictionary) -> bool:
	var checked := Record.normalize(data)
	if checked.is_empty() or not is_instance_valid(_player):
		return false
	_state = checked
	_player.global_position = Vector3(2.6, 0.07, 7.0)
	_player.rotation.y = 0.0
	_player.velocity = Vector3.ZERO
	return true

func tick(_delta: float) -> void:
	pass

func client_position() -> Vector3:
	return POINTS.nurse[0]

func is_traversing() -> bool:
	return false

func objective() -> String:
	if not _state.briefed:
		return "Remettre vos informations à la soignante, au poste de tri."
	if not _state.rested:
		return "Souffler et refaire le plein dans la réserve."
	if _state.route.is_empty():
		return "Comparer les deux accès au 14, dans le hall des sorties."
	return "Consulter le bilan à la sortie choisie, ou rester avec les témoins."

func prompt() -> String:
	match _target():
		"nurse": return "Parler à Salomé" if _state.briefed else "Remettre vos informations"
		"stores": return "Se reposer et refaire le plein"
		"register": return "Lire le registre des arrivées"
		"remi": return "Parler à Rémi"
		"maelle": return "Parler à Maëlle"
		"direct", "service": return "Consulter le bilan" if _state.route == _target() else ("Choisir l’accès direct" if _target() == "direct" else "Choisir le détour de service")
		"arrival": return "Consulter le bilan"
	return ""

func interact() -> void:
	var target := _target()
	match target:
		"nurse":
			notice.emit("SALOMÉ VIDAL · SOIGNANTE\n" + _nurse_words())
			_mark("briefed", true)
		"stores":
			if resupply.is_valid() and not resupply.call():
				notice.emit("Le plein n’a pas pu être enregistré. Réessayez.")
				return
			_mark("rested", true)
			notice.emit("Eau, pansements, une heure assise. État physique et air au maximum, ancrages et fusées complétés.")
		"register":
			_mark("read", true)
			notice.emit("REGISTRE DES ARRIVÉES\n" + "\n".join(register_lines()))
		"remi": notice.emit("RÉMI LACOSTE\n" + WORDS.remi)
		"maelle": notice.emit("MAËLLE · MONITRICE\n" + WORDS.maelle)
		"direct", "service":
			if _state.route == target:
				completed.emit()
				return
			_mark("route", target)
			notice.emit(ROUTES[target] + "\nChoix enregistré. Il peut changer jusqu’au départ.")
		"arrival": completed.emit()

func _mark(key: String, value: Variant) -> void:
	if _state[key] != value:
		_state[key] = value
		checkpoint_reached.emit()

## She knows the vocabulary, not the bunker, and separates people from phenomena.
func _nurse_words() -> String:
	var clues: Array = campaign_record.get("clues", [])
	if not _state.briefed:
		return WORDS.first
	if clues.any(func(id: String) -> bool: return "deliveries" in id or id.begins_with("evidence_")):
		return WORDS.forms
	return WORDS.papers

## One line per operation, from what really happened. Nobody is listed twice.
func register_lines() -> Array[String]:
	var lines: Array[String] = []
	var names := {"survivor_30": "Ana Rios", "survivor_28": "Samuel Breton", "survivor_26": "Nora Haddad"}
	var out: Array[String] = []
	for id: String in names:
		if id in campaign_record.get("rescued", []):
			out.append(names[id])
	lines.append("Toit : " + (", ".join(out) + " hissés, partis avec Bravo." if not out.is_empty() else "aucun départ confirmé."))
	lines.append("A23 : deux agents reçus au poste." if campaign_record.get("duo", "") == "received" else "A23 : aucun agent signalé.")
	for group: Array in [["commerce", "A20", {"mina": "Mina Bensaïd", "theo": "Théo Lenoir", "sofia": "Sofia"}], ["residential", "A17", {"jeanne": "Jeanne Morel", "marc": "Marc", "ines": "Inès"}]]:
		var people: Array[String] = []
		for id: String in group[2]:
			if campaign_record.get(group[0], {}).get(id, "") == "received":
				people.append(group[2][id])
		lines.append("%s : %s." % [group[1], ", ".join(people) + " à l’abri là-haut" if not people.is_empty() else "personne d’enregistré"])
	var ledger: Array = campaign_record.get("supplies_used", [])
	if Storekeeper.TALKED in ledger:
		lines.append("A21 : le magasinier accepte qu’on lui porte des soins. Il a partagé sa réserve.")
	elif Storekeeper.YIELDED in ledger:
		lines.append("A21 : le magasinier refuse toute visite depuis l’altercation.")
	else:
		lines.append("A21 : un homme seul garde une réserve. Personne ne lui a parlé.")
	if Flusher.EXPOSED in ledger:
		lines.append("A18 : un ancien de la sécurité s’est laissé convaincre par la lumière. Il n’attaque plus.")
	elif Flusher.BEATEN in ledger:
		lines.append("A18 : un ancien de la sécurité a lâché sa barre après l’altercation.")
	lines.append("A16 : Rémi Lacoste et Maëlle, ici, alcôves 1 et 2.")
	return lines

func report() -> String:
	var text := "Refuge médical · %s · %s." % ["informations remises" if _state.briefed else "informations à remettre", "équipe reposée" if _state.rested else "repos possible dans la réserve"]
	text += "\n\n" + "\n".join(register_lines())
	return text + "\n\n" + ("Itinéraire retenu : " + ROUTES[_state.route] if not _state.route.is_empty() else "Itinéraire vers le 14 : à choisir.")

func _target() -> String:
	if not is_instance_valid(_player):
		return ""
	var best := ""
	var nearest := INF
	for id: String in POINTS:
		var point: Vector3 = POINTS[id][0]
		var distance := Vector2(point.x - _player.global_position.x, point.z - _player.global_position.z).length()
		if distance < POINTS[id][1] and distance < nearest and _sees(point):
			best = id
			nearest = distance
	return best

func _sees(point: Vector3) -> bool:
	var eye := _player.global_position + Vector3.UP * 1.45
	var target := Vector3(point.x, eye.y, point.z)
	var ray := PhysicsRayQueryParameters3D.create(eye, target.move_toward(eye, 0.3), 1, [_player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
