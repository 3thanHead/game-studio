class_name Goal
extends Area3D
## End-of-level flag. Origin is at the base of the pole. The pennant extends along
## local +X, so rotate the node to face the camera's approach.

const POLE_H := 4.0

var _t := 0.0
var _raised := 0.0
var _reached := false
var _flag: Node3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.4, POLE_H, 1.4)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = POLE_H / 2.0
	add_child(col)
	body_entered.connect(_on_body_entered)

	Art.part(self, Art.box(Vector3(0.6, 0.25, 0.6)), Art.mat(Color("5b6770"), 0.6), Vector3(0, 0.125, 0))
	Art.part(self, Art.cyl(0.06, 0.06, POLE_H), Art.mat(Color("e8eef2"), 0.4, 0.3), Vector3(0, POLE_H / 2.0, 0))
	Art.part(self, Art.sphere(0.15), Art.mat(Color("ffd23f"), 0.25, 0.7, 0.4), Vector3(0, POLE_H, 0))

	# Pennant: starts low on the pole, rises to the top when reached.
	_flag = Node3D.new()
	add_child(_flag)
	var tri := Art.triangle(Vector3(0, 0, 0), Vector3(1.0, -0.35, 0), Vector3(0, -0.7, 0))
	Art.part(_flag, tri, Art.double_sided(Color("2bb3a3")), Vector3(0.05, 0, 0))
	Art.part(_flag, Art.sphere(0.1), Art.mat(Color("fff6d5"), 0.5), Vector3(0.33, -0.33, 0), Vector3.ZERO, Vector3(1, 1, 0.3))


func _process(delta: float) -> void:
	_t += delta
	_flag.position.y = lerpf(1.5, POLE_H - 0.15, _raised)
	_flag.rotation.y = sin(_t * 4.0) * 0.3


func _on_body_entered(body: Node) -> void:
	if _reached or not (body is Player) or body.dead:
		return
	_reached = true
	Sparkle.spawn(get_parent(), global_position + Vector3.UP * POLE_H)
	create_tween().tween_property(self, "_raised", 1.0, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().call_group("game", "level_complete")
