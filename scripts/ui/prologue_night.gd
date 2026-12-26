extends CanvasLayer
## The night after the prologue: the masters leave the temple one by one, then
## the sky tears. Goes on by itself; a tap, J or A shows the next line.

signal finished

const LINE_TIME := 4.2
const HOLD := 2.4
const FADE := 1.0
const WALK_TIME := 3.6
## Who walks past in which line: [line, delay, coat, hair or hat]
const WALKERS := [
	[0, 0.4, Color(0.3, 0.36, 0.47), Color(0.85, 0.85, 0.9)],
	[1, 0.0, Color(0.2, 0.38, 0.26), Color(0.62, 0.55, 0.36)],
	[1, 0.6, Color(0.42, 0.44, 0.5), Color(0.3, 0.45, 0.42)],
	[1, 1.2, Color(0.7, 0.55, 0.3), Color(0.45, 0.3, 0.2)],
]

var _t := 0.0
var _done := false
var _canvas: Control
var _stars: Array[Vector3] = []


func _ready() -> void:
	layer = 22
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 110:
		_stars.append(Vector3(rng.randf(), rng.randf() * 0.62, rng.randf() * TAU))
	Music.play("title", 2.5)


func _length() -> float:
	return FADE + LINE_TIME * PrologueData.NIGHT.size() + HOLD


func _process(delta: float) -> void:
	var before := _t
	_t += delta
	var rift := _line_start(2) + 0.8
	if before < rift and _t >= rift:
		Sfx.play("explosion", 0.5)
	if _t >= _length():
		_finish()
	_canvas.queue_redraw()


func _line_start(i: int) -> float:
	return FADE + LINE_TIME * i


func _finish() -> void:
	if not _done:
		_done = true
		finished.emit()


## The next line, or the end after the last one.
func advance() -> void:
	if _t < 0.5:
		return
	for i in PrologueData.NIGHT.size():
		if _t < _line_start(i):
			_t = _line_start(i)
			return
	_finish()


func _unhandled_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventScreenTouch or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) and event.pressed
	if tap or event.is_action_pressed("attack") or event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		advance()


func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size
	var a := clampf(_t / FADE, 0.0, 1.0)
	var top := Color(0.02, 0.03, 0.09, a)
	var low := Color(0.12, 0.16, 0.26, a)
	_canvas.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vp.x, 0), vp, Vector2(0, vp.y)]), PackedColorArray([top, top, low, low]))
	for s in _stars:
		_canvas.draw_circle(Vector2(s.x * vp.x, s.y * vp.y), 1.4, Color(1, 1, 1, a * (0.35 + 0.35 * sin(_t * 1.5 + s.z))))
	var rift := clampf((_t - _line_start(2) - 0.8) / 1.2, 0.0, 1.0)
	if rift > 0.0:
		_draw_rift(vp, rift)
	# The temple hill
	var ground := vp.y * 0.74
	var dark := Color(0.03, 0.05, 0.06, a)
	for i in 16:
		var x := vp.x * (i + 0.5) / 16.0
		var h := 90.0 + 70.0 * absf(sin(i * 2.4))
		if i in [10, 11, 12]:
			continue   # the gate stands here
		_canvas.draw_colored_polygon(PackedVector2Array([Vector2(x, ground - h), Vector2(x + 46, ground + 4), Vector2(x - 46, ground + 4)]), dark.lightened(0.05))
	var gx := vp.x * 0.72
	for side: float in [-1.0, 1.0]:
		_canvas.draw_rect(Rect2(gx + side * 62.0 - 6.0, ground - 150.0, 12, 152), Color(0.3, 0.09, 0.08, a))
	_canvas.draw_rect(Rect2(gx - 96.0, ground - 164.0, 192, 15), Color(0.3, 0.09, 0.08, a))
	_canvas.draw_rect(Rect2(gx - 74.0, ground - 132.0, 148, 9), Color(0.26, 0.08, 0.07, a))
	_canvas.draw_rect(Rect2(0, ground, vp.x, vp.y - ground), dark)
	for w: Array in WALKERS:
		var k := (_t - _line_start(w[0]) - float(w[1])) / WALK_TIME
		if k > 0.0 and k < 1.0:
			_draw_walker(Vector2(lerpf(vp.x * 0.3, vp.x * 0.74, k), ground), k, w)
	if _t > _line_start(3):
		# The Wacht, alone below it.
		_draw_figure(Vector2(vp.x * 0.42, ground), 0.0, Color(0.32, 0.4, 0.52), Color(0.36, 0.24, 0.16), clampf(_t - _line_start(3), 0.0, 1.0))
	for i in PrologueData.NIGHT.size():
		var la := clampf((_t - _line_start(i)) * 1.5, 0.0, 1.0)
		if la > 0.0:
			_line(Vector2(vp.x * 0.5, vp.y * 0.82 + i * 28.0), Lang.t(PrologueData.NIGHT[i]), vp.x - 40.0, Color(0.93, 0.92, 1.0, la))


func _draw_walker(at: Vector2, k: float, w: Array) -> void:
	_draw_figure(at, _t, w[2], w[3], minf(1.0, minf(k, 1.0 - k) * 8.0))


func _draw_figure(at: Vector2, step: float, coat: Color, hair: Color, a: float) -> void:
	coat = Color(coat.darkened(0.35), a)
	var s := sin(step * 8.0) * 7.0
	_canvas.draw_line(at + Vector2(-2, -22), at + Vector2(-5 + s, 0), coat.darkened(0.3), 6.0)
	_canvas.draw_line(at + Vector2(2, -22), at + Vector2(5 - s, 0), coat.darkened(0.3), 6.0)
	_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -50), at + Vector2(9, -50), at + Vector2(11, -16), at + Vector2(-13, -16)]), coat)
	_canvas.draw_circle(at + Vector2(1, -58), 7.0, Color(0.6, 0.5, 0.45, a))
	_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -58), at + Vector2(9, -61), at + Vector2(0, -71)]), Color(hair.darkened(0.25), a))


func _draw_rift(vp: Vector2, k: float) -> void:
	var pts := PackedVector2Array()
	var jag := [10.0, -26.0, 14.0, -8.0, 30.0, -20.0, 6.0, -30.0, 18.0, -12.0, 24.0, 0.0]
	for i in jag.size():
		var f := i / float(jag.size() - 1)
		if f > k and i > 1:
			break
		pts.append(Vector2(vp.x * (0.2 + 0.5 * f), vp.y * (0.1 + 0.26 * f) + jag[i]))
	# Fine cracks to the sides
	for b: Array in [[2, Vector2(38, 46)], [4, Vector2(-26, 58)], [5, Vector2(64, -34)], [7, Vector2(30, 62)], [9, Vector2(-34, -52)]]:
		if pts.size() > b[0] + 1:
			var from := pts[b[0]]
			_canvas.draw_polyline(PackedVector2Array([from, from + b[1] * Vector2(0.4, 0.62), from + b[1]]), Color(0.75, 0.5, 1.0, 0.7 * k), 2.0)
	for w: Array in [[60.0, 0.08], [30.0, 0.16], [13.0, 0.45]]:
		_canvas.draw_polyline(pts, Color(0.6, 0.3, 1.0, float(w[1]) * k), w[0])
	_canvas.draw_polyline(pts, Color(1, 0.95, 1, k), 4.0)


func _line(at: Vector2, text: String, room: float, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var fs := 20
	while fs > 11 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	var x := at.x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	_canvas.draw_string_outline(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, color.a * 0.8))
	_canvas.draw_string(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
