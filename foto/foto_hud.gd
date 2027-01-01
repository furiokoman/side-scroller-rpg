extends CanvasLayer
## Life, energy, how many are left, the touch buttons and the end card.

const TouchButton := preload("res://scripts/ui/touch_button.gd")
const BUTTONS := [
	["attack", "ATK", 54.0, Vector2(-80, -84)],
	["jump", "JUMP", 40.0, Vector2(-194, -56)],
	["dash", "DASH", 34.0, Vector2(-188, -150)],
	["skill_1", "1", 38.0, Vector2(-82, -196)],
	["guard", "BLOCK", 30.0, Vector2(-284, -48)],
]
const MOVE := [["move_left", "<", 52.0, Vector2(74, -78)], ["move_right", ">", 52.0, Vector2(196, -78)]]

var game: Node
var _bars := Control.new()
var _touch := Control.new()
var _buttons: Array = []
var _hp := 1.0
var _t := 0.0
var _card: Control


func _ready() -> void:
	layer = 5
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for c: Control in [_bars, _touch]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_bars.draw.connect(_draw_bars)
	for d: Array in BUTTONS + MOVE:
		var b := TouchButton.new()
		b.action = d[0]
		b.label = d[1]
		b.radius = d[2]
		b.color = Color(1.0, 0.93, 0.84)
		b.slide_in = d in MOVE
		b.set_meta("at", d[3])
		_touch.add_child(b)
		_buttons.append(b)
	_touch.visible = GameInput.touch_ui()
	get_viewport().size_changed.connect(_lay)
	_lay.call_deferred()


func _lay() -> void:
	var vp := get_viewport().get_visible_rect().size
	for b: Control in _buttons:
		var at: Vector2 = b.get_meta("at")
		b.position = Vector2(vp.x if at.x < 0.0 else 0.0, vp.y) + at - b.size * 0.5


func _process(delta: float) -> void:
	_t += delta
	_hp = lerpf(_hp, game.player.hp / game.player.stats.max_hp, 1.0 - exp(-10.0 * delta))
	for b: Control in _buttons:
		if b.action == "skill_1":
			var sk: Node = game.player.skills
			b.set_state("Leerenschnitt", fposmod(sk.charge_t, 1.0) if sk.charge_t >= 0.0 else sk.ready_ratio("getsuga"), false)
	_bars.queue_redraw()


func _draw_bars() -> void:
	var vp := _bars.size
	var f := ThemeDB.fallback_font
	var at := Vector2(26, 26)
	for b: Array in [[_hp, Color(0.72, 0.16, 0.1), 9.0], [game.player.energy / game.player.stats.max_energy, Color(0.42, 0.3, 0.82), 5.0]]:
		_bars.draw_rect(Rect2(at - Vector2(1, 1), Vector2(232, b[2] + 2.0)), Color(0, 0, 0, 0.55))
		_bars.draw_rect(Rect2(at, Vector2(230.0 * clampf(b[0], 0.0, 1.0), b[2])), b[1])
		_bars.draw_rect(Rect2(at, Vector2(230.0 * clampf(b[0], 0.0, 1.0), 2.0)), Color(1, 1, 1, 0.18))
		at.y += b[2] + 5.0
	_text(f, Vector2(vp.x - 250, 36), "Foto-Teststück  ·  noch %d Gegner" % game.left, 14, 0.75, HORIZONTAL_ALIGNMENT_RIGHT, 226)
	if _t < 9.0:
		var a := clampf(minf(_t, 9.0 - _t), 0.0, 1.0)
		var s := "A / D laufen · Leertaste springen · Shift Dash · J Schwert · K Leerenschnitt (halten lädt auf) · E Blocken"
		if _touch.visible:
			s = "1 = Leerenschnitt, halten lädt ihn auf"
		_text(f, Vector2(0, vp.y * 0.2), s, 16, 0.9 * a, HORIZONTAL_ALIGNMENT_CENTER, vp.x)


func _text(f: Font, at: Vector2, s: String, fs: int, a: float, al: HorizontalAlignment, w: float) -> void:
	_bars.draw_string_outline(f, at, s, al, w, fs, 5, Color(0, 0, 0, 0.6 * a))
	_bars.draw_string(f, at, s, al, w, fs, Color(0.96, 0.91, 0.85, a))


func end(won: bool) -> void:
	if _card:
		return
	_touch.visible = false
	_card = ColorRect.new()
	_card.color = Color(0.03, 0.02, 0.02, 0.0)
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_card)
	create_tween().tween_property(_card, "color:a", 0.66, 0.6)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	_card.add_child(box)
	for l: Array in [["Ende des Teststücks" if won else "Besiegt", 34], ["So könnte das ganze Spiel aussehen." if won else "Gleich noch einmal?", 17]]:
		var t := Label.new()
		t.text = l[0]
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", l[1])
		t.add_theme_color_override("font_color", Color(0.96, 0.9, 0.83))
		box.add_child(t)
	var b := Button.new()
	b.text = "  Noch einmal spielen  "
	b.add_theme_font_size_override("font_size", 20)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(260, 52)
	b.pressed.connect(func() -> void: game.again())
	box.add_child(b)
	b.grab_focus()
