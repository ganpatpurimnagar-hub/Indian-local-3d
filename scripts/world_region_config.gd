extends Resource
class_name WorldRegionConfig

@export var region_id: StringName
@export var region_name: String
@export var center: Vector2
@export var dimensions: Vector2
@export var display_color: Color = Color(0.3, 0.4, 0.3)

func is_valid() -> bool:
	return not region_id.is_empty() and not region_name.strip_edges().is_empty() and dimensions.x > 0.0 and dimensions.y > 0.0
