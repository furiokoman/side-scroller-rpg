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
const INT_UNSET := -99999999
## limit_bottom as set in the scene / for touch: distance below the ground.
var _base_bottom := INT_UNSET
## Smoothed ground height under the target.
var _ground := 0.0
var _frame_y := -80.0
## How far the target is down in a cellar, smoothed.
var _down := 0.0

## World zoom (smaller = more world on screen). Touch layouts render at a
## smaller base height, so they need less zoom for the same view.
const DESKTOP_ZOOM := 0.95
const TOUCH_ZOOM := 0.7
## Co-op: zoom out a bit more per extra player (down to this factor), so a
## bigger group fits on screen.
const COOP_ZOOM_PER_PLAYER := 0.05
const COOP_ZOOM_MIN := 0.8
## Versus: see the others early.
const VERSUS_ZOOM := 0.86

var base_zoom := DESKTOP_ZOOM


func _ready() -> void:
	_last_us = Time.get_ticks_usec()
	if DisplayServer.is_touchscreen_available():
		_frame_y = -30.0  # ground just above DASH / U, so the buttons never cover the fighters
		limit_bottom = 320
		# The touch layout renders at a smaller base height so text and buttons
		# stay big; zoom the world out so it still shows enough sky and arena.
		base_zoom = TOUCH_ZOOM
	zoom = Vector2.ONE * _goal_zoom()
	# Bigger texts: the layout changes at once, so the camera has to as well.
	Settings.changed.connect(func() -> void: zoom = Vector2.ONE * _goal_zoom())
	if target:
		global_position = target.global_position


func _goal_zoom() -> float:
	var k := 1.0
	if VersusData.on():
		k = VERSUS_ZOOM
	elif Net.is_coop():
		k = maxf(COOP_ZOOM_MIN, 1.0 - COOP_ZOOM_PER_PLAYER * (Net.player_count() - 1))
	return base_zoom * k / Settings.ui_scale


## Ground height the camera is framed on right now (world).
func ground_height() -> float:
	return _ground


## Where that ground lies on the screen while the player stands on it. The
## backdrop puts its horizon there.
func rest_ground_y(view: Vector2) -> float:
	var below := float(limit_bottom if _base_bottom == INT_UNSET else _base_bottom)
	var center := minf(_frame_y, below - view.y / zoom.x * 0.5)
	return view.y * 0.5 - center * zoom.x


## The ground below the target (maps have several floors).
func _floor() -> float:
	return MapGen.floor_at(target.global_position.x, target.global_position.y - 40.0)


## At the target at once (it was moved over a long way).
func snap() -> void:
	_ground = _floor()
	_down = 0.0
	if _base_bottom == INT_UNSET:
		_base_bottom = limit_bottom
	limit_bottom = int(_ground) + _base_bottom
	global_position = target.global_position + Vector2(0, _frame_y)
	reset_smoothing()


## Rooms: the picture stays in them as far as it fits.
func _inside(goal: Vector2, view: Rect2) -> Vector2:
	var half := get_viewport_rect().size / zoom.x * 0.5
	var c := view.get_center()
	limit_bottom = maxi(limit_bottom, int(view.end.y))
	goal.x = c.x if view.size.x <= half.x * 2.0 else clampf(goal.x, view.position.x + half.x, view.end.x - half.x)
	if view.size.y > half.y * 2.0:
		goal.y = clampf(goal.y, view.position.y + half.y, view.end.y - half.y)
	else:
		goal.y = view.end.y - half.y
	return goal


func add_shake(amount: float) -> void:
	_shake = minf(_shake + amount, max_shake)


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real_dt := minf((now - _last_us) / 1_000_000.0, 0.1)
	_last_us = now

	var zg := _goal_zoom()
	var side := -1.0 if MapGen.upside != null else 1.0
	if absf(zoom.x - zg) > 0.001 or signf(zoom.y) != side:
		zoom = Vector2(1.0, side) * lerpf(zoom.x, zg, 1.0 - exp(-2.0 * real_dt))
	if target:
		var facing: float = target.get("facing") if target.get("facing") != null else 1.0
		_look = lerpf(_look, facing * look_ahead, 1.0 - exp(-3.0 * delta))
		var goal := target.global_position + Vector2(_look, _frame_y)
		# High jumps / flying: follow only half the height, so the ground
		# (and the enemies on it) stays on screen. Higher up (sky towers)
		# the camera blends over to following fully.
		# Heights count from the ground around the player (maps go up and down).
		_ground = lerpf(_ground, _floor(), 1.0 - exp(-4.0 * delta))
		# The lower limit (how much is shown below the ground) moves with it.
		if _base_bottom == INT_UNSET:
			_base_bottom = limit_bottom
		var ty: float = target.global_position.y - _ground
		# Down in a cellar or a tunnel the camera may look deeper.
		var down := clampf(ty, 0.0, 260.0) if MapGen.hollow_at(target.global_position.x, target.global_position.y - 40.0) else 0.0
		_down = lerpf(_down, down, 1.0 - exp(-5.0 * delta))
		limit_bottom = int(_ground + _down) + _base_bottom
		if ty < 0.0:
			var k := clampf((-ty - 200.0) / 400.0, 0.0, 1.0)
			goal.y = _ground + lerpf(ty * 0.5 + _frame_y, ty + 20.0, k)
		else:
			goal.y = _ground + minf(ty, 260.0) + _frame_y
			if MapGen.shaft_at(target.global_position.x):
				# Free fall: down with the target, looking ahead.
				goal.y = target.global_position.y + 60.0
				limit_bottom = int(goal.y) + 2000
				global_position.y = lerpf(global_position.y, goal.y, 1.0 - exp(-10.0 * delta))
			elif MapGen.current.has("layered") and ty > 0.0:
				# Falling next to the ground: down with it.
				goal.y = target.global_position.y + _frame_y
				limit_bottom = int(target.global_position.y) + _base_bottom
		var half_w := get_viewport_rect().size.x / zoom.x * 0.5
		if clamp_x.y - clamp_x.x <= half_w * 2.0:
			goal.x = (clamp_x.x + clamp_x.y) * 0.5
		else:
			goal.x = clampf(goal.x, clamp_x.x + half_w, clamp_x.y - half_w)
		var view := MapGen.view_at(target.global_position)
		if view.has_area():
			goal = _inside(goal, view)
		if side < 0.0:
			# The lower limit is of no use in a picture that is turned over.
			goal.y = minf(goal.y, limit_bottom - get_viewport_rect().size.y / zoom.x * 0.5)
			limit_bottom = 10000000
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))

	_shake = maxf(0.0, _shake - 40.0 * real_dt)
	offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake if _shake > 0.0 else Vector2.ZERO
