extends Node3D

@export var vehicle_green_duration: float = 7.0
@export var clearance_duration: float = 1.0
@export var pedestrian_walk_duration: float = 4.0
@export var intersection_center := Vector3(120.0, 0.0, 50.0)

# 0: east-west green, 1: amber clearance, 2: pedestrian walk,
# 3: north-south green, 4: amber clearance, 5: pedestrian walk.
var phase := 0
var phase_time := 0.0
var lamps: Array[Dictionary] = []

func _ready() -> void:
	_create_signal_heads()
	_update_lamps()

func _physics_process(delta: float) -> void:
	phase_time += delta
	var duration := _current_phase_duration()
	# Preserve elapsed time if a frame takes longer than the current phase.
	while phase_time >= duration:
		phase_time -= duration
		phase = (phase + 1) % 6
		_update_lamps()
		duration = _current_phase_duration()

func _current_phase_duration() -> float:
	var duration := vehicle_green_duration
	if phase == 1 or phase == 4:
		duration = clearance_duration
	elif phase == 2 or phase == 5:
		duration = pedestrian_walk_duration
	return maxf(duration, 0.1)

func can_pass(direction: Vector3) -> bool:
	var horizontal := absf(direction.x) >= absf(direction.z)
	return (phase == 0 and horizontal) or (phase == 3 and not horizontal)

func is_pedestrian_walk(horizontal_crossing: bool) -> bool:
	# Phase 2 serves the north/south crosswalk; phase 5 serves east/west.
	return (phase == 2 and not horizontal_crossing) or (phase == 5 and horizontal_crossing)

func _create_signal_heads() -> void:
	_add_signal_head(intersection_center + Vector3(-3.0, 0.0, -3.0), true)
	_add_signal_head(intersection_center + Vector3(3.0, 0.0, 3.0), false)

func _add_signal_head(location: Vector3, faces_horizontal: bool) -> void:
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.07
	pole_mesh.bottom_radius = 0.09
	pole_mesh.height = 3.0
	pole.mesh = pole_mesh
	var pole_material := StandardMaterial3D.new()
	pole_material.albedo_color = Color(0.10, 0.11, 0.12)
	pole_mesh.material = pole_material
	pole.position = location + Vector3(0.0, 1.5, 0.0)
	add_child(pole)
	var housing := MeshInstance3D.new()
	var housing_mesh := BoxMesh.new()
	housing_mesh.size = Vector3(0.42, 1.05, 0.34)
	housing.mesh = housing_mesh
	housing.position = location + Vector3(0.0, 2.05, 0.0)
	var housing_material := StandardMaterial3D.new()
	housing_material.albedo_color = Color(0.055, 0.06, 0.065)
	housing_mesh.material = housing_material
	add_child(housing)
	var red := _make_lamp(Color(0.9, 0.04, 0.025))
	var amber := _make_lamp(Color(0.95, 0.48, 0.02))
	var green := _make_lamp(Color(0.04, 0.82, 0.16))
	red.position = housing.position + Vector3(0.0, 0.32, 0.19)
	amber.position = housing.position + Vector3(0.0, 0.0, 0.19)
	green.position = housing.position + Vector3(0.0, -0.32, 0.19)
	add_child(red)
	add_child(amber)
	add_child(green)
	lamps.append({"horizontal": faces_horizontal, "red": red, "amber": amber, "green": green})

func _make_lamp(tint: Color) -> MeshInstance3D:
	var lamp := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.105
	mesh.height = 0.21
	lamp.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint * 0.025
	lamp.material_override = material
	return lamp

func _update_lamps() -> void:
	for item in lamps:
		var horizontal: bool = item.horizontal
		var active_green := (phase == 0 and horizontal) or (phase == 3 and not horizontal)
		var active_amber := (phase == 1 and horizontal) or (phase == 4 and not horizontal)
		var active_red := not active_green and not active_amber
		_set_lamp(item.red, active_red)
		_set_lamp(item.amber, active_amber)
		_set_lamp(item.green, active_green)

func _set_lamp(lamp: MeshInstance3D, active: bool) -> void:
	var material := lamp.material_override as StandardMaterial3D
	if material:
		material.emission = material.albedo_color * (1.6 if active else 0.025)
