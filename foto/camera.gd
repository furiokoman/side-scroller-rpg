extends "res://scripts/fx/shake_camera.gd"
## Closer to the figures than the real game, so one sees what they are made of.

const SHOWN := 455.0     # game pixels from top to bottom
const SHOWN_TOUCH := 415.0   # a phone is small: closer still


func _ready() -> void:
	super()
	_frame_y = -78.0 if DisplayServer.is_touchscreen_available() else -112.0
	limit_bottom = 400
	_base_bottom = 400


func _goal_zoom() -> float:
	return get_viewport_rect().size.y / (SHOWN_TOUCH if GameInput.touch_ui() else SHOWN) if is_inside_tree() else 1.6
