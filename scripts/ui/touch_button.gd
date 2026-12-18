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

var _finger := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * radius * 2.0
	size = custom_minimum_size


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and _contains(touch.position):
			_press(touch.index)
		elif not touch.pressed and touch.index == _finger:
			_release()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _finger and not _contains(drag.position, 1.4):
			_release()
		elif slide_in and _finger == -1 and _contains(drag.position):
			_press(drag.index)


func _contains(screen_pos: Vector2, scale_factor := 1.15) -> bool:
	var center := get_global_rect().get_center()
	return screen_pos.distance_to(center) <= radius * scale_factor


func _press(index: int) -> void:
	_finger = index
	Input.action_press(action)
	queue_redraw()


func _release() -> void:
	_finger = -1
	Input.action_release(action)
	queue_redraw()


func force_release() -> void:
	if _finger != -1:
		_release()


func _notification(what: int) -> void:
	# Never leave an action stuck when hidden or removed.
	if (what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_EXIT_TREE) and _finger != -1:
		_release()


func _draw() -> void:
	var c := size * 0.5
	var pressed := _finger != -1
	draw_circle(c, radius, Color(color, 0.35 if pressed else 0.16))
	draw_arc(c, radius, 0, TAU, 40, Color(color, 0.7 if pressed else 0.45), 3.0)
	# "<" and ">" are drawn as triangles (fonts may lack arrow glyphs).
	if label == "<" or label == ">":
		var d := -1.0 if label == "<" else 1.0
		var r := radius * 0.35
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(d * r, 0), c + Vector2(-d * r * 0.6, -r), c + Vector2(-d * r * 0.6, r),
		]), Color(1, 1, 1, 0.85))
		return
	var font := ThemeDB.fallback_font
	var fs := int(radius * 0.42)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))
