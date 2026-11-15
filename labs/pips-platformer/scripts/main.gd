extends Node2D
## Builds the level from an ASCII map, spawns everything, and runs the game loop.
##
## Map legend:
##   #  ground          B  brick (solid)      ?  bonus block (hit from below)
##   -  one-way plank   o  coin               E  slime enemy
##   ^  spikes          P  player start       F  goal flag

const TILE := 32
const START_LIVES := 3

const LEVEL := [
	"................................................................................................................",
	"................................................................................................................",
	"................................................................................................................",
	"................................................................................................................",
	"................................................................................................................",
	".............................................ooo................................................................",
	"...........o.o..............................B?BBB...............................................................",
	"......................................................................ooooo.....................................",
	"......................................................................-----......................o..............",
	"..........B?B?B.........................-----............?BB?.........................B?B........B..............",
	".........................ooo.......................oooo...........................ooo...........BB..............",
	"....oooo.......................................................................................BBB..............",
	"..P.............E.....................E.......................E...^^......E................E..BBBB........F.....",
	"#########################...#######################....###########################...###########################",
	"#########################...#######################....###########################...###########################",
]

# Survive scene reloads so lives and coins carry over after a death.
static var lives := START_LIVES
static var coins := 0

var player: Player
var time_elapsed := 0.0
var finished := false
var hud_label: Label
var message_label: Label


func _ready() -> void:
	add_to_group("game")
	_sync_physics_to_display()
	_setup_input()
	_build_background()
	_build_level()
	_build_hud()
	_update_hud()
	_show_message("Arrows / A D to move   Space to jump", 3.0)


func _process(delta: float) -> void:
	if not finished and player and not player.dead:
		time_elapsed += delta
		_update_hud()
	if Input.is_action_just_pressed("restart"):
		if finished or lives <= 0:
			lives = START_LIVES
			coins = 0
		get_tree().reload_current_scene()
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().quit()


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


# --- Construction -----------------------------------------------------------

## Run one physics step per rendered frame (e.g. 165 Hz on a 165 Hz screen).
## With 60 Hz physics on a faster display, objects only move every 2-3 frames and
## the camera, parallax layers and sprites drift out of step, which reads as vibration.
## All movement code is delta-based, so gameplay feels the same at any tick rate.
func _sync_physics_to_display() -> void:
	var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	if hz > 0.0:
		Engine.physics_ticks_per_second = clampi(roundi(hz), 60, 240)


func _setup_input() -> void:
	if InputMap.has_action("jump"):
		return  # already registered on a previous load
	_add_keys("move_left", [KEY_LEFT, KEY_A])
	_add_keys("move_right", [KEY_RIGHT, KEY_D])
	_add_keys("jump", [KEY_SPACE, KEY_UP, KEY_W])
	_add_keys("restart", [KEY_R])
	var pad_jump := InputEventJoypadButton.new()
	pad_jump.button_index = JOY_BUTTON_A
	InputMap.action_add_event("jump", pad_jump)
	for pair in [["move_left", -1.0], ["move_right", 1.0]]:
		var axis := InputEventJoypadMotion.new()
		axis.axis = JOY_AXIS_LEFT_X
		axis.axis_value = pair[1]
		InputMap.action_add_event(pair[0], axis)
		var dpad := InputEventJoypadButton.new()
		dpad.button_index = JOY_BUTTON_DPAD_LEFT if pair[1] < 0 else JOY_BUTTON_DPAD_RIGHT
		InputMap.action_add_event(pair[0], dpad)


func _add_keys(action: String, keys: Array) -> void:
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _build_background() -> void:
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -10
	add_child(sky_layer)
	var sky := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color("4aa8ff"))
	grad.set_color(1, Color("bfe8ff"))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	sky.texture = tex
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky_layer.add_child(sky)

	_add_parallax(0.15, Backdrop.Kind.CLOUDS, Vector2(-12, 0))
	_add_parallax(0.3, Backdrop.Kind.FAR_HILLS, Vector2.ZERO)
	_add_parallax(0.55, Backdrop.Kind.NEAR_HILLS, Vector2.ZERO)


func _add_parallax(scale_x: float, kind: Backdrop.Kind, autoscroll: Vector2) -> void:
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(scale_x, 1.0)
	p.repeat_size = Vector2(Backdrop.WIDTH, 0)
	p.repeat_times = 4
	p.autoscroll = autoscroll
	var art := Backdrop.new()
	art.kind = kind
	art.base_y = LEVEL.size() * TILE
	p.add_child(art)
	add_child(p)


func _build_level() -> void:
	var rows: int = LEVEL.size()
	var cols := 0
	for r in LEVEL:
		cols = max(cols, r.length())

	var tiles := TileArt.new()
	tiles.tile = TILE
	add_child(tiles)

	var solids := StaticBody2D.new()
	solids.collision_layer = 1
	add_child(solids)

	var player_start := Vector2(64, 0)

	for y in rows:
		var row: String = LEVEL[y]
		var x := 0
		while x < cols:
			var c: String = row[x] if x < row.length() else "."
			var cell_pos := Vector2(x * TILE, y * TILE)
			var center := cell_pos + Vector2(TILE, TILE) * 0.5
			match c:
				"#", "B", "-":
					# Merge horizontal runs into a single collider to avoid edge snagging.
					var start := x
					while x + 1 < cols and x + 1 < row.length() and row[x + 1] == c:
						x += 1
					var run := x - start + 1
					for i in run:
						tiles.cells[Vector2i(start + i, y)] = c
					_add_run_shape(solids, start, y, run, c == "-")
				"?":
					var block := BonusBlock.new()
					block.position = center
					add_child(block)
				"o":
					var coin := Coin.new()
					coin.position = center
					add_child(coin)
				"^":
					var spike := Spikes.new()
					spike.position = center
					add_child(spike)
				"E":
					var slime := Slime.new()
					slime.position = Vector2(center.x, cell_pos.y + TILE - Slime.SIZE / 2.0)
					slime.kill_y = rows * TILE + 200
					add_child(slime)
				"F":
					var goal := Goal.new()
					goal.position = Vector2(center.x, cell_pos.y + TILE)
					add_child(goal)
				"P":
					player_start = Vector2(center.x, cell_pos.y + TILE)
			x += 1

	player = Player.new()
	player.position = player_start
	player.kill_y = rows * TILE + 100
	player.died.connect(_on_player_died)
	add_child(player)

	var cam := Camera2D.new()
	cam.zoom = Vector2(1.6, 1.6)
	cam.limit_left = 0
	cam.limit_right = cols * TILE
	cam.limit_bottom = rows * TILE
	cam.limit_top = -TILE * 4
	# Update in lockstep with the player's physics movement so they never drift apart.
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	cam.drag_vertical_enabled = true
	cam.drag_top_margin = 0.3
	cam.drag_bottom_margin = 0.1
	cam.offset = Vector2(0, -24)
	player.add_child(cam)


func _add_run_shape(body: StaticBody2D, x: int, y: int, run: int, one_way: bool) -> void:
	var shape := RectangleShape2D.new()
	var col := CollisionShape2D.new()
	if one_way:
		shape.size = Vector2(run * TILE, 10)
		col.position = Vector2(x * TILE + run * TILE * 0.5, y * TILE + 5)
		col.one_way_collision = true
	else:
		shape.size = Vector2(run * TILE, TILE)
		col.position = Vector2(x * TILE + run * TILE * 0.5, y * TILE + TILE * 0.5)
	col.shape = shape
	body.add_child(col)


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
	hud_label.text = "COINS  %02d      LIVES  %d      TIME  %05.1f" % [coins, max(lives, 0), time_elapsed]


func _show_message(text: String, duration: float) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	if duration > 0.0:
		var tw := create_tween()
		tw.tween_interval(duration)
		tw.tween_property(message_label, "modulate:a", 0.0, 0.6)
