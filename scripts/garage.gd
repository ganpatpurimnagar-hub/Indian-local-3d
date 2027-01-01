extends Area3D

var nearby_vehicle: CharacterBody3D
var garage_ui: CanvasLayer

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("drivable_vehicles"):
		nearby_vehicle = body as CharacterBody3D
		if is_instance_valid(MissionManager):
			MissionManager.notify_garage_reached(body)
		if OS.has_feature("mobile"):
			_show_mobile_menu()

func _on_body_exited(body: Node3D) -> void:
	if body == nearby_vehicle:
		nearby_vehicle = null
		if garage_ui:
			garage_ui.queue_free()
			garage_ui = null

func _unhandled_input(event: InputEvent) -> void:
	if nearby_vehicle == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			nearby_vehicle.call("repair_vehicle")
		elif event.keycode == KEY_2:
			nearby_vehicle.call("cycle_paint")

func _show_mobile_menu() -> void:
	garage_ui = CanvasLayer.new()
	garage_ui.name = "GarageMenu"
	get_tree().current_scene.add_child(garage_ui)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-145, -65)
	panel.custom_minimum_size = Vector2(290, 130)
	garage_ui.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "METRO GARAGE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var repair := Button.new()
	repair.text = "Repair vehicle"
	repair.pressed.connect(func() -> void:
		if nearby_vehicle:
			nearby_vehicle.call("repair_vehicle")
	)
	column.add_child(repair)
	var paint := Button.new()
	paint.text = "Change paint"
	paint.pressed.connect(func() -> void:
		if nearby_vehicle:
			nearby_vehicle.call("cycle_paint")
	)
	column.add_child(paint)
