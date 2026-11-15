class_name Puff
## One-shot bursts of floating feathers (or confetti, if given colors).


static func burst(parent: Node, at: Vector3, count := 8, speed := 3.0, colors: Array = []) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = count
	p.lifetime = 1.3
	p.explosiveness = 1.0
	var piece := BoxMesh.new()
	piece.size = Vector3(0.16, 0.03, 0.08)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	piece.material = m
	p.mesh = piece
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -3.0, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.particle_flag_rotate_y = true
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.7, 1))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	if colors.is_empty():
		p.color = Color("fffaf0")
	else:
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		g.offsets = PackedFloat32Array()
		g.colors = PackedColorArray()
		for i in colors.size():
			g.add_point(float(i) / colors.size(), colors[i])
		p.color_initial_ramp = g
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
