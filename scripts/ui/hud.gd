extends CanvasLayer
## Heads-up display for step 1: hit counter, controls help, rotate hint.
## HP / Energy / Overdrive bars arrive in step 2.

var _hits := 0
var _hit_timer := 0.0
var _pop := 0.0
var _canvas: Control


func _ready() -> void:
	layer = 5
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)


## Called by main.gd whenever the player lands a hit.
func register_hit(_damage: int, _crit: bool) -> void:
	_hits += 1
	_hit_timer = 1.6
	_pop = 1.0


func _process(delta: float) -> void:
	_hit_timer -= delta
	if _hit_timer <= 0.0:
		_hits = 0
	_pop = maxf(0.0, _pop - delta * 6.0)
	_canvas.queue_redraw()


func _on_draw() -> void:
	var font := ThemeDB.fallback_font
	var vp := _canvas.get_viewport_rect().size

	# Combo counter (right side)
	if _hits >= 2:
		var size := int(46 + _pop * 14)
		var text := "%d HITS" % _hits
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var p := Vector2(vp.x - w - 40, 110)
		var a := clampf(_hit_timer * 2.0, 0.0, 1.0)
		_canvas.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0, 0, 0, a))
		_canvas.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 0.8, 0.3, a))

	# Controls help (keyboard only)
	if not DisplayServer.is_touchscreen_available():
		var lines := [
			"A/D oder Pfeile: Laufen    W/Leertaste: Springen (2x)",
			"Shift: Dash    J/Linksklick: 3er-Kombo    R: Neustart",
		]
		for i in lines.size():
			var pos := Vector2(20, 30 + i * 22)
			_canvas.draw_string_outline(font, pos, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.6))
			_canvas.draw_string(font, pos, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.75))

	# Portrait phone: ask to rotate
	if vp.y > vp.x:
		_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.8))
		var msg := "Bitte Handy quer halten"
		var fs := 40
		var w2 := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_canvas.draw_string(font, Vector2((vp.x - w2) * 0.5, vp.y * 0.5), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
