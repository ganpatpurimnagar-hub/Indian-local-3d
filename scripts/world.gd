extends Node3D

const WORLD_WIDTH := 200.0
const WORLD_DEPTH := 100.0

var region_data := [
	{"name":"Mountain Region","center":Vector2(30, 82),"size":Vector2(60, 36),"color":Color(0.30,0.39,0.42)},
	{"name":"Village Region","center":Vector2(62, 62),"size":Vector2(66, 34),"color":Color(0.35,0.43,0.29)},
	{"name":"Desert Region","center":Vector2(160, 76),"size":Vector2(78, 48),"color":Color(0.62,0.48,0.29)},
	{"name":"Metro City","center":Vector2(122, 49),"size":Vector2(54, 38),"color":Color(0.29,0.36,0.43)},
	{"name":"Old City","center":Vector2(91, 49),"size":Vector2(30, 25),"color":Color(0.49,0.38,0.29)},
	{"name":"Industrial Zone","center":Vector2(157, 27),"size":Vector2(42, 30),"color":Color(0.39,0.40,0.39)},
	{"name":"Coastal Region","center":Vector2(122, 9),"size":Vector2(70, 18),"color":Color(0.24,0.43,0.47)}
]

func _ready() -> void:
	_create_ground()
	_create_regions()
	_create_roads()
	_create_landmarks()
	_create_metro_blocks()
	_create_pedestrians()
	_create_traffic_signals()
	_create_traffic()
	_create_sun()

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
	mesh_instance.material_override = material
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
		region.name = str(data.name).replace(" ", "")
		var mesh := BoxMesh.new()
		mesh.size = Vector3(data.size.x, 0.12, data.size.y)
		region.mesh = mesh
		region.position = Vector3(data.center.x, 0.02, data.center.y)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = data.color
		mat.roughness = 1.0
		region.material_override = mat
		add_child(region)

func _create_roads() -> void:
	_add_road(Vector3(5,0.12,50), Vector3(190,0.12,50), 3.0)
	_add_road(Vector3(120,0.13,5), Vector3(120,0.13,95), 2.5)
	_add_road(Vector3(45,0.13,78), Vector3(160,0.13,75), 1.5)
	_add_road(Vector3(55,0.13,25), Vector3(165,0.13,25), 1.5)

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
	road.material_override = mat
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
	marker.material_override = material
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
		building.material_override = material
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
		body_mesh.material_override = body_material
		pedestrian.add_child(body_mesh)
		pedestrian.position = routes[i][0]
		add_child(pedestrian)


func _create_traffic_signals() -> void:
	var signal_controller := Node3D.new()
	signal_controller.name = "MetroTrafficSignal"
	signal_controller.set_script(load("res://scripts/traffic_signal.gd"))
	add_child(signal_controller)
	var pole_material := StandardMaterial3D.new()
	pole_material.albedo_color = Color(0.12, 0.13, 0.14)
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.08
	pole_mesh.bottom_radius = 0.10
	pole_mesh.height = 3.0
	for location in [Vector3(117.0, 1.5, 47.0), Vector3(123.0, 1.5, 53.0)]:
		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = pole_material
		pole.position = location
		signal_controller.add_child(pole)
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.35, 0.85, 0.28)
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.09
	lamp_mesh.height = 0.18
	for index in range(2):
		var pole := signal_controller.get_child(index) as MeshInstance3D
		var head := MeshInstance3D.new()
		head.mesh = head_mesh
		head.position = pole.position + Vector3(0.0, 1.15, 0.0)
		signal_controller.add_child(head)
		var lamp := MeshInstance3D.new()
		lamp.mesh = lamp_mesh
		lamp.name = "HorizontalLamp_%d" % index if index == 0 else "VerticalLamp_%d" % index
		lamp.position = pole.position + Vector3(0.0, 1.38, 0.16)
		signal_controller.add_child(lamp)
	_create_crosswalk_markings()


func _create_crosswalk_markings() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.88, 0.89, 0.84)
	paint.roughness = 1.0
	for i in range(7):
		var stripe := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.28, 0.025, 3.0)
		stripe.mesh = mesh
		stripe.position = Vector3(116.0 + float(i) * 0.48, 0.19, 50.0)
		stripe.material_override = paint
		add_child(stripe)
	for i in range(7):
		var stripe := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(2.5, 0.025, 0.28)
		stripe.mesh = mesh
		stripe.position = Vector3(120.0, 0.20, 46.0 + float(i) * 0.48)
		stripe.material_override = paint
		add_child(stripe)

func _create_traffic() -> void:
	var routes := [
		[Vector3(10, 0.55, 49.1), Vector3(185, 0.55, 49.1)],
		[Vector3(185, 0.55, 50.9), Vector3(10, 0.55, 50.9)],
		[Vector3(48, 0.55, 74.1), Vector3(156, 0.55, 74.1)],
		[Vector3(156, 0.55, 75.9), Vector3(48, 0.55, 75.9)],
		[Vector3(119.1, 0.55, 8), Vector3(119.1, 0.55, 92)],
		[Vector3(120.9, 0.55, 92), Vector3(120.9, 0.55, 8)]
	]
	var paint_colors := [
		Color(0.72, 0.16, 0.12), Color(0.12, 0.28, 0.68),
		Color(0.76, 0.72, 0.60), Color(0.14, 0.16, 0.18),
		Color(0.18, 0.48, 0.28), Color(0.68, 0.62, 0.18)
	]
	for i in range(routes.size()):
		var traffic_car := Node3D.new()
		traffic_car.name = "TrafficCar_%02d" % i
		traffic_car.set_script(load("res://scripts/traffic_car.gd"))
		traffic_car.set("route_points", PackedVector3Array(routes[i]))
		traffic_car.set("cruise_speed", 5.0 + float(i % 3) * 0.8)
		traffic_car.set("start_offset", float(i) / float(routes.size()))
		traffic_car.set("intersection_position", Vector3(120, 0.55, 75) if i == 2 or i == 3 else Vector3(120, 0.55, 50))
		traffic_car.set("signal_controller", get_node("MetroTrafficSignal"))
		var body_mesh := BoxMesh.new()
		body_mesh.size = Vector3(1.45, 0.65, 2.8)
		var body := MeshInstance3D.new()
		body.name = "Body"
		body.mesh = body_mesh
		var body_material := StandardMaterial3D.new()
		body_material.albedo_color = paint_colors[i]
		body_material.metallic = 0.25
		body_material.roughness = 0.48
		body.material_override = body_material
		traffic_car.add_child(body)
		var cabin_mesh := BoxMesh.new()
		cabin_mesh.size = Vector3(1.15, 0.48, 1.35)
		var cabin := MeshInstance3D.new()
		cabin.mesh = cabin_mesh
		cabin.position = Vector3(0, 0.53, -0.12)
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.12, 0.20, 0.25)
		glass.metallic = 0.35
		cabin.material_override = glass
		traffic_car.add_child(cabin)
		add_child(traffic_car)
