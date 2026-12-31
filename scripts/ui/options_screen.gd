extends RefCounted
## Options screen, opened from the title and the pause menu. menu_layer.gd owns
## it and passes on drawing, input and controller commands. The values live in
## core/settings.gd; keys in core/game_input.gd, controller buttons in
## core/gamepad.gd.
##
## New setting: add a row in _rows(), its texts to locale/*.po. Every row is a list of values to step
## through, so mouse, touch, keyboard and controller all work by themselves.

const PERCENT := [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
## Actions on the key screen, in reading order. "pause" is missing on purpose:
## Esc always works, also to get out of here.
const KEY_ACTIONS := ["move_left", "move_right", "fly_up", "fly_down", "jump", "dash", "attack", "guard", "potion", "use",
	"switch_style", "skill_1", "skill_2", "skill_3", "skill_4", "skill_5",
	"clones_dismiss", "ultimate", "skill_tree", "mute", "restart"]
const ACTION_NAMES := {
	"move_left": "Nach links", "move_right": "Nach rechts",
	"fly_up": "Nach oben / zielen", "fly_down": "Nach unten / fallen",
	"jump": "Springen", "dash": "Dash", "attack": "Kombo", "guard": "Blocken", "potion": "Heiltrank", "use": "Durchgehen", "switch_style": "Stil wechseln",
	"ultimate": "Evolution",
	"skill_tree": "Skilltree", "mute": "Ton an / aus", "restart": "Neuer Run",
}
## Keys that can't be bound: Esc is pause, the others belong to the system.
const NOT_BINDABLE := [KEY_ESCAPE, KEY_META, KEY_F11, KEY_PRINT, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK]

## Buttons below the tab; "controls" and "reports" are screens of menu_layer.gd.
const BUTTONS := ["reset", "controls", "reports", "back"]

const ACCENT := Color(0.6, 0.8, 1.0)
const GOLD := Color(1.0, 0.85, 0.4)

var menu: CanvasLayer          # menu_layer.gd, for its text helpers
var from := "pause"            # screen "Zurück" goes to
var tab := "sound"
## id -> Rect2, rebuilt every draw. "row:<key>", "key:<action>:<slot>",
## BUTTONS can be selected; the rest is only for mouse and touch.
var rects := {}
var focus := ""
## Action waiting for its new key or button: [action, slot]; empty = none.
var capturing: Array = []

var _t := 0.0
var _by_keys := false          # arrows used: show the selection
var _note := ""                # line above the buttons, e.g. what was swapped


func open(from_screen: String, which := "") -> void:
	from = from_screen
	tab = which if which != "" else String(_tabs()[0][0])
	focus = ""
	_note = ""
	_t = 0.0
	_by_keys = false
	stop_capture()


## Back from a screen that was opened from here.
func resume(which := "") -> void:
	if which != "":
		tab = which
		focus = ""
	_note = ""
	_t = 0.0


func close() -> void:
	stop_capture()
	menu.open(from)


func process(delta: float) -> void:
	_t += delta


# ---------------------------------------------------------------------------
# What there is to set
# ---------------------------------------------------------------------------

func _tabs() -> Array:
	var out := []
	out.append(["general", "Allgemein"])
	out.append(["sound", "Ton"])
	out.append(["keys", "Touch" if GameInput.touch_device() else "Maus & Tastatur"])
	out.append(["pad", "Gamepad"])
	out.append(["access", "Barrierefreiheit"])
	return out


## [key, title, description, values, names]; names = [] shows percent bars.
func _rows() -> Array:
	var on_off := [[false, true], ["Aus", "An"]]
	var rows := []
	match tab:
		"general":
			rows.append(["language", "Sprache", "", Lang.NAMES.keys(), Lang.NAMES.values()])
			if Settings.can_fullscreen():
				rows.append(["fullscreen", "Vollbild", "Auch mit F11 oder Alt + Enter" if Settings.has_window() else "Browser: Esc beendet das Vollbild"] + on_off)
			if Settings.has_window():
				var full := Settings.is_fullscreen()
				var heights := _heights(full)
				var names := heights.map(func(h: int) -> String:
					return "Automatisch" if h == 0 else "%d x %d" % [roundi(h * 16.0 / 9.0), h])
				rows.append(["render_height" if full else "window_height", "Auflösung",
					"Niedriger = schneller auf schwachen PCs" if full else "Größe des Fensters", heights, names])
				rows.append(["vsync", "VSync", "Verhindert Risse im Bild"] + on_off)
		"sound":
			rows.append(["volume_master", "Gesamt", "Lautstärke von allem", PERCENT, []])
			rows.append(["volume_music", "Musik", "", PERCENT, []])
			rows.append(["volume_sfx", "Effekte", "Schläge, Skills, Menüs", PERCENT, []])
			rows.append(["muted", "Stumm", "Alles aus"] + on_off)
		"keys":
			if GameInput.touch_device():
				rows.append(["touch_size", "Größe", "Wie groß die Knöpfe sind", [0.85, 1.0, 1.15], ["Klein", "Normal", "Groß"]])
				rows.append(["touch_opacity", "Sichtbarkeit", "Wie deutlich die Knöpfe zu sehen sind", PERCENT.slice(3), []])
				rows.append(["touch_mirror", "Seiten tauschen", "Laufen rechts, angreifen links"] + on_off)
		"access":
			rows.append(["color_filter", "Farbenblind-Modus", "Verschiebt Farben, die schwer zu unterscheiden sind",
				Settings.COLOR_FILTERS, ["Aus", "Rotschwäche", "Grünschwäche", "Blauschwäche"]])
			if not DisplayServer.is_touchscreen_available():
				rows.append(["ui_scale", "Schriftgröße", "Texte, Menüs und Anzeigen", [1.0, 1.25, 1.5], ["Normal", "Groß", "Sehr groß"]])
			rows.append(["shake", "Bildschirm-Wackeln", "Bei harten Treffern und Explosionen", [0.0, 0.5, 1.0], ["Aus", "Wenig", "Normal"]])
			rows.append(["reduce_flashes", "Weniger Blitzen", "Kein Aufblitzen und Flackern bei Treffern"] + on_off)
			rows.append(["dim_background", "Dunkler Hintergrund", "Figuren und Schüsse heben sich besser ab"] + on_off)
			rows.append(["hold_combo", "Kombo durch Halten", "Angriff halten statt immer wieder drücken"] + on_off)
			rows.append(["long_texts", "Texte länger zeigen", "Story und Hinweise bleiben fast doppelt so lang"] + on_off)
			rows.append(["vibration", "Vibration", "Handy und Controller"] + on_off)
	return rows


## Resolutions that fit this screen. The current one is always in the list.
func _heights(full: bool) -> Array:
	var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var out := [0] if full else []
	for h: int in Settings.HEIGHTS:
		if h <= screen.y or h == (Settings.render_height if full else Settings.window_height):
			out.append(h)
	return out


func _value(key: String) -> Variant:
	match key:
		"fullscreen":
			return Settings.is_fullscreen()
		"language":
			return Lang.current()
	return Settings.get(key)


func _index(row: Array) -> int:
	for i in row[3].size():
		if row[3][i] is float:
			if is_equal_approx(row[3][i], _value(row[0])):
				return i
		elif row[3][i] == _value(row[0]):
			return i
	return 0


func _step(key: String, by: int, wrap := false) -> void:
	for row: Array in _rows():
		if row[0] != key:
			continue
		var n: int = row[3].size()
		var i := _index(row) + by
		i = posmod(i, n) if wrap else clampi(i, 0, n - 1)
		_set_to(row, i)


func _set_to(row: Array, i: int) -> void:
	if i == _index(row):
		return
	if row[0] == "language":
		Lang.choose(row[3][i])
	else:
		Settings.change(row[0], row[3][i])
	Sfx.play("orb", 1.4)
	if row[0] == "vibration" and Settings.vibration:
		GameInput.vibrate(60)


## What can be bound on the tabs "keys" and "pad"; empty where the tab has
## rows instead.
func _key_actions() -> Array:
	if tab == "pad":
		return KEY_ACTIONS.filter(func(a: String) -> bool:
			return Gamepad.button_of(a) >= 0 and Gamepad.button_of(a) not in Gamepad.FIXED)
	return KEY_ACTIONS if tab == "keys" and not GameInput.touch_device() else []


## Skills get their name once learned, so nothing is spoiled before.
func _action_name(action: String) -> String:
	if ACTION_NAMES.has(action):
		return ACTION_NAMES[action]
	if action == "clones_dismiss":
		return "Klone auflösen" if GameState.has_skill("clones") else "Noch unbekannt"
	for b: Array in SkillData.SKILL_BUTTONS:
		if b[0] == action and GameState.has_skill(b[1]):
			return SkillData.SKILLS[b[1]].name
	return Lang.t("Skill %s") % action.trim_prefix("skill_")


func _reset() -> void:
	if not _key_actions().is_empty():
		if tab == "pad":
			Gamepad.actions = Gamepad.default_actions()
		else:
			GameInput.reset_keys()
		Settings.save()
	else:
		Settings.reset(_rows().map(func(r: Array) -> String: return r[0]).filter(func(key: String) -> bool: return key != "language"))
	_note = "Standard wiederhergestellt"


# ---------------------------------------------------------------------------
# Binding keys and buttons
# ---------------------------------------------------------------------------

func _start_capture(action: String, slot: int) -> void:
	capturing = [action, slot]
	_note = ""
	Gamepad.capture = _on_button


func stop_capture() -> void:
	capturing = []
	Gamepad.capture = Callable()


func _on_button(code: int) -> void:
	if code == JOY_BUTTON_START or tab != "pad":   # waiting for a key: any button cancels
		stop_capture()
		return
	if code in Gamepad.FIXED or not Gamepad.actions.has(code):
		return
	var action: String = capturing[0]
	var other: String = Gamepad.actions[code]
	Gamepad.rebind(action, code)
	_bound(action, other if other != "" else action, Gamepad.label(action), Gamepad.label(other))


func _on_key(event: InputEventKey) -> void:
	var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if code == KEY_ESCAPE:
		stop_capture()
		return
	if tab == "pad":
		return   # waiting for a controller button
	if code == KEY_NONE or code in NOT_BINDABLE:
		_note = "Diese Taste geht nicht, nimm eine andere"
		return
	var action: String = capturing[0]
	var other := action
	for a: String in GameInput.keys:
		if code in GameInput.keys[a]:
			other = a
	var old: int = GameInput.keys[action][capturing[1]]
	GameInput.rebind(action, capturing[1], code, event.key_label)
	_bound(action, other, GameInput.key_name(code), GameInput.key_name(old))


func _bound(action: String, other: String, new_name: String, old_name: String) -> void:
	stop_capture()
	Settings.save()
	Sfx.play("pick", 1.2)
	_note = Lang.t("%s liegt jetzt auf %s") % [Lang.t(_action_name(action)), new_name]
	if other != action:
		_note += Lang.t(", %s auf %s") % [Lang.t(_action_name(other)), old_name]


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func input(event: InputEvent, tap: Vector2) -> void:
	if _t < 0.2:   # the tap that opened this screen can arrive twice
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and not capturing.is_empty():
		_on_key(key)
	elif key and key.pressed and capturing.is_empty():
		_menu_key(key)
	elif tap.x >= 0.0:
		_tap(tap)
	else:
		return
	menu.get_viewport().set_input_as_handled()


func _menu_key(key: InputEventKey) -> void:
	_by_keys = true
	match key.physical_keycode:
		KEY_ESCAPE:
			if not key.echo:
				close()
		KEY_TAB:
			_switch_tab(-1 if key.shift_pressed else 1)
		KEY_UP:
			_command("up")
		KEY_DOWN:
			_command("down")
		KEY_LEFT:
			_command("left")
		KEY_RIGHT:
			_command("right")
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not key.echo:
				_command("ok")


func pad_command(cmd: String) -> void:
	match cmd:
		"prev":
			_switch_tab(-1)
		"next":
			_switch_tab(1)
		"back", "start":
			Sfx.play("pick", 1.0)
			close()
		_:
			_command(cmd)


func _switch_tab(by: int) -> void:
	var ids := _tabs().map(func(t: Array) -> String: return t[0])
	_open_tab(ids[posmod(ids.find(tab) + by, ids.size())])


func _open_tab(id: String) -> void:
	tab = id
	focus = ""
	_note = ""
	Sfx.play("pick", 1.2)


## What can be selected, id -> Rect2.
func selectable() -> Dictionary:
	var out := {}
	for id: String in rects:
		if id.begins_with("row:") or id.begins_with("key:") or id in BUTTONS:
			out[id] = rects[id]
	return out


func current() -> String:
	var all := selectable()
	return focus if all.has(focus) or all.is_empty() else String(all.keys()[0])


func _command(cmd: String) -> void:
	var id := current()
	if cmd == "ok":
		_press(id)
	elif id.begins_with("row:") and cmd in ["left", "right"]:
		_step(id.trim_prefix("row:"), 1 if cmd == "right" else -1)
	elif cmd in ["up", "down", "left", "right"]:
		var to := Gamepad.neighbor(selectable(), id, cmd)
		if to != id:
			Sfx.play("orb", 1.4)
		focus = to


func _press(id: String) -> void:
	if id.begins_with("row:"):
		_step(id.trim_prefix("row:"), 1, true)
	elif id.begins_with("key:"):
		var p := id.split(":")
		Sfx.play("pick", 1.0)
		_start_capture(p[1], int(p[2]))
	elif id.begins_with("tab:"):
		_open_tab(id.trim_prefix("tab:"))
	elif id == "reset":
		Sfx.play("pick", 1.0)
		_reset()
	elif id == "controls" and from == "controls":
		close()   # it was opened from there
	elif id in ["controls", "reports"]:
		menu._press(id)
	elif id == "back":
		Sfx.play("pick", 1.0)
		close()


func _tap(at: Vector2) -> void:
	_by_keys = false
	if not capturing.is_empty():
		stop_capture()
		return
	for id: String in rects:
		if not rects[id].has_point(at):
			continue
		if id.begins_with("less:"):
			_step(id.trim_prefix("less:"), -1)
		elif id.begins_with("more:"):
			_step(id.trim_prefix("more:"), 1)
		elif id.begins_with("bar:"):
			for row: Array in _rows():
				if row[0] == id.trim_prefix("bar:"):
					var k: float = (at.x - rects[id].position.x) / rects[id].size.x
					_set_to(row, clampi(roundi(k * (row[3].size() - 1)), 0, row[3].size() - 1))
		elif id.begins_with("row:"):
			continue   # only its arrows, so a tap on the text changes nothing
		else:
			_press(id)
		return


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func draw(canvas: Control, vp: Vector2) -> void:
	rects.clear()
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.93))
	menu._text(Vector2(vp.x * 0.5, 38), "OPTIONEN", 30, GOLD, 8)
	_draw_tabs(canvas, vp)
	var area := Rect2(vp.x * 0.5 - minf(vp.x - 32.0, 900.0) * 0.5, 100, minf(vp.x - 32.0, 900.0), vp.y - 100.0 - 82.0)
	if _key_actions().is_empty():
		_draw_rows(canvas, area)
	else:
		_draw_keys(canvas, area)
	var note := _note
	if note == "" and not _key_actions().is_empty():
		note = Lang.t("Knopf wählen und den neuen drücken. %s und %s bleiben fest.") % [Gamepad.label("skill_tree"), Gamepad.label("pause")] if tab == "pad" \
			else "Taste anklicken und die neue drücken. Esc bleibt Pause."
	menu._text(Vector2(vp.x * 0.5, vp.y - 66), note, 14, Color(0.8, 0.9, 1.0, 0.9), 3)
	var buttons := [["reset", "Standard", Color(0.85, 0.85, 1.0)], ["controls", "Steuerung", Color(0.85, 0.85, 1.0)], ["back", "Zurück", ACCENT]]
	if not CrashLog.reports.is_empty():
		buttons.insert(2, ["reports", Lang.t("Fehlerberichte (%d)") % CrashLog.reports.size(), Color(1.0, 0.6, 0.4)])
	var w := minf(232.0, (vp.x - 20.0) / buttons.size())
	for i in buttons.size():
		_button(canvas, buttons[i][0], Rect2(vp.x * 0.5 + w * (i - buttons.size() * 0.5) + 6.0, vp.y - 56.0, w - 12.0, 42), buttons[i][1], buttons[i][2])
	if (_by_keys or Gamepad.active) and capturing.is_empty() and rects.has(current()):
		Gamepad.draw_focus(canvas, rects[current()])
	if not capturing.is_empty():
		_draw_capture(canvas, vp)


func _button(canvas: Control, id: String, r: Rect2, label: String, color: Color) -> void:
	rects[id] = r
	canvas.draw_rect(r, Color(color, 0.22))
	canvas.draw_rect(r, Color(color, 0.9), false, 2.0)
	menu._text(Vector2(r.get_center().x, r.get_center().y + 7.0), label, 19, Color.WHITE, 4)


func _draw_tabs(canvas: Control, vp: Vector2) -> void:
	var tabs := _tabs()
	var w := minf(200.0, (vp.x - 120.0) / tabs.size())
	var x := vp.x * 0.5 - w * tabs.size() * 0.5
	for t: Array in tabs:
		var r := Rect2(x + 3.0, 52, w - 6.0, 36)
		rects["tab:" + t[0]] = r
		var on: bool = t[0] == tab
		canvas.draw_rect(r, Color(ACCENT, 0.3 if on else 0.08))
		if on:
			canvas.draw_rect(Rect2(r.position + Vector2(0, 33), Vector2(r.size.x, 3)), GOLD)
		menu._fit_text_centered(Vector2(r.get_center().x, 76), t[1], 17, r.size.x - 12.0, Color(1, 1, 1, 1.0 if on else 0.7))
		x += w
	if Gamepad.active:
		menu._text(Vector2(vp.x * 0.5 - w * tabs.size() * 0.5 - 28.0, 76), Gamepad.command_label("prev"), 17, Color(1, 1, 1, 0.8), 3)
		menu._text(Vector2(x + 28.0, 76), Gamepad.command_label("next"), 17, Color(1, 1, 1, 0.8), 3)


func _draw_rows(canvas: Control, area: Rect2) -> void:
	var rows := _rows()
	var h := minf(area.size.y / rows.size(), 58.0)
	var control_w := 280.0
	for i in rows.size():
		var row: Array = rows[i]
		var key: String = row[0]
		var r := Rect2(area.position.x, area.position.y + h * i, area.size.x, h - 6.0)
		canvas.draw_rect(r, Color(1, 1, 1, 0.05))
		var cy := r.get_center().y
		var text_w := r.size.x - control_w - 24.0
		menu._fit_text(Vector2(r.position.x + 12.0, cy + (0.0 if row[2] != "" else 6.0)), row[1], 17, text_w, Color.WHITE)
		if row[2] != "":
			menu._fit_text(Vector2(r.position.x + 12.0, cy + 14.0), row[2], 12, text_w, Color(0.8, 0.85, 0.95))
		# ◀ value ▶
		var c := Rect2(r.end.x - control_w, r.position.y, control_w, r.size.y)
		var at := _index(row)
		var bw := 48.0
		_arrow(canvas, "less:" + key, Rect2(c.position, Vector2(bw, c.size.y)), -1.0, at > 0)
		_arrow(canvas, "more:" + key, Rect2(c.end.x - bw, c.position.y, bw, c.size.y), 1.0, at < row[3].size() - 1)
		var mid := Rect2(c.position.x + bw + 6.0, c.position.y, c.size.x - bw * 2.0 - 12.0, c.size.y)
		if row[4].is_empty():
			var bar := Rect2(mid.position.x, cy - 5.0, mid.size.x - 58.0, 10.0)
			canvas.draw_rect(bar, Color(1, 1, 1, 0.15))
			canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * at / (row[3].size() - 1.0), bar.size.y)), GOLD)
			rects["bar:" + key] = Rect2(bar.position.x, c.position.y, bar.size.x, c.size.y)
			menu._text(Vector2(mid.end.x - 26.0, cy + 6.0), "%d %%" % roundi(row[3][at] * 100.0), 16, Color.WHITE, 3)
		else:
			menu._text(Vector2(mid.get_center().x, cy + 6.0), row[4][at], 17, GOLD if at > 0 or row[3].size() > 2 else Color(1, 1, 1, 0.7), 3)
		rects["row:" + key] = r   # last: the arrows on it win


func _arrow(canvas: Control, id: String, r: Rect2, dir: float, on: bool) -> void:
	rects[id] = r
	var a := 1.0 if on else 0.25
	canvas.draw_rect(r, Color(ACCENT, 0.2 * a))
	var c := r.get_center()
	canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(8.0 * dir, 0), c + Vector2(-6.0 * dir, -9), c + Vector2(-6.0 * dir, 9)]), Color(1, 1, 1, a))


func _draw_keys(canvas: Control, area: Rect2) -> void:
	var actions := _key_actions()
	var per_col := ceili(actions.size() / 2.0)
	var h := minf(area.size.y / per_col, 46.0)
	var col_w := area.size.x * 0.5
	for i in actions.size():
		var action: String = actions[i]
		var pos := area.position + Vector2(col_w * (i / per_col), h * (i % per_col))
		var names: Array = [Gamepad.label(action)] if tab == "pad" else GameInput.keys[action].map(GameInput.key_name)
		var chip_w := 92.0
		var x := pos.x + col_w - 12.0 - (chip_w + 6.0) * names.size()
		menu._fit_text(Vector2(pos.x + 10.0, pos.y + h * 0.5 + 5.0), _action_name(action), 16, x - pos.x - 16.0, Color.WHITE)
		for slot in names.size():
			var r := Rect2(x + (chip_w + 6.0) * slot, pos.y + 2.0, chip_w, h - 5.0)
			rects["key:%s:%d" % [action, slot]] = r
			canvas.draw_rect(r, Color(1, 1, 1, 0.12))
			canvas.draw_rect(r, Color(1, 1, 1, 0.5), false, 2.0)
			menu._fit_text_centered(r.get_center() + Vector2(0, 5.5), names[slot], 15, chip_w - 8.0, Color.WHITE)


func _draw_capture(canvas: Control, vp: Vector2) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.6))
	var r := Rect2(vp.x * 0.5 - 250.0, vp.y * 0.5 - 70.0, 500, 140)
	canvas.draw_rect(r, Color(0.06, 0.07, 0.14))
	canvas.draw_rect(r, GOLD, false, 3.0)
	var pad := tab == "pad"
	menu._text(Vector2(vp.x * 0.5, r.position.y + 42), _action_name(capturing[0]), 24, GOLD, 5)
	menu._text(Vector2(vp.x * 0.5, r.position.y + 78), "Drück den neuen Knopf" if pad else "Drück die neue Taste", 19, Color.WHITE, 4)
	menu._text(Vector2(vp.x * 0.5, r.position.y + 112), _note if _note != "" else Lang.t("%s = abbrechen") % (Gamepad.label("pause") if pad else "Esc"), 15, Color(0.8, 0.85, 0.95), 3)
