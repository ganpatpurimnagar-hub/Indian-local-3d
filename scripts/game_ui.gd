extends CanvasLayer

var player: CharacterBody3D
var vehicle: Node
var garage: Node3D
var hud_label: Label
var objective_label: Label
var pause_panel: PanelContainer
var replay_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main := get_tree().current_scene
	player = main.get_node_or_null("Player") as CharacterBody3D
	vehicle = main.get_node_or_null("StarterCar")
	garage = main.get_node_or_null("MetroGarage")
	_build_hud()
	MissionManager.mission_updated.connect(_on_mission_updated)
	_on_mission_updated("Metro Garage Run", MissionManager.get_objective_text(), MissionManager.mission_completed)
	SaveManager.load_game()
	replay_button = Button.new()
	replay_button.text = "Replay Starter Mission"
	replay_button.position = Vector2(16, 145)
	replay_button.visible = MissionManager.mission_completed
	replay_button.pressed.connect(_replay_mission)
	add_child(replay_button)

func _process(_delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(vehicle):
		return
	var driving: bool = vehicle.get("driver") == player
	var speed := absf(float(vehicle.get("speed"))) if driving else 0.0
	hud_label.text = "SPEED  %03d km/h\n%s" % [int(speed * 3.6), "DRIVING" if driving else "ON FOOT"]
	var near_garage := is_instance_valid(garage) and player.global_position.distance_to(garage.global_position) < 12.0
	hud_label.text += "\n" + ("Garage service nearby" if near_garage else "Metro Garage")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_toggle_pause()
		get_viewport().set_input_as_handled()

func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	var top := VBoxContainer.new()
	top.position = Vector2(16, 16)
	top.custom_minimum_size = Vector2(255, 95)
	root.add_child(top)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 17)
	top.add_child(hud_label)
	objective_label = Label.new()
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.custom_minimum_size = Vector2(270, 48)
	top.add_child(objective_label)
	var pause_button := Button.new()
	pause_button.text = "Ⅱ  PAUSE"
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.position = Vector2(-122, 18)
	pause_button.pressed.connect(_toggle_pause)
	root.add_child(pause_button)

func _on_mission_updated(title: String, objective: String, _completed: bool) -> void:
	if is_instance_valid(objective_label):
		objective_label.text = title + "\n" + objective
	if is_instance_valid(replay_button):
		replay_button.visible = _completed

func _replay_mission() -> void:
	MissionManager.start_starter_mission()
	SaveManager.save_game()

func _toggle_pause() -> void:
	if get_tree().paused:
		_resume()
	else:
		_open_pause_menu()

func _open_pause_menu() -> void:
	SaveManager.save_game()
	get_tree().paused = true
	pause_panel = PanelContainer.new()
	pause_panel.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-170, -190)
	pause_panel.custom_minimum_size = Vector2(340, 380)
	add_child(pause_panel)
	var column := VBoxContainer.new()
	pause_panel.add_child(column)
	var heading := Label.new()
	heading.text = "PAUSED"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	_add_menu_button(column, "Resume", _resume)
	_add_menu_button(column, "Restart", _restart)
	_add_menu_button(column, "Quit to Menu", _quit_to_menu)
	var master_label := Label.new()
	master_label.text = "Master volume"
	column.add_child(master_label)
	var master_slider := HSlider.new()
	master_slider.min_value = 0.0
	master_slider.max_value = 1.0
	master_slider.step = 0.05
	master_slider.value = AudioManager.master_volume
	master_slider.value_changed.connect(AudioManager.set_master_volume)
	column.add_child(master_slider)
	var effects_label := Label.new()
	effects_label.text = "Effects volume"
	column.add_child(effects_label)
	var effects_slider := HSlider.new()
	effects_slider.min_value = 0.0
	effects_slider.max_value = 1.0
	effects_slider.step = 0.05
	effects_slider.value = AudioManager.effects_volume
	effects_slider.value_changed.connect(AudioManager.set_effects_volume)
	column.add_child(effects_slider)

func _add_menu_button(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	button.pressed.connect(callback)
	parent.add_child(button)

func _resume() -> void:
	if is_instance_valid(pause_panel):
		pause_panel.queue_free()
		pause_panel = null
	get_tree().paused = false

func _restart() -> void:
	get_tree().paused = false
	SaveManager.clear_save()
	get_tree().reload_current_scene()

func _quit_to_menu() -> void:
	SaveManager.save_game()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
