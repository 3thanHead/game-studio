class_name Art
## Procedural mesh and material helpers. Like the 2D demo, everything is built from
## code, so there are no asset files to import.

static var _mats := {}
static var _dirt: StandardMaterial3D
static var _brick: StandardMaterial3D


static func mat(color: Color, roughness := 0.8, metallic := 0.0, emission := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [color.to_html(), roughness, metallic, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


## Material for flat, single-triangle meshes that must be visible from both sides.
static func double_sided(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func part(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func sphere(radius: float, height := -1.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0 if height < 0.0 else height
	m.radial_segments = 24
	m.rings = 12
	return m


## Cylinder along Y. A top radius of 0 makes a cone.
static func cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 20
	m.rings = 1
	return m


## Flat five-pointed star in the XY plane, facing +Z.
static func star(outer: float, inner: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var pts: Array[Vector3] = []
	for i in 10:
		var a := PI / 2.0 + PI * i / 5.0
		var r := outer if i % 2 == 0 else inner
		pts.append(Vector3(cos(a) * r, sin(a) * r, 0))
	for i in 10:
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(pts[(i + 1) % 10])
		st.add_vertex(pts[i])
	return st.commit()


static func triangle(a: Vector3, b: Vector3, c: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	return st.commit()


## Speckled dirt, mapped in world space so neighbouring blocks line up.
static func dirt() -> StandardMaterial3D:
	if _dirt:
		return _dirt
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	var grad := Gradient.new()
	grad.set_color(0, Color("7d4527"))
	grad.set_color(1, Color("b0703f"))
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	_dirt = StandardMaterial3D.new()
	_dirt.albedo_texture = tex
	_dirt.uv1_triplanar = true
	_dirt.uv1_world_triplanar = true
	_dirt.uv1_scale = Vector3(0.25, 0.25, 0.25)
	_dirt.roughness = 0.95
	return _dirt


## Brick wall texture drawn into an Image, matching the 2D demo's brick colours.
static func brick() -> StandardMaterial3D:
	if _brick:
		return _brick
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color("5e2b14"))
	var bounds := Rect2i(0, 0, 64, 64)
	for row in 4:
		var y0 := row * 16
		var off := 0 if row % 2 == 0 else 16
		for k in range(-1, 3):
			var x0 := off + k * 32
			img.fill_rect(Rect2i(x0 + 1, y0 + 1, 30, 14).intersection(bounds), Color("c4562a"))
			img.fill_rect(Rect2i(x0 + 2, y0 + 2, 28, 3).intersection(bounds), Color("e07a4a"))
	img.generate_mipmaps()
	_brick = StandardMaterial3D.new()
	_brick.albedo_texture = ImageTexture.create_from_image(img)
	_brick.uv1_triplanar = true
	_brick.uv1_world_triplanar = true
	_brick.uv1_scale = Vector3(0.5, 0.5, 0.5)
	_brick.roughness = 0.85
	return _brick
