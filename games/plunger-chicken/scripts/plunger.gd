class_name Plunger
extends Node2D
## The plunger fired from the chicken's gun. It flies straight, sticks to platforms and
## hook rings, and flies back to the gun when let go.

enum State { FLYING, STUCK, RETRACTING }

const SPEED := 1300.0
const RANGE := 480.0
const RETRACT_SPEED := 2400.0
const HOOK_MASK := 1 | 4  # platforms and hook rings

var chicken: Chicken
var state := State.FLYING
var vel := Vector2.ZERO
var ray_start := Vector2.ZERO


func _ready() -> void:
	add_to_group("plungers")
	rotation = vel.angle()
	z_index = 2


func _physics_process(delta: float) -> void:
	match state:
		State.FLYING:
			_fly(delta)
		State.RETRACTING:
			if not is_instance_valid(chicken):
				queue_free()
				return
			var target := chicken.gun_tip()
			global_position = global_position.move_toward(target, RETRACT_SPEED * delta)
			rotation = (global_position - target).angle()
			if global_position.distance_to(target) < 8.0:
				queue_free()


func _fly(delta: float) -> void:
	var to := global_position + vel * delta
	var query := PhysicsRayQueryParameters2D.create(ray_start, to, HOOK_MASK)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit:
		global_position = hit.position
		rotation = (-hit.normal).angle()  # cup flat against the surface
		state = State.STUCK
		chicken.on_plunger_stuck()
		return
	global_position = to
	ray_start = to
	if global_position.distance_to(chicken.global_position) > RANGE:
		chicken.let_go()  # missed: fly back


func retract() -> void:
	state = State.RETRACTING


func _draw() -> void:
	# Local +x points the way the cup faces.
	draw_rect(Rect2(-20, -1.5, 16, 3), Color("b07a3c"))
	Smooth.polygon(self, Chicken._cup_points(Vector2(2, 0), 8.0), Color("e8423b"))
	draw_line(Vector2(-3, -7), Vector2(-3, 7), Color("a82b26"), 2.0, true)
