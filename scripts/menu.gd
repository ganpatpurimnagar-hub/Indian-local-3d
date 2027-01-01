extends Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.035, 0.055, 0.085, 1.0)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER)
	column.position = Vector2(-155, -110)
	column.custom_minimum_size = Vector2(310, 220)
	add_child(column)
	var title := Label.new()
	title.text = "INDIAN LOCAL 3D"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Open-world life simulator"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	var start := Button.new()
	start.text = "Start Game"
	start.custom_minimum_size.y = 52
	start.pressed.connect(_start_game)
	column.add_child(start)
	var quit := Button.new()
	quit.text = "Exit"
	quit.custom_minimum_size.y = 44
	quit.pressed.connect(func() -> void: get_tree().quit())
	column.add_child(quit)

func _start_game() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")
