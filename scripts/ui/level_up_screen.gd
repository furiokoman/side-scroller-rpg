extends CanvasLayer
## Level-up overlay: shows 3 upgrade cards, color-coded by path.
## Works while the game is paused. Pick by tapping/clicking a card,
## pressing 1/2/3, or A/D (arrows) + J/Space/Enter.

signal card_chosen(card: Dictionary)

## Avoids picking a card by accident while mashing (longer on touch,
## where the attack finger may still be on the screen).
var INPUT_DELAY := 0.65 if DisplayServer.is_touchscreen_available() else 0.4

var _cards: Array[Dictionary] = []
var _rects: Array[Rect2] = []
var _selected := 0
var _t := 0.0
var _canvas: Control


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	visible = false


func show_cards(cards: Array[Dictionary]) -> void:
	_cards = cards
	_selected = 0
	_t = 0.0
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or _t < INPUT_DELAY:
		return
	var pick := -1
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: pick = 0
			KEY_2: pick = 1
			KEY_3: pick = 2
			KEY_A, KEY_LEFT: _selected = posmod(_selected - 1, _cards.size())
			KEY_D, KEY_RIGHT: _selected = posmod(_selected + 1, _cards.size())
			KEY_J, KEY_SPACE, KEY_ENTER: pick = _selected
	elif (event is InputEventScreenTouch and event.pressed) or \
			(event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		for i in _rects.size():
			if _rects[i].has_point(event.position):
				pick = i
	if pick >= 0 and pick < _cards.size():
		get_viewport().set_input_as_handled()
		visible = false
		card_chosen.emit(_cards[pick])


func _kind_label(c: Dictionary) -> String:
	match c.kind:
		"passive":
			return "PASSIV"
		"active":
			return "AKTIV · Taste " + str(SkillData.SKILLS[c.skill].slot)
		"modifier":
			return "TECHNIK"
		"evolution":
			return "EVOLUTION · Taste U"
		"fusion":
			return "★ FUSION ★"
	return "HEILUNG"


func _card_color(c: Dictionary) -> Color:
	if c.kind == "fusion":
		var p: Array = c.paths
		return SkillData.PATHS[p[0]].color.lerp(SkillData.PATHS[p[1]].color, 0.5)
	if SkillData.PATHS.has(c.path):
		return SkillData.PATHS[c.path].color
	return Color(0.4, 0.9, 0.5)


func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var appear := clampf(_t / 0.25, 0.0, 1.0)
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.65 * appear))

	var title := "LEVEL UP!  Stufe %d" % GameState.level
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	_canvas.draw_string_outline(font, Vector2((vp.x - tw) * 0.5, 70), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color.BLACK)
	_canvas.draw_string(font, Vector2((vp.x - tw) * 0.5, 70), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1, 0.85, 0.3))

	var n := _cards.size()
	var gap := 24.0
	var w := minf(300.0, (vp.x - 60.0 - gap * (n - 1)) / n)
	var h := minf(360.0, vp.y - 150.0)
	var total := w * n + gap * (n - 1)
	var x0 := (vp.x - total) * 0.5
	var y0 := 100.0 + (1.0 - appear) * 60.0
	_rects.clear()

	for i in n:
		var c: Dictionary = _cards[i]
		var col := _card_color(c)
		var r := Rect2(x0 + i * (w + gap), y0, w, h)
		_rects.append(r)
		var sel := i == _selected
		if sel:
			_canvas.draw_rect(r.grow(6), Color(col, 0.5 + 0.3 * sin(_t * 6.0)))
		_canvas.draw_rect(r, Color(0.1, 0.09, 0.14, 0.97))
		_canvas.draw_rect(Rect2(r.position, Vector2(w, 46)), col)
		if c.kind == "evolution" or c.kind == "fusion":
			# Shiny border for special cards
			_canvas.draw_rect(r, Color(1, 0.9, 0.5, 0.6 + 0.4 * sin(_t * 8.0)), false, 3.0)

		var pad := 14.0
		var inner := w - pad * 2.0
		_canvas.draw_string(font, r.position + Vector2(pad, 30), _kind_label(c), HORIZONTAL_ALIGNMENT_LEFT, inner, 16, Color(0.05, 0.05, 0.08))
		# Number hint for keyboard
		_canvas.draw_string(font, r.position + Vector2(w - 26, 30), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0, 0, 0, 0.6))

		var name_size := 26 if c.kind != "evolution" else 30
		_canvas.draw_multiline_string(font, r.position + Vector2(pad, 86), c.name, HORIZONTAL_ALIGNMENT_LEFT, inner, name_size, 2, Color.WHITE)
		_canvas.draw_multiline_string(font, r.position + Vector2(pad, 160), c.desc, HORIZONTAL_ALIGNMENT_LEFT, inner, 18, 5, Color(0.85, 0.85, 0.9))

		# Footer: path + level
		var footer := ""
		if SkillData.PATHS.has(c.path):
			var p: Dictionary = SkillData.PATHS[c.path]
			footer = "%s (%s)" % [p.short, p.universe]
		elif c.kind == "fusion":
			var ps: Array = c.paths
			footer = "%s + %s" % [SkillData.PATHS[ps[0]].universe, SkillData.PATHS[ps[1]].universe]
		_canvas.draw_string(font, r.position + Vector2(pad, h - 38), footer, HORIZONTAL_ALIGNMENT_LEFT, inner, 15, col.lightened(0.3))
		var have := int(GameState.build.get(c.id, 0))
		if int(c.max) > 1 and c.kind != "heal":
			for k in int(c.max):
				var filled := k < have + 1
				var pr := Rect2(r.position + Vector2(pad + k * 22.0, h - 26), Vector2(16, 10))
				_canvas.draw_rect(pr, col if filled else Color(1, 1, 1, 0.15))
		elif c.kind != "heal":
			_canvas.draw_string(font, r.position + Vector2(pad, h - 14), "NEU", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.9, 0.5))

	var hint := "Karte antippen  ·  1 / 2 / 3  ·  A/D + J"
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_canvas.draw_string(font, Vector2((vp.x - hw) * 0.5, minf(y0 + h + 34, vp.y - 10)), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.6))
