extends Node

const SAVE_PATH := "user://save_data.json"
const SAVE_VERSION := 1

func save_game() -> bool:
	var main := get_tree().current_scene
	if main == null:
		push_warning("SaveManager: no current scene; save aborted.")
		return false

	var player := main.get_node_or_null("Player") as CharacterBody3D
	var vehicle := main.get_node_or_null("StarterCar")
	if player == null:
		push_warning("SaveManager: Player node missing; save aborted.")
		return false
	if not is_instance_valid(vehicle) or not vehicle.has_method("get_save_state"):
		push_warning("SaveManager: StarterCar missing or incompatible; save aborted.")
		return false

	var player_pos := player.global_position
	if not _is_finite_vector3(player_pos):
		push_warning("SaveManager: player position is not finite; save aborted.")
		return false

	var vehicle_state: Variant = vehicle.call("get_save_state")
	if not vehicle_state is Dictionary:
		push_warning("SaveManager: vehicle get_save_state returned invalid data; save aborted.")
		return false

	var mission_state: Dictionary = {}
	if is_instance_valid(MissionManager) and MissionManager.has_method("get_save_state"):
		var mission_raw: Variant = MissionManager.get_save_state()
		if mission_raw is Dictionary:
			mission_state = mission_raw

	var data := {
		"version": SAVE_VERSION,
		"player_position": [player_pos.x, player_pos.y, player_pos.z],
		"vehicle": vehicle_state,
		"mission": mission_state
	}

	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: could not open save file for write: %s" % FileAccess.get_open_error())
		return false

	file.store_string(JSON.stringify(data))
	file.close()
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("SaveManager: save file could not be opened for read.")
		return false

	var raw_text := file.get_as_text()
	file.close()
	if raw_text.strip_edges().is_empty():
		push_warning("SaveManager: save file is empty; using a fresh session.")
		return false

	var parsed: Variant = JSON.parse_string(raw_text)
	if not parsed is Dictionary:
		push_warning("SaveManager: save file is not a valid JSON object; using a fresh session.")
		return false

	var data: Dictionary = parsed
	if int(data.get("version", 0)) != SAVE_VERSION:
		push_warning("SaveManager: unsupported save version; using a fresh session.")
		return false

	# Validate the entire payload before mutating any live game state.
	var validated := _validate_save_payload(data)
	if not validated.get("ok", false):
		push_warning("SaveManager: save payload failed validation (%s); using a fresh session." % str(validated.get("reason", "unknown")))
		return false

	var main := get_tree().current_scene
	if main == null:
		push_warning("SaveManager: no current scene during load; aborted.")
		return false

	var player := main.get_node_or_null("Player") as CharacterBody3D
	var vehicle := main.get_node_or_null("StarterCar")

	# Apply only after full validation so a corrupt section cannot partially mutate state.
	if player != null and validated.has("player_position"):
		var pos: Vector3 = validated["player_position"]
		player.global_position = pos
		if player is CharacterBody3D:
			player.velocity = Vector3.ZERO

	if is_instance_valid(vehicle) and vehicle.has_method("apply_save_state") and validated.has("vehicle"):
		vehicle.call("apply_save_state", validated["vehicle"])

	if is_instance_valid(MissionManager) and MissionManager.has_method("apply_save_state") and validated.has("mission"):
		MissionManager.apply_save_state(validated["mission"])

	return true

func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var absolute_path := ProjectSettings.globalize_path(SAVE_PATH)
		var err := DirAccess.remove_absolute(absolute_path)
		if err != OK:
			push_warning("SaveManager: failed to remove save file (error %s)." % err)

func _validate_save_payload(data: Dictionary) -> Dictionary:
	var result := {"ok": false, "reason": ""}

	var position_data: Variant = data.get("player_position", null)
	if not position_data is Array or position_data.size() != 3:
		result["reason"] = "player_position must be a 3-element array"
		return result
	var px := float(position_data[0])
	var py := float(position_data[1])
	var pz := float(position_data[2])
	if not (is_finite(px) and is_finite(py) and is_finite(pz)):
		result["reason"] = "player_position contains non-finite values"
		return result
	# Soft bounds to reject clearly corrupted coordinates while remaining compatible.
	if absf(px) > 5000.0 or absf(py) > 500.0 or absf(pz) > 5000.0:
		result["reason"] = "player_position out of reasonable world bounds"
		return result

	var vehicle_data: Variant = data.get("vehicle", {})
	if not vehicle_data is Dictionary:
		result["reason"] = "vehicle state is not a dictionary"
		return result
	var vehicle_dict: Dictionary = vehicle_data
	var vehicle_pos: Variant = vehicle_dict.get("position", null)
	if vehicle_pos != null:
		if not vehicle_pos is Array or vehicle_pos.size() != 3:
			result["reason"] = "vehicle.position must be a 3-element array"
			return result
		var vx := float(vehicle_pos[0])
		var vy := float(vehicle_pos[1])
		var vz := float(vehicle_pos[2])
		if not (is_finite(vx) and is_finite(vy) and is_finite(vz)):
			result["reason"] = "vehicle.position contains non-finite values"
			return result
		if absf(vx) > 5000.0 or absf(vy) > 500.0 or absf(vz) > 5000.0:
			result["reason"] = "vehicle.position out of reasonable world bounds"
			return result

	var mission_data: Variant = data.get("mission", {})
	if not mission_data is Dictionary:
		result["reason"] = "mission state is not a dictionary"
		return result

	result["ok"] = true
	result["player_position"] = Vector3(px, py, pz)
	result["vehicle"] = vehicle_dict
	result["mission"] = mission_data
	return result

func _is_finite_vector3(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)
