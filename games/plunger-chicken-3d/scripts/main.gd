extends Node3D
## Plunger Chicken 3D: builds the level from the lists below and runs the game.
##
## You can change the level! Positions are Vector3(x, y, z):
##   x = left/right, y = up/down, z = forward/back (the level goes toward NEGATIVE z).
## Falling into the clouds sends you back to the last checkpoint.

const START := Vector3(0, 0.6, 3)

## [center, size] of each floating island.
const ISLANDS := [
	[Vector3(0, 0, 0), Vector3(10, 1, 10)],         # start
	[Vector3(0, 0.5, -9), Vector3(4, 1, 4)],        # stepping stones
	[Vector3(3, 1.2, -15), Vector3(4, 1, 4)],
	[Vector3(0, 0.5, -21), Vector3(5, 1, 5)],
	[Vector3(0, -2.0, -40), Vector3(10, 1, 10)],     # after the first swing
	[Vector3(0, -0.5, -48), Vector3(3, 1, 3)],      # climb
	[Vector3(3, 1.0, -52), Vector3(3, 1, 3)],
	[Vector3(0, 2.5, -56), Vector3(3, 1, 3)],
	[Vector3(12, 1.0, -63.5), Vector3(8, 1, 8)],    # after the second swing
	[Vector3(12, -0.5, -81), Vector3(7, 1, 10)],    # rest island between two rings
	[Vector3(12, -1.5, -96), Vector3(10, 1, 10)],
	[Vector3(12, 10.0, -111), Vector3(6, 1, 18)],   # the ceiling (plunge the underside!)
	[Vector3(12, -2.5, -126), Vector3(10, 1, 10)],
	[Vector3(12, -1.5, -134), Vector3(3, 1, 3)],
	[Vector3(12, 0.0, -139), Vector3(3, 1, 3)],
	[Vector3(12, -1.5, -155), Vector3(12, 1, 12)],  # the nest island
]

## Glowing rings the plunger can stick to.
const RINGS := [
	Vector3(0, 9, -30),
	Vector3(6, 12, -60),
	Vector3(12, 12, -72),
	Vector3(12, 12, -89),
	Vector3(12, 11, -145),
]

const CORN := [
	Vector3(-2, 1.3, -1), Vector3(0, 1.3, -1), Vector3(2, 1.3, -1),
	Vector3(0, 1.8, -9), Vector3(3, 2.5, -15), Vector3(0, 1.8, -21),
	Vector3(0, 4.5, -27), Vector3(0, 3.5, -30), Vector3(0, 4.5, -33),
	Vector3(0, -0.7, -40),
	Vector3(0, 0.8, -48), Vector3(3, 2.3, -52), Vector3(0, 3.8, -56),
	Vector3(5, 7, -60), Vector3(8, 6.5, -61.5), Vector3(12, 2.3, -63.5),
	Vector3(12, 6.5, -72), Vector3(12, 0.8, -81), Vector3(12, 6.5, -89), Vector3(12, -0.2, -96),
	Vector3(12, 5, -106), Vector3(12, 4.5, -112), Vector3(12, 5, -118), Vector3(12, -1.2, -126),
	Vector3(12, -0.2, -134), Vector3(12, 1.3, -139), Vector3(12, 6.5, -145),
]

## Checkpoint flags (on top of islands).
const CHECKPOINTS := [
	Vector3(3, -1.5, -41),
	Vector3(14.5, 1.5, -64),
	Vector3(15, -1, -96),
	Vector3(15, -2, -126),
]

const SIGNS := [
	[Vector3(-3, 0.5, 1), "WASD to run\nSPACE to jump"],
	[Vector3(3, 0.5, -2), "Move the mouse to look.\nCLICK to shoot your plunger!"],
	[Vector3(-1.8, 1.0, -21), "Aim at the glowing ring!\nHOLD click to swing,\nLET GO to fly!"],
	[Vector3(1.0, 3.0, -55.5), "HOLD RIGHT-CLICK to zip\nup your rope!"],
	[Vector3(15, -1, -93), "Plungers stick UNDER\nplatforms too!"],
]

const NEST := Vector3(12, -1, -157)

var chicken: Chicken
var rig: CameraRig
var respawn_point := START
var corn := 0
var corn_total := 0
var oopsies := 0
var time_elapsed := 0.0
var finished := false

var _sfx: Sfx
var _corn_label: Label
var _oops_label: Label
var _message: Label


func _ready() -> void:
	add_to_group("game")
	_sync_physics_to_display()
	_setup_input()
	_sfx = Sfx.new()
	add_child(_sfx)
	_build_environment()
	_build_level()
	_build_hud()
	_update_hud()


func _process(delta: float) -> void:
	if not finished:
		time_elapsed += delta
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()


# --- Called by things in the level --------------------------------------------

func sfx(sound: String) -> void:
	_sfx.play(sound)


func collect_corn() -> void:
	corn += 1
	sfx("corn")
	_update_hud()


func reach_checkpoint(cp: Node3D) -> void:
	respawn_point = cp.global_position + Vector3(-1.2, 0.1, 0)
	sfx("checkpoint")
	_show_message("Checkpoint!", 1.2)


func win() -> void:
	if finished:
		return
	finished = true
	chicken.input_enabled = false
	chicken.let_go()
	sfx("win")
	_show_message("YOU DID IT!\nYou found %d of %d corn in %d seconds!\n\nPress R to play again" % [corn, corn_total, int(time_elapsed)], 0.0)


func _on_chicken_fell() -> void:
	oopsies += 1
	sfx("oops")
	chicken.respawn(respawn_point)
	_update_hud()


# --- Setup ----------------------------------------------------------------------

## One physics step per screen refresh keeps motion perfectly smooth on fast displays.
func _sync_physics_to_display() -> void:
	var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	if hz > 0.0:
		Engine.physics_ticks_per_second = clampi(roundi(hz), 60, 240)


func _setup_input() -> void:
	if InputMap.has_action("shoot"):
		return
	_add_keys("move_forward", [KEY_W, KEY_UP])
	_add_keys("move_back", [KEY_S, KEY_DOWN])
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("jump", [KEY_SPACE])
	_add_keys("restart", [KEY_R])
	for pair in [["shoot", MOUSE_BUTTON_LEFT], ["zip", MOUSE_BUTTON_RIGHT]]:
		InputMap.add_action(pair[0])
		var click := InputEventMouseButton.new()
		click.button_index = pair[1]
		InputMap.action_add_event(pair[0], click)
	InputMap.action_add_event("zip", _key(KEY_SHIFT))


func _add_keys(action: String, keys: Array) -> void:
	InputMap.add_action(action)
	for k in keys:
		InputMap.action_add_event(action, _key(k))


func _key(k: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	return ev


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("3d8fe0")
	sky_mat.sky_horizon_color = Color("bfe6ff")
	sky_mat.ground_horizon_color = Color("e8f4ff")
	sky_mat.ground_bottom_color = Color("ffffff")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color("cfe8ff")
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	_build_clouds()


## A fluffy sea of clouds below the islands, plus some puffy clouds in the sky.
func _build_clouds() -> void:
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1500, 1500)
	var sea_mat := StandardMaterial3D.new()
	sea_mat.albedo_color = Color("f4f9ff")
	sea_mat.roughness = 1.0
	plane.material = sea_mat
	sea.mesh = plane
	sea.position = Vector3(0, -10, -80)
	add_child(sea)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var puffs: Array[Transform3D] = []
	# Cloud sea bumps
	for i in 420:
		var p := Vector3(rng.randf_range(-70, 90), -10.0, rng.randf_range(40, -220))
		var s := rng.randf_range(2.5, 6.0)
		puffs.append(Transform3D(Basis.from_scale(Vector3(s * 1.4, s * 0.7, s * 1.4)), p))
	# Sky clouds: clusters of puffs well away from the path
	for i in 26:
		var side := -1.0 if i % 2 == 0 else 1.0
		var c := Vector3(6 + side * rng.randf_range(35, 80), rng.randf_range(8, 30), rng.randf_range(20, -220))
		for j in 5:
			var s := rng.randf_range(3.0, 5.5)
			var off := Vector3(rng.randf_range(-6, 6), rng.randf_range(-1, 1.5), rng.randf_range(-3, 3))
			puffs.append(Transform3D(Basis.from_scale(Vector3(s * 1.3, s * 0.8, s)), c + off))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 2.0
	puff_mesh.radial_segments = 16
	puff_mesh.rings = 8
	var puff_mat := StandardMaterial3D.new()
	puff_mat.albedo_color = Color.WHITE
	puff_mat.roughness = 1.0
	puff_mesh.material = puff_mat
	mm.mesh = puff_mesh
	mm.instance_count = puffs.size()
	for i in puffs.size():
		mm.set_instance_transform(i, puffs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_level() -> void:
	for isl in ISLANDS:
		LevelThings.island(self, isl[0], isl[1])
	for p in RINGS:
		_place(LevelThings.HookRing.new(), p)
	for p in CORN:
		_place(LevelThings.Corn.new(), p)
	corn_total = CORN.size()
	for p in CHECKPOINTS:
		_place(LevelThings.Checkpoint.new(), p)
	for s in SIGNS:
		LevelThings.sign_post(self, s[0], s[1])
	_place(LevelThings.Nest.new(), NEST)

	chicken = Chicken.new()
	chicken.position = START
	chicken.fell.connect(_on_chicken_fell)
	add_child(chicken)

	rig = CameraRig.new()
	rig.target = chicken
	add_child(rig)


func _place(node: Node3D, at: Vector3) -> void:
	node.position = at
	add_child(node)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var cross := Crosshair.new()
	cross.chicken = chicken
	layer.add_child(cross)
	_corn_label = _hud_label(layer, 34)
	_corn_label.position = Vector2(24, 14)
	_oops_label = _hud_label(layer, 24)
	_oops_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_oops_label.offset_left = -320
	_oops_label.offset_right = -24
	_oops_label.offset_top = 20
	_oops_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_message = _hud_label(layer, 46)
	_message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_color", Color("fff1a8"))


func _hud_label(parent: Node, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color("3a2a1a"))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _update_hud() -> void:
	_corn_label.text = "Corn  %d / %d" % [corn, corn_total]
	_oops_label.text = "Oopsies: %d" % oopsies


func _show_message(text: String, duration: float) -> void:
	_message.text = text
	_message.modulate.a = 1.0
	if duration > 0.0:
		var tw := create_tween()
		tw.tween_interval(duration)
		tw.tween_property(_message, "modulate:a", 0.0, 0.5)
