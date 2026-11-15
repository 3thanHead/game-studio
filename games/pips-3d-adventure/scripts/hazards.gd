class_name Spikes
extends Area3D
## One-tile patch of metal spikes. Touching them kills the player. Origin is at the base.


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.85, 0.35, 0.85)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.175
	add_child(col)

	Art.part(self, Art.box(Vector3(1.0, 0.06, 1.0)), Art.mat(Color("6e7781"), 0.6), Vector3(0, 0.03, 0))
	var cone := Art.cyl(0.0, 0.12, 0.4)
	var metal := Art.mat(Color("c9d1d9"), 0.3, 0.6)
	for i in 3:
		for j in 3:
			Art.part(self, cone, metal, Vector3((i - 1) * 0.3, 0.26, (j - 1) * 0.3))
	body_entered.connect(func(body): if body is Player: body.die())
