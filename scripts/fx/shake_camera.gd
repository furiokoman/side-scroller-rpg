extends Camera2D
## Follow camera with trauma-based screen shake.
## Shake decays in real time so it keeps moving during hitstop.

@export var target: Node2D
@export var look_ahead := 90.0
@export var follow_speed := 6.0
@export var max_shake := 18.0

## Horizontal range the camera may show (arena lock). x = left, y = right.
var clamp_x := Vector2(-INF, INF)

var _shake := 0.0
var _last_us := 0
var _look := 0.0


## Vertical framing. On touch devices the ground sits higher on screen so
## the on-screen buttons sit on the ground band instead of over the fight.
var _frame_y := -80.0

## World zoom on touch devices (desktop uses the scene's 1.15).
const TOUCH_ZOOM := 0.82


func _ready() -> void:
	_last_us = Time.get_ticks_usec()
	if DisplayServer.is_touchscreen_available():
		_frame_y = -30.0  # ground just above DASH / U, so the buttons never cover the fighters
		limit_bottom = 320
		# The touch layout renders at a smaller base height so text and buttons
		# stay big; zoom the world out so it still shows enough sky and arena.
		zoom = Vector2(TOUCH_ZOOM, TOUCH_ZOOM)
	if target:
		global_position = target.global_position


func add_shake(amount: float) -> void:
	_shake = minf(_shake + amount, max_shake)


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real_dt := minf((now - _last_us) / 1_000_000.0, 0.1)
	_last_us = now

	if target:
		var facing: float = target.get("facing") if target.get("facing") != null else 1.0
		_look = lerpf(_look, facing * look_ahead, 1.0 - exp(-3.0 * delta))
		var goal := target.global_position + Vector2(_look, _frame_y)
		# High jumps / flying: follow only half the height, so the ground
		# (and the enemies on it) stays on screen.
		if target.global_position.y < 0.0:
			goal.y = target.global_position.y * 0.5 + _frame_y
		var half_w := get_viewport_rect().size.x / zoom.x * 0.5
		if clamp_x.y - clamp_x.x <= half_w * 2.0:
			goal.x = (clamp_x.x + clamp_x.y) * 0.5
		else:
			goal.x = clampf(goal.x, clamp_x.x + half_w, clamp_x.y - half_w)
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))

	_shake = maxf(0.0, _shake - 40.0 * real_dt)
	offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake if _shake > 0.0 else Vector2.ZERO
