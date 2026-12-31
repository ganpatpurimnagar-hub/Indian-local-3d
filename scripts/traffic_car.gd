extends Node3D

@export var route_points: PackedVector3Array = PackedVector3Array()
@export var cruise_speed: float = 5.5
@export_range(0.0, 1.0) var start_offset: float = 0.0

var route_length := 0.0
var travelled := 0.0
var current_segment := 0

func _ready() -> void:
	add_to_group("traffic")
	if route_points.size() < 2:
		set_physics_process(false)
		return
	for i in range(route_points.size()):
		var next_index := (i + 1) % route_points.size()
		route_length += route_points[i].distance_to(route_points[next_index])
	travelled = route_length * start_offset
	_place_on_route()

func _physics_process(delta: float) -> void:
	if route_length <= 0.0:
		return
	travelled = fposmod(travelled + cruise_speed * delta, route_length)
	_place_on_route()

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
