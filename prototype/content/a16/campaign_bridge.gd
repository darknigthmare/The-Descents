extends CanvasLayer
## A16 owns a separate viewport for the duration of the visit. The original
## mission, report, scroll position and selected controls stay in memory.

const CHAPTER_PATH := "res://content/a16/chapitre.tscn"
const Store = preload("res://scripts/save_store.gd")
const REFUGE = preload("res://content/a15/chapitre.gd")
const REFUGE_RECORD = preload("res://content/a15/pointage.gd")
const DESCENT = preload("res://content/descente/chapitre.gd")
const MOUNTAIN = preload("res://content/descente/montagne.gd")
const BUTTON_NAME := &"DescendreAu16"
const OVERLAY_NAME := &"ChapitreSportsA16"

var campaign: Node
var campaign_hud: CanvasLayer
var return_button: Button
var previous_mode: ProcessMode
var previous_visibility: bool
var view: SubViewport
var chapter: Node
var closing := false
var drawing := false

static func attach(hud: CanvasLayer) -> void:
	var panel: Control = hud.get("end_panel")
	var footer: Container = panel.get("footer")
	var button := footer.get_node_or_null(NodePath(BUTTON_NAME)) as Button
	if not _eligible(hud):
		if button:
			button.hide()
		return
	if not button:
		var template: Button = panel.get("descent_button")
		# Copy the host's sizing, style and focus mode, but not its signals.
		button = template.duplicate(0) as Button
		button.name = BUTTON_NAME
		button.text = "Descendre au 16"
		button.tooltip_text = "Sports et loisirs"
		footer.add_child(button)
		button.pressed.connect(_open.bind(hud, button))
	button.show()
	var previous: Control = panel.get("return_button")
	var next: Control = panel.get("completion_text")
	previous.focus_next = previous.get_path_to(button)
	button.focus_previous = button.get_path_to(previous)
	button.focus_next = button.get_path_to(next)
	next.focus_previous = next.get_path_to(button)

static func _eligible(hud: CanvasLayer) -> bool:
	var panel: Control = hud.get("end_panel")
	var model: Dictionary = panel.get("model")
	var host := hud.get_parent()
	return hud.visible and panel.is_visible_in_tree() and host.get("started") == true \
		and host.get("completed") == true and host.get("paused") == false \
		and model.get("completed", false) and int(model.get("floor", 0)) == 17 \
		and model.get("residential_phase", "") == "complete"

static func _open(hud: CanvasLayer, button: Button) -> void:
	if not _eligible(hud):
		return
	var window := hud.get_tree().root
	if window.has_node(NodePath(OVERLAY_NAME)):
		return
	var scene := load(CHAPTER_PATH) as PackedScene
	if not scene:
		return
	var instance := scene.instantiate()
	if not instance.has_signal("return_requested") or not "embedded" in instance:
		instance.free()
		push_error("Le chapitre A16 ne fournit pas son point de retour.")
		return
	_show(hud, button, instance)

## Mountain Hole, from the main menu: same viewport, another record.
static func open_mountain(hud: CanvasLayer, button: Button) -> void:
	if not hud.get_tree().root.has_node(NodePath(OVERLAY_NAME)):
		_show(hud, button, MOUNTAIN.new())

static func _show(hud: CanvasLayer, button: Button, instance: Node) -> void:
	var overlay := new()
	overlay.name = OVERLAY_NAME
	overlay.layer = 100
	overlay.campaign_hud = hud
	overlay.campaign = hud.get_parent()
	overlay.return_button = button
	overlay.chapter = instance
	overlay._equip(instance)
	if instance is MOUNTAIN:
		instance.campaign_key = MOUNTAIN.KEY
	hud.get_tree().root.add_child(overlay)

func _equip(instance: Node) -> void:
	instance.embedded = true
	instance.exterior_time = float(campaign.world.atmosphere.snapshot().get("weather_time",96.0))
	instance.campaign_key = "%s|%s" % [campaign.save_path, campaign.current_seed]
	instance.comfort = campaign.preferences.duplicate(true)
	instance.transferred = FileAccess.file_exists(REFUGE_RECORD.path_for(instance.campaign_key))
	instance.campaign_record = {"rescued": campaign.rescued.duplicate(), "clues": campaign.clues.duplicate(), "supplies_used": campaign.supplies_used.duplicate(),
		"duo": campaign.continuation.escort_state, "commerce": campaign.commerce.snapshot().people, "residential": campaign.residential.snapshot().people}
	instance.comfort_changed.connect(campaign._setting_changed)
	instance.return_requested.connect(_on_return)
	instance.level_requested.connect(_change_level, CONNECT_DEFERRED)
	if instance is DESCENT:
		instance.by_service = REFUGE_RECORD.load_checkpoint(REFUGE_RECORD.path_for(instance.campaign_key)).get("route", "") == "service"
	if instance is REFUGE:
		instance.resupply = _resupply

## All chapters share this viewport. The one being left is freed first.
func _change_level(floor_number: int) -> void:
	if closing:
		return
	_keep_weather()
	chapter.free()
	match floor_number:
		14: chapter = DESCENT.new()
		15: chapter = REFUGE.new()
		_: chapter = (load(CHAPTER_PATH) as PackedScene).instantiate()
	_equip(chapter)
	view.add_child(chapter)

## Rest and standard kit, written back to the campaign it belongs to. Its world
## is suspended here, so the record of the 17 is amended rather than taken again.
func _resupply() -> bool:
	var saved: Dictionary = Store.load_data(campaign.save_path)
	if saved.is_empty() or saved.seed != campaign.current_seed or not saved.completed:
		return false
	var rest := {"health": 100.0, "oxygen": 100.0, "stress": minf(campaign.stress, 8.0), "anchors": maxi(campaign.anchors, 4), "flares": maxi(campaign.flares, 3)}
	saved.merge(rest, true)
	if Store.save_data(saved, campaign.save_path) != OK:
		return false
	for key: String in rest:
		campaign.set(key, rest[key])
	return true

func _keep_weather() -> void:
	if is_instance_valid(campaign) and is_instance_valid(chapter.architecture.weather):
		var coast_time := float(chapter.architecture.weather.snapshot().weather_time)
		campaign.world.atmosphere.set_mission_offset(maxf(0.0,coast_time-campaign.world.elapsed))

func _ready() -> void:
	previous_mode = campaign.process_mode
	previous_visibility = campaign_hud.visible
	campaign_hud.hide()
	campaign.process_mode = Node.PROCESS_MODE_DISABLED
	# The tower above keeps its state but is no longer drawn behind the chapter.
	drawing = get_tree().root.disable_3d
	get_tree().root.disable_3d = true
	var container := SubViewportContainer.new()
	container.name = "Ecran"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_STOP
	container.focus_mode = Control.FOCUS_ALL
	add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	view.name = "Etage"
	view.world_3d = World3D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.audio_listener_enable_3d = true
	view.scaling_3d_scale = get_tree().root.scaling_3d_scale
	container.add_child(view)
	container.grab_focus()
	# If the host is closed by another system, release this secondary viewport.
	campaign.tree_exiting.connect(_on_host_exit, CONNECT_ONE_SHOT)
	view.add_child(chapter)

func _on_host_exit() -> void:
	closing = true
	# Closing the game: this node may already be out of the tree.
	(Engine.get_main_loop() as SceneTree).root.disable_3d = drawing
	queue_free()

func _on_return() -> void:
	if closing:
		return
	closing = true
	view.set_input_as_handled()
	get_viewport().set_input_as_handled()
	_close.call_deferred()

func _close() -> void:
	# Free the chapter before restoring focus and the mouse. Its _exit_tree or
	# current camera must not be able to override the restored state.
	if is_instance_valid(chapter):
		_keep_weather()
		view.remove_child(chapter)
		chapter.free()
	if is_instance_valid(campaign) and campaign.is_inside_tree():
		campaign.tree_exiting.disconnect(_on_host_exit)
		campaign.process_mode = previous_mode
		get_tree().root.disable_3d = drawing
		campaign_hud.visible = previous_visibility
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if return_button.is_visible_in_tree():
			return_button.grab_focus()
	queue_free()
