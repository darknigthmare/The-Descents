extends CanvasLayer
## A16 owns a separate viewport for the duration of the visit. The original
## mission, report, scroll position and selected controls stay in memory.

const CHAPTER_PATH := "res://content/a16/chapitre.tscn"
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
	var overlay := new()
	overlay.name = OVERLAY_NAME
	overlay.layer = 100
	overlay.campaign_hud = hud
	overlay.campaign = hud.get_parent()
	overlay.return_button = button
	overlay.chapter = instance
	instance.set("embedded", true)
	instance.set("exterior_time", float(overlay.campaign.world.atmosphere.snapshot().get("weather_time",96.0)))
	var host := overlay.campaign
	instance.set("campaign_key", "%s|%s" % [host.get("save_path"),host.get("current_seed")])
	instance.set("comfort", host.get("preferences").duplicate(true))
	instance.connect("comfort_changed",host._setting_changed)
	window.add_child(overlay)

func _ready() -> void:
	previous_mode = campaign.process_mode
	previous_visibility = campaign_hud.visible
	campaign_hud.hide()
	campaign.process_mode = Node.PROCESS_MODE_DISABLED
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
	container.add_child(view)
	container.grab_focus()
	chapter.connect("return_requested", _on_return)
	# If the host is closed by another system, release this secondary viewport.
	campaign.tree_exiting.connect(_on_host_exit, CONNECT_ONE_SHOT)
	view.add_child(chapter)

func _on_host_exit() -> void:
	closing = true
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
		if is_instance_valid(campaign) and is_instance_valid(chapter.architecture.weather):
			var coast_time := float(chapter.architecture.weather.snapshot().weather_time)
			campaign.world.atmosphere.set_mission_offset(maxf(0.0,coast_time-campaign.world.elapsed))
		chapter.free()
	if is_instance_valid(campaign) and campaign.is_inside_tree():
		campaign.tree_exiting.disconnect(_on_host_exit)
		campaign.process_mode = previous_mode
		campaign_hud.visible = previous_visibility
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if return_button.is_visible_in_tree():
			return_button.grab_focus()
	queue_free()
