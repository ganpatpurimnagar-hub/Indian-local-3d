extends Node

signal mission_updated(title: String, objective: String, completed: bool)

var mission_started := true
var mission_completed := false
var objective_index := 0
var current_vehicle: Node

func _ready() -> void:
	_emit_update()

func start_starter_mission() -> void:
	mission_started = true
	mission_completed = false
	objective_index = 0
	current_vehicle = null
	_emit_update()

func notify_vehicle_entered(vehicle: Node) -> void:
	if mission_started and not mission_completed:
		current_vehicle = vehicle
		if objective_index == 0:
			objective_index = 1
			_emit_update()

func notify_vehicle_exited(vehicle: Node) -> void:
	if vehicle == current_vehicle:
		current_vehicle = null

func notify_vehicle_repaired(vehicle: Node) -> void:
	if mission_started and not mission_completed and vehicle == current_vehicle and objective_index == 1:
		objective_index = 2
		_emit_update()

func notify_garage_reached(vehicle: Node) -> void:
	if mission_started and not mission_completed and vehicle == current_vehicle and objective_index >= 1:
		mission_completed = true
		_emit_update()
		AudioManager.play_mission_complete()

func get_save_state() -> Dictionary:
	return {"started": mission_started, "completed": mission_completed, "objective_index": objective_index}

func apply_save_state(data: Dictionary) -> void:
	mission_started = bool(data.get("started", true))
	mission_completed = bool(data.get("completed", false))
	objective_index = clampi(int(data.get("objective_index", 0)), 0, 2)
	_emit_update()

func get_objective_text() -> String:
	if mission_completed:
		return "Starter mission complete"
	if objective_index == 0:
		return "Enter the starter vehicle"
	if objective_index == 1:
		return "Drive to Metro Garage"
	return "Vehicle serviced — reach the garage"

func _emit_update() -> void:
	mission_updated.emit("Metro Garage Run", get_objective_text(), mission_completed)
