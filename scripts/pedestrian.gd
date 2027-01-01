extends CharacterBody3D

@export var patrol_points: PackedVector3Array = PackedVector3Array()
@export var walk_speed: float = 1.5
@export var turn_speed: float = 5.0
@export var wait_for_crossing_signal: bool = false
@export var crossing_controller: Node

var target_index := 1
var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))

func _ready() -> void:
	add_to_group("pedestrians")
	if patrol_points.size() > 1:
		global_position = patrol_points[0]

func _physics_process(delta: float) -> void:
	if patrol_points.size() < 2:
		return
	var target := patrol_points[target_index]
	var offset := target - global_position
	offset.y = 0.0
	if wait_for_crossing_signal:
		var horizontal_crossing := absf(offset.x) > absf(offset.z)
		if not is_instance_valid(crossing_controller) or not crossing_controller.has_method("is_pedestrian_walk"):
			velocity.x = 0.0
			velocity.z = 0.0
			velocity.y -= gravity * delta
			move_and_slide()
			return
		if not bool(crossing_controller.call("is_pedestrian_walk", horizontal_crossing)):
			velocity.x = 0.0
			velocity.z = 0.0
			velocity.y -= gravity * delta
			move_and_slide()
			return
	if offset.length() < 0.45:
		target_index = (target_index + 1) % patrol_points.size()
		return

	var direction := offset.normalized()
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	velocity.y -= gravity * delta
	var desired_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, turn_speed * delta)
	move_and_slide()
