class_name Plunger
extends Node3D
## The plunger fired from the chicken's gun. It flies straight, sticks to platforms and
## hook rings, and zooms back to the gun when let go. It also draws its own rope.

enum State { FLYING, STUCK, RETRACTING }

const SPEED := 55.0
const RANGE := 18.0
const RETRACT_SPEED := 70.0
const HOOK_MASK := 1 | 4  # platforms and hook rings

var chicken: Chicken
var state := State.FLYING
var vel := Vector3.ZERO
var _ray_start := Vector3.ZERO
var _rope: Node3D


func _ready() -> void:
	add_to_group("plungers")
	# Plunger: wooden stick behind (+Z), red rubber cup in front (-Z).
	ChickenModel.cylinder(self, Vector3(0, 0, 0.3), 0.035, 0.035, 0.55, Color("b07a3c"), Vector3(PI / 2.0, 0, 0))
	ChickenModel.cylinder(self, Vector3(0, 0, -0.02), 0.22, 0.07, 0.16, Color("e8423b"), Vector3(-PI / 2.0, 0, 0))
	# Rope: a thin cylinder stretched from the gun to the plunger every frame.
	_rope = Node3D.new()
	_rope.top_level = true
	add_child(_rope)
	ChickenModel.cylinder(_rope, Vector3(0, 0, -0.5), 0.03, 0.03, 1.0, Color("c9a36b"), Vector3(PI / 2.0, 0, 0))


func launch(from: Vector3, ray_from: Vector3, dir: Vector3) -> void:
	global_position = from
	_ray_start = ray_from  # start the hit check inside the chicken, so close walls count
	vel = dir * SPEED
	_face(dir)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(chicken):
		queue_free()
		return
	match state:
		State.FLYING:
			_fly(delta)
		State.RETRACTING:
			var target := chicken.gun_tip()
			global_position = global_position.move_toward(target, RETRACT_SPEED * delta)
			_face(global_position - target)
			if global_position.distance_to(target) < 0.3:
				queue_free()
	_update_rope()


func _fly(delta: float) -> void:
	var to := global_position + vel * delta
	var query := PhysicsRayQueryParameters3D.create(_ray_start, to, HOOK_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		global_position = hit.position
		_face(-hit.normal)  # cup flat against the surface
		state = State.STUCK
		chicken.on_plunger_stuck()
		return
	global_position = to
	_ray_start = to
	if global_position.distance_to(chicken.center()) > RANGE:
		chicken.let_go()  # missed: come back


func retract() -> void:
	state = State.RETRACTING


func _face(dir: Vector3) -> void:
	if dir.length() < 0.001:
		return
	var up := Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT
	look_at(global_position + dir, up)


func _update_rope() -> void:
	var a := chicken.gun_tip()
	var b := global_transform * Vector3(0, 0, 0.55)  # end of the stick
	var d := b - a
	var length := d.length()
	_rope.visible = length > 0.05
	if not _rope.visible:
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT
	_rope.global_transform = Transform3D(Basis.looking_at(d, up) * Basis.from_scale(Vector3(1, 1, length)), a)
