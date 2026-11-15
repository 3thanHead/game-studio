extends Node2D
## Builds the level from the map below and runs the game.
##
## You can draw your own level! Each letter is one block (32 pixels):
##   =  floating grassy platform     #  dirt ground
##   O  hook ring (plunger sticks)   *  corn to collect
##   C  where the chicken starts     !  checkpoint flag
##   N  the golden nest (the goal)   S  help sign (text from SIGN_TEXTS, left to right)
## Falling off the bottom sends you back to the last checkpoint.

const TILE := 32

const SIGN_TEXTS := [
	"A / D to run\nSPACE to jump",
	"Point with the mouse.\nCLICK to shoot your plunger!",
	"Plunge the glowing ring!\nHOLD click to swing,\nLET GO to fly!",
	"While swinging:\nW / S pulls the rope in and out.\nA / D swings harder!",
	"Plungers stick UNDER platforms too!",
]

const LEVEL := [
	"....................................................................................................................................................................",
	"....................................................................................................................................................................",
	"....................................................................................................................................................................",
	".....................................................................O................................................................................O.............",
	"..............................................................................................................==================....................................",
	"....................................................................................O.........O.....................................................................",
	"......................................................................................................................................................*.............",
	".....................................O..............................***.............................................................................................",
	"...............................................................*.................................................*...........*......................................",
	"..............................................................===...........*........................................*...*.......................*..................",
	"...........................................................*..............========.**........**.................................................===.................",
	"...................................*...*..................===............................*............!..S..................................*...............!..N....",
	".....................................*.................*................................====.........======................................===.............#########",
	"......................*...............................===............................................................................*.....................#########",
	"......* * *.....**...===...S....................................................................................................==========..........................",
	"...C.S......S..====.......====.................!..S.................................................................................................................",
	"#############...............................==========..............................................................................................................",
	"#############.......................................................................................................................................................",
	"....................................................................................................................................................................",
	"....................................................................................................................................................................",
	"....................................................................................................................................................................",
	"....................................................................................................................................................................",
]

var chicken: Chicken
var respawn_point := Vector2.ZERO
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
	_build_background()
	_build_level()
	_build_hud()
	_update_hud()


func _process(delta: float) -> void:
	if not finished:
		time_elapsed += delta
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().quit()


# --- Called by things in the level --------------------------------------------

func sfx(sound: String) -> void:
	_sfx.play(sound)


func collect_corn() -> void:
	corn += 1
	sfx("corn")
	_update_hud()


func reach_checkpoint(cp: Checkpoint) -> void:
	respawn_point = cp.global_position + Vector2(0, -Chicken.HALF.y - 2)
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
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("jump", [KEY_SPACE])
	_add_keys("up", [KEY_W, KEY_UP])
	_add_keys("down", [KEY_S, KEY_DOWN])
	_add_keys("restart", [KEY_R])
	InputMap.add_action("shoot")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("shoot", click)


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
	var grad := Gradient.new()
	grad.set_color(0, Color("62b6ff"))
	grad.set_color(1, Color("d4f0ff"))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(0, 1)
	var sky := TextureRect.new()
	sky.texture = tex
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky_layer.add_child(sky)

	for layer in [[0.1, Backdrop.Kind.CLOUDS, Vector2(-15, 0)], [0.25, Backdrop.Kind.FAR_HILLS, Vector2.ZERO], [0.5, Backdrop.Kind.NEAR_HILLS, Vector2.ZERO]]:
		var p := Parallax2D.new()
		p.scroll_scale = Vector2(layer[0], 0.6)
		p.repeat_size = Vector2(Backdrop.WIDTH, 0)
		p.repeat_times = 3
		p.autoscroll = layer[2]
		var art := Backdrop.new()
		art.kind = layer[1]
		art.base_y = LEVEL.size() * TILE
		p.add_child(art)
		add_child(p)


func _build_level() -> void:
	var rows: int = LEVEL.size()
	var cols := 0
	for r: String in LEVEL:
		cols = maxi(cols, r.length())

	var art := WorldArt.new()
	art.tile = TILE
	add_child(art)
	var solids := StaticBody2D.new()
	solids.collision_layer = 1
	add_child(solids)

	var signs: Array[HelpSign] = []
	var start := Vector2(80, 300)

	for y in rows:
		var row: String = LEVEL[y]
		var x := 0
		while x < row.length():
			var c := row[x]
			var center := Vector2(x * TILE + TILE / 2.0, y * TILE + TILE / 2.0)
			var ground := Vector2(center.x, (y + 1) * TILE)
			match c:
				"=", "#":
					# Join a whole row of blocks into one collider so the chicken never snags.
					var x0 := x
					while x + 1 < row.length() and row[x + 1] == c:
						x += 1
					var w := x - x0 + 1
					art.runs.append([x0, y, w, c])
					for i in w:
						art.cells[Vector2i(x0 + i, y)] = c
					var shape := RectangleShape2D.new()
					shape.size = Vector2(w * TILE, TILE)
					var col := CollisionShape2D.new()
					col.shape = shape
					col.position = Vector2((x0 + w / 2.0) * TILE, y * TILE + TILE / 2.0)
					solids.add_child(col)
				"O":
					_place(HookRing.new(), center)
				"*":
					_place(Corn.new(), center)
					corn_total += 1
				"!":
					_place(Checkpoint.new(), ground)
				"N":
					_place(Nest.new(), ground)
				"S":
					var s := HelpSign.new()
					s.position = ground
					signs.append(s)
				"C":
					start = ground + Vector2(0, -Chicken.HALF.y - 2)
			x += 1

	# Signs get their text in left-to-right order.
	signs.sort_custom(func(a, b): return a.position.x < b.position.x)
	for i in signs.size():
		signs[i].text = SIGN_TEXTS[i] if i < SIGN_TEXTS.size() else ""
		add_child(signs[i])

	var rope := Rope.new()
	add_child(rope)

	chicken = Chicken.new()
	chicken.position = start
	chicken.kill_y = rows * TILE + 150
	chicken.fell.connect(_on_chicken_fell)
	add_child(chicken)
	rope.chicken = chicken
	respawn_point = start

	var sea := CloudSea.new()
	sea.width = cols * TILE
	sea.top = rows * TILE - 40
	add_child(sea)

	var cam := chicken.camera
	cam.zoom = Vector2(1.25, 1.25)
	cam.limit_left = 0
	cam.limit_right = cols * TILE
	cam.limit_top = -6 * TILE
	cam.limit_bottom = rows * TILE + 2 * TILE

	var crosshair := Crosshair.new()
	crosshair.chicken = chicken
	add_child(crosshair)


func _place(node: Node2D, at: Vector2) -> void:
	node.position = at
	add_child(node)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_corn_label = _hud_label(layer, 34)
	_corn_label.position = Vector2(24, 14)
	_oops_label = _hud_label(layer, 24)
	_oops_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_oops_label.offset_left = -320
	_oops_label.offset_right = -24
	_oops_label.offset_top = 20
	_oops_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_message = _hud_label(layer, 46)
	_message.set_anchors_preset(Control.PRESET_FULL_RECT)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_color", Color("fff1a8"))


func _hud_label(parent: Node, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color("3a2a1a"))
	l.add_theme_constant_override("outline_size", 10)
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
