class_name Sparkle
extends Node3D
## Short-lived particle burst; optionally shows a coin popping upward.


static func spawn(parent: Node, at: Vector3, with_coin := false) -> void:
	var s := Sparkle.new()
	parent.add_child(s)
	s.global_position = at
	s._start(with_coin)


func _start(with_coin: bool) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 16
	p.explosiveness = 1.0
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3.ZERO
	p.damping_min = 4.0
	p.damping_max = 6.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var dot := Art.sphere(0.06)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1, 0.95, 0.6)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot.material = glow
	p.mesh = dot
	add_child(p)
	p.emitting = true

	if with_coin:
		var coin := Art.part(self, Art.cyl(0.3, 0.3, 0.08), Art.mat(Color("ffd23f"), 0.25, 0.7, 0.25), Vector3.ZERO, Vector3(PI / 2.0, 0, 0))
		var tw := create_tween().set_parallel()
		tw.tween_property(coin, "position:y", 1.4, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(coin, "rotation:y", TAU * 2.0, 0.5)
		tw.tween_property(coin, "scale", Vector3.ZERO, 0.15).set_delay(0.35)

	get_tree().create_timer(1.0).timeout.connect(queue_free)
