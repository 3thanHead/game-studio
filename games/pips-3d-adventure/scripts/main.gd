extends Node3D
## Builds the 3D course, spawns everything, and runs the game loop.
## Same rules as the 2D demo: collect coins, bump bonus blocks from below,
## stomp slimes, avoid spikes and falls, reach the flag.
##
## Units are metres; one 2D tile ~ one metre. The course runs roughly along +X.

const START_LIVES := 3
const KILL_Y := -12.0

# Survive scene reloads so lives and coins carry over after a death.
static var lives := START_LIVES
static var coins := 0

var player: Player
var time_elapsed := 0.0
var finished := false
var hud_label: Label
var message_label: Label
var _clouds: Node3D


func _ready() -> void:
	add_to_group("game")
	_sync_physics_to_display()
	_setup_input()
	_build_world()
	_build_level()
	_build_hud()
	_update_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_show_message("WASD / stick to move   Mouse / Q E to look   Space to jump", 4.0)


func _process(delta: float) -> void:
	if not finished and player and not player.dead:
		time_elapsed += delta
		_update_hud()
	_clouds.position.x = fmod(_clouds.position.x + delta * 0.6, 60.0)
	if Input.is_action_just_pressed("restart"):
		if finished or lives <= 0:
			lives = START_LIVES
			coins = 0
		get_tree().reload_current_scene()
	if Input.is_action_just_pressed("ui_cancel"):
		# First Esc frees the mouse, second one quits.
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Called by game objects -------------------------------------------------

func add_coin() -> void:
	coins += 1
	_update_hud()


func level_complete() -> void:
	if finished:
		return
	finished = true
	player.input_enabled = false
	_show_message("LEVEL CLEAR!\nCoins: %d   Time: %.1fs\n\nPress R to play again" % [coins, time_elapsed], 0.0)


func _on_player_died() -> void:
	lives -= 1
	if lives <= 0:
		_update_hud()
		_show_message("GAME OVER\n\nPress R to try again", 0.0)
	else:
		get_tree().reload_current_scene()


# --- Setup ------------------------------------------------------------------

## Run one physics step per rendered frame, as in the 2D demo, so the camera and
## Pip never drift out of step on high-refresh displays.
func _sync_physics_to_display() -> void:
	var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	if hz > 0.0:
		Engine.physics_ticks_per_second = clampi(roundi(hz), 60, 240)


func _setup_input() -> void:
	if InputMap.has_action("jump"):
		return  # already registered on a previous load
	_add_keys("move_left", [KEY_LEFT, KEY_A])
	_add_keys("move_right", [KEY_RIGHT, KEY_D])
	_add_keys("move_forward", [KEY_UP, KEY_W])
	_add_keys("move_back", [KEY_DOWN, KEY_S])
	_add_keys("jump", [KEY_SPACE])
	_add_keys("cam_left", [KEY_Q])
	_add_keys("cam_right", [KEY_E])
	_add_keys("restart", [KEY_R])
	var pad_jump := InputEventJoypadButton.new()
	pad_jump.button_index = JOY_BUTTON_A
	InputMap.action_add_event("jump", pad_jump)
	for spec in [
		["move_left", JOY_AXIS_LEFT_X, -1.0, JOY_BUTTON_DPAD_LEFT],
		["move_right", JOY_AXIS_LEFT_X, 1.0, JOY_BUTTON_DPAD_RIGHT],
		["move_forward", JOY_AXIS_LEFT_Y, -1.0, JOY_BUTTON_DPAD_UP],
		["move_back", JOY_AXIS_LEFT_Y, 1.0, JOY_BUTTON_DPAD_DOWN],
	]:
		var axis := InputEventJoypadMotion.new()
		axis.axis = spec[1]
		axis.axis_value = spec[2]
		InputMap.action_add_event(spec[0], axis)
		var dpad := InputEventJoypadButton.new()
		dpad.button_index = spec[3]
		InputMap.action_add_event(spec[0], dpad)


func _add_keys(action: String, keys: Array) -> void:
	InputMap.add_action(action, 0.2)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _build_world() -> void:
	# Sky in the same blues as the 2D gradient
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("4aa8ff")
	sky_mat.sky_horizon_color = Color("bfe8ff")
	sky_mat.ground_horizon_color = Color("bfe8ff")
	sky_mat.ground_bottom_color = Color("4aa8ff")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("bfe8ff")
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -40, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	# Sea far below (falling in costs a life)
	var sea := PlaneMesh.new()
	sea.size = Vector2(800, 800)
	Art.part(self, sea, Art.mat(Color("3a8fd9"), 0.1, 0.2), Vector3(40, -10, -8))

	# Rolling hills on the horizon, the 3D version of the parallax layers
	for i in 14:
		var a := TAU * i / 14.0
		var r := 140.0 + (i % 3) * 25.0
		var col := Color("8fd3c7") if i % 2 == 0 else Color("5fb98a")
		var s := 30.0 + (i * 7) % 15
		Art.part(self, Art.sphere(1.0), Art.mat(col, 0.95), Vector3(40 + cos(a) * r, -12, -8 + sin(a) * r), Vector3.ZERO, Vector3(s, s * 0.55, s))

	# Drifting clouds
	_clouds = Node3D.new()
	add_child(_clouds)
	var cloud_mat := Art.mat(Color(1, 1, 1), 1.0)
	for i in 12:
		var c := Node3D.new()
		c.position = Vector3(-30 + i * 11.0, 16 + (i * 5) % 7, -30 + (i * 13) % 45)
		_clouds.add_child(c)
		Art.part(c, Art.sphere(1.6), cloud_mat)
		Art.part(c, Art.sphere(1.3), cloud_mat, Vector3(1.8, -0.3, 0.2))
		Art.part(c, Art.sphere(1.1), cloud_mat, Vector3(-1.7, -0.4, -0.1))
		Art.part(c, Art.box(Vector3(4.5, 0.8, 2.2)), cloud_mat, Vector3(0, -0.8, 0))


# --- Level ------------------------------------------------------------------

func _build_level() -> void:
	# A: start island
	_island(0, 0, 16, 12, 0)
	_tree(Vector3(-6, 0, -4), 1.1)
	_tree(Vector3(-5, 0, 4), 0.9)
	_tree(Vector3(5, 0, 4.5), 1.0)
	_coin_line(Vector3(-2, 0.8, 3), Vector3(1, 0.8, 3), 4)
	_block_row(Vector3(1, 3.5, -1), "B?B?B")
	_slime(Vector3(4, 0, 1.5), Vector3.RIGHT)

	# Gap with a coin arc
	_coins([Vector3(9, 1.6, 0), Vector3(10, 2.2, 0), Vector3(11, 1.6, 0)])

	# B: second island with spikes and a hidden bonus block
	_island(18, 0, 12, 10, 0)
	_slime(Vector3(18, 0, -2), Vector3.BACK)
	_spikes(Vector3(16, 0, 2))
	_spikes(Vector3(17, 0, 2))
	_block_row(Vector3(20, 3.5, 2), "B?B")
	_tree(Vector3(22, 0, -3.5), 1.2)

	# Brick pillars climbing up and to the left
	var steps := [Vector3(26, 1, -3), Vector3(29, 2, -6), Vector3(32, 3, -9)]
	for s: Vector3 in steps:
		_bricks(Vector3(s.x, (s.y - 6.0) / 2.0, s.z), Vector3(2, s.y + 6.0, 2))
		_coins([s + Vector3(0, 0.8, 0)])

	# C: raised island with a floating block ring
	_island(40, -10, 10, 10, 3)
	_slime(Vector3(39, 3, -7.5), Vector3.RIGHT)
	_slime(Vector3(42, 3, -12), Vector3.BACK)
	_spikes(Vector3(37.5, 3, -12.5))
	_spikes(Vector3(37.5, 3, -13.5))
	_block_row(Vector3(38, 6.5, -10), "B?BBB")
	_coin_line(Vector3(38, 7.8, -10), Vector3(40, 7.8, -10), 3)
	_tree(Vector3(43.5, 3, -6.5), 0.9)

	# Plank bridge
	_plank(Vector3(50, 3 - 0.125, -10), Vector3(10, 0.25, 2))
	_coin_line(Vector3(47, 3.8, -10), Vector3(53, 3.8, -10), 5)
	_slime(Vector3(50, 3, -10), Vector3.LEFT)

	# D: island with a brick staircase
	_island(60, -10, 10, 10, 3)
	_block_row(Vector3(57, 6.5, -10), "B?B")
	for i in 4:
		var top := 4.0 + i
		_bricks(Vector3(61 + i, (3.0 + top) / 2.0, -10), Vector3(1, top - 3.0, 4))
	_coins([Vector3(64, 7.8, -10)])
	_slime(Vector3(57, 3, -7), Vector3.RIGHT)

	# E: goal island
	_island(74, -10, 14, 14, 0)
	_tree(Vector3(70, 0, -15), 1.2)
	_tree(Vector3(79, 0, -5), 1.0)
	_tree(Vector3(79.5, 0, -14.5), 0.8)
	_slime(Vector3(71, 0, -6), Vector3.BACK)
	_coin_line(Vector3(72, 0.8, -12), Vector3(72, 0.8, -8), 3)
	var goal := Goal.new()
	goal.position = Vector3(77, 0, -10)
	goal.rotation.y = PI / 2.0  # pennant faces the approaching camera
	add_child(goal)

	# Player and camera
	player = Player.new()
	player.position = Vector3(-5, 0, 0)
	player.kill_y = KILL_Y
	player.died.connect(_on_player_died)
	add_child(player)

	var rig := CameraRig.new()
	rig.target = player
	add_child(rig)
	player.cam_rig = rig


func _solid(center: Vector3, size: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = center
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	Art.part(body, Art.box(size), material)
	add_child(body)
	return body


## Grass-topped dirt island whose top surface is at height `top`.
## Islands extend down to y = -5 so they read as mesas rising out of the sea.
func _island(cx: float, cz: float, w: float, d: float, top: float) -> void:
	var depth := top + 5.0
	var body := _solid(Vector3(cx, top - depth / 2.0, cz), Vector3(w, depth, d), Art.dirt())
	Art.part(body, Art.box(Vector3(w + 0.08, 0.3, d + 0.08)), Art.mat(Color("58c742"), 0.9), Vector3(0, depth / 2.0 - 0.14, 0))


func _bricks(center: Vector3, size: Vector3) -> void:
	_solid(center, size, Art.brick())


func _plank(center: Vector3, size: Vector3) -> void:
	_solid(center, size, Art.mat(Color("b07a3c"), 0.8))


## Row of 1 m blocks along +X: "B" = brick, "?" = bonus block.
func _block_row(start: Vector3, pattern: String) -> void:
	for i in pattern.length():
		var p := start + Vector3(i, 0, 0)
		if pattern[i] == "?":
			var block := BonusBlock.new()
			block.position = p
			add_child(block)
		else:
			_bricks(p, Vector3.ONE)


func _coins(points: Array) -> void:
	for p: Vector3 in points:
		var coin := Coin.new()
		coin.position = p
		add_child(coin)


func _coin_line(a: Vector3, b: Vector3, n: int) -> void:
	var pts := []
	for i in n:
		pts.append(a.lerp(b, float(i) / maxf(n - 1, 1)))
	_coins(pts)


func _slime(pos: Vector3, dir: Vector3) -> void:
	var slime := Slime.new()
	slime.position = pos
	slime.dir = dir
	slime.kill_y = KILL_Y - 8.0
	add_child(slime)


func _spikes(pos: Vector3) -> void:
	var s := Spikes.new()
	s.position = pos
	add_child(s)


func _tree(pos: Vector3, s: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = pos
	var shape := CylinderShape3D.new()
	shape.radius = 0.2 * s
	shape.height = 1.4 * s
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.7 * s
	body.add_child(col)
	add_child(body)
	var leaf := Art.mat(Color("3d9a2e"), 0.9)
	var leaf_hi := Art.mat(Color("58c742"), 0.9)
	Art.part(body, Art.cyl(0.14 * s, 0.2 * s, 1.4 * s), Art.mat(Color("7a4f22"), 0.9), Vector3(0, 0.7 * s, 0))
	Art.part(body, Art.sphere(0.85 * s), leaf, Vector3(0, 1.9 * s, 0))
	Art.part(body, Art.sphere(0.6 * s), leaf_hi, Vector3(0.4 * s, 2.5 * s, 0.1 * s))
	Art.part(body, Art.sphere(0.5 * s), leaf, Vector3(-0.4 * s, 2.4 * s, -0.25 * s))


# --- HUD --------------------------------------------------------------------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	hud_label = Label.new()
	hud_label.position = Vector2(24, 16)
	hud_label.add_theme_font_size_override("font_size", 28)
	hud_label.add_theme_color_override("font_color", Color.WHITE)
	hud_label.add_theme_color_override("font_outline_color", Color("1d2b53"))
	hud_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(hud_label)

	message_label = Label.new()
	message_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 40)
	message_label.add_theme_color_override("font_color", Color("fff1a8"))
	message_label.add_theme_color_override("font_outline_color", Color("1d2b53"))
	message_label.add_theme_constant_override("outline_size", 12)
	layer.add_child(message_label)


func _update_hud() -> void:
	hud_label.text = "COINS  %02d      LIVES  %d      TIME  %05.1f" % [coins, maxi(lives, 0), time_elapsed]


func _show_message(text: String, duration: float) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	if duration > 0.0:
		var tw := create_tween()
		tw.tween_interval(duration)
		tw.tween_property(message_label, "modulate:a", 0.0, 0.6)
