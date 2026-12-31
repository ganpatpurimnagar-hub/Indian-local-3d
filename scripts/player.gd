extends CharacterBody3D

@export var walk_speed: float = 5.5
@export var sprint_speed: float = 8.0
@export var jump_velocity: float = 4.5
@export var mouse_sensitivity: float = 0.0025

@onready var camera_pivot: Node3D = $CameraPivot

var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var camera_pitch: float = -0.18
var touch_layer: CanvasLayer
var _vehicle_interact_guard := false
var _vehicle_guard_epoch := 0

func _ready() -> void:
	_ensure_input_actions()
	if OS.has_feature("mobile"):
		_create_touch_controls()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _ensure_input_actions() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("jump", KEY_SPACE)
	_add_key_action("sprint", KEY_SHIFT)
	_add_key_action("interact", KEY_F)

func _add_key_action(action_name: String, key: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var key_event := InputEventKey.new()
	key_event.physical_keycode = key
	if not InputMap.action_has_event(action_name, key_event):
		InputMap.action_add_event(action_name, key_event)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(event.relative)
	elif event is InputEventScreenDrag:
		if event.position.x > get_viewport().get_visible_rect().size.x * 0.38:
			_rotate_camera(event.relative)

func _rotate_camera(relative_motion: Vector2) -> void:
	rotate_y(-relative_motion.x * mouse_sensitivity)
	camera_pitch = clampf(camera_pitch - relative_motion.y * mouse_sensitivity, -0.9, 0.45)
	camera_pivot.rotation.x = camera_pitch

func _create_touch_controls() -> void:
	touch_layer = CanvasLayer.new()
	touch_layer.name = "TouchControls"
	get_tree().current_scene.add_child(touch_layer)

	_add_touch_button(touch_layer, "↑", "move_forward", Vector2(104, -190), false)
	_add_touch_button(touch_layer, "↓", "move_back", Vector2(104, -86), false)
	_add_touch_button(touch_layer, "←", "move_left", Vector2(20, -138), false)
	_add_touch_button(touch_layer, "→", "move_right", Vector2(164, -138), false)
	_add_touch_button(touch_layer, "JUMP", "jump", Vector2(-112, -190), true)
	_add_touch_button(touch_layer, "RUN", "sprint", Vector2(-112, -104), true)
	_add_touch_button(touch_layer, "ENTER", "interact", Vector2(-112, -276), true)

func _add_touch_button(layer: CanvasLayer, caption: String, action_name: String, offset: Vector2, right_side: bool) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(76, 68)
	button.modulate = Color(1, 1, 1, 0.78)
	if right_side:
		button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		button.position = offset
	else:
		button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		button.position = Vector2(offset.x, offset.y)
	button.button_down.connect(func() -> void: Input.action_press(action_name))
	button.button_up.connect(func() -> void: Input.action_release(action_name))
	layer.add_child(button)

func is_vehicle_interaction_guarded() -> bool:
	return _vehicle_interact_guard

func start_vehicle_interact_cooldown(seconds: float = 0.55) -> void:
	_vehicle_interact_guard = true
	_vehicle_guard_epoch += 1
	var guard_epoch := _vehicle_guard_epoch
	_release_vehicle_interact_guard_after(seconds, guard_epoch)

func _release_vehicle_interact_guard_after(seconds: float, guard_epoch: int) -> void:
	await get_tree().create_timer(maxf(seconds, 0.05)).timeout
	if guard_epoch == _vehicle_guard_epoch:
		_vehicle_interact_guard = false

func _try_enter_vehicle() -> bool:
	if _vehicle_interact_guard:
		return false
	start_vehicle_interact_cooldown(0.65)

	var nearest_vehicle: Node3D = null
	var nearest_distance_squared := 3.5 * 3.5

	for candidate in get_tree().get_nodes_in_group("drivable_vehicles"):
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if not candidate.has_method("enter_vehicle"):
			continue
		if candidate.get("driver") != null:
			continue

		var vehicle := candidate as Node3D
		var distance_squared := global_position.distance_squared_to(vehicle.global_position)
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_vehicle = vehicle

	if nearest_vehicle == null:
		return false

	var entered := bool(nearest_vehicle.call("enter_vehicle", self))
	if not entered:
		return false
	set_controls_visible(false)
	return true

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("interact"):
		if _try_enter_vehicle():
			return

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input_2d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_2d.x, 0.0, input_2d.y)).normalized()
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed

	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 7.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 7.0 * delta)

	move_and_slide()

func set_controls_visible(is_visible: bool) -> void:
	if is_instance_valid(touch_layer):
		touch_layer.visible = is_visible
