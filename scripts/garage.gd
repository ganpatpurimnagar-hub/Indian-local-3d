extends Area3D

var nearby_vehicle: CharacterBody3D
var garage_ui: CanvasLayer
var _garage_notified_for: CharacterBody3D
var _menu_shown_for: CharacterBody3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(nearby_vehicle):
		if nearby_vehicle != null:
			nearby_vehicle = null
			_clear_garage_ui()
			_garage_notified_for = null
			_menu_shown_for = null
		return

	var driver: Variant = nearby_vehicle.get("driver")
	if driver == null:
		# Driver left while still overlapping the bay — close mobile UI if open.
		if is_instance_valid(garage_ui):
			_clear_garage_ui()
			_menu_shown_for = null
		return

	# Notify mission once per vehicle entry into the service bay.
	if _garage_notified_for != nearby_vehicle and is_instance_valid(MissionManager):
		MissionManager.notify_garage_reached(nearby_vehicle)
		_garage_notified_for = nearby_vehicle

	if OS.has_feature("mobile") and _menu_shown_for != nearby_vehicle:
		_show_mobile_menu()
		_menu_shown_for = nearby_vehicle

func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("drivable_vehicles") or not body is CharacterBody3D:
		return
	nearby_vehicle = body as CharacterBody3D
	var driver: Variant = nearby_vehicle.get("driver")
	if driver != null:
		if _garage_notified_for != nearby_vehicle and is_instance_valid(MissionManager):
			MissionManager.notify_garage_reached(nearby_vehicle)
			_garage_notified_for = nearby_vehicle
		if OS.has_feature("mobile") and _menu_shown_for != nearby_vehicle:
			_show_mobile_menu()
			_menu_shown_for = nearby_vehicle

func _on_body_exited(body: Node3D) -> void:
	if body != nearby_vehicle:
		return
	nearby_vehicle = null
	_garage_notified_for = null
	_menu_shown_for = null
	_clear_garage_ui()

func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(nearby_vehicle):
		return
	var driver: Variant = nearby_vehicle.get("driver")
	if driver == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_repair_nearby_vehicle()
		elif event.keycode == KEY_2:
			_change_nearby_vehicle_paint()

func _show_mobile_menu() -> void:
	if is_instance_valid(garage_ui):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	garage_ui = CanvasLayer.new()
	garage_ui.name = "GarageMenu"
	garage_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	scene.add_child(garage_ui)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-150, -88)
	panel.custom_minimum_size = Vector2(300, 176)
	garage_ui.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "METRO GARAGE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var status := Label.new()
	status.text = "Service bay — repair or change paint"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(status)
	var repair := Button.new()
	repair.text = "Repair / Service Vehicle"
	repair.custom_minimum_size.y = 44
	repair.pressed.connect(_repair_nearby_vehicle)
	column.add_child(repair)
	var paint := Button.new()
	paint.text = "Change Paint"
	paint.custom_minimum_size.y = 44
	paint.pressed.connect(_change_nearby_vehicle_paint)
	column.add_child(paint)

func _clear_garage_ui() -> void:
	if is_instance_valid(garage_ui):
		garage_ui.queue_free()
	garage_ui = null

func _repair_nearby_vehicle() -> void:
	if not is_instance_valid(nearby_vehicle):
		return
	if nearby_vehicle.has_method("repair_vehicle"):
		nearby_vehicle.call("repair_vehicle")

func _change_nearby_vehicle_paint() -> void:
	if not is_instance_valid(nearby_vehicle):
		return
	if nearby_vehicle.has_method("cycle_paint"):
		nearby_vehicle.call("cycle_paint")
