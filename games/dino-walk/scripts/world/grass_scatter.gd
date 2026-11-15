class_name GrassScatter
extends MultiMeshInstance3D
## Fills a disc of flat ground with grass clumps (one MultiMesh, so it draws in a single call).
## Placement is seeded, so the meadow looks the same every run.

@export var clump_count: int = 45000
@export var radius: float = 70.0
@export var blades_per_clump: int = 6
@export var seed_value: int = 1234
## Circles (x, z, radius) where no grass grows, e.g. the pond.
@export var keep_out: Array[Vector3] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _build_clump(rng)
	mm.instance_count = clump_count
	var placed := 0
	while placed < clump_count:
		var angle := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var pos := Vector3(cos(angle) * r, 0.0, sin(angle) * r)
		if _is_kept_out(pos):
			continue
		var clump_basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.4))
		mm.set_instance_transform(placed, Transform3D(clump_basis, pos))
		var tint := rng.randf_range(0.75, 1.15)
		mm.set_instance_color(placed, Color(tint, tint * rng.randf_range(0.95, 1.08), tint * 0.9))
		placed += 1
	multimesh = mm


func _is_kept_out(pos: Vector3) -> bool:
	for zone in keep_out:
		if Vector2(pos.x - zone.x, pos.z - zone.y).length() < zone.z:
			return true
	return false


## One clump: several thin, curved, tapered blades. UV.y runs 0 at the root to 1 at the tip.
func _build_clump(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades_per_clump:
		var yaw := rng.randf() * TAU
		var offset := Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12))
		var height := rng.randf_range(0.35, 0.7)
		var width := rng.randf_range(0.025, 0.045)
		var lean := rng.randf_range(0.05, 0.25)
		var side := Vector3(cos(yaw), 0.0, sin(yaw))
		var out := Vector3(-sin(yaw), 0.0, cos(yaw))
		var segments := 3
		var rows: Array[PackedVector3Array] = []
		for s in segments + 1:
			var t := float(s) / segments
			var center := offset + Vector3.UP * height * t + out * lean * t * t
			var half := width * (1.0 - t)
			rows.append(PackedVector3Array([center - side * half, center + side * half]))
		for s in segments:
			var t0 := float(s) / segments
			var t1 := float(s + 1) / segments
			var a := rows[s][0]
			var b := rows[s][1]
			var c := rows[s + 1][0]
			var d := rows[s + 1][1]
			_vert(st, a, t0); _vert(st, b, t0); _vert(st, c, t1)
			_vert(st, b, t0); _vert(st, d, t1); _vert(st, c, t1)
	return st.commit()


func _vert(st: SurfaceTool, pos: Vector3, height_fraction: float) -> void:
	st.set_color(Color.WHITE)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0.5, height_fraction))
	st.add_vertex(pos)
