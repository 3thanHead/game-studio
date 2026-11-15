extends Node3D
## Bakes the walkable area (ground minus trees, rocks and the pond) when the level loads.

@export var navigation_region: NavigationRegion3D


func _ready() -> void:
	navigation_region.bake_navigation_mesh(true)
