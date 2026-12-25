extends "res://content/a16/chapitre.gd"
## Refuge médical : même pause, mêmes réglages et même plan que le 16.
const Refuge = preload("res://content/a15/refuge.gd")
const Rooms = preload("res://content/a15/architecture.gd")
const Dimensions = preload("res://scripts/tower_dimensions.gd")
var resupply := Callable()

func _init() -> void:
	name = "RefugeMedical"
	record = preload("res://content/a15/pointage.gd")

func _ready() -> void:
	super()
	ui.compass.text = "AUBE  /  %s     •     REFUGE MÉDICAL" % Dimensions.wayfinding_label(15).to_upper()

func _new_architecture() -> Node3D:
	return Rooms.new()

func _new_mission() -> Node3D:
	var refuge := Refuge.new()
	refuge.campaign_record = campaign_record
	refuge.resupply = resupply
	return refuge

func _on_promenade() -> bool:
	return false

func _brief() -> void:
	_menu_mode("brief")
	ui.panel("Refuge médical","OPÉRATION ORPHÉE     /     AUBE • A15")
	ui.paragraph("Quelques pièces au cœur du 15 tiennent encore. Une soignante y accueille ceux qui viennent d’en haut. Rémi et Maëlle sont descendus avec vous.")
	ui.paragraph("Rien ne presse ici. Remettez vos informations, reposez-vous, puis comparez les deux accès au 14.",Interface.MINT)
	if checkpoint.is_empty():
		_controls()
		ui.button("Entrer dans le refuge","start",true)
	else:
		ui.paragraph(_checkpoint_text(),Interface.MINT)
		ui.button("Reprendre au refuge","resume_save",true)
	_ways_out(false)

func _checkpoint_text() -> String:
	if write_failed:
		return "Écriture du pointage impossible. La visite continue pour cette session."
	if checkpoint.is_empty():
		return "Le premier pointage se fait en entrant."
	var route: String = {"": "itinéraire à choisir", "direct": "accès direct retenu", "service": "détour de service retenu"}[checkpoint.route]
	return "Dernier pointage • %s • %s." % ["informations remises" if checkpoint.briefed else "arrivée", route]

func _pause() -> void:
	_menu_mode("pause")
	ui.panel("Au refuge","TOUR AUBE     /     PALIER 15",582)
	ui.paragraph(mission.objective())
	ui.paragraph(_checkpoint_text(),Interface.MINT)
	ui.button("Reprendre","play",true)
	ui.button("Consulter le plan","map")
	ui.button("Réglages du son et du regard","settings")
	_ways_out(false)

func _plan() -> void:
	map_origin = mode
	_menu_mode("map")
	ui.map_panel(mission.client_position(),map_origin == "pause",15,preload("res://content/a15/plan.gd"),
		["T  Tri     P  Plein et repos     G  Registre", "D et S  Les deux accès au 14 : direct ou par le service."])

func _report() -> void:
	_menu_mode("report")
	ui.panel("Bilan du refuge","OPÉRATION ORPHÉE     /     COMPTE RENDU",582)
	ui.paragraph(mission.report())
	if embedded and not mission.snapshot().route.is_empty():
		ui.paragraph("L’accès au 14 est ouvert. Vous pourrez remonter ici jusqu’à la terrasse du socle.",Interface.GOLD)
		ui.button("Descendre au 14","level_14",true)
	ui.button("Revenir au refuge","play",not embedded)
	_ways_out(false)

func _ways_out(primary: bool) -> void:
	if embedded:
		ui.button("Remonter au 16","level_16",primary)
		ui.button("Retour au bilan du 17","return")
	else:
		ui.button("Quitter le chapitre","return",primary)
