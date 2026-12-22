extends CanvasLayer
## Small message at the top of the screen when an achievement unlocks. Several
## wait in line. Runs in real time, also in menus and slow motion.

const SHOW_TIME := 3.6
const SLIDE := 0.25
const MAX_WAITING := 4
const SIZE := Vector2(400, 62)
const GOLD := Color(1.0, 0.82, 0.35)

var _queue: Array = []   # [title, text, is an unlock]
var _more := 0
var _t := 0.0
var _last_ms := 0
var _canvas: Control


func _ready() -> void:
	layer = 45
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	visible = false


func note(title: String, text: String, unlock := false) -> void:
	# A flood (first start after an update, big level jumps) ends in one line.
	if _queue.size() >= MAX_WAITING:
		_more += 1
		_queue[-1] = [Lang.t("+%d weitere Errungenschaften") % (_more + 1), "Pausenmenü: Errungenschaften", false]
		return
	_more = 0
	_queue.append([title, text, unlock])
	if _queue.size() == 1:
		_next()


func _next() -> void:
	_t = 0.0
	_last_ms = Time.get_ticks_msec()
	visible = not _queue.is_empty()
	if visible:
		Sfx.play("pick", 1.8)


func _process(_delta: float) -> void:
	if not visible:
		return
	var now := Time.get_ticks_msec()
	_t += minf((now - _last_ms) / 1000.0, 0.1)
	_last_ms = now
	if _t >= SHOW_TIME:
		_queue.pop_front()
		_next()
	_canvas.queue_redraw()


func _on_draw() -> void:
	if _queue.is_empty():
		return
	var e: Array = _queue[0]
	var k := smoothstep(0.0, 1.0, minf(_t, SHOW_TIME - _t) / SLIDE)
	var w := minf(SIZE.x, _canvas.size.x - 20.0)
	var r := Rect2((_canvas.size.x - w) * 0.5, lerpf(-SIZE.y - 4.0, 8.0, k), w, SIZE.y)
	_canvas.draw_rect(r, Color(0.05, 0.05, 0.1, 0.94))
	_canvas.draw_rect(r, GOLD, false, 2.0)
	draw_medal(_canvas, r.position + Vector2(32, SIZE.y * 0.5), true)
	var font := ThemeDB.fallback_font
	var x := r.position.x + 62.0
	var max_w := w - 72.0
	var small := Lang.t("Errungenschaft") + ": " + Lang.t(e[1]) if e[2] else Lang.t(e[1])
	fit_text(_canvas, font, Vector2(x, r.position.y + 27.0), Lang.t(e[0]), 20, max_w, GOLD)
	fit_text(_canvas, font, Vector2(x, r.position.y + 49.0), small, 15, max_w, Color(0.9, 0.92, 1.0))


## Left-aligned text that shrinks until it fits.
static func fit_text(c: CanvasItem, font: Font, pos: Vector2, text: String, size: int, max_w: float, color: Color) -> void:
	while size > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
		size -= 1
	c.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Medal with a four-pointed star; gray while locked.
static func draw_medal(c: CanvasItem, pos: Vector2, got: bool, r := 19.0) -> void:
	var col := GOLD if got else Color(0.4, 0.42, 0.5)
	c.draw_circle(pos, r, Color(col, 0.22))
	c.draw_arc(pos, r, 0.0, TAU, 32, col, 2.0)
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(pos + Vector2.UP.rotated(i * TAU / 8.0) * (r * 0.72 if i % 2 == 0 else r * 0.26))
	c.draw_colored_polygon(pts, col)
