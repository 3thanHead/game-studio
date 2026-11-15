class_name Slime
extends CharacterBody3D
## Patrolling enemy. Walks along `dir`, turns around at walls and ledges.
## Stomp it from above. Origin is at its base.

const RADIUS := 0.4
const HEIGHT := 0.55

@export var speed := 1.8

var dir := Vector3.RIGHT
var kill_y := -20.0
var dead := false

var _t := 0.0
var _turn_cd := 0.0
var _ray: RayCast3D
var _visual: Node3D
var _blob: MeshInstance3D


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS * 0.9
	shape.height = HEIGHT
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = HEIGHT / 2.0
	add_child(col)

	_ray = RayCast3D.new()
	_ray.collision_mask = 1
	_ray.target_position = Vector3(0, -0.8, 0)
	add_child(_ray)

	_visual = Node3D.new()
	add_child(_visual)
	_blob = Art.part(_visual, Art.sphere(0.42, 0.62), Art.mat(Color("8e44d9"), 0.15), Vector3(0, 0.27, 0))
	Art.part(_visual, Art.sphere(0.08), Art.mat(Color("c792ff"), 0.2), Vector3(-0.17, 0.46, 0.22))
	for side in [-1.0, 1.0]:
		Art.part(_visual, Art.sphere(0.08), Art.mat(Color.WHITE, 0.3), Vector3(side * 0.12, 0.35, 0.36))
		Art.part(_visual, Art.sphere(0.04), Art.mat(Color.BLACK, 0.2), Vector3(side * 0.12, 0.35, 0.42))
	_visual.rotation.y = atan2(dir.x, dir.z)
	_t = randf() * TAU


func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	_turn_cd -= delta
	velocity.y = maxf(velocity.y - 40.0 * delta, -25.0)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	move_and_slide()

	_ray.position = dir * (RADIUS + 0.1) + Vector3.UP * 0.3
	_ray.force_raycast_update()
	if _turn_cd <= 0.0 and (is_on_wall() or (is_on_floor() and not _ray.is_colliding())):
		dir = -dir
		_turn_cd = 0.3

	_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-10.0 * delta))
	var w := sin(_t * 10.0) * 0.06
	_blob.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)

	if global_position.y < kill_y:
		queue_free()


func squash() -> void:
	dead = true
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(1.4, 0.2, 1.4), 0.08)
	tw.tween_interval(0.35)
	tw.tween_property(_visual, "scale", Vector3.ZERO, 0.2)
	tw.tween_callback(queue_free)
