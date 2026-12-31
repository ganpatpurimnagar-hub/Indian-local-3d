extends CharacterBody3D

@export var acceleration := 13.0
@export var reverse_acceleration := 7.0
@export var max_forward_speed := 22.0
@export var max_reverse_speed := 8.0
@export var steering_rate := 1.7
@export var drag := 5.0

@onready var vehicle_camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var camera_pivot: Node3D = $CameraPivot

var driver: CharacterBody3D
var speed := 0.0
var camera_pitch := -0.16
var touch_layer: CanvasLayer

func _ready() -> void:
	add_to_group("drivable_vehicles")
	_ensure_drive_actions()

func _ensure_drive_actions() -> void:
	_add_key("drive_forward", KEY_W)
	_add_key("drive_reverse", KEY_S)
	_add_key("drive_left", KEY_A)
	_add_key("drive_right", KEY_D)
	_add_key("interact", KEY_F)

func _add_key(action_name: String, key: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.physical_keycode = key
	if not InputMap.action_has_event(action_name, event):
		InputMap.action_add_event(action_name, event)

func enter_vehicle(character: CharacterBody3D) -> void:
	if driver != null:
		return
	driver = character
	driver.set_physics_process(false)
	driver.get_node("Body").visible = false
	driver.get_node("CollisionShape3D").set_deferred("disabled", true)
	driver.get_node("CameraPivot/SpringArm3D/Camera3D").current = false
	vehicle_camera.current = true
	if OS.has_feature("mobile"):
		_create_drive_controls()

func exit_vehicle() -> void:
	if driver == null:
		return
	var old_driver := driver
	driver = null
	vehicle_camera.current = false
	old_driver.global_position = global_position + global_transform.basis.x * 2.5 + Vector3.UP * 0.2
	old_driver.velocity = Vector3.ZERO
	old_driver.get_node("Body").visible = true
	old_driver.get_node("CollisionShape3D").set_deferred("disabled", false)
	old_driver.get_node("CameraPivot/SpringArm3D/Camera3D").current = true
	old_driver.set_physics_process(true)
	if old_driver.has_method("set_controls_visible"):
		old_driver.set_controls_visible(true)
	if touch_layer:
		touch_layer.queue_free()
		touch_layer = null

func _unhandled_input(event: InputEvent) -> void:
	if driver == null:
		return
	if event is InputEventScreenDrag and event.position.x < get_viewport().get_visible_rect().size.x * 0.62:
		rotate_y(-event.relative.x * 0.002)
		camera_pitch = clampf(camera_pitch - event.relative.y * 0.002, -0.7, 0.25)
		camera_pivot.rotation.x = camera_pitch

func _physics_process(delta: float) -> void:
	if driver == null:
		return
	if Input.is_action_just_pressed("interact"):
		exit_vehicle()
		return

	var throttle := Input.get_action_strength("drive_forward") - Input.get_action_strength("drive_reverse")
	var steering := Input.get_action_strength("drive_right") - Input.get_action_strength("drive_left")
	if throttle > 0.0:
		speed = move_toward(speed, max_forward_speed, acceleration * delta)
	elif throttle < 0.0:
		speed = move_toward(speed, -max_reverse_speed, reverse_acceleration * delta)
	else:
		speed = move_toward(speed, 0.0, drag * delta)

	if absf(speed) > 0.15:
		var steering_factor := clampf(absf(speed) / 5.0, 0.25, 1.0)
		rotate_y(-steering * steering_rate * steering_factor * delta * signf(speed))

	var forward := -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	velocity.y -= 18.0 * delta
	move_and_slide()

func _create_drive_controls() -> void:
	touch_layer = CanvasLayer.new()
	touch_layer.name = "VehicleTouchControls"
	get_tree().current_scene.add_child(touch_layer)
	_add_button("▲", "drive_forward", Vector2(-190, -190), true)
	_add_button("▼", "drive_reverse", Vector2(-190, -105), true)
	_add_button("◀", "drive_left", Vector2(20, -150), false)
	_add_button("▶", "drive_right", Vector2(105, -150), false)
	var exit_button := Button.new()
	exit_button.text = "EXIT"
	exit_button.custom_minimum_size = Vector2(78, 58)
	exit_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	exit_button.position = Vector2(-96, 24)
	exit_button.pressed.connect(exit_vehicle)
	touch_layer.add_child(exit_button)

func _add_button(caption: String, action_name: String, offset: Vector2, right_side: bool) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(76, 68)
	button.modulate = Color(1, 1, 1, 0.8)
	button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if right_side else Control.PRESET_BOTTOM_LEFT)
	button.position = offset
	button.button_down.connect(func() -> void: Input.action_press(action_name))
	button.button_up.connect(func() -> void: Input.action_release(action_name))
	touch_layer.add_child(button)

func repair_vehicle() -> void:
	speed = 0.0
	velocity = Vector3.ZERO
	global_position.y = maxf(global_position.y, 0.0)

func cycle_paint() -> void:
	var colors := [
		Color(0.12, 0.32, 0.68),
		Color(0.72, 0.12, 0.10),
		Color(0.12, 0.48, 0.28),
		Color(0.72, 0.68, 0.55),
		Color(0.10, 0.11, 0.13)
	]
	var current := int(get_meta("paint_index", 0))
	current = (current + 1) % colors.size()
	set_meta("paint_index", current)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = colors[current]
	paint.metallic = 0.55
	paint.roughness = 0.32
	$Body.material_override = paint
	$Roof.material_override = paint
