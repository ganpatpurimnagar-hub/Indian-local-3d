extends Node

const SAVE_PATH := "user://save_data.json"

func save_game() -> bool:
	var main := get_tree().current_scene
	if main == null:
		return false
	var player := main.get_node_or_null("Player") as CharacterBody3D
	var vehicle := main.get_node_or_null("StarterCar")
	if player == null or not is_instance_valid(vehicle) or not vehicle.has_method("get_save_state"):
		return false
	var data := {"version": 1, "player_position": [player.global_position.x, player.global_position.y, player.global_position.z], "vehicle": vehicle.call("get_save_state"), "mission": MissionManager.get_save_state()}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Save unavailable: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("Save could not be opened.")
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or int(parsed.get("version", 0)) != 1:
		push_warning("Save file is missing or invalid; using a fresh session.")
		return false
	var main := get_tree().current_scene
	if main == null:
		return false
	var player := main.get_node_or_null("Player") as CharacterBody3D
	var vehicle := main.get_node_or_null("StarterCar")
	var position_data: Variant = parsed.get("player_position", [])
	if player != null and position_data is Array and position_data.size() == 3:
		player.global_position = Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
	var vehicle_data: Variant = parsed.get("vehicle", {})
	if is_instance_valid(vehicle) and vehicle.has_method("apply_save_state") and vehicle_data is Dictionary:
		vehicle.call("apply_save_state", vehicle_data)
	var mission_data: Variant = parsed.get("mission", {})
	if mission_data is Dictionary:
		MissionManager.apply_save_state(mission_data)
	return true

func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
