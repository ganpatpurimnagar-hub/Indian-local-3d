extends Node3D

@export var phase_duration: float = 7.0
@export var clearance_duration: float = 1.0

var phase_time := 0.0
var horizontal_green := true
var clearance_time := 0.0
var horizontal_lamps: Array[MeshInstance3D] = []
var vertical_lamps: Array[MeshInstance3D] = []

func _ready() -> void:
	for child in get_children():
		if child is MeshInstance3D and child.name.begins_with("HorizontalLamp"):
			horizontal_lamps.append(child)
		elif child is MeshInstance3D and child.name.begins_with("VerticalLamp"):
			vertical_lamps.append(child)
	_update_lamps()

func _physics_process(delta: float) -> void:
	phase_time += delta
	if clearance_time > 0.0:
		clearance_time = maxf(0.0, clearance_time - delta)
		if clearance_time == 0.0:
			_update_lamps()
		return
	if phase_time >= phase_duration:
		phase_time = 0.0
		horizontal_green = not horizontal_green
		clearance_time = clearance_duration
		_update_lamps()

func can_pass(direction: Vector3) -> bool:
	if clearance_time > 0.0:
		return false
	var horizontal := absf(direction.x) >= absf(direction.z)
	return horizontal == horizontal_green

func _update_lamps() -> void:
	_set_lamp_group(horizontal_lamps, horizontal_green and clearance_time <= 0.0)
	_set_lamp_group(vertical_lamps, not horizontal_green and clearance_time <= 0.0)

func _set_lamp_group(lamps: Array[MeshInstance3D], green: bool) -> void:
	for lamp in lamps:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.05, 0.8, 0.16) if green else Color(0.85, 0.04, 0.025)
		material.emission_enabled = true
		material.emission = material.albedo_color
		lamp.material_override = material
