extends RefCounted
## Screen "Schwierigkeit": asked once before a new game starts
## (main.gd, _with_difficulty). Picking a row only marks it, a second button
## starts: the choice can't be changed later. Drawn on the menu's canvas; its
## buttons begin with "diff_", so menu_layer.gd hands their presses to press().

var _menu: CanvasLayer      # menu_layer.gd: _text, _button, signals
var _sel := DifficultyData.NORMAL


func _init(menu: CanvasLayer) -> void:
	_menu = menu


func opened() -> void:
	_sel = DifficultyData.NORMAL


## Keyboard: W / S pick, Enter / J / Leertaste start, Esc goes back.
func key_choice(event: InputEvent) -> String:
	if event.is_action_pressed("pause"):
		return "diff_back"
	if event is InputEventKey and event.pressed and not event.echo:
		var ids := DifficultyData.LEVELS.keys()
		match event.physical_keycode:
			KEY_UP, KEY_W:
				return "diff_" + ids[wrapi(ids.find(_sel) - 1, 0, ids.size())]
			KEY_DOWN, KEY_S:
				return "diff_" + ids[wrapi(ids.find(_sel) + 1, 0, ids.size())]
			KEY_ENTER, KEY_KP_ENTER:
				return "diff_go"
		if event.is_action_pressed("attack") or event.is_action_pressed("jump"):
			return "diff_go"
	return ""


func press(id: String) -> void:
	match id:
		"diff_back":
			_menu.open("title")
		"diff_go":
			_menu.difficulty_chosen.emit(_sel)
		_:
			_sel = id.trim_prefix("diff_")
			_menu._focus = "diff_go" if Gamepad.active else ""


func draw(canvas: Control, vp: Vector2) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.93))
	var tight := vp.y < 620.0
	_menu._text(Vector2(vp.x * 0.5, 38 if tight else 64), "SCHWIERIGKEIT", 28 if tight else 40, Color(1, 0.85, 0.4), 8)
	_menu._text(Vector2(vp.x * 0.5, 62 if tight else 98), "Gilt für diesen Spielstand und lässt sich später nicht mehr ändern.", 16, Color(1.0, 0.8, 0.5), 3)
	var ids := DifficultyData.LEVELS.keys()
	var top := 76.0 if tight else 124.0
	var bottom := vp.y - (66.0 if tight else 100.0)
	var gap := 8.0
	var h := minf((bottom - top) / ids.size() - gap, 96.0)
	var w := minf(vp.x - 40.0, 760.0)
	for i in ids.size():
		var info: Dictionary = DifficultyData.LEVELS[ids[i]]
		var on: bool = ids[i] == _sel
		var c: Color = info.color
		var r := Rect2(vp.x * 0.5 - w * 0.5, top + (h + gap) * i, w, h)
		_menu._buttons["diff_" + ids[i]] = r
		canvas.draw_rect(r, Color(c, 0.3 if on else 0.08))
		canvas.draw_rect(Rect2(r.position, Vector2(6, h)), c)
		canvas.draw_rect(r, Color(c, 1.0 if on else 0.35), false, 3.0 if on else 1.5)
		var cy := r.get_center().y
		_menu._fit_text(Vector2(r.position.x + 28.0, cy - 3.0), info.name, 23, w - 90.0, c.lightened(0.35))
		_menu._fit_text(Vector2(r.position.x + 28.0, cy + 20.0), info.desc, 16, w - 90.0, Color(0.9, 0.92, 1.0))
		if on:
			_menu._text(Vector2(r.end.x - 32.0, cy + 9.0), "✓", 26, c, 0)
	var by := vp.y - (54.0 if tight else 74.0)
	var keys := not GameInput.touch_ui() and not Gamepad.active
	_menu._button("diff_back", Rect2(vp.x * 0.5 - 236.0, by, 180, 46), "Zurück", Color(0.6, 0.8, 1.0))
	_menu._button("diff_go", Rect2(vp.x * 0.5 - 44.0, by, 280, 46), Lang.t("Spiel beginnen") + ("  (%s)" % "Enter" if keys else ""), Color(0.4, 1.0, 0.6))
