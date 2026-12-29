extends Control
## Round on-screen button for touch devices. Supports multi-touch: each
## button tracks its own finger, so you can run and attack at the same time.
## It simply presses/releases a normal input action (see game_input.gd).

@export var action := "attack"
@export var label := "ATK"
@export var radius := 60.0
@export var color := Color(1, 1, 1)
## Movement buttons let a finger slide from one to the other.
@export var slide_in := false
## ↑ / ↓: the thumb off-center to the left / right also presses move_left /
## move_right, so one thumb can aim (and fly) diagonally.
@export var side_moves := false

## Optional small text under the label (e.g. the skill on it).
var sub_label := ""
## 0..1: cooldown / charge fill. 1 = ready.
var ready_ratio := 1.0
## Pulsing glow (e.g. U when the Overdrive bar is full).
var glow := false

## Sealed on this stage (SealData): grey. _back: 1 -> 0 after it came back.
var _sealed := false
var _back := 0.0

var _finger := -1
var _side := ""              # move action held through side_moves
var _t := 0.0


func set_state(sub: String, ratio: float, glowing: bool) -> void:
	if sub == sub_label and absf(ratio - ready_ratio) < 0.01 and glowing == glow and not glow:
		return
	sub_label = sub
	ready_ratio = ratio
	glow = glowing
	queue_redraw()


func set_sealed(on: bool, back: float) -> void:
	if on == _sealed and back == _back:
		return
	_sealed = on
	_back = back
	queue_redraw()


func _process(delta: float) -> void:
	if glow:
		_t += delta
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_radius(radius)


func set_radius(r: float) -> void:
	radius = r
	custom_minimum_size = Vector2.ONE * radius * 2.0
	size = custom_minimum_size
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and _contains(touch.position):
			_press(touch.index)
			_update_side(touch.position)
		elif not touch.pressed and touch.index == _finger:
			_release()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _finger and not _contains(drag.position, 1.25 if side_moves else 1.4):
			_release()
		elif drag.index == _finger:
			_update_side(drag.position)
		elif slide_in and _finger == -1 and _contains(drag.position):
			_press(drag.index)
			_update_side(drag.position)


func _contains(screen_pos: Vector2, scale_factor := 1.15) -> bool:
	var center := get_global_rect().get_center()
	return screen_pos.distance_to(center) <= radius * scale_factor


func _press(index: int) -> void:
	_finger = index
	Input.action_press(action)
	queue_redraw()


func _update_side(at: Vector2) -> void:
	if not side_moves:
		return
	var dx := at.x - get_global_rect().get_center().x
	var side := ""
	if absf(dx) > radius * 0.45:
		side = "move_left" if dx < 0.0 else "move_right"
	if side == _side:
		return
	if _side != "":
		Input.action_release(_side)
	_side = side
	if _side != "":
		Input.action_press(_side)
	queue_redraw()


func _release() -> void:
	_finger = -1
	if _side != "":
		Input.action_release(_side)
		_side = ""
	Input.action_release(action)
	queue_redraw()


func force_release() -> void:
	if _finger != -1:
		_release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()
	# Never leave an action stuck when hidden or removed.
	if (what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_EXIT_TREE) and _finger != -1:
		_release()


func _draw() -> void:
	var c := size * 0.5
	if _back > 0.0:
		draw_arc(c, radius + 6.0, 0, TAU, 40, Color(1.0, 0.95, 0.6, _back), 5.0)
	modulate = Color(0.55, 0.55, 0.6, 0.75) if _sealed else Color.WHITE
	if _sealed:
		draw_line(c + Vector2(-0.7, 0.7) * radius, c + Vector2(0.7, -0.7) * radius, Color(0.8, 0.7, 1.0), 4.0)
	var pressed := _finger != -1
	var is_ready := ready_ratio >= 1.0
	if glow:
		draw_circle(c, radius * (1.15 + 0.08 * sin(_t * 8.0)), Color(color, 0.25))
	draw_circle(c, radius, Color(color, 0.4 if pressed else (0.18 if is_ready else 0.08)))
	# Cooldown: arc fills up clockwise until the skill is ready again.
	if not is_ready:
		draw_arc(c, radius - 4.0, -PI / 2, -PI / 2 + TAU * ready_ratio, 32, Color(color, 0.8), 6.0)
	draw_arc(c, radius, 0, TAU, 40, Color(color, 0.75 if pressed else (0.5 if is_ready else 0.25)), 3.0)
	# "<" and ">" are drawn as triangles (fonts may lack arrow glyphs).
	if label == "<" or label == ">":
		var d := -1.0 if label == "<" else 1.0
		var r := radius * 0.35
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(d * r, 0), c + Vector2(-d * r * 0.6, -r), c + Vector2(-d * r * 0.6, r),
		]), Color(1, 1, 1, 0.85))
		return
	if side_moves:
		# Small arrows left and right: slide there for diagonal.
		for d: float in [-1.0, 1.0]:
			var on := _side == ("move_left" if d < 0.0 else "move_right")
			var tip := c + Vector2(d * radius * 0.8, 0)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-d * 8.0, -6.0), tip + Vector2(-d * 8.0, 6.0)]),
				Color(1, 1, 1, 0.95 if on else 0.45))
	var font := ThemeDB.fallback_font
	var text := Lang.t(label)
	var sub := Lang.t(sub_label)
	var fs := int(radius * (0.42 if text.length() > 1 else 0.6))
	var text_col := Color(1, 1, 1, 0.95 if is_ready else 0.45)
	var y := fs * 0.35 - (radius * 0.18 if sub_label != "" else 0.0)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, c + Vector2(-w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.5))
	draw_string(font, c + Vector2(-w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)
	if sub_label != "":
		# Shrink the sub label until it fits the button, so neighbouring
		# buttons' labels never run into each other.
		var max_w := radius * 2.1
		var sfs := 11
		var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		while sw > max_w and sfs > 8:
			sfs -= 1
			sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		var sp := c + Vector2(-minf(sw, max_w) * 0.5, radius * 0.45)
		draw_string_outline(font, sp, sub, HORIZONTAL_ALIGNMENT_LEFT, max_w, sfs, 3, Color(0, 0, 0, 0.7))
		draw_string(font, sp, sub, HORIZONTAL_ALIGNMENT_LEFT, max_w, sfs, Color(1, 1, 1, 0.85 if is_ready else 0.5))
