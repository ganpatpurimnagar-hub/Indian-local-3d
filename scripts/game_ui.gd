extends CanvasLayer

var player: CharacterBody3D
var vehicle: Node
var garage: Node3D
var world: Node
var hud_label: Label
var objective_label: Label
var interaction_prompt_label: Label
var mission_feedback_label: Label
var qa_overlay_label: Label
var pause_panel: PanelContainer
var replay_button: Button
var qa_overlay_enabled := false
var _pause_input_locked := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main := get_tree().current_scene
	if main == null:
		push_warning("Game UI could not find the current scene.")
		return
	player = main.get_node_or_null("Player") as CharacterBody3D
	vehicle = main.get_node_or_null("StarterCar")
	garage = main.get_node_or_null("MetroGarage") as Node3D
	world = main
	_build_hud()
	if is_instance_valid(MissionManager) and not MissionManager.mission_updated.is_connected(_on_mission_updated):
		MissionManager.mission_updated.connect(_on_mission_updated)
	if is_instance_valid(MissionManager):
		_on_mission_updated("Metro Garage Run", MissionManager.get_objective_text(), MissionManager.mission_completed)
	replay_button = Button.new()
	replay_button.text = "Replay Metro Garage Run"
	replay_button.position = Vector2(16, 170)
	replay_button.visible = is_instance_valid(MissionManager) and MissionManager.mission_completed
	replay_button.pressed.connect(_replay_mission)
	add_child(replay_button)
	if is_instance_valid(SaveManager):
		SaveManager.load_game()
	_update_interaction_prompt()

func _process(_delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(vehicle):
		return
	var driver: Variant = vehicle.get("driver")
	var driving := driver == player
	var speed := absf(float(vehicle.get("speed"))) if driving else 0.0
	if is_instance_valid(hud_label):
		hud_label.text = "SPEED  %03d km/h\n%s" % [int(speed * 3.6), "DRIVING" if driving else "ON FOOT"]
		var near_garage := is_instance_valid(garage) and player.global_position.distance_to(garage.global_position) < 12.0
		hud_label.text += "\n" + ("Metro Garage service bay nearby" if near_garage else "Metro Garage")
	_update_interaction_prompt()
	_update_qa_overlay()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _pause_input_locked:
		get_viewport().set_input_as_handled()
		return
	_toggle_pause()
	get_viewport().set_input_as_handled()

func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(root)

	var top := VBoxContainer.new()
	top.position = Vector2(16, 16)
	top.custom_minimum_size = Vector2(285, 112)
	root.add_child(top)

	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 17)
	top.add_child(hud_label)

	objective_label = Label.new()
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.custom_minimum_size = Vector2(285, 48)
	top.add_child(objective_label)

	mission_feedback_label = Label.new()
	mission_feedback_label.add_theme_font_size_override("font_size", 16)
	mission_feedback_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.72))
	top.add_child(mission_feedback_label)

	interaction_prompt_label = Label.new()
	interaction_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interaction_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	interaction_prompt_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	interaction_prompt_label.position = Vector2(12, -94)
	interaction_prompt_label.custom_minimum_size = Vector2(0, 42)
	interaction_prompt_label.add_theme_font_size_override("font_size", 17)
	root.add_child(interaction_prompt_label)

	qa_overlay_label = Label.new()
	qa_overlay_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	qa_overlay_label.position = Vector2(-270, 62)
	qa_overlay_label.custom_minimum_size = Vector2(250, 76)
	qa_overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	qa_overlay_label.add_theme_font_size_override("font_size", 14)
	qa_overlay_label.visible = false
	qa_overlay_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(qa_overlay_label)

	var pause_button := Button.new()
	pause_button.text = "Ⅱ  PAUSE"
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.position = Vector2(-122, 18)
	pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.pressed.connect(_on_pause_button_pressed)
	root.add_child(pause_button)

func _on_pause_button_pressed() -> void:
	if _pause_input_locked:
		return
	_toggle_pause()

func _update_interaction_prompt() -> void:
	if not is_instance_valid(interaction_prompt_label) or not is_instance_valid(player) or not is_instance_valid(vehicle):
		return
	var driver: Variant = vehicle.get("driver")
	if driver == player:
		interaction_prompt_label.text = "TAP EXIT / F — Leave vehicle"
		return
	if _find_nearest_available_vehicle() != null:
		interaction_prompt_label.text = "TAP ENTER / F — Enter vehicle"
		return
	if is_instance_valid(garage) and player.global_position.distance_to(garage.global_position) < 12.0:
		interaction_prompt_label.text = "METRO GARAGE — Bring a vehicle into the marked service bay"
		return
	interaction_prompt_label.text = ""

func _find_nearest_available_vehicle() -> Node3D:
	if not is_instance_valid(player):
		return null
	var nearest: Node3D
	var nearest_distance_squared := 3.5 * 3.5
	var tree := get_tree()
	if tree == null:
		return null
	for candidate in tree.get_nodes_in_group("drivable_vehicles"):
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if not candidate.has_method("enter_vehicle") or candidate.get("driver") != null:
			continue
		var candidate_node := candidate as Node3D
		var distance_squared := player.global_position.distance_squared_to(candidate_node.global_position)
		if distance_squared <= nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest = candidate_node
	return nearest

func _update_qa_overlay() -> void:
	if not qa_overlay_enabled or not is_instance_valid(qa_overlay_label):
		return
	if not is_instance_valid(player):
		qa_overlay_label.text = "QA DEBUG\nFPS: %d\nPlayer: unavailable\nRegion: Unknown" % Engine.get_frames_per_second()
		return
	var p := player.global_position
	qa_overlay_label.text = "QA DEBUG\nFPS: %d\nPlayer: %.1f, %.1f, %.1f\nRegion: %s" % [
		Engine.get_frames_per_second(), p.x, p.y, p.z, _get_region_name(p)
	]

func _get_region_name(position: Vector3) -> String:
	if not is_instance_valid(world):
		return "Unknown"
	var regions: Variant = world.get("region_data")
	if regions == null or not regions is Array:
		return "Unknown"
	for region in regions:
		if region == null:
			continue
		# Support both Resource instances and plain dictionaries safely.
		var center: Variant = null
		var dimensions: Variant = null
		var region_name: Variant = null
		if region is Object:
			if "center" in region:
				center = region.center
			if "dimensions" in region:
				dimensions = region.dimensions
			if "region_name" in region:
				region_name = region.region_name
		elif region is Dictionary:
			center = region.get("center", null)
			dimensions = region.get("dimensions", null)
			region_name = region.get("region_name", null)
		else:
			continue
		if not center is Vector2 or not dimensions is Vector2:
			continue
		if dimensions.x <= 0.0 or dimensions.y <= 0.0:
			continue
		var half_size: Vector2 = dimensions * 0.5
		if absf(position.x - center.x) <= half_size.x and absf(position.z - center.y) <= half_size.y:
			return str(region_name) if region_name != null else "Unnamed Region"
	return "Unmapped Area"

func _on_mission_updated(title: String, objective: String, completed: bool) -> void:
	if is_instance_valid(objective_label):
		objective_label.text = title + "\n" + objective
	if is_instance_valid(mission_feedback_label):
		mission_feedback_label.text = "MISSION COMPLETE" if completed else ""
	if is_instance_valid(replay_button):
		replay_button.visible = completed

func _replay_mission() -> void:
	if not is_instance_valid(MissionManager):
		return
	MissionManager.start_starter_mission()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()

func _toggle_pause() -> void:
	if _pause_input_locked:
		return
	_pause_input_locked = true
	if get_tree().paused:
		_resume()
	else:
		_open_pause_menu()
	# Brief lock prevents the same Escape/button press from double-toggling.
	await get_tree().create_timer(0.12).timeout
	_pause_input_locked = false

func _open_pause_menu() -> void:
	if is_instance_valid(pause_panel):
		return
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	get_tree().paused = true
	pause_panel = PanelContainer.new()
	pause_panel.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-170, -210)
	pause_panel.custom_minimum_size = Vector2(340, 420)
	add_child(pause_panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320, 400)
	scroll.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	pause_panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(300, 0)
	column.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	scroll.add_child(column)
	var heading := Label.new()
	heading.text = "PAUSED"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	_add_menu_button(column, "Resume", _resume)
	_add_menu_button(column, "Restart", _restart)
	_add_menu_button(column, "Quit to Menu", _quit_to_menu)
	var qa_button := Button.new()
	qa_button.text = "QA Overlay: ON" if qa_overlay_enabled else "QA Overlay: OFF"
	qa_button.custom_minimum_size.y = 42
	qa_button.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	qa_button.pressed.connect(_toggle_qa_overlay)
	column.add_child(qa_button)
	var master_label := Label.new()
	master_label.text = "Master volume"
	column.add_child(master_label)
	var master_slider := HSlider.new()
	master_slider.min_value = 0.0
	master_slider.max_value = 1.0
	master_slider.step = 0.05
	master_slider.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	if is_instance_valid(AudioManager):
		master_slider.value = AudioManager.master_volume
		master_slider.value_changed.connect(AudioManager.set_master_volume)
	else:
		master_slider.value = 0.8
	column.add_child(master_slider)
	var effects_label := Label.new()
	effects_label.text = "Effects volume"
	column.add_child(effects_label)
	var effects_slider := HSlider.new()
	effects_slider.min_value = 0.0
	effects_slider.max_value = 1.0
	effects_slider.step = 0.05
	effects_slider.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	if is_instance_valid(AudioManager):
		effects_slider.value = AudioManager.effects_volume
		effects_slider.value_changed.connect(AudioManager.set_effects_volume)
	else:
		effects_slider.value = 0.8
	column.add_child(effects_slider)

func _toggle_qa_overlay() -> void:
	qa_overlay_enabled = not qa_overlay_enabled
	if is_instance_valid(qa_overlay_label):
		qa_overlay_label.visible = qa_overlay_enabled
		_update_qa_overlay()
	if is_instance_valid(pause_panel):
		for child in pause_panel.find_children("*", "Button", true, false):
			if child is Button and str(child.text).begins_with("QA Overlay:"):
				child.text = "QA Overlay: ON" if qa_overlay_enabled else "QA Overlay: OFF"

func _add_menu_button(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	button.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	button.pressed.connect(callback)
	parent.add_child(button)

func _resume() -> void:
	if is_instance_valid(pause_panel):
		pause_panel.queue_free()
		pause_panel = null
	get_tree().paused = false

func _restart() -> void:
	get_tree().paused = false
	if is_instance_valid(SaveManager):
		SaveManager.clear_save()
	get_tree().reload_current_scene()

func _quit_to_menu() -> void:
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
