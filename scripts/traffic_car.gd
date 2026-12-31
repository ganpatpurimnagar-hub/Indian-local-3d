extends Node3D

@export var route_points: PackedVector3Array = PackedVector3Array()
@export var cruise_speed: float = 5.5
@export var acceleration: float = 3.0
@export var braking: float = 7.0
@export_range(0.0, 1.0) var start_offset: float = 0.0
@export var intersection_position := Vector3(120.0, 0.55, 50.0)
@export var signal_controller: Node

var route_length := 0.0
var travelled := 0.0
var current_speed := 0.0
var waiting_at_signal := false
var waiting_for_vehicle := false
var intersection_committed := false

func _ready() -> void:
	add_to_group("traffic")
	if route_points.size() < 2:
		set_physics_process(false)
		return
	for i in range(route_points.size()):
		var next_index := (i + 1) % route_points.size()
		route_length += route_points[i].distance_to(route_points[next_index])
	travelled = route_length * start_offset
	current_speed = cruise_speed
	_place_on_route()

func _physics_process(delta: float) -> void:
	if route_length <= 0.0:
		return
	var direction := _current_direction()
	var distance_to_intersection := Vector2(global_position.x - intersection_position.x, global_position.z - intersection_position.z).length()
	if distance_to_intersection > 11.0:
		intersection_committed = false
	if signal_controller != null and distance_to_intersection <= 6.0 and signal_controller.can_pass(direction):
		intersection_committed = true
	waiting_at_signal = false
	var target_speed := cruise_speed
	if signal_controller != null and distance_to_intersection < 9.0 and not intersection_committed:
		if not signal_controller.can_pass(direction):
			waiting_at_signal = true
			# Progressive approach speed; stop before entering the junction.
			target_speed = cruise_speed * clampf((distance_to_intersection - 3.0) / 6.0, 0.0, 1.0)
	waiting_for_vehicle = _has_vehicle_ahead(direction)
	if waiting_for_vehicle:
		target_speed = minf(target_speed, 0.0)
	var rate := braking if target_speed < current_speed else acceleration
	current_speed = move_toward(current_speed, target_speed, rate * delta)
	travelled = fposmod(travelled + current_speed * delta, route_length)
	_place_on_route()

func _has_vehicle_ahead(direction: Vector3) -> bool:
	for other in get_tree().get_nodes_in_group("traffic"):
		if other == self or not is_instance_valid(other):
			continue
		var offset: Vector3 = other.global_position - global_position
		var forward_distance := offset.dot(direction)
		if forward_distance <= 0.0 or forward_distance > 4.2:
			continue
		var lateral_distance := (offset - direction * forward_distance).length()
		if lateral_distance < 1.35:
			return true
	return false

func _current_direction() -> Vector3:
	var remaining := travelled
	for i in range(route_points.size()):
		var next_index := (i + 1) % route_points.size()
		var a := route_points[i]
		var b := route_points[next_index]
		var length := a.distance_to(b)
		if remaining <= length or i == route_points.size() - 1:
			return (b - a).normalized()
		remaining -= length
	return Vector3.RIGHT

func _place_on_route() -> void:
	var remaining := travelled
	for i in range(route_points.size()):
		var next_index := (i + 1) % route_points.size()
		var from_point := route_points[i]
		var to_point := route_points[next_index]
		var segment_length := from_point.distance_to(to_point)
		if remaining <= segment_length or i == route_points.size() - 1:
			var weight := 0.0 if segment_length <= 0.001 else clampf(remaining / segment_length, 0.0, 1.0)
			global_position = from_point.lerp(to_point, weight)
			var direction := to_point - from_point
			if direction.length_squared() > 0.001:
				look_at(global_position + direction.normalized(), Vector3.UP)
			return
		remaining -= segment_length
