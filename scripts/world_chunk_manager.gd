extends Node3D
## Streams lightweight region-surface chunks around the active player.
## The existing mainland ground remains the shared collision floor.

@export var target_path: NodePath = NodePath("../Player")
@export_range(4.0, 64.0, 1.0) var chunk_size: float = 16.0
@export_range(1, 8, 1) var load_radius: int = 2
@export_range(2, 10, 1) var unload_radius: int = 3
@export_range(0.05, 2.0, 0.05) var update_interval: float = 0.25
@export var world_width: float = 200.0
@export var world_depth: float = 100.0

var region_configs: Array = []
var _target: Node3D
var _loaded_chunks: Dictionary = {}
var _update_elapsed: float = 0.0

func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		push_warning("WorldChunkManager: target player was not found at %s." % target_path)
		set_process(false)
		return
	if chunk_size <= 0.0:
		push_warning("WorldChunkManager: chunk_size must be greater than zero.")
		set_process(false)
		return
	_update_chunks()

func _process(delta: float) -> void:
	_update_elapsed += delta
	if _update_elapsed < update_interval:
		return
	_update_elapsed = 0.0
	_update_chunks()

func _update_chunks() -> void:
	if not is_instance_valid(_target):
		return
	var player_position := _target.global_position
	var centre := Vector2i(
		floori(player_position.x / chunk_size),
		floori(player_position.z / chunk_size)
	)
	for z in range(centre.y - load_radius, centre.y + load_radius + 1):
		for x in range(centre.x - load_radius, centre.x + load_radius + 1):
			var key := Vector2i(x, z)
			if _is_chunk_in_world(key) and not _loaded_chunks.has(key):
				_create_chunk(key)
	_unload_distant_chunks(centre)

func _is_chunk_in_world(key: Vector2i) -> bool:
	var origin_x := float(key.x) * chunk_size
	var origin_z := float(key.y) * chunk_size
	return origin_x < world_width and origin_z < world_depth and origin_x + chunk_size > 0.0 and origin_z + chunk_size > 0.0

func _create_chunk(key: Vector2i) -> void:
	var origin_x := float(key.x) * chunk_size
	var origin_z := float(key.y) * chunk_size
	var width := minf(chunk_size, world_width - origin_x)
	var depth := minf(chunk_size, world_depth - origin_z)
	if width <= 0.0 or depth <= 0.0:
		return

	var tile := MeshInstance3D.new()
	tile.name = "WorldChunk_%d_%d" % [key.x, key.y]
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, 0.08, depth)
	tile.mesh = mesh
	tile.position = Vector3(origin_x + width * 0.5, 0.025, origin_z + depth * 0.5)

	var material := StandardMaterial3D.new()
	material.albedo_color = _get_region_color(tile.position.x, tile.position.z)
	material.roughness = 1.0
	tile.material_override = material
	add_child(tile)
	_loaded_chunks[key] = tile

func _get_region_color(world_x: float, world_z: float) -> Color:
	for region in region_configs:
		if region == null:
			continue
		var centre: Vector2 = region.get("center")
		var dimensions: Vector2 = region.get("dimensions")
		var half_size := dimensions * 0.5
		if absf(world_x - centre.x) <= half_size.x and absf(world_z - centre.y) <= half_size.y:
			return region.get("display_color")
	return Color(0.18, 0.25, 0.19)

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

func get_loaded_chunk_count() -> int:
	return _loaded_chunks.size()
