extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)

func _run() -> void:
	var packed_scene := load("res://scenes/main.tscn") as PackedScene
	_check(packed_scene != null, "Gameplay scene resource loads")
	if packed_scene == null:
		_finish()
		return

	var scene_change_error := change_scene_to_packed(packed_scene)
	_check(scene_change_error == OK, "Gameplay scene can be installed as the current scene")
	if scene_change_error != OK:
		_finish()
		return
	for wait_frame in range(3):
		if current_scene != null:
			break
		await process_frame
	var main := current_scene
	_check(main != null, "Gameplay scene becomes the current scene")
	if main == null:
		_finish()
		return
	await physics_frame
	await physics_frame

	var mesh_nodes := main.find_children("*", "MeshInstance3D", true, false)
	var invalid_mesh_count := 0
	for mesh_node in mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			invalid_mesh_count += 1
			push_error("MeshInstance3D has no Mesh resource: %s" % mesh_instance.get_path())
			continue
		var mesh_resource: Mesh = mesh_instance.mesh
		var mesh_rid := mesh_resource.get_rid()
		if not mesh_rid.is_valid() or mesh_resource.get_surface_count() <= 0:
			invalid_mesh_count += 1
			push_error("MeshInstance3D has an invalid or empty Mesh resource: %s" % mesh_instance.get_path())
	_check(not mesh_nodes.is_empty(), "Gameplay scene creates mesh instances")
	_check(invalid_mesh_count == 0, "All live gameplay MeshInstance3D resources have valid RIDs and surfaces")

	var starter := main.get_node_or_null("StarterCar") as CharacterBody3D
	var garage := main.get_node_or_null("MetroGarage") as Area3D
	_check(starter != null and garage != null, "Starter vehicle and garage exist")
	if starter != null and garage != null:
		_check(not garage.get_overlapping_bodies().has(starter), "Starter vehicle does not overlap the garage trigger at spawn")

	var north_south_traffic := main.get_node_or_null("TrafficCar_04") as CharacterBody3D
	_check(north_south_traffic != null, "North-south traffic route uses a physics body")
	if north_south_traffic != null:
		var traffic_shape := north_south_traffic.get_node_or_null("TrafficBodyCollision") as CollisionShape3D
		_check(traffic_shape != null, "Traffic vehicle has a collision shape")
		_check((north_south_traffic.collision_layer & 1) != 0, "Player collision mask can detect traffic vehicle bodies")
		var extra_checks: Array = north_south_traffic.get("additional_signal_checks")
		_check(extra_checks.size() == 1, "North-south traffic route has a secondary signal check")
		if extra_checks.size() == 1:
			var extra_check: Dictionary = extra_checks[0]
			_check(extra_check.get("controller") == main.get_node_or_null("NorthCorridorTrafficSignal"), "Secondary route signal points to North Corridor controller")

	var metro_signal := main.get_node_or_null("MetroTrafficSignal")
	_check(metro_signal != null, "Metro traffic signal exists")
	if metro_signal != null:
		var lamp_list: Array = metro_signal.get("lamps")
		_check(not lamp_list.is_empty(), "Traffic signal lamps were created")
		if not lamp_list.is_empty():
			var first_lamp_data: Dictionary = lamp_list[0]
			var red_lamp := first_lamp_data.get("red") as MeshInstance3D
			_check(red_lamp != null and red_lamp.material_override is StandardMaterial3D, "Signal lamp material override is available for phase updates")
		metro_signal.set("phase", 2)
		_check(bool(metro_signal.call("is_pedestrian_walk", false)), "Phase 2 enables the north-south crosswalk")
		_check(not bool(metro_signal.call("is_pedestrian_walk", true)), "Phase 2 keeps the east-west crosswalk stopped")
		metro_signal.set("phase", 5)
		_check(bool(metro_signal.call("is_pedestrian_walk", true)), "Phase 5 enables the east-west crosswalk")
		_check(not bool(metro_signal.call("is_pedestrian_walk", false)), "Phase 5 keeps the north-south crosswalk stopped")

	var ui := main.get_node_or_null("GameUI")
	_check(ui != null, "Gameplay UI exists")
	if ui != null:
		var selected_region := str(ui.call("_get_region_name", Vector3(100.0, 0.0, 49.0)))
		_check(selected_region == "Old City", "QA region lookup selects the smallest containing region")
		ui.set("qa_overlay_enabled", true)
		ui.set("vehicle", null)
		ui.call("_process", 0.016)
		var overlay := ui.get("qa_overlay_label") as Label
		_check(overlay != null and overlay.text.contains("QA DEBUG"), "QA overlay continues updating without a vehicle reference")

	_finish()

func _finish() -> void:
	if failures.is_empty():
		print("BUG REGRESSION CHECKS PASSED")
		quit(0)
	else:
		push_error("BUG REGRESSION CHECKS FAILED: %d" % failures.size())
		for failure in failures:
			push_error(" - " + failure)
		quit(1)
