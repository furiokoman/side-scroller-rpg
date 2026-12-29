extends RefCounted
## Screens "friends" and "join" (menu_layer.gd). friends: co-op, versus or
## join. join: a small window for the room number, with its own keys, so it
## works the same with fingers, mouse, keyboard and controller. Whether the
## room plays co-op or versus shows in the host's first answer: "vlobby" is
## taken care of by versus.gd, "welcome" by main.gd.
## Their buttons begin with "fr_" and "join_", except "coop", "versus", "join".

const BLUE := Color(0.5, 0.8, 1.0)
const RED := Color(1.0, 0.55, 0.45)
const GREEN := Color(0.4, 1.0, 0.6)
const ORANGE := Color(1.0, 0.75, 0.4)
const KEYS := ["1234567890", "ABCDEFGHIJ", "KLMNOPQRST", "UVWXYZ"]
const MIN_LENGTH := 3
const MAX_LENGTH := 8
const PATIENCE := 15.0       # seconds until we give up on a room
const EMPTY_AFTER := 2.0     # seconds in a room without anyone else

var _menu: CanvasLayer
var _canvas: Control
var _code := ""
var _note := ""
var _waiting := false
var _wait_t := 0.0
var _empty_t := 0.0


func _init(menu: CanvasLayer) -> void:
	_menu = menu


## The join window opens empty.
func opened() -> void:
	_code = ""
	_note = ""
	_waiting = false


func key_choice(event: InputEvent) -> String:
	if not event is InputEventKey or not event.pressed:
		return ""
	var key: int = event.keycode if event.keycode != 0 else event.physical_keycode
	if _menu.screen == "friends":
		if event.echo:
			return ""
		return {KEY_ESCAPE: "fr_back", KEY_K: "coop", KEY_V: "versus", KEY_J: "join"}.get(key, "")
	if key == KEY_BACKSPACE:
		return "join_del"
	if event.echo:
		return ""
	if key == KEY_ESCAPE:
		return "join_back"
	if key in [KEY_ENTER, KEY_KP_ENTER]:
		return "join_go"
	if key == KEY_V and event.is_command_or_control_pressed():
		return "join_paste" if _can_paste() else ""
	if key >= KEY_KP_0 and key <= KEY_KP_9:
		key = key - KEY_KP_0 + KEY_0
	if (key >= KEY_A and key <= KEY_Z) or (key >= KEY_0 and key <= KEY_9):
		return "join_key_" + char(key)
	return ""


func press(id: String) -> void:
	if id == "fr_back":
		_menu.open("title")
	elif id == "join_back":
		if _waiting:
			_stop("")
		else:
			_menu.open("friends")
	elif _waiting:
		return
	elif id == "join_del":
		_code = _code.left(-1)
	elif id == "join_go":
		_go()
	elif id == "join_paste":
		_paste()
	elif id.begins_with("join_key_") and _code.length() < MAX_LENGTH:
		_note = ""
		_code += id.trim_prefix("join_key_")


## Browsers don't let a page read the clipboard just like that.
func _can_paste() -> bool:
	return not OS.has_feature("web")


## A copied invite link (or bare number) from a chat.
func _paste() -> void:
	var room: String = Net.room_from_text(DisplayServer.clipboard_get())
	if room == "":
		_note = "Kein Einladungslink in der Zwischenablage. Link kopieren, dann nochmal."
		return
	_code = room
	_go()


func _go() -> void:
	if _code.length() < MIN_LENGTH:
		return
	_note = ""
	_waiting = true
	_wait_t = 0.0
	_empty_t = 0.0
	Net.join(_code)


func _stop(note: String) -> void:
	_waiting = false
	_note = note
	Net.leave()


func process(delta: float) -> void:
	if not _waiting:
		return
	_wait_t += delta
	_empty_t = _empty_t + delta if Net.in_room() and not Net.partner else 0.0
	if Net.state == Net.State.ERROR:
		_stop(Net.error_text)
	elif _empty_t > EMPTY_AFTER:
		_stop("In diesem Raum ist gerade niemand.")
	elif _wait_t > PATIENCE:
		_stop("Der Raum antwortet nicht. Bitte nochmal versuchen.")


func draw(canvas: Control, vp: Vector2) -> void:
	_canvas = canvas
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.08, 0.9))
	if _menu.screen == "join":
		_draw_join(vp)
	else:
		_draw_friends(vp)


func _draw_friends(vp: Vector2) -> void:
	_menu._text(Vector2(vp.x * 0.5, vp.y * 0.17), Lang.t("Mit Freunden spielen").to_upper(), 42, Color(0.6, 0.85, 1.0), 8)
	var keys := not GameInput.touch_ui() and not Gamepad.active
	var room := Lang.t("Raum öffnen, bis %d Spieler")
	var list := [["coop", "Koop", "K", BLUE, "Zusammen durch die Story", room % Net.COOP_PLAYERS],
		["versus", "Versus", "V", RED, "Gegeneinander, auch mit Bots", room % Net.MAX_PLAYERS],
		["join", "Join", "J", GREEN, "Zu Freunden in den Raum", "Nur die Raumnummer eingeben"]]
	var w := minf(340.0, (vp.x - 40.0) / 3.0 - 16.0)
	var h := minf(210.0, vp.y * 0.38)
	var x := vp.x * 0.5 - (w + 16.0) * 1.5 + 8.0
	for b: Array in list:
		var r := Rect2(x, vp.y * 0.28, w, h)
		var c: Color = b[3]
		_menu._buttons[b[0]] = r
		_canvas.draw_rect(r, Color(c, 0.16))
		_canvas.draw_rect(r, Color(c, 0.9), false, 3.0)
		var mid := r.get_center()
		_menu._fit_text_centered(Vector2(mid.x, mid.y - 18.0), Lang.t(b[1]) + ("  (%s)" % b[2] if keys else ""), 34, w - 24.0, Color.WHITE)
		_menu._fit_text_centered(Vector2(mid.x, mid.y + 24.0), b[4], 18, w - 24.0, c.lightened(0.45))
		_menu._fit_text_centered(Vector2(mid.x, mid.y + 50.0), b[5], 16, w - 24.0, Color(0.88, 0.9, 1.0, 0.85))
		x += w + 16.0
	_menu._button("fr_back", Rect2(vp.x * 0.5 - 100.0, vp.y * 0.82 - 25.0, 200, 50), "Zurück", Color(0.6, 0.8, 1.0))


func _draw_join(vp: Vector2) -> void:
	var box := Rect2(vp * 0.5 - Vector2(300, 212), Vector2(600, 424))
	_canvas.draw_rect(box, Color(0.05, 0.07, 0.16))
	_canvas.draw_rect(box, Color(GREEN, 0.8), false, 3.0)
	var mid := box.get_center().x
	var y := box.position.y
	_menu._text(Vector2(mid, y + 36.0), "Raumnummer eingeben", 26, Color.WHITE, 4)
	var field := Rect2(mid - 170.0, y + 50.0, 340, 58)
	_canvas.draw_rect(field, Color(0, 0, 0, 0.5))
	_canvas.draw_rect(field, Color(GREEN, 0.5), false, 2.0)
	var cursor := not _waiting and _code.length() < MAX_LENGTH and fmod(_menu._t, 1.0) < 0.6
	var font := ThemeDB.fallback_font
	var tw := font.get_string_size(_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	_canvas.draw_string(font, Vector2(mid - tw * 0.5, y + 94.0), _code, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1.0, 0.85, 0.35))
	if cursor:
		_canvas.draw_rect(Rect2(mid + tw * 0.5 + 4.0, y + 60.0, 3, 38), Color(1, 1, 1, 0.8))
	if _waiting:
		_menu._fit_text_centered(Vector2(mid, y + 220.0), Net.status_text() if Net.state == Net.State.CONNECTING else "Raum gefunden, gleich geht es los ...", 20, 560.0, Color.WHITE)
		_menu._button("join_back", Rect2(mid - 110.0, box.end.y - 62.0, 220, 48), "Abbrechen", Color(0.6, 0.8, 1.0))
		return
	if _note != "":
		_menu._fit_text_centered(Vector2(mid, y + 130.0), _note, 17, 560.0, ORANGE)
	var step := Vector2(57, 54)
	var x0 := mid - step.x * 5.0
	y += 140.0
	for row: String in KEYS:
		for i in row.length():
			_menu._button("join_key_" + row[i], Rect2(x0 + step.x * i + 3.0, y, step.x - 6.0, step.y - 6.0), row[i], BLUE)
		if row.length() < 10:
			_menu._button("join_del", Rect2(x0 + step.x * row.length() + 3.0, y, step.x * (10 - row.length()) - 6.0, step.y - 6.0), Lang.t("← Löschen"), ORANGE)
		y += step.y
	var list := [["join_back", "Zurück", Color(0.6, 0.8, 1.0)]]
	if _can_paste():
		list.append(["join_paste", "Link einfügen", Color(1.0, 0.85, 0.35)])
	list.append(["join_go", "Beitreten", GREEN if _code.length() >= MIN_LENGTH else Color(0.5, 0.55, 0.6)])
	var w := step.x * 10.0 / list.size()
	for i in list.size():
		_menu._button(list[i][0], Rect2(x0 + w * i + 3.0, box.end.y - 62.0, w - 6.0, 48), list[i][1], list[i][2])
