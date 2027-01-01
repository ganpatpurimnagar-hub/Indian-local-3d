extends Node3D
## Streams lightweight, subtly varied region-surface chunks around the active player.
## The existing mainland ground remains the shared collision floor.

@export var target_path: NodePath = NodePath("../Player")
@export_range(4.0, 64.0, 1.0) var chunk_size: float = 16.0
@export_range(1, 8, 1) var load_radius: int = 2
@export_range(2, 10, 1) var unload_radius: int = 3
@export_range(0.05, 2.0, 0.05) var update_interval: float = 0.25
@export_range(2, 16, 1) var terrain_subdivisions: int = 8
@export_range(0.0, 0.08, 0.005) var terrain_height_variation: float = 0.035
@export var world_width: float = 200.0
@export var world_depth: float = 100.0

var region_configs: Array = []
var _target: Node3D
var _loaded_chunks: Dictionary = {}
var _region_materials: Dictionary = {}
var _fallback_material: StandardMaterial3D
var _terrain_material: StandardMaterial3D
var _terrain_noise: FastNoiseLite
var _update_elapsed: float = 0.0

func _ready() -> void:
	_fallback_material = _make_material(Color(0.18, 0.25, 0.19))
	_terrain_material = StandardMaterial3D.new()
	_terrain_material.vertex_color_use_as_albedo = true
	_terrain_material.roughness = 1.0
	_terrain_noise = FastNoiseLite.new()
	_terrain_noise.seed = 73421
	_terrain_noise.frequency = 0.08
	_terrain_noise.fractal_octaves = 3
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		push_warning("WorldChunkManager: target player was not found at %s." % target_path)
		set_process(false)
		return
	if chunk_size <= 0.0 or world_width <= 0.0 or world_depth <= 0.0:
		push_warning("WorldChunkManager: world dimensions and chunk_size must be greater than zero.")
		set_process(false)
		return
	terrain_subdivisions = maxi(terrain_subdivisions, 2)
	_update_chunks()

func _process(delta: float) -> void:
	_update_elapsed += delta
	if _update_elapsed < maxf(update_interval, 0.05):
		return
	_update_elapsed = 0.0
	_update_chunks()

func _update_chunks() -> void:
	if not is_instance_valid(_target):
		return
	var centre := _world_position_to_chunk(_target.global_position)
	for z in range(centre.y - load_radius, centre.y + load_radius + 1):
		for x in range(centre.x - load_radius, centre.x + load_radius + 1):
			var key := Vector2i(x, z)
			if _is_chunk_in_world(key) and not _loaded_chunks.has(key):
				_create_chunk(key)
	_unload_distant_chunks(centre)

func _world_position_to_chunk(world_position: Vector3) -> Vector2i:
	return Vector2i(floori(world_position.x / chunk_size), floori(world_position.z / chunk_size))

func _is_chunk_in_world(key: Vector2i) -> bool:
	var origin_x := float(key.x) * chunk_size
	var origin_z := float(key.y) * chunk_size
	return origin_x < world_width and origin_z < world_depth and origin_x + chunk_size > 0.0 and origin_z + chunk_size > 0.0

func _create_chunk(key: Vector2i) -> void:
	var origin_x := float(key.x) * chunk_size
	var origin_z := float(key.y) * chunk_size
	var start_x := maxf(origin_x, 0.0)
	var start_z := maxf(origin_z, 0.0)
	var end_x := minf(origin_x + chunk_size, world_width)
	var end_z := minf(origin_z + chunk_size, world_depth)
	var width := end_x - start_x
	var depth := end_z - start_z
	if width <= 0.0 or depth <= 0.0:
		return

	var tile := MeshInstance3D.new()
	tile.name = "WorldChunk_%d_%d" % [key.x, key.y]
	tile.mesh = _build_chunk_mesh(start_x, start_z, width, depth)
	tile.position.y = 0.025
	var chunk_mesh := tile.mesh as ArrayMesh
	if chunk_mesh == null or chunk_mesh.get_surface_count() == 0:
		tile.queue_free()
		push_warning("WorldChunkManager: generated an empty terrain mesh for chunk %s." % key)
		return
	chunk_mesh.surface_set_material(0, _terrain_material)
	add_child(tile)
	_loaded_chunks[key] = tile

func _build_chunk_mesh(start_x: float, start_z: float, width: float, depth: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var divisions := maxi(terrain_subdivisions, 2)
	for z_index in range(divisions + 1):
		var v := float(z_index) / float(divisions)
		for x_index in range(divisions + 1):
			var u := float(x_index) / float(divisions)
			var world_x := start_x + u * width
			var world_z := start_z + v * depth
			var variation := _terrain_noise.get_noise_2d(world_x, world_z)
			var height := variation * terrain_height_variation
			surface.set_uv(Vector2(u, v))
			surface.set_color(_get_terrain_color(world_x, world_z, variation))
			surface.add_vertex(Vector3(u * width, height, v * depth))

	for z_index in range(divisions):
		for x_index in range(divisions):
			var top_left := z_index * (divisions + 1) + x_index
			var top_right := top_left + 1
			var bottom_left := top_left + divisions + 1
			var bottom_right := bottom_left + 1
			surface.add_index(top_left)
			surface.add_index(bottom_left)
			surface.add_index(top_right)
			surface.add_index(top_right)
			surface.add_index(bottom_left)
			surface.add_index(bottom_right)

	surface.generate_normals()
	return surface.commit()

func _get_terrain_color(world_x: float, world_z: float, variation: float) -> Color:
	var base_color := _get_region_color(world_x, world_z)
	var shade := 1.0 + variation * 0.10
	return Color(
		clampf(base_color.r * shade, 0.0, 1.0),
		clampf(base_color.g * shade, 0.0, 1.0),
		clampf(base_color.b * shade, 0.0, 1.0),
		1.0
	)

func _get_region_color(world_x: float, world_z: float) -> Color:
	var selected_region: Resource
	var selected_area := INF
	for region in region_configs:
		if not is_instance_valid(region):
			continue
		var centre: Vector2 = region.get("center")
		var dimensions: Vector2 = region.get("dimensions")
		if dimensions.x <= 0.0 or dimensions.y <= 0.0:
			continue
		var half_size := dimensions * 0.5
		if absf(world_x - centre.x) > half_size.x or absf(world_z - centre.y) > half_size.y:
			continue
		var area := dimensions.x * dimensions.y
		if area < selected_area:
			selected_area = area
			selected_region = region
	if selected_region == null:
		return _fallback_material.albedo_color
	var region_color: Color = selected_region.get("display_color")
	return region_color

func _make_material(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 1.0
	return material

func _exit_tree() -> void:
	# Release generated mesh RIDs while their MeshInstance3D nodes are still valid.
	# This avoids stale renderer references when the streamed world is torn down.
	var chunks_to_release: Array = _loaded_chunks.values()
	_loaded_chunks.clear()
	for chunk_variant in chunks_to_release:
		var chunk := chunk_variant as MeshInstance3D
		if is_instance_valid(chunk):
			chunk.mesh = null

func _unload_distant_chunks(centre: Vector2i) -> void:
	var keys_to_remove: Array[Vector2i] = []
	for key_variant in _loaded_chunks.keys():
		var key: Vector2i = key_variant
		var distance := maxi(absi(key.x - centre.x), absi(key.y - centre.y))
		if distance > unload_radius:
			keys_to_remove.append(key)
	for key in keys_to_remove:
		var chunk: Node = _loaded_chunks[key]
		_loaded_chunks.erase(key)
		if is_instance_valid(chunk):
			chunk.queue_free()

func refresh_now() -> void:
	_update_chunks()

func is_position_loaded(world_position: Vector3) -> bool:
	return _loaded_chunks.has(_world_position_to_chunk(world_position))

func get_loaded_chunk_count() -> int:
	return _loaded_chunks.size()

func get_loaded_chunk_keys() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for key_variant in _loaded_chunks.keys():
		result.append(key_variant as Vector2i)
	return result
