extends Node3D

@export var phase_duration: float = 7.0
@export var clearance_duration: float = 1.0

var phase_time := 0.0
var horizontal_green := true
var clearance_time := 0.0

func _physics_process(delta: float) -> void:
	phase_time += delta
	if clearance_time > 0.0:
		clearance_time = maxf(0.0, clearance_time - delta)
		return
	if phase_time >= phase_duration:
		phase_time = 0.0
		horizontal_green = not horizontal_green
		clearance_time = clearance_duration

func can_pass(direction: Vector3) -> bool:
	if clearance_time > 0.0:
		return false
	var horizontal := absf(direction.x) >= absf(direction.z)
	return horizontal == horizontal_green
