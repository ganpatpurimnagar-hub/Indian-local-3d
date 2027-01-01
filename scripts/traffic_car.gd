extends Node3D

@export var route_points: PackedVector3Array = PackedVector3Array()
@export var cruise_speed: float = 5.5
@export var acceleration: float = 3.0
@export var braking: float = 7.0
@export_range(1.0, 30.0, 0.5) var following_lookahead: float = 12.0
@export_range(0.5, 8.0, 0.1) var following_min_gap: float = 3.5
@export_range(0.5, 3.0, 0.05) var vehicle_half_length: float = 1.4
@export_range(0.0, 2.0, 0.05) var closing_speed_gap_factor: float = 0.8
@export_range(0.5, 3.0, 0.05) var same_lane_tolerance: float = 1.35
@export_range(0.0, 1.0) var start_offset: float = 0.0
@export var intersection_position := Vector3(120.0, 0.55, 50.0)
@export var signal_controller: Node
@export var additional_signal_checks: Array[Dictionary] = []

var route_length := 0.0
var travelled := 0.0
var current_speed := 0.0
var waiting_at_signal := false
var waiting_for_vehicle := false
var intersection_committed := false
var _committed_signal_id := -1
var baked_points := PackedVector3Array()
var baked_cumulative := PackedFloat32Array()

func _ready() -> void:
	add_to_group("traffic")
	if route_points.size() < 3:
		set_physics_process(false)
		return
	_build_route_cache()
	if route_length <= 0.01:
		set_physics_process(false)
		return
	travelled = route_length * start_offset
	current_speed = cruise_speed
	_create_collision_monitor()
	_place_on_route()

func _create_collision_monitor() -> void:
	var monitor := Area3D.new()
	monitor.name = "TrafficCollisionMonitor"
	monitor.collision_layer = 2
	monitor.collision_mask = 2
	monitor.monitoring = true
	monitor.monitorable = true
	add_child(monitor)
	var collision := CollisionShape3D.new()
	collision.name = "VehicleProximityShape"
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.55, 0.85, 2.95)
	collision.shape = shape
	monitor.add_child(collision)

func _build_route_cache() -> void:
	baked_points.clear()
	baked_cumulative.clear()
	route_length = 0.0
	const subdivisions := 8
	for i in range(route_points.size()):
		var p0 := route_points[(i - 1 + route_points.size()) % route_points.size()]
		var p1 := route_points[i]
		var p2 := route_points[(i + 1) % route_points.size()]
		var p3 := route_points[(i + 2) % route_points.size()]
		for step in range(subdivisions):
			var t := float(step) / float(subdivisions)
			baked_points.append(_catmull_rom(p0, p1, p2, p3, t))
	if baked_points.size() < 2:
		return
	baked_cumulative.append(0.0)
	for i in range(baked_points.size()):
		var next_index := (i + 1) % baked_points.size()
		route_length += baked_points[i].distance_to(baked_points[next_index])
		baked_cumulative.append(route_length)

func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)

func _sample_route(distance: float) -> Vector3:
	if baked_points.is_empty():
		return global_position
	var wrapped := fposmod(distance, route_length)
	for i in range(baked_points.size()):
		var segment_end := baked_cumulative[i + 1]
		if wrapped <= segment_end or i == baked_points.size() - 1:
			var segment_start := baked_cumulative[i]
			var segment_length := segment_end - segment_start
			var weight := 0.0 if segment_length <= 0.0001 else clampf((wrapped - segment_start) / segment_length, 0.0, 1.0)
			return baked_points[i].lerp(baked_points[(i + 1) % baked_points.size()], weight)
	return baked_points[0]
func _physics_process(delta: float) -> void:
	if route_length <= 0.0:
		return
	var direction := _current_direction()
	var signal_checks := _get_signal_checks()
	var active_signal_index := -1
	var active_controller: Node
	var distance_to_intersection := INF
	for i in range(signal_checks.size()):
		var check: Dictionary = signal_checks[i]
		var check_controller: Node = check["controller"]
		var check_position: Vector3 = check["position"]
		var check_distance := _distance_along_route_to_intersection(check_position)
		if check_distance < distance_to_intersection:
			distance_to_intersection = check_distance
			active_signal_index = i
			active_controller = check_controller

	if _committed_signal_id != active_signal_index:
		_committed_signal_id = -1
	if active_signal_index >= 0 and distance_to_intersection > 11.0:
		_committed_signal_id = -1
	if active_controller != null and distance_to_intersection <= 6.0 and active_controller.can_pass(direction):
		_committed_signal_id = active_signal_index

	intersection_committed = active_signal_index >= 0 and _committed_signal_id == active_signal_index
	waiting_at_signal = false
	var target_speed := cruise_speed
	if active_controller != null and distance_to_intersection < 9.0 and not intersection_committed:
		if not active_controller.can_pass(direction):
			waiting_at_signal = true
			# Progressive approach speed; stop before entering the junction.
			target_speed = cruise_speed * clampf((distance_to_intersection - 3.0) / 6.0, 0.0, 1.0)

	var vehicle_speed_limit := _vehicle_speed_limit(direction)
	var emergency_collision := _has_overlapping_traffic_vehicle(direction)
	waiting_for_vehicle = vehicle_speed_limit < cruise_speed - 0.05 or emergency_collision
	if emergency_collision:
		# Stop when another traffic vehicle enters the body-sized proximity volume.
		vehicle_speed_limit = 0.0
	target_speed = minf(target_speed, vehicle_speed_limit)
	var rate := braking if target_speed < current_speed else acceleration
	current_speed = move_toward(current_speed, target_speed, rate * delta)
	travelled = fposmod(travelled + current_speed * delta, route_length)
	_place_on_route()

func _get_signal_checks() -> Array[Dictionary]:
	var checks: Array[Dictionary] = []
	if is_instance_valid(signal_controller):
		checks.append({"controller": signal_controller, "position": intersection_position})
	for check_variant in additional_signal_checks:
		if not check_variant is Dictionary:
			continue
		var check: Dictionary = check_variant
		var controller: Variant = check.get("controller")
		var position: Variant = check.get("position")
		if controller is Node and is_instance_valid(controller) and position is Vector3:
			checks.append({"controller": controller, "position": position})
	return checks

func _distance_along_route_to_intersection(intersection: Vector3) -> float:
	if baked_points.is_empty() or route_length <= 0.0:
		return INF
	var nearest_route_distance := 0.0
	var nearest_world_distance := INF
	var intersection_xz := Vector2(intersection.x, intersection.z)
	for i in range(baked_points.size()):
		var point := baked_points[i]
		var world_distance := Vector2(point.x, point.z).distance_squared_to(intersection_xz)
		if world_distance < nearest_world_distance:
			nearest_world_distance = world_distance
			nearest_route_distance = baked_cumulative[i]
	return fposmod(nearest_route_distance - travelled, route_length)

func _has_overlapping_traffic_vehicle(direction: Vector3) -> bool:
	var monitor := get_node_or_null("TrafficCollisionMonitor") as Area3D
	if monitor == null:
		return false
	for other_area in monitor.get_overlapping_areas():
		if not is_instance_valid(other_area):
			continue
		var other_vehicle := other_area.get_parent()
		if other_vehicle == self or other_vehicle == null or not other_vehicle.is_in_group("traffic"):
			continue
		# Only apply emergency braking to a vehicle ahead in the same lane.
		# Crossing traffic is handled by the signal controller; stopping both
		# cars on overlapping cross-traffic volumes can otherwise deadlock them.
		if not other_vehicle.has_method("_current_direction"):
			continue
		var other_direction: Vector3 = other_vehicle.call("_current_direction")
		if direction.dot(other_direction) < 0.65:
			continue
		var offset: Vector3 = other_vehicle.global_position - global_position
		var forward_distance := offset.dot(direction)
		if forward_distance <= 0.0:
			continue
		var lateral_distance := (offset - direction * forward_distance).length()
		if lateral_distance <= same_lane_tolerance:
			return true
	return false

func _vehicle_speed_limit(direction: Vector3) -> float:
	var allowed_speed := cruise_speed
	for other in get_tree().get_nodes_in_group("traffic"):
		if other == self or not is_instance_valid(other):
			continue
		# Ignore crossing or opposing traffic when checking the lead vehicle.
		if not other.has_method("_current_direction"):
			continue
		var other_direction: Vector3 = other.call("_current_direction")
		if direction.dot(other_direction) < 0.65:
			continue
		var offset: Vector3 = other.global_position - global_position
		var forward_distance := offset.dot(direction)
		if forward_distance <= 0.0 or forward_distance > following_lookahead:
			continue
		var lateral_distance := (offset - direction * forward_distance).length()
		if lateral_distance >= same_lane_tolerance:
			continue
		# Convert centre-to-centre distance into clear space between the two car bodies.
		var lead_half_length := maxf(float(other.get("vehicle_half_length")), 0.5)
		var body_clearance := vehicle_half_length + lead_half_length
		var clear_gap := maxf(forward_distance - body_clearance, 0.0)
		# Increase the required clear gap when closing quickly, then match lead speed.
		var lead_speed := maxf(float(other.get("current_speed")), 0.0)
		var closing_speed := maxf(current_speed - lead_speed, 0.0)
		var desired_clear_gap := following_min_gap + closing_speed * closing_speed_gap_factor
		var following_speed := clampf(lead_speed + (clear_gap - desired_clear_gap) * 0.85, 0.0, cruise_speed)
		allowed_speed = minf(allowed_speed, following_speed)
	return allowed_speed

func _current_direction() -> Vector3:
	var behind := _sample_route(travelled - 0.6)
	var ahead := _sample_route(travelled + 0.6)
	var tangent := ahead - behind
	return tangent.normalized() if tangent.length_squared() > 0.001 else Vector3.RIGHT

func _place_on_route() -> void:
	global_position = _sample_route(travelled)
	var direction := _sample_route(travelled + 0.8) - global_position
	if direction.length_squared() > 0.001:
		look_at(global_position + direction.normalized(), Vector3.UP)
