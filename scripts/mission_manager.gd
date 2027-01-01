extends Node

signal mission_updated(title: String, objective: String, completed: bool)

var mission_started := true
var mission_completed := false
var objective_index := 0
var current_vehicle: Node
var garage_reached := false
var vehicle_serviced := false

func _ready() -> void:
	_emit_update()

func start_starter_mission() -> void:
	mission_started = true
	mission_completed = false
	objective_index = 0
	current_vehicle = null
	garage_reached = false
	vehicle_serviced = false
	var main := get_tree().current_scene
	if main != null:
		var starter := main.get_node_or_null("StarterCar")
		if is_instance_valid(starter) and starter.get("driver") != null:
			current_vehicle = starter
			objective_index = 1
	_emit_update()

func notify_vehicle_entered(vehicle: Node) -> void:
	if not mission_started or mission_completed or not is_instance_valid(vehicle):
		return
	current_vehicle = vehicle
	if objective_index == 0:
		objective_index = 1
		_emit_update()

func notify_vehicle_exited(vehicle: Node) -> void:
	if is_instance_valid(current_vehicle) and vehicle == current_vehicle:
		current_vehicle = null

func notify_vehicle_repaired(vehicle: Node) -> void:
	if not mission_started or mission_completed or not is_instance_valid(vehicle) or vehicle != current_vehicle:
		return
	vehicle_serviced = true
	if garage_reached:
		_complete_mission()
	else:
		_emit_update()

func notify_garage_reached(vehicle: Node) -> void:
	if not mission_started or mission_completed or garage_reached or not is_instance_valid(vehicle) or vehicle != current_vehicle:
		return
	garage_reached = true
	objective_index = 2
	if vehicle_serviced:
		_complete_mission()
	else:
		_emit_update()

func _complete_mission() -> void:
	if mission_completed:
		return
	mission_completed = true
	_emit_update()
	if is_instance_valid(AudioManager):
		AudioManager.play_mission_complete()

func get_save_state() -> Dictionary:
	return {
		"started": mission_started,
		"completed": mission_completed,
		"objective_index": objective_index,
		"garage_reached": garage_reached,
		"vehicle_serviced": vehicle_serviced
	}

func apply_save_state(data: Dictionary) -> void:
	mission_started = bool(data.get("started", true))
	mission_completed = bool(data.get("completed", false))
	objective_index = clampi(int(data.get("objective_index", 0)), 0, 2)
	garage_reached = bool(data.get("garage_reached", objective_index >= 2))
	vehicle_serviced = bool(data.get("vehicle_serviced", mission_completed))
	if mission_completed:
		objective_index = 2
	_emit_update()

func get_objective_text() -> String:
	if mission_completed:
		return "Mission complete — vehicle serviced at Metro Garage"
	if objective_index == 0:
		return "Enter the starter vehicle"
	if objective_index == 1:
		return "Drive the vehicle into Metro Garage"
	if garage_reached and not vehicle_serviced:
		return "Service the vehicle to complete the run"
	return "Drive to Metro Garage and service the vehicle"

func _emit_update() -> void:
	mission_updated.emit("Metro Garage Run", get_objective_text(), mission_completed)
