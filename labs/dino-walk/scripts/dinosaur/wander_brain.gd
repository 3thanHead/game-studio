class_name WanderBrain
extends Node
## Autopilot: picks random destinations on the navigation mesh and steers a Dinosaur
## along the path. Only steers while enabled, and only once the navigation mesh is baked.

signal destination_chosen(destination: Vector3)

@export var body: Dinosaur
@export var agent: NavigationAgent3D
@export var navigation_region: NavigationRegion3D
## Destinations are picked inside this radius around the world origin.
@export var wander_radius: float = 42.0
## A new destination must be at least this far from where the dinosaur is.
@export var min_trip_length: float = 14.0
@export var enabled: bool = false:
	set = set_enabled

var _navigation_ready: bool = false


func _ready() -> void:
	navigation_region.bake_finished.connect(_on_navigation_baked)
	agent.navigation_finished.connect(_pick_destination)


func set_enabled(value: bool) -> void:
	enabled = value
	if enabled and _navigation_ready:
		_pick_destination()


func _physics_process(_delta: float) -> void:
	if not (enabled and _navigation_ready):
		return
	if agent.is_navigation_finished():
		body.desired_direction = Vector3.ZERO
		return
	body.desired_direction = agent.get_next_path_position() - body.global_position


func _on_navigation_baked() -> void:
	# The new mesh only becomes queryable once the navigation server syncs our map.
	var map := agent.get_navigation_map()
	while (await NavigationServer3D.map_changed) != map:
		pass
	_navigation_ready = true
	if enabled:
		_pick_destination()


func _pick_destination() -> void:
	if not (enabled and _navigation_ready):
		return
	if _try_pick_destination():
		return
	# Nothing usable this time (e.g. the map is still syncing): try again shortly.
	get_tree().create_timer(0.5).timeout.connect(_pick_destination)


func _try_pick_destination() -> bool:
	var map := agent.get_navigation_map()
	for attempt in 30:
		var angle := randf() * TAU
		var radius := sqrt(randf()) * wander_radius
		var candidate := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var point := NavigationServer3D.map_get_closest_point(map, candidate)
		# Skip points on top of obstacles and trips that are too short.
		if absf(point.y) > 0.5:
			continue
		if point.distance_to(body.global_position) < min_trip_length:
			continue
		agent.target_position = point
		destination_chosen.emit(point)
		return true
	return false
