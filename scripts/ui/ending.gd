extends CanvasLayer
## The ending after stage 20: closing scenes, credits, statistics. After it
## the story goes on as "Die Ewige Wacht". Also opened again from the
## Chronik. Covers everything and keeps all input to itself; the texts are in
## data/ending_data.gd.
##   tap / J / A : next line, next page
##   Esc / B     : skip to the statistics

## Statistics confirmed. replay = opened from the Chronik.
signal finished(replay: bool)

const LINE_GAP := 2.6        # seconds between two lines of a scene
const SCENE_HOLD := 5.0      # ... a finished scene stays before it moves on
const FADE := 0.8
const SCROLL := 62.0         # credits, pixels per second
const SCROLL_FAST := 420.0
## One tap can arrive twice (touch + mouse).
const TAP_GUARD := 0.25

const TITLE_SIZE := 64
const HEAD_SIZE := 19
const LINE_SIZE := 27

var page := ""               # "" (closed), "scenes", "credits", "stats"
var replay := false
var _scene := 0
var _t := 0.0                # seconds on this scene / page
var _clock := 0.0
var _scroll := 0.0
var _fast := false           # credits: button held
var _guard := 0.0
var _canvas: Control
var _stars: Array[Vector3] = []   # x, y (0..1), phase
var _buttons := {}           # id -> Rect2


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20
	for i in 150:
		_stars.append(Vector3(rng.randf(), rng.randf() * 0.7, rng.randf() * TAU))


func is_open() -> bool:
	return page != ""


func open(as_replay := false) -> void:
	replay = as_replay
	visible = true
	_scene = 0
	_show_page("scenes")
	Music.play("title", 2.5)


func close() -> void:
	page = ""
	visible = false
	_buttons.clear()


func _show_page(p: String) -> void:
	page = p
	_t = 0.0
	_scroll = 0.0
	_fast = false
	_guard = TAP_GUARD


func _process(delta: float) -> void:
	if not is_open():
		return
	_t += delta
	_clock += delta
	_guard = maxf(0.0, _guard - delta)
	if page == "scenes" and _t > _scene_length():
		_next_scene()
	elif page == "credits":
		_scroll += delta * (SCROLL_FAST if _fast else SCROLL)
		if _scroll > _credits_height() + _canvas.get_viewport_rect().size.y / _scale():
			_show_page("stats")
	_canvas.queue_redraw()


## Seconds until all lines of the scene are there / until it moves on.
func _lines_done() -> float:
	return FADE + LINE_GAP * (EndingData.SCENES[_scene].lines.size() - 1) + FADE


func _scene_length() -> float:
	return _lines_done() + SCENE_HOLD


func _next_scene() -> void:
	if _scene + 1 < EndingData.SCENES.size():
		_scene += 1
		_show_page("scenes")
	else:
		_show_page("credits")


## Tap or confirm: first shows the whole scene, then goes on.
func advance() -> void:
	if _guard > 0.0:
		return
	_guard = TAP_GUARD
	match page:
		"scenes":
			if _t < _lines_done():
				_t = _lines_done()
			else:
				_next_scene()
		"credits":
			_fast = true
		"stats":
			_finish()


func skip() -> void:
	if _guard > 0.0:
		return
	if page == "stats":
		if replay:
			_finish()
	else:
		_show_page("stats")


## In co-op only the host starts the next stage; guests stay on this page.
func _finish() -> void:
	if not replay and Net.is_guest():
		return
	Sfx.play("pick", 1.0)
	finished.emit(replay)


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	# The sound key works everywhere; everything else stays here.
	if event.is_action_pressed("mute"):
		Sfx.toggle_mute()
	get_viewport().set_input_as_handled()
	var tap := Vector2(-1, -1)
	var released := false
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		if event.pressed:
			tap = event.position / _scale()
		else:
			released = true
	if tap.x >= 0.0:
		if _buttons.has("skip") and _buttons["skip"].grow(8).has_point(tap):
			skip()
		elif page != "stats" or _buttons.get("go", Rect2()).grow(8).has_point(tap):
			advance()
	elif event.is_action_pressed("pause"):
		skip()
	elif event.is_action_pressed("attack") or event.is_action_pressed("jump") \
			or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ENTER):
		advance()
	elif released or (event is InputEventKey and not event.pressed):
		_fast = false


## Menu command from the controller (core/gamepad.gd).
func pad_command(cmd: String) -> void:
	match cmd:
		"ok", "start":
			if page == "credits" and _fast:
				_fast = false   # no release event here: press again to slow down
			else:
				advance()
		"back":
			skip()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _text(pos: Vector2, text: String, size: int, color: Color, outline := 5) -> void:
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	var p := pos - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5, 0)
	if outline > 0:
		_canvas.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, color.a * 0.8))
	_canvas.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## The pages are laid out for at least 1280 x 720. With bigger texts (options)
## the layout is smaller than that, so everything is drawn scaled down.
func _scale() -> float:
	var vp := _canvas.get_viewport_rect().size
	return minf(1.0, minf(vp.x / 1280.0, vp.y / 720.0))


func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size / _scale()
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _scale())
	_buttons.clear()
	match page:
		"scenes":
			_draw_scene(vp)
		"credits":
			_draw_credits(vp)
		"stats":
			_draw_stats(vp)
	if page in ["scenes", "credits"]:
		var label := Lang.t("Überspringen")
		if Gamepad.active:
			label += "  (%s)" % Gamepad.command_label("back")
		elif not GameInput.touch_ui():
			label += "  (Esc)"
		_button("skip", Rect2(vp.x - 216.0, 18.0, 198.0, 42.0), label, Color(0.7, 0.75, 0.95), 17)


func _button(id: String, r: Rect2, label: String, color: Color, size := 22) -> void:
	_buttons[id] = r
	_canvas.draw_rect(r, Color(color, 0.2))
	_canvas.draw_rect(r, Color(color, 0.8), false, 2.0)
	_text(Vector2(r.get_center().x, r.get_center().y + size * 0.36), label, size, Color.WHITE, 4)


func _draw_scene(vp: Vector2) -> void:
	var scene: Dictionary = EndingData.SCENES[_scene]
	_sky(vp)
	match String(scene.art):
		"rift":
			_art_rift(vp)
		"souls":
			_art_souls(vp)
		"fires":
			_art_fires(vp)
		"lihin":
			_art_lihin(vp)
		"watch":
			_art_watch(vp)
	# Lines on a dark band at the bottom
	var lines: Array = scene.lines
	_canvas.draw_rect(Rect2(0, vp.y - 176.0, vp.x, 176.0), Color(0.01, 0.01, 0.04, 0.72))
	for i in lines.size():
		var a := clampf((_t - LINE_GAP * i) / FADE, 0.0, 1.0)
		_text(Vector2(vp.x * 0.5, vp.y - 126.0 + i * 42.0), lines[i], 25, Color(0.95, 0.93, 1.0, a))
	# Fade from and to black
	var dark := maxf(1.0 - _t / FADE, 1.0 - (_scene_length() - _t) / FADE)
	if dark > 0.0:
		_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, clampf(dark, 0.0, 1.0)))


## How far into its scenes the ending is: more stars with every picture.
func _sky(vp: Vector2, stars := -1) -> void:
	var top := Color(0.02, 0.02, 0.09)
	var low := Color(0.13, 0.12, 0.3)
	_canvas.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vp.x, 0), vp, Vector2(0, vp.y)]), PackedColorArray([top, top, low, low]))
	var n := stars if stars >= 0 else mini(_stars.size(), 30 + 35 * _scene)
	for i in n:
		var s := _stars[i]
		var a := 0.55 + 0.35 * sin(_clock * 1.3 + s.z)
		if _scene == 0 and page == "scenes":
			a *= clampf((_t - LINE_GAP - i * 0.12) / FADE, 0.0, 1.0)   # one after another
		_canvas.draw_circle(Vector2(s.x * vp.x, s.y * vp.y), 1.2 + 1.3 * fposmod(s.z, 1.0), Color(0.9, 0.93, 1.0, a))


func _hills(vp: Vector2, base: float, height: float, color: Color, shift: float) -> void:
	var pts := PackedVector2Array([Vector2(0, vp.y)])
	for i in 33:
		var x := vp.x * i / 32.0
		pts.append(Vector2(x, _hill_y(vp, base, height, shift, x)))
	pts.append(vp)
	_canvas.draw_colored_polygon(pts, color)


func _hill_y(vp: Vector2, base: float, height: float, shift: float, x: float) -> float:
	var k := x / vp.x * TAU
	return vp.y * base - height * (0.5 + 0.3 * sin(k + shift) + 0.2 * sin(k * 2.3 + shift * 1.7))


func _fire(p: Vector2, s: float) -> void:
	var f := 0.9 + 0.1 * sin(_clock * 7.0 + p.x)
	for i in 4:
		_canvas.draw_circle(p + Vector2(0, -14.0 * s), (58.0 - i * 13.0) * s * f, Color(1.0, 0.55, 0.2, 0.07 + 0.03 * i))
	_canvas.draw_rect(Rect2(p + Vector2(-13, -4) * s, Vector2(26, 8) * s), Color(0.1, 0.08, 0.12))
	for i in 3:
		var x := (i - 1) * 7.0 * s
		var h := (30.0 if i == 1 else 19.0) * s * (0.88 + 0.12 * sin(_clock * 9.0 + i * 2.0 + p.x))
		_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(x - 7 * s, -3 * s), p + Vector2(x + 7 * s, -3 * s), p + Vector2(x, -h)]), Color(1.0, 0.6, 0.2))
	_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -3) * s, p + Vector2(5, -3) * s, p + Vector2(0, -17) * s]), Color(1.0, 0.92, 0.6))


## Small cloaked silhouette; p = feet.
func _figure(p: Vector2, s: float, color: Color, accent: Color, sword := false) -> void:
	var sway := sin(_clock * 1.6 + p.x) * 3.0 * s
	_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -44) * s, p + Vector2(6, -44) * s,
		p + Vector2(12, 0) * s, p + Vector2(-13 * s - sway, 0)]), color)
	_canvas.draw_circle(p + Vector2(0, -52) * s, 9.0 * s, color)
	# Scarf in the wind
	_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -45) * s, p + Vector2(-5, -39) * s, p + Vector2(-31 * s, -41 * s + sway)]), accent)
	if sword:
		_canvas.draw_line(p + Vector2(12, -30) * s, p + Vector2(20, 0) * s, Color(0.8, 0.85, 0.95), 2.5 * s)


func _art_rift(vp: Vector2) -> void:
	# The rift narrows to a line and goes out.
	var open_w := 1.0 - smoothstep(0.0, 5.5, _t)
	var c := Vector2(vp.x * 0.5, vp.y * 0.3)
	if open_w > 0.0:
		var half := vp.y * 0.25
		for i in 3:
			var w := (90.0 - i * 26.0) * open_w + 3.0 * (3 - i)
			var pts := PackedVector2Array()
			for k in 9:
				var v := k / 8.0 * 2.0 - 1.0
				pts.append(c + Vector2(w * (1.0 - v * v) + 7.0 * sin(k * 2.4) * open_w, v * half))
			for k in range(7, 0, -1):
				var v := k / 8.0 * 2.0 - 1.0
				pts.append(c + Vector2(-w * (1.0 - v * v) + 7.0 * sin(k * 3.1) * open_w, v * half))
			_canvas.draw_colored_polygon(pts, [Color(0.5, 0.25, 0.85, 0.25), Color(0.7, 0.5, 1.0, 0.5), Color(0.03, 0.0, 0.08)][i] * Color(1, 1, 1, minf(1.0, open_w * 4.0)))
	_hills(vp, 0.72, 90.0, Color(0.08, 0.07, 0.17), 0.6)
	_hills(vp, 0.8, 70.0, Color(0.04, 0.035, 0.1), 2.8)
	for i in 5:
		var x := vp.x * (0.42 + 0.05 * i)
		_figure(Vector2(x, _hill_y(vp, 0.8, 70.0, 2.8, x) + 3.0), 0.75, Color(0.015, 0.01, 0.04), SkillData.PATHS[SkillData.PATHS.keys()[i]].color.darkened(0.25), i == 0)


func _art_souls(vp: Vector2) -> void:
	_hills(vp, 0.76, 60.0, Color(0.05, 0.045, 0.12), 1.4)
	for i in 5:
		var x := vp.x * (0.18 + 0.16 * i)
		var y := _hill_y(vp, 0.76, 60.0, 1.4, x) + 8.0
		var col: Color = SkillData.PATHS[SkillData.PATHS.keys()[i]].color
		_canvas.draw_circle(Vector2(x, y - 50.0), 74.0, Color(col, 0.07))
		var stone := PackedVector2Array([Vector2(x - 24, y), Vector2(x - 19, y - 82), Vector2(x, y - 106), Vector2(x + 19, y - 82), Vector2(x + 24, y)])
		_canvas.draw_colored_polygon(stone, Color(0.17, 0.16, 0.27))
		_canvas.draw_polyline(PackedVector2Array([Vector2(x - 4, y - 84), Vector2(x + 5, y - 58), Vector2(x - 5, y - 36), Vector2(x + 3, y - 10)]), Color(col, 0.9), 3.0)
	# One light after the other leaves the stones.
	for i in 36:
		var s := _stars[i]
		var age := _t * 0.55 - i * 0.13
		if age <= 0.0:
			continue
		var x0 := vp.x * (0.18 + 0.16 * (i % 5))
		var p := Vector2(x0 + sin(age * 1.5 + s.z) * (12.0 + age * 14.0), vp.y * 0.66 - age * 70.0)
		var a := clampf(age * 2.0, 0.0, 1.0) * clampf(p.y / 90.0, 0.0, 1.0)
		_canvas.draw_circle(p, 11.0, Color(1.0, 0.92, 0.7, 0.16 * a))
		_canvas.draw_circle(p, 3.6, Color(1.0, 0.96, 0.85, a))


func _art_fires(vp: Vector2) -> void:
	_hills(vp, 0.6, 110.0, Color(0.1, 0.09, 0.21), 0.2)
	_hills(vp, 0.77, 70.0, Color(0.05, 0.045, 0.12), 3.4)
	for i in 4:
		var x := vp.x * (0.17 + 0.22 * i)
		var y := _hill_y(vp, 0.77, 70.0, 3.4, x) + 4.0
		var ink := Color(0.02, 0.015, 0.05)
		match i:
			0:   # village
				for k in 2:
					var hx := x - 110.0 + k * 52.0
					_canvas.draw_rect(Rect2(hx, y - 32, 40, 40), ink)
					_canvas.draw_colored_polygon(PackedVector2Array([Vector2(hx - 7, y - 32), Vector2(hx + 47, y - 32), Vector2(hx + 20, y - 58)]), ink)
					_canvas.draw_rect(Rect2(hx + 15, y - 20, 10, 11), Color(1.0, 0.8, 0.4, 0.8))
			1:   # lighthouse
				_canvas.draw_colored_polygon(PackedVector2Array([Vector2(x - 84, y + 8), Vector2(x - 46, y + 8), Vector2(x - 54, y - 104), Vector2(x - 76, y - 104)]), ink)
				_canvas.draw_rect(Rect2(x - 75, y - 124, 20, 20), Color(1.0, 0.85, 0.5, 0.85))
				_canvas.draw_colored_polygon(PackedVector2Array([Vector2(x - 82, y - 124), Vector2(x - 48, y - 124), Vector2(x - 65, y - 142)]), ink)
			2:   # desert fortress
				_canvas.draw_rect(Rect2(x - 118, y - 60, 80, 70), ink)
				for k in 3:
					_canvas.draw_rect(Rect2(x - 118 + k * 30, y - 74, 20, 16), ink)
			3:   # pines
				for k in 3:
					var tx := x - 118.0 + k * 34.0
					var th := 112.0 - 24.0 * (k % 2)
					_canvas.draw_colored_polygon(PackedVector2Array([Vector2(tx - 19, y + 10), Vector2(tx + 19, y + 10), Vector2(tx, y - th)]), ink)
		_fire(Vector2(x, y), 1.0)
		_figure(Vector2(x + 48.0, y + 2.0), 0.95, ink, Color(0.86, 0.88, 1.0) if i == 0 else SkillData.PATHS[["sword", "power", "energy", "technique"][i]].color.darkened(0.15))   # Lihin, Korrag, Sarukh, Ren
	# The fifth one, high up at the seal
	var rock := Vector2(vp.x * 0.5, vp.y * 0.3)
	_canvas.draw_arc(rock + Vector2(0, -40), 96.0, 0.0, TAU, 48, Color(SkillData.PATHS.shadow.color, 0.35), 3.0)
	_canvas.draw_colored_polygon(PackedVector2Array([rock + Vector2(-92, 0), rock + Vector2(92, 0), rock + Vector2(34, 34), rock + Vector2(-6, 58), rock + Vector2(-48, 28)]), Color(0.02, 0.015, 0.05))
	_fire(rock, 0.8)
	_figure(rock + Vector2(46, 2), 0.8, Color(0.02, 0.015, 0.05), Color(0.85, 0.25, 0.3), true)


func _art_lihin(vp: Vector2) -> void:
	var moon := Vector2(vp.x * 0.68, vp.y * 0.25)
	_canvas.draw_circle(moon, 88.0, Color(0.9, 0.92, 1.0, 0.06))
	_canvas.draw_circle(moon, 54.0, Color(0.93, 0.94, 1.0))
	_hills(vp, 0.68, 120.0, Color(0.08, 0.075, 0.18), 5.0)
	# The slope she sits on
	var ink := Color(0.03, 0.03, 0.08)
	_canvas.draw_colored_polygon(PackedVector2Array([Vector2(0, vp.y * 0.52), Vector2(vp.x * 0.3, vp.y * 0.6), Vector2(vp.x * 0.66, vp.y * 0.74), Vector2(vp.x, vp.y * 0.79), vp, Vector2(0, vp.y)]), ink)
	# The rebuilt roofs of Ascheheim
	for k in 3:
		var h := Vector2(vp.x * (0.06 + 0.085 * k), vp.y * (0.535 + 0.02 * k))
		_canvas.draw_rect(Rect2(h.x - 30, h.y - 42, 60, 60), ink)
		_canvas.draw_colored_polygon(PackedVector2Array([h + Vector2(-42, -42), h + Vector2(42, -42), h + Vector2(0, -78)]), ink)
		_canvas.draw_rect(Rect2(h.x - 7, h.y - 26, 14, 15), Color(1.0, 0.8, 0.4, 0.8))
	_fire(Vector2(vp.x * 0.56, vp.y * 0.71), 1.0)
	# Lihin, sitting, long pale hair in the wind
	var p := Vector2(vp.x * 0.45, vp.y * 0.655)
	var pale := Color(0.86, 0.88, 1.0)
	var sway := sin(_clock * 1.4) * 5.0
	_canvas.draw_circle(p + Vector2(2, -46), 84.0, Color(0.8, 0.85, 1.0, 0.06))
	_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -72), p + Vector2(4, -80), p + Vector2(-20, -30), p + Vector2(-62 - sway, -22 + sway)]), pale.darkened(0.12))
	_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -56), p + Vector2(8, -56), p + Vector2(18, -10), p + Vector2(56, 2), p + Vector2(54, 14), p + Vector2(-20, 8)]), Color(0.5, 0.52, 0.76))
	_canvas.draw_circle(p + Vector2(3, -69), 13.0, pale)
	# Grass
	for i in 40:
		var x := vp.x * (0.3 + 0.35 * i / 40.0)
		var y := vp.y * lerpf(0.6, 0.74, float(i) / 40.0 * 0.97) + 2.0
		_canvas.draw_line(Vector2(x, y), Vector2(x + 4.0 + sin(_clock * 1.6 + i) * 3.0, y - 9.0 - (i % 3) * 3.0), Color(0.09, 0.11, 0.18), 2.0)


func _art_watch(vp: Vector2) -> void:
	# The seal: a quiet ring of light with the five path colors, and the
	# fifth fire below it.
	var c := Vector2(vp.x * 0.5, vp.y * 0.36)
	var r := vp.y * 0.24
	_canvas.draw_circle(c, r, Color(0.02, 0.0, 0.06, 0.75))
	for i in 5:
		var col: Color = SkillData.PATHS[SkillData.PATHS.keys()[i]].color
		var a0 := _clock * 0.12 + i * TAU / 5.0
		_canvas.draw_arc(c, r, a0, a0 + TAU / 5.0 - 0.08, 28, Color(col, 0.25), 14.0)
		_canvas.draw_arc(c, r, a0, a0 + TAU / 5.0 - 0.08, 28, col.lightened(0.3), 3.5)
	_hills(vp, 0.78, 60.0, Color(0.035, 0.03, 0.09), 4.6)
	var at := Vector2(c.x, _hill_y(vp, 0.78, 60.0, 4.6, c.x) + 4.0)
	_canvas.draw_circle(at + Vector2(0, -50), 95.0, Color(0.7, 0.75, 1.0, 0.07))
	_figure(at, 1.7, Color(0.015, 0.01, 0.04), Color(0.85, 0.25, 0.3), true)


func _credits_height() -> float:
	var h := 190.0
	for block: Array in EndingData.CREDITS:
		h += 40.0 + 38.0 * block[1].size() + 34.0
	return h


func _draw_credits(vp: Vector2) -> void:
	_sky(vp, _stars.size())
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.35))
	var y := vp.y + 70.0 - _scroll
	_text(Vector2(vp.x * 0.5, y), String(ProjectSettings.get_setting("application/config/name")).to_upper(), TITLE_SIZE, Color(1.0, 0.85, 0.35), 10)
	_text(Vector2(vp.x * 0.5, y + 44.0), "Der Riss der Leere", 24, Color(0.9, 0.9, 1.0))
	y += 120.0
	for block: Array in EndingData.CREDITS:
		_text(Vector2(vp.x * 0.5, y + 22.0), block[0], HEAD_SIZE, Color(0.7, 0.8, 1.0))
		y += 40.0
		for line: String in block[1]:
			_text(Vector2(vp.x * 0.5, y + 20.0), line, LINE_SIZE, Color.WHITE)
			y += 38.0
		y += 34.0


## [label, value] pairs of the statistics page.
func _stat_rows() -> Array:
	var s: Dictionary = GameState.stats
	var best := ""
	var best_l := 0
	for id: String in GameState.disciplines():
		if GameState.prof_level(id) > best_l:
			best = id
			best_l = GameState.prof_level(id)
	var rows := [
		["Spielzeit", time_text(float(s.time))],
		["Besiegte Gegner", str(int(s.kills))],
		["Besiegte Bosse", str(int(s.bosses))],
		["Niederlagen", str(int(s.deaths))],
		["Längste Trefferserie", str(int(s.combo))],
		["Level", str(GameState.level)],
		["Runs", str(GameState.runs)],
		["Erinnerungssplitter", "%d / %d" % [GameState.memories.size(), StoryData.memory_total()]],
	]
	if best != "":
		rows.append(["Höchste Meisterung", "%s %d" % [MasteryData.discipline_name(best, best_l), best_l]])
	return rows


static func time_text(seconds: float) -> String:
	var m := int(seconds / 60.0)
	return Lang.t("%d Std. %d Min.") % [m / 60, m % 60] if m >= 60 else Lang.t("%d Min.") % m


func _draw_stats(vp: Vector2) -> void:
	_sky(vp, _stars.size())
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.45))
	_text(Vector2(vp.x * 0.5, 84), "DAS SIEGEL HÄLT", 48, Color(1.0, 0.85, 0.4), 9)
	_text(Vector2(vp.x * 0.5, 120), "Die Statistik dieser Wacht", 21, Color(0.9, 0.9, 1.0))
	var font := ThemeDB.fallback_font
	var w := 620.0
	var x := vp.x * 0.5 - w * 0.5
	var rows := _stat_rows()
	for i in rows.size():
		var y := 146.0 + i * 43.0
		_canvas.draw_rect(Rect2(x, y, w, 38), Color(0.55, 0.65, 1.0, 0.11))
		_canvas.draw_string(font, Vector2(x + 18.0, y + 27.0), Lang.t(rows[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(0.82, 0.86, 1.0))
		var vw := font.get_string_size(rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		_canvas.draw_string(font, Vector2(x + w - 18.0 - vw, y + 27.0), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	var y2 := 146.0 + rows.size() * 43.0 + 20.0
	if GameState.stats.get("late", false):
		_text(Vector2(vp.x * 0.5, y2), "Zeit, Gegner, Bosse, Niederlagen und Serie zählen erst seit dem Update mit dem Ende.", 15, Color(0.8, 0.85, 1.0, 0.75), 3)
	var by := vp.y - 74.0
	if replay:
		_button("go", Rect2(vp.x * 0.5 - 120.0, by, 240, 54), "Zurück", Color(0.6, 0.8, 1.0))
		return
	_text(Vector2(vp.x * 0.5, by - 18.0), "Die Geschichte ist erzählt. Die Ewige Wacht beginnt.", 20, Color(0.95, 0.9, 0.75))
	if Net.is_guest():
		_text(Vector2(vp.x * 0.5, by + 32.0), "Der Gastgeber startet die nächste Stage", 21, Color.WHITE)
	else:
		_button("go", Rect2(vp.x * 0.5 - 170.0, by, 340, 54), "Weiter zur Ewigen Wacht", Color(0.4, 1.0, 0.6))
