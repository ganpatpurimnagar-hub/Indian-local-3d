extends CharacterBody3D

@export var acceleration := 13.0
@export var reverse_acceleration := 7.0
@export var max_forward_speed := 22.0
@export var max_reverse_speed := 8.0
@export var steering_rate := 1.7
@export var drag := 5.0
@export var interaction_cooldown_seconds := 0.55

@onready var vehicle_camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var camera_pivot: Node3D = $CameraPivot

var driver: CharacterBody3D
var speed := 0.0
var camera_pitch := -0.16
var touch_layer: CanvasLayer
var _interaction_locked_until_msec := 0
var _exit_requested := false
var is_repaired := true

func _ready() -> void:
	add_to_group("drivable_vehicles")
	_ensure_drive_actions()
	_validate_vehicle_camera_setup()

func _validate_vehicle_camera_setup() -> void:
	if vehicle_camera == null:
		vehicle_camera = get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if camera_pivot == null:
		camera_pivot = get_node_or_null("CameraPivot") as Node3D
	if vehicle_camera == null:
		push_warning("Vehicle %s: missing vehicle camera reference." % name)
	if camera_pivot == null:
		push_warning("Vehicle %s: missing camera pivot reference." % name)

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

func enter_vehicle(character: CharacterBody3D) -> bool:
	if not is_instance_valid(character) or not is_inside_tree() or driver != null:
		return false
	if Time.get_ticks_msec() < _interaction_locked_until_msec:
		return false
	if not character.has_method("is_vehicle_interaction_guarded"):
		return false
	if not bool(character.call("is_vehicle_interaction_guarded")):
		return false

	# Validate required character nodes before mutating state.
	var body_node := character.get_node_or_null("Body") as Node3D
	var collision_node := character.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var camera_node := character.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if body_node == null or collision_node == null or camera_node == null:
		push_warning("Vehicle enter aborted: character is missing Body, CollisionShape3D, or camera.")
		return false

	# Ensure vehicle camera is usable before committing the driver.
	if vehicle_camera == null:
		_validate_vehicle_camera_setup()
	if vehicle_camera == null:
		push_warning("Vehicle enter aborted: vehicle camera is missing.")
		return false

	driver = character
	speed = 0.0
	velocity = Vector3.ZERO
	_exit_requested = false

	driver.set_physics_process(false)
	body_node.visible = false
	collision_node.set_deferred("disabled", true)
	camera_node.current = false
	vehicle_camera.current = true

	if is_instance_valid(MissionManager):
		MissionManager.notify_vehicle_entered(self)
	if OS.has_feature("mobile"):
		_create_drive_controls()
	return true

func exit_vehicle() -> bool:
	if not is_instance_valid(driver) or not is_inside_tree() or _exit_requested:
		return false
	_exit_requested = true
	return true

func _complete_vehicle_exit() -> void:
	var old_driver := driver
	if not is_instance_valid(old_driver):
		driver = null
		_exit_requested = false
		_clear_touch_controls()
		return

	var collision_node := old_driver.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision_node == null:
		# Recover best-effort if collision shape was removed at runtime.
		_force_release_driver(old_driver)
		return

	var exit_position := _find_safe_exit_position(old_driver, collision_node)
	if exit_position == Vector3.INF:
		# Last-resort offset so the player is never trapped in the vehicle forever.
		exit_position = global_position + global_transform.basis.x.normalized() * 2.8 + Vector3.UP * 0.2
		push_warning("Vehicle exit: no clear exit position found; using fallback offset.")

	driver = null
	speed = 0.0
	velocity = Vector3.ZERO
	if is_instance_valid(vehicle_camera):
		vehicle_camera.current = false

	old_driver.global_position = exit_position
	old_driver.velocity = Vector3.ZERO

	var body_node := old_driver.get_node_or_null("Body") as Node3D
	var camera_node := old_driver.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if body_node != null:
		body_node.visible = true
	collision_node.set_deferred("disabled", false)
	if camera_node != null:
		camera_node.current = true
	old_driver.set_physics_process(true)

	if old_driver.has_method("set_controls_visible"):
		old_driver.call("set_controls_visible", true)
	if old_driver.has_method("start_vehicle_interact_cooldown"):
		old_driver.call("start_vehicle_interact_cooldown", interaction_cooldown_seconds)

	_interaction_locked_until_msec = Time.get_ticks_msec() + int(interaction_cooldown_seconds * 1000.0)
	_clear_touch_controls()

	if is_instance_valid(MissionManager):
		MissionManager.notify_vehicle_exited(self)
	_exit_requested = false

func _force_release_driver(old_driver: CharacterBody3D) -> void:
	driver = null
	speed = 0.0
	velocity = Vector3.ZERO
	if is_instance_valid(vehicle_camera):
		vehicle_camera.current = false
	var body_node := old_driver.get_node_or_null("Body") as Node3D
	if body_node != null:
		body_node.visible = true
	var camera_node := old_driver.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if camera_node != null:
		camera_node.current = true
	old_driver.set_physics_process(true)
	if old_driver.has_method("set_controls_visible"):
		old_driver.call("set_controls_visible", true)
	if old_driver.has_method("start_vehicle_interact_cooldown"):
		old_driver.call("start_vehicle_interact_cooldown", interaction_cooldown_seconds)
	_interaction_locked_until_msec = Time.get_ticks_msec() + int(interaction_cooldown_seconds * 1000.0)
	_clear_touch_controls()
	if is_instance_valid(MissionManager):
		MissionManager.notify_vehicle_exited(self)
	_exit_requested = false

func _clear_touch_controls() -> void:
	if is_instance_valid(touch_layer):
		touch_layer.queue_free()
	touch_layer = null

func _find_safe_exit_position(character: CharacterBody3D, collision_node: CollisionShape3D) -> Vector3:
	var exit_shape: Shape3D = collision_node.shape
	if not exit_shape is CapsuleShape3D:
		var fallback_capsule := CapsuleShape3D.new()
		fallback_capsule.radius = 0.45
		fallback_capsule.height = 1.8
		exit_shape = fallback_capsule

	var right := global_transform.basis.x.normalized()
	var forward := -global_transform.basis.z.normalized()
	var offsets := [
		right * 2.5,
		-right * 2.5,
		-forward * 2.8,
		forward * 3.2,
		right * 4.0,
		-right * 4.0,
		right * 2.5 + forward * 2.0,
		-right * 2.5 + forward * 2.0
	]
	for offset in offsets:
		var candidate: Vector3 = global_position + offset + Vector3.UP * 0.15
		if _is_exit_position_clear(character, collision_node, exit_shape, candidate):
			return candidate
	return Vector3.INF

func _is_exit_position_clear(character: CharacterBody3D, collision_node: CollisionShape3D, exit_shape: Shape3D, candidate: Vector3) -> bool:
	var space := get_world_3d()
	if space == null or space.direct_space_state == null:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = exit_shape
	var shape_origin := candidate + character.global_transform.basis * collision_node.position
	query.transform = Transform3D(character.global_transform.basis, shape_origin)
	query.collision_mask = character.collision_mask
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid(), character.get_rid()]
	return space.direct_space_state.intersect_shape(query, 1).is_empty()

func _unhandled_input(event: InputEvent) -> void:
	if driver == null or not is_instance_valid(camera_pivot):
		return
	if event is InputEventScreenDrag and event.position.x < get_viewport().get_visible_rect().size.x * 0.62:
		rotate_y(-event.relative.x * 0.002)
		camera_pitch = clampf(camera_pitch - event.relative.y * 0.002, -0.7, 0.25)
		camera_pivot.rotation.x = camera_pitch

func _physics_process(delta: float) -> void:
	if driver == null:
		return
	if not is_instance_valid(driver):
		driver = null
		_exit_requested = false
		_clear_touch_controls()
		if is_instance_valid(vehicle_camera):
			vehicle_camera.current = false
		return
	if _exit_requested:
		_complete_vehicle_exit()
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
	_clear_touch_controls()
	var scene := get_tree().current_scene
	if scene == null:
		return
	touch_layer = CanvasLayer.new()
	touch_layer.name = "VehicleTouchControls"
	scene.add_child(touch_layer)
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
	if not is_instance_valid(touch_layer):
		return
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
	is_repaired = true
	if is_instance_valid(MissionManager):
		MissionManager.notify_vehicle_repaired(self)

func get_save_state() -> Dictionary:
	return {
		"position": [global_position.x, global_position.y, global_position.z],
		"paint_index": int(get_meta("paint_index", 0)),
		"is_repaired": is_repaired
	}

func apply_save_state(data: Dictionary) -> void:
	if data == null or not data is Dictionary:
		return
	var position_data: Variant = data.get("position", [])
	if position_data is Array and position_data.size() == 3:
		var px := float(position_data[0])
		var py := float(position_data[1])
		var pz := float(position_data[2])
		if is_finite(px) and is_finite(py) and is_finite(pz):
			global_position = Vector3(px, py, pz)
	is_repaired = bool(data.get("is_repaired", true))
	var colors := [Color(0.12, 0.32, 0.68), Color(0.72, 0.12, 0.10), Color(0.12, 0.48, 0.28), Color(0.72, 0.68, 0.55), Color(0.10, 0.11, 0.13)]
	var paint_index := clampi(int(data.get("paint_index", 0)), 0, colors.size() - 1)
	set_meta("paint_index", paint_index)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = colors[paint_index]
	paint.metallic = 0.55
	paint.roughness = 0.32
	var body := get_node_or_null("Body") as MeshInstance3D
	var roof := get_node_or_null("Roof") as MeshInstance3D
	if body != null:
		body.material_override = paint
	if roof != null:
		roof.material_override = paint
	if is_repaired:
		repair_vehicle()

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
	var body := get_node_or_null("Body") as MeshInstance3D
	var roof := get_node_or_null("Roof") as MeshInstance3D
	if body != null:
		body.material_override = paint
	if roof != null:
		roof.material_override = paint
