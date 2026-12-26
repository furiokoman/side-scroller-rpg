extends RefCounted
## Screen "Spielstände", opened from the title and the pause menu: pick one of
## the save slots, start a new game in an empty one, delete one. Drawn on the
## menu's canvas; its buttons begin with "slot_", so menu_layer.gd hands their
## presses over to press().

var _menu: CanvasLayer      # menu_layer.gd: _text, _button, signals
var _rows := []             # per slot: [has a game, title, details, color]
var _sel := 1               # keyboard selection
var _armed := 0             # slot whose delete button was pressed once ...
var _armed_t := 0.0         # ... and how long the second press counts


func _init(menu: CanvasLayer) -> void:
	_menu = menu


func opened() -> void:
	_sel = SaveSlots.current()
	_armed = 0
	_rows = []
	for slot in range(1, SaveSlots.count() + 1):
		# The running game may be ahead of its file.
		_rows.append(_row(GameState.to_config() if slot == SaveSlots.current() else SaveSlots.read(slot)))


func _row(cfg: ConfigFile) -> Array:
	if cfg == null or not GameState.config_used(cfg):
		return [false, Lang.t("Leer"), Lang.t("Neues Spiel beginnen"), Color(0.75, 0.8, 0.95)]
	var level: String = GameState.config_difficulty(cfg)
	var info: Dictionary = DifficultyData.LEVELS.get(level, {})
	var details := Lang.t("Stage %d  ·  Rekord: Stage %d  ·  Run %d") % [
		int(cfg.get_value("progress", "stage", 1)), int(cfg.get_value("meta", "best_stage", 1)), int(cfg.get_value("meta", "runs", 1))]
	var secs := float(cfg.get_value("stats", "stats", {}).get("time", 0.0))
	if secs >= 60.0:
		details += "  ·  " + Lang.t("%d:%02d Std.") % [int(secs / 3600.0), int(secs / 60.0) % 60]
	var title := Lang.t("Level %d") % int(cfg.get_value("progress", "level", 1))
	if not info.is_empty():
		title = Lang.t(info.name) + "  ·  " + title
	return [true, title, details, info.get("color", Color.WHITE)]


func process(delta: float) -> void:
	_armed_t -= delta
	if _armed_t <= 0.0:
		_armed = 0


## Keyboard: W / S or 1-4 pick, Enter opens, Esc goes back.
func key_choice(event: InputEvent) -> String:
	if event.is_action_pressed("pause"):
		return "slot_back"
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_UP, KEY_W:
				_sel = wrapi(_sel - 1, 1, _rows.size() + 1)
			KEY_DOWN, KEY_S:
				_sel = wrapi(_sel + 1, 1, _rows.size() + 1)
			KEY_ENTER, KEY_KP_ENTER:
				return "slot_use_%d" % _sel
	return ""


func press(id: String) -> void:
	if id == "slot_back":
		_menu.open(_menu._slots_from)
		return
	if Net.in_room():
		return   # everyone else is in the middle of it
	var slot := int(id.get_slice("_", 2))
	if id.begins_with("slot_use_"):
		if slot == SaveSlots.current() and _rows[slot - 1][0]:
			# Already loaded: just go on.
			_menu.open(_menu._slots_from)
			return
		_menu.slot_chosen.emit(slot)
	elif _armed != slot:
		_armed = slot
		_armed_t = 3.0
	else:
		_armed = 0
		if slot == SaveSlots.current():
			_menu.wipe_pressed.emit()
		else:
			SaveSlots.erase(slot)
			opened()


func draw(canvas: Control, vp: Vector2) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.93))
	var tight := vp.y < 620.0
	_menu._text(Vector2(vp.x * 0.5, 38 if tight else 64), "SPIELSTÄNDE", 28 if tight else 40, Color(1, 0.85, 0.4), 8)
	var hint := "Im Koop geht das nicht. Bitte erst den Koop verlassen." if Net.in_room() else "Jeder Spielstand hat seinen eigenen Fortschritt. Die Errungenschaften gelten für alle."
	_menu._text(Vector2(vp.x * 0.5, 62 if tight else 98), hint, 15, Color(0.8, 0.85, 1.0, 0.85), 3)
	var top := 76.0 if tight else 124.0
	var bottom := vp.y - (66.0 if tight else 100.0)
	var gap := 8.0
	var h := minf((bottom - top) / _rows.size() - gap, 96.0)
	var w := minf(vp.x - 40.0, 860.0)
	var x := vp.x * 0.5 - w * 0.5
	for i in _rows.size():
		_draw_slot(canvas, Rect2(x, top + (h + gap) * i, w, h), i + 1)
	_menu._button("slot_back", Rect2(vp.x * 0.5 - 100.0, vp.y - (54.0 if tight else 74.0), 200, 46), "Zurück", Color(0.6, 0.8, 1.0))


func _draw_slot(canvas: Control, r: Rect2, slot: int) -> void:
	var used: bool = _rows[slot - 1][0]
	var color: Color = _rows[slot - 1][3]
	var now := slot == SaveSlots.current()
	var del_w := 150.0 if used else 0.0
	var main := Rect2(r.position, Vector2(r.size.x - (del_w + 8.0 if used else 0.0), r.size.y))
	_menu._buttons["slot_use_%d" % slot] = main
	canvas.draw_rect(main, Color(color, 0.18 if used else 0.06))
	canvas.draw_rect(Rect2(main.position, Vector2(6, main.size.y)), Color(color, 0.9 if used else 0.3))
	var keyboard := not Gamepad.active and not GameInput.touch_ui()
	canvas.draw_rect(main, Color(color, 1.0 if keyboard and slot == _sel else 0.4), false, 3.0 if keyboard and slot == _sel else 1.5)
	var cy := main.get_center().y
	_menu._text(Vector2(main.position.x + 42.0, cy + 11.0), str(slot), 30, Color(1, 1, 1, 0.9 if used else 0.5), 4)
	var tx := main.position.x + 80.0
	var tw := main.size.x - 92.0 - (120.0 if now else 0.0)
	_menu._fit_text(Vector2(tx, cy - 3.0), _rows[slot - 1][1], 21, tw, Color.WHITE if used else color)
	_menu._fit_text(Vector2(tx, cy + 20.0), _rows[slot - 1][2], 15, tw, Color(0.82, 0.87, 1.0, 0.95 if used else 0.6))
	if now:
		_menu._text(Vector2(main.end.x - 64.0, cy + 5.0), "Geladen ✓", 15, Color(0.5, 1.0, 0.6), 3)
	if used:
		_menu._button("slot_del_%d" % slot, Rect2(r.end.x - del_w, r.position.y, del_w, r.size.y),
			"Wirklich löschen?" if _armed == slot else "Löschen", Color(1.0, 0.4, 0.4) if _armed == slot else Color(0.7, 0.45, 0.45))
