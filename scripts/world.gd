extends Node3D

const WORLD_WIDTH := 200.0
const WORLD_DEPTH := 100.0
const WorldRegionConfig = preload("res://scripts/world_region_config.gd")

var region_data: Array[WorldRegionConfig] = []

func _configure_regions() -> void:
	region_data.clear()
	_add_region(&"mountain", "Mountain Region", Vector2(30, 82), Vector2(60, 36), Color(0.30, 0.39, 0.42))
	_add_region(&"village", "Village Region", Vector2(62, 62), Vector2(66, 34), Color(0.35, 0.43, 0.29))
	_add_region(&"desert", "Desert Region", Vector2(160, 76), Vector2(78, 48), Color(0.62, 0.48, 0.29))
	_add_region(&"metro", "Metro City", Vector2(122, 49), Vector2(54, 38), Color(0.29, 0.36, 0.43))
	_add_region(&"old_city", "Old City", Vector2(91, 49), Vector2(30, 25), Color(0.49, 0.38, 0.29))
	_add_region(&"industrial", "Industrial Zone", Vector2(157, 27), Vector2(42, 30), Color(0.39, 0.40, 0.39))
	_add_region(&"coastal", "Coastal Region", Vector2(122, 9), Vector2(70, 18), Color(0.24, 0.43, 0.47))

func _add_region(region_id: StringName, region_name: String, center: Vector2, dimensions: Vector2, tint: Color) -> void:
	var config := WorldRegionConfig.new()
	config.region_id = region_id
	config.region_name = region_name
	config.center = center
	config.dimensions = dimensions
	config.display_color = tint
	if not config.is_valid():
		push_warning("Skipping invalid world region configuration: %s" % region_id)
		return
	for existing in region_data:
		if existing.region_id == region_id:
			push_warning("Skipping duplicate world region ID: %s" % region_id)
			return
	region_data.append(config)

func _ready() -> void:
	_configure_regions()
	_create_ground()
	_create_chunk_manager()
	_create_roads()
	_create_road_markings()
	_create_landmarks()
	_create_metro_blocks()
	_create_traffic_signals()
	_create_pedestrians()
	_create_traffic()
	_create_sun()

func _create_chunk_manager() -> void:
	var chunk_manager := Node3D.new()
	chunk_manager.name = "WorldChunkManager"
	chunk_manager.set_script(load("res://scripts/world_chunk_manager.gd"))
	chunk_manager.set("region_configs", region_data)
	chunk_manager.set("world_width", WORLD_WIDTH)
	chunk_manager.set("world_depth", WORLD_DEPTH)
	add_child(chunk_manager)

func _create_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "MainlandGround"
	add_child(body)
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(WORLD_WIDTH, 0.5, WORLD_DEPTH)
	mesh_instance.mesh = box
	mesh_instance.position = Vector3(WORLD_WIDTH * 0.5, -0.3, WORLD_DEPTH * 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.18, 0.25, 0.19)
	box.material = material
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	collision.shape = shape
	collision.position = mesh_instance.position
	body.add_child(collision)

func _create_regions() -> void:
	for data in region_data:
		var region := MeshInstance3D.new()
		region.name = str(data.region_name).replace(" ", "")
		var mesh := BoxMesh.new()
		mesh.size = Vector3(data.dimensions.x, 0.12, data.dimensions.y)
		region.mesh = mesh
		region.position = Vector3(data.center.x, 0.02, data.center.y)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = data.display_color
		mat.roughness = 1.0
		mesh.material = mat
		add_child(region)

func _create_roads() -> void:
	_add_road(Vector3(5,0.12,50), Vector3(190,0.12,50), 3.0)
	_add_road(Vector3(120,0.13,5), Vector3(120,0.13,95), 2.5)
	_add_road(Vector3(45,0.13,78), Vector3(160,0.13,75), 1.5)
	_add_road(Vector3(55,0.13,25), Vector3(165,0.13,25), 1.5)

func _create_road_markings() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.88, 0.86, 0.72)
	paint.roughness = 1.0
	# Dashed centre lines on the two main Metro corridors.
	for x in range(12, 188, 8):
		# Keep the centre dash clear of the central junction and its crosswalks.
		if x >= 112 and x <= 128:
			continue
		_add_marking(Vector3(float(x), 0.19, 50.0), Vector3(3.2, 0.025, 0.12), paint)
	for z in range(10, 92, 8):
		if z >= 42 and z <= 58:
			continue
		_add_marking(Vector3(120.0, 0.20, float(z)), Vector3(0.12, 0.025, 2.8), paint)
	# Zebra crossings on both sides of the central junction.
	for z in [46.5, 53.5]:
		for x in range(116, 125, 2):
			_add_marking(Vector3(float(x), 0.205, z), Vector3(0.85, 0.025, 0.55), paint)
	for x in [116.5, 123.5]:
		for z in range(46, 55, 2):
			_add_marking(Vector3(x, 0.215, float(z)), Vector3(0.55, 0.025, 0.85), paint)
	# Stop bars sit before each zebra crossing on the four vehicle approaches.
	_add_marking(Vector3(115.7, 0.22, 49.1), Vector3(0.14, 0.03, 2.35), paint)
	_add_marking(Vector3(124.3, 0.22, 50.9), Vector3(0.14, 0.03, 2.35), paint)
	_add_marking(Vector3(119.1, 0.22, 45.7), Vector3(2.1, 0.03, 0.14), paint)
	_add_marking(Vector3(120.9, 0.22, 54.3), Vector3(2.1, 0.03, 0.14), paint)

func _add_marking(location: Vector3, dimensions: Vector3, material: Material) -> void:
	var marking := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	marking.mesh = mesh
	marking.position = location
	mesh.material = material
	add_child(marking)


func _add_road(a: Vector3, b: Vector3, width: float) -> void:
	var road := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var distance := Vector2(b.x - a.x, b.z - a.z).length()
	mesh.size = Vector3(width, 0.08, distance if absf(b.z-a.z) > absf(b.x-a.x) else width)
	if absf(b.x-a.x) > absf(b.z-a.z):
		mesh.size = Vector3(distance, 0.08, width)
	road.mesh = mesh
	road.position = (a+b)*0.5
	road.rotation.y = -atan2(b.z-a.z, b.x-a.x) + PI*0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.10,0.11,0.12)
	mesh.material = mat
	add_child(road)

func _create_landmarks() -> void:
	_add_landmark("Metro Tower", Vector3(122, 2, 52), Vector3(4, 4, 4), Color(0.55,0.67,0.74))
	_add_landmark("Railway Station", Vector3(108, 1, 45), Vector3(7, 2, 4), Color(0.72,0.65,0.43))
	_add_landmark("Historic Fort", Vector3(91, 1.5, 52), Vector3(5, 3, 5), Color(0.68,0.48,0.30))
	_add_landmark("Village Square", Vector3(62, 1, 64), Vector3(4, 2, 4), Color(0.56,0.64,0.40))
	_add_landmark("Desert Fort", Vector3(171, 1.5, 82), Vector3(6, 3, 5), Color(0.77,0.59,0.36))
	_add_landmark("Freight Depot", Vector3(158, 1, 26), Vector3(7, 2, 5), Color(0.48,0.50,0.50))
	_add_landmark("Mountain Viewpoint", Vector3(30, 2, 87), Vector3(4, 4, 4), Color(0.58,0.61,0.64))
	_add_landmark("Harbour", Vector3(143, 1, 8), Vector3(7, 2, 4), Color(0.35,0.54,0.62))

func _add_landmark(label: String, location: Vector3, dimensions: Vector3, tint: Color) -> void:
	var marker := MeshInstance3D.new()
	marker.name = label.replace(" ", "")
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	marker.mesh = mesh
	marker.position = location
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	mesh.material = material
	add_child(marker)

func _create_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.1
	add_child(sun)


func _create_metro_blocks() -> void:
	var building_colors := [
		Color(0.42, 0.48, 0.53),
		Color(0.55, 0.52, 0.46),
		Color(0.35, 0.42, 0.48),
		Color(0.62, 0.59, 0.52)
	]
	var block_positions := [
		Vector2(108, 39), Vector2(114, 39), Vector2(127, 39), Vector2(134, 39),
		Vector2(108, 44), Vector2(114, 44), Vector2(127, 44), Vector2(134, 44),
		Vector2(108, 56), Vector2(114, 56), Vector2(127, 56), Vector2(134, 56),
		Vector2(108, 62), Vector2(114, 62), Vector2(127, 62), Vector2(134, 62)
	]
	for i in range(block_positions.size()):
		var footprint := Vector2(3.8, 3.6)
		var height := 3.5 + float((i * 7) % 5) * 1.15
		var building_body := StaticBody3D.new()
		building_body.name = "MetroBuilding_%02d" % i
		var mesh := BoxMesh.new()
		mesh.size = Vector3(footprint.x, height, footprint.y)
		var building := MeshInstance3D.new()
		building.mesh = mesh
		building.position.y = height * 0.5
		var material := StandardMaterial3D.new()
		material.albedo_color = building_colors[i % building_colors.size()]
		material.roughness = 0.82
		mesh.material = material
		building_body.add_child(building)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = mesh.size
		collision.shape = shape
		collision.position.y = height * 0.5
		building_body.add_child(collision)
		building_body.position = Vector3(block_positions[i].x, 0.0, block_positions[i].y)
		add_child(building_body)

func _create_pedestrians() -> void:
	var routes := [
		[Vector3(111, 0, 47), Vector3(116, 0, 47), Vector3(116, 0, 53), Vector3(111, 0, 53)],
		[Vector3(126, 0, 46), Vector3(132, 0, 46), Vector3(132, 0, 54), Vector3(126, 0, 54)],
		[Vector3(104, 0, 57), Vector3(110, 0, 57), Vector3(110, 0, 61), Vector3(104, 0, 61)],
		[Vector3(136, 0, 55), Vector3(140, 0, 55), Vector3(140, 0, 60), Vector3(136, 0, 60)]
	]
	for i in range(routes.size()):
		var pedestrian := CharacterBody3D.new()
		pedestrian.name = "Pedestrian_%02d" % i
		pedestrian.set_script(load("res://scripts/pedestrian.gd"))
		pedestrian.set("patrol_points", PackedVector3Array(routes[i]))
		pedestrian.set("walk_speed", 1.4 + float(i % 2) * 0.25)
		var collision := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.28
		capsule.height = 1.5
		collision.shape = capsule
		collision.position.y = 0.75
		pedestrian.add_child(collision)
		var body_mesh := MeshInstance3D.new()
		var capsule_mesh := CapsuleMesh.new()
		capsule_mesh.radius = 0.28
		capsule_mesh.height = 1.5
		body_mesh.mesh = capsule_mesh
		body_mesh.position.y = 0.75
		var body_material := StandardMaterial3D.new()
		body_material.albedo_color = Color(0.72, 0.48 + float(i) * 0.06, 0.30)
		capsule_mesh.material = body_material
		pedestrian.add_child(body_mesh)
		pedestrian.position = routes[i][0]
		add_child(pedestrian)

	# Two signal-controlled pedestrians crossing the Metro junction.
	var crossing_routes := [
		PackedVector3Array([Vector3(120.0, 0.0, 45.4), Vector3(120.0, 0.0, 54.6)]),
		PackedVector3Array([Vector3(115.4, 0.0, 50.0), Vector3(124.6, 0.0, 50.0)])
	]
	for i in range(crossing_routes.size()):
		var crosser := CharacterBody3D.new()
		crosser.name = "CrossingPedestrian_%02d" % i
		crosser.set_script(load("res://scripts/pedestrian.gd"))
		crosser.set("patrol_points", crossing_routes[i])
		crosser.set("walk_speed", 1.25)
		crosser.set("wait_for_crossing_signal", true)
		crosser.set("crossing_controller", get_node("MetroTrafficSignal"))
		var collision := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.28
		capsule.height = 1.5
		collision.shape = capsule
		collision.position.y = 0.75
		crosser.add_child(collision)
		var visual := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.28
		mesh.height = 1.5
		visual.mesh = mesh
		visual.position.y = 0.75
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.22, 0.48, 0.72) if i == 0 else Color(0.72, 0.42, 0.18)
		mesh.material = material
		crosser.add_child(visual)
		crosser.position = crossing_routes[i][0]
		add_child(crosser)


func _create_traffic_signals() -> void:
	var metro_signal := Node3D.new()
	metro_signal.name = "MetroTrafficSignal"
	metro_signal.set_script(load("res://scripts/traffic_signal.gd"))
	metro_signal.set("intersection_center", Vector3(120.0, 0.0, 50.0))
	add_child(metro_signal)

	var north_corridor_signal := Node3D.new()
	north_corridor_signal.name = "NorthCorridorTrafficSignal"
	north_corridor_signal.set_script(load("res://scripts/traffic_signal.gd"))
	north_corridor_signal.set("intersection_center", Vector3(120.0, 0.0, 75.0))
	add_child(north_corridor_signal)


func _create_traffic() -> void:
	# Closed waypoint loops prevent cars from reversing along the same lane.
	# Route 0 uses extra control points to form a gradual Metro junction turn.
	var routes := [
		[Vector3(10, 0.55, 49.1), Vector3(115.5, 0.55, 49.1), Vector3(117.2, 0.55, 49.25), Vector3(118.7, 0.55, 49.9), Vector3(119.7, 0.55, 51.0), Vector3(120.45, 0.55, 52.4), Vector3(120.9, 0.55, 54.0), Vector3(120.9, 0.55, 72.0), Vector3(10, 0.55, 72.0), Vector3(8.0, 0.55, 70.0), Vector3(8.0, 0.55, 51.1)],
		[Vector3(185, 0.55, 50.9), Vector3(14.5, 0.55, 50.9), Vector3(12.0, 0.55, 50.3), Vector3(10.0, 0.55, 48.5), Vector3(9.1, 0.55, 46.0), Vector3(9.1, 0.55, 28.0), Vector3(185, 0.55, 28.0), Vector3(187.0, 0.55, 30.0), Vector3(187.0, 0.55, 48.9)],
		[Vector3(48, 0.55, 74.1), Vector3(156, 0.55, 74.1), Vector3(158, 0.55, 76.1), Vector3(158, 0.55, 80.0), Vector3(46, 0.55, 80.0), Vector3(46, 0.55, 76.1)],
		[Vector3(156, 0.55, 75.9), Vector3(48, 0.55, 75.9), Vector3(46, 0.55, 73.9), Vector3(46, 0.55, 70.0), Vector3(158, 0.55, 70.0), Vector3(158, 0.55, 73.9)],
		[Vector3(119.1, 0.55, 8), Vector3(119.1, 0.55, 92), Vector3(117.1, 0.55, 94), Vector3(112.0, 0.55, 94), Vector3(112.0, 0.55, 6), Vector3(117.1, 0.55, 6)],
		[Vector3(120.9, 0.55, 92), Vector3(120.9, 0.55, 8), Vector3(122.9, 0.55, 6), Vector3(128.0, 0.55, 6), Vector3(128.0, 0.55, 94), Vector3(122.9, 0.55, 94)]
	]
	var paint_colors := [
		Color(0.72, 0.16, 0.12), Color(0.12, 0.28, 0.68),
		Color(0.76, 0.72, 0.60), Color(0.14, 0.16, 0.18),
		Color(0.18, 0.48, 0.28), Color(0.68, 0.62, 0.18)
	]
	for i in range(routes.size()):
		var traffic_car := CharacterBody3D.new()
		traffic_car.name = "TrafficCar_%02d" % i
		traffic_car.collision_layer = 1
		traffic_car.collision_mask = 0
		traffic_car.set_script(load("res://scripts/traffic_car.gd"))
		traffic_car.set("route_points", PackedVector3Array(routes[i]))
		traffic_car.set("cruise_speed", 5.0 + float(i % 3) * 0.8)
		traffic_car.set("start_offset", float(i) / float(routes.size()))
		var uses_north_signal := i == 2 or i == 3
		traffic_car.set("intersection_position", Vector3(120, 0.55, 75) if uses_north_signal else Vector3(120, 0.55, 50))
		traffic_car.set("signal_controller", get_node("NorthCorridorTrafficSignal") if uses_north_signal else get_node("MetroTrafficSignal"))
		if i == 4 or i == 5:
			var extra_signal_checks: Array[Dictionary] = [
				{"position": Vector3(120.0, 0.55, 75.0), "controller": get_node("NorthCorridorTrafficSignal")}
			]
			traffic_car.set("additional_signal_checks", extra_signal_checks)
		var body_collision := CollisionShape3D.new()
		body_collision.name = "TrafficBodyCollision"
		var body_collision_shape := BoxShape3D.new()
		body_collision_shape.size = Vector3(1.55, 0.85, 2.95)
		body_collision.shape = body_collision_shape
		traffic_car.add_child(body_collision)
		var body_mesh := BoxMesh.new()
		body_mesh.size = Vector3(1.45, 0.65, 2.8)
		var body := MeshInstance3D.new()
		body.name = "Body"
		body.mesh = body_mesh
		var body_material := StandardMaterial3D.new()
		body_material.albedo_color = paint_colors[i]
		body_material.metallic = 0.25
		body_material.roughness = 0.48
		body_mesh.material = body_material
		traffic_car.add_child(body)
		var cabin_mesh := BoxMesh.new()
		cabin_mesh.size = Vector3(1.15, 0.48, 1.35)
		var cabin := MeshInstance3D.new()
		cabin.mesh = cabin_mesh
		cabin.position = Vector3(0, 0.53, -0.12)
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.12, 0.20, 0.25)
		glass.metallic = 0.35
		cabin_mesh.material = glass
		traffic_car.add_child(cabin)
		add_child(traffic_car)
