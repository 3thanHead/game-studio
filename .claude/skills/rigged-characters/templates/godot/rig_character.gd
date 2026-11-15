class_name RigCharacter
extends Node2D
## A cut-out character built by the rigged-characters skill (Skeleton2D + Bone2D + AnimationPlayer).
## The art faces left; set `facing_right` to mirror it. Animations crossfade, so switching is smooth.

signal animation_finished(anim_name: StringName)

@export var facing_right := false:
	set(value):
		facing_right = value
		scale.x = -absf(scale.x) if value else absf(scale.x)
@export var blend_time := 0.12

@onready var _player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	facing_right = facing_right
	_player.animation_finished.connect(func(n: StringName) -> void: animation_finished.emit(n))


## Plays `anim_name` (idle, walk, run, attack, hurt, death) unless it is already playing.
func play(anim_name: StringName, restart := false) -> void:
	if restart or _player.current_animation != anim_name:
		_player.play(anim_name, blend_time)


## Faces the character along a horizontal direction (ignores zero).
func face(direction_x: float) -> void:
	if direction_x != 0.0:
		facing_right = direction_x > 0.0


## Playback speed multiplier of the AnimationPlayer (1.0 = authored speed).
var speed_scale: float:
	get:
		return _player.speed_scale
	set(value):
		_player.speed_scale = value


## Ground speed (px/s) at which `anim_name` keeps the feet planted, or 1.0 when the animation has none
## (idle, attack, ...). Moving at `speed` with animation speed `speed / ground_speed()` avoids sliding.
func ground_speed(anim_name: StringName) -> float:
	if not _player.has_animation(anim_name):
		return 1.0
	return float(_player.get_animation(anim_name).get_meta(&"ground_speed", 1.0))


func animation_names() -> PackedStringArray:
	var names := _player.get_animation_list()
	var out := PackedStringArray()
	for n in names:
		if n != "RESET":
			out.append(n)
	return out
