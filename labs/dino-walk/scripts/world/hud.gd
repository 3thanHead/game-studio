extends CanvasLayer
## On-screen control hints and the current control mode.

@onready var _mode: Label = $Mode


func _ready() -> void:
	_on_autopilot_changed(false)


func _on_autopilot_changed(enabled: bool) -> void:
	_mode.text = "Mode: AUTOPILOT (wandering)" if enabled else "Mode: YOU are driving"
