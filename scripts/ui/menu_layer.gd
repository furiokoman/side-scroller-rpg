extends CanvasLayer
## Title screen and pause menu. Runs while the game is paused.
##   title : shown on first start, tap / J / Space / Enter starts
##   pause : Esc / P or the "II" button (top right); buttons for
##           resume, restart and sound on/off; shows the current build.

signal start_pressed
signal resume_pressed
signal restart_pressed
signal pause_requested
signal tree_requested
signal wipe_pressed
signal coop_host_pressed
signal coop_leave_pressed

var screen := ""            # "", "title", "pause", "coop"
var _coop_from := "title"   # where the coop screen was opened from
var _shared_t := 0.0
## Note under the room code after "Link einfügen" (app only), and how long it shows.
var _paste_note := ""
var _paste_t := 0.0
var _t := 0.0
var _canvas: Control
var _wipe_armed := 0.0       # >0: next tap on "wipe" really deletes
var _buttons := {}          # id -> Rect2 (rebuilt every draw)
var _pause_btn := Rect2()
## Set by main while the skill tree is open. In co-op the tree doesn't pause
## the game, so this (not get_tree().paused) hides the pause button.
var overlay_open := false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)


func open(which: String) -> void:
	if which == "coop" and screen != "coop":
		_coop_from = screen if screen != "" else "title"
	screen = which
	_t = 0.0


func close() -> void:
	screen = ""


func _process(delta: float) -> void:
	_wipe_armed = maxf(0.0, _wipe_armed - delta)
	_shared_t = maxf(0.0, _shared_t - delta)
	_paste_t = maxf(0.0, _paste_t - delta)
	_t += delta
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	var tap_pos := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		tap_pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap_pos = event.position

	match screen:
		"title":
			if _t < 0.3:
				return
			if tap_pos.x >= 0.0 and _buttons.has("coop") and _buttons["coop"].has_point(tap_pos):
				get_viewport().set_input_as_handled()
				_press("coop")
				return
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_C:
				get_viewport().set_input_as_handled()
				_press("coop")
				return
			var go: bool = tap_pos.x >= 0.0 or event.is_action_pressed("attack") or event.is_action_pressed("jump") \
				or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_ENTER)
			if go:
				get_viewport().set_input_as_handled()
				start_pressed.emit()
		"pause":
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				resume_pressed.emit()
				return
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_M:
				Sfx.toggle_mute()
			if tap_pos.x >= 0.0:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
		"coop":
			if _t < 0.2:
				return
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				_press("coop_back")
				return
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ENTER and Net.in_room():
				get_viewport().set_input_as_handled()
				_press("coop_go")
				return
			if tap_pos.x >= 0.0:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
		"":
			if tap_pos.x >= 0.0 and not get_tree().paused and not overlay_open and _pause_btn.grow(10).has_point(tap_pos):
				get_viewport().set_input_as_handled()
				pause_requested.emit()


func _press(id: String) -> void:
	Sfx.play("pick", 1.0)
	match id:
		"resume":
			resume_pressed.emit()
		"restart":
			restart_pressed.emit()
		"sound":
			Sfx.toggle_mute()
		"tree":
			tree_requested.emit()
		"coop":
			if not Net.in_room() and Net.state != Net.State.CONNECTING:
				coop_host_pressed.emit()
			open("coop")
		"coop_share":
			_share()
		"coop_paste":
			_join_from_clipboard()
		"coop_go":
			if _coop_from == "title":
				start_pressed.emit()
			else:
				resume_pressed.emit()
		"coop_retry":
			if Net.url_room != "":
				Net.join(Net.url_room)
			else:
				coop_host_pressed.emit()
		"coop_back":
			if Net.state == Net.State.CONNECTING or Net.state == Net.State.ERROR:
				Net.leave()
			open(_coop_from)
		"coop_leave":
			coop_leave_pressed.emit()
		"wipe":
			if _wipe_armed > 0.0:
				_wipe_armed = 0.0
				wipe_pressed.emit()
			else:
				_wipe_armed = 3.0


func _text(pos: Vector2, text: String, size: int, color: Color, outline := 6) -> void:
	var font := ThemeDB.fallback_font
	var p := pos - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5, 0)
	if outline > 0:
		_canvas.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, color.a * 0.8))
	_canvas.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _button(id: String, rect: Rect2, label: String, color: Color) -> void:
	_buttons[id] = rect
	_canvas.draw_rect(rect, Color(color, 0.25))
	_canvas.draw_rect(rect, Color(color, 0.9), false, 3.0)
	_text(Vector2(rect.get_center().x, rect.get_center().y + 8), label, 22, Color.WHITE, 4)


func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size
	_buttons.clear()

	# Small pause button (top right) while playing
	if screen == "":
		if get_tree().paused or overlay_open:   # e.g. skill tree open
			return
		_pause_btn = Rect2(vp.x - 62, 14, 44, 44)
		_canvas.draw_rect(_pause_btn, Color(0, 0, 0, 0.35))
		_canvas.draw_rect(Rect2(_pause_btn.position + Vector2(13, 11), Vector2(6, 22)), Color(1, 1, 1, 0.8))
		_canvas.draw_rect(Rect2(_pause_btn.position + Vector2(25, 11), Vector2(6, 22)), Color(1, 1, 1, 0.8))
		return

	if screen == "title":
		_draw_title(vp)
	elif screen == "pause":
		_draw_pause(vp)
	elif screen == "coop":
		_draw_coop(vp)


func _draw_title(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.02, 0.08, 0.72))
	# Four path colors as light beams behind the title
	var i := 0
	for p: String in SkillData.PATHS:
		var c: Color = SkillData.PATHS[p].color
		var x := vp.x * (0.2 + 0.2 * i) + sin(_t * 1.5 + i) * 30.0
		_canvas.draw_rect(Rect2(x - 40, 0, 80, vp.y), Color(c, 0.08 + 0.04 * sin(_t * 3.0 + i)))
		i += 1
	var cy := vp.y * 0.32
	var bob := sin(_t * 2.0) * 4.0
	_text(Vector2(vp.x * 0.5, cy + bob), "SPIRIT CLASH", 78, Color(1.0, 0.85, 0.35), 12)
	_text(Vector2(vp.x * 0.5, cy + 46), "Der Riss der Leere", 24, Color(0.9, 0.9, 1.0), 5)

	if GameState.has_progress():
		_text(Vector2(vp.x * 0.5, cy + 84), "Run %d  ·  Level %d  ·  Rekord: Stage %d" % [GameState.runs, GameState.level, GameState.best_stage], 20, Color(0.6, 1.0, 0.7), 4)
	var a := 0.55 + 0.45 * sin(_t * 4.0)
	var touch := DisplayServer.is_touchscreen_available()
	_text(Vector2(vp.x * 0.5, vp.y * 0.62), "Tippen zum Starten (Vollbild)" if touch else "J / Leertaste / Klick zum Starten", 30, Color(1, 1, 1, a), 6)

	var lines := [
		"Laufen A/D  ·  Springen W  ·  Dash Shift  ·  Kombo J",
		"Skills 1-5  ·  Evolution U  ·  Skillbaum Tab  ·  Pause Esc",
	] if not touch else [
		"Links: laufen  ·  Rechts: ATK, JUMP, DASH, Skills, U",
		"BAUM oben rechts = Skillbaum  ·  II = Pause",
	]
	for k in lines.size():
		_text(Vector2(vp.x * 0.5, vp.y * 0.81 + k * 26), lines[k], 18, Color(0.85, 0.85, 0.95, 0.85), 4)
	# Online co-op
	var cw := 300.0
	_button("coop", Rect2(vp.x * 0.5 - cw * 0.5, vp.y * 0.66, cw, 48), "Mit Freunden spielen" + ("" if touch else " (C)"), Color(0.5, 0.8, 1.0))


func _draw_pause(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.7))
	_text(Vector2(vp.x * 0.5, 80), "PAUSE", 56, Color(1, 0.85, 0.4), 10)
	_text(Vector2(vp.x * 0.5, 116), "Stage %d  ·  Level %d  ·  Run %d  ·  Rekord: Stage %d" % [GameState.stage, GameState.level, GameState.runs, GameState.best_stage], 20, Color.WHITE, 4)

	# Build overview: path levels
	var x := vp.x * 0.5 - 300.0
	var y := 160.0
	var i := 0
	for p: String in SkillData.PATHS:
		var info: Dictionary = SkillData.PATHS[p]
		var lvl := GameState.path_level(p)
		var bx := x + i * 150.0
		_canvas.draw_rect(Rect2(bx, y, 140, 56), Color(info.color, 0.2))
		_canvas.draw_rect(Rect2(bx, y, 140, 6), info.color)
		_text(Vector2(bx + 70, y + 28), info.short, 18, Color.WHITE, 3)
		_text(Vector2(bx + 70, y + 50), "%d Punkte" % lvl, 16, info.color.lightened(0.3), 3)
		i += 1

	var names: Array[String] = []
	for id: String in GameState.build:
		var u := SkillData.find(id)
		if not u.is_empty():
			var n := int(GameState.build[id])
			names.append(u.name + ("" if n == 1 else " x%d" % n))
	var listing := ", ".join(names) if not names.is_empty() else "Noch nichts gelernt"
	_canvas.draw_multiline_string(ThemeDB.fallback_font, Vector2(x, y + 92), listing, HORIZONTAL_ALIGNMENT_CENTER, 600, 16, 4, Color(0.85, 0.85, 0.95))

	var bw := 150.0
	var gap := 12.0
	var by := minf(y + 190, vp.y - 80)
	var bx0 := vp.x * 0.5 - (bw * 5.0 + gap * 4.0) * 0.5
	var tree_label := "Skillbaum" + (" (%d)" % GameState.skill_points if GameState.skill_points > 0 else "")
	_button("resume", Rect2(bx0, by, bw, 54), "Weiter", Color(0.4, 1.0, 0.6))
	_button("tree", Rect2(bx0 + (bw + gap), by, bw, 54), tree_label, Color(1.0, 0.85, 0.35))
	_button("restart", Rect2(bx0 + (bw + gap) * 2.0, by, bw, 54), "Neuer Run", Color(1.0, 0.45, 0.4))
	_button("sound", Rect2(bx0 + (bw + gap) * 3.0, by, bw, 54), "Ton: " + ("aus" if Sfx.muted else "an"), Color(0.6, 0.8, 1.0))
	_button("coop", Rect2(bx0 + (bw + gap) * 4.0, by, bw, 54), "Koop" + (" ✓" if Net.is_coop() else ""), Color(0.5, 0.8, 1.0))
	# Version (bottom left) so players can compare builds.
	var ver := Updater.version_text()
	var vw := ThemeDB.fallback_font.get_string_size(ver, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	_text(Vector2(16.0 + vw * 0.5, vp.y - 26.0), ver, 15, Color(0.8, 0.85, 1.0, 0.75), 3)
	# Small, out of the way: wipe the saved progress (tap twice).
	var wr := Rect2(vp.x - 230, vp.y - 50, 214, 36)
	_buttons["wipe"] = wr
	var armed := _wipe_armed > 0.0
	_canvas.draw_rect(wr, Color(0.8, 0.2, 0.2, 0.35 if armed else 0.12))
	_canvas.draw_rect(wr, Color(1.0, 0.4, 0.4, 0.9 if armed else 0.4), false, 2.0)
	var wl := "Wirklich alles löschen?" if armed else "Fortschritt löschen"
	_text(Vector2(wr.get_center().x, wr.position.y + 24), wl, 15, Color(1, 0.85, 0.85, 1.0 if armed else 0.6), 3)


## Co-op screen: room code, invite link, share button, connection state.
func _draw_coop(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.08, 0.85))
	_text(Vector2(vp.x * 0.5, 70), "KOOP  ·  BIS %d SPIELER" % Net.MAX_PLAYERS, 46, Color(0.6, 0.85, 1.0), 8)
	var st := Net.status_text()
	_text(Vector2(vp.x * 0.5, 108), st, 20, Color(1, 1, 1, 0.9), 4)
	var bw := 220.0
	var by := vp.y - 90.0
	if Net.in_room():
		_text(Vector2(vp.x * 0.5, 160), "Schick deinen Freunden diesen Link (Spieler %d von max. %d):" % [Net.spieler, Net.MAX_PLAYERS], 20, Color(0.85, 0.85, 0.95), 4)
		_text(Vector2(vp.x * 0.5, 214), Net.code, 54, Color(1.0, 0.85, 0.35), 8)
		var link := Net.invite_link()
		var fs := 18
		while fs > 10 and ThemeDB.fallback_font.get_string_size(link, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > vp.x - 40:
			fs -= 1
		_text(Vector2(vp.x * 0.5, 252), link, fs, Color(0.7, 0.9, 1.0), 3)
		if _paste_t > 0.0:
			_text(Vector2(vp.x * 0.5, 284), _paste_note, 18, Color(1.0, 0.75, 0.4), 3)
		elif _shared_t > 0.0:
			_text(Vector2(vp.x * 0.5, 284), "Link kopiert / geteilt", 18, Color(0.5, 1.0, 0.6), 3)
		_text(Vector2(vp.x * 0.5, 316), "Jeder behält seinen eigenen Fortschritt. Wer fällt, steht nach der Welle wieder auf. Alle K.O. = Stage neu.", 15, Color(0.85, 0.85, 0.95, 0.8), 3)
		var go_label := "Spiel starten" if _coop_from == "title" else "Weiter spielen"
		# The app has no page URL to open an invite with: its extra button
		# joins the room of a link copied to the clipboard instead.
		var paste := not OS.has_feature("web") and not Net.partner
		var n := 4.0 if paste else 3.0
		var x0 := vp.x * 0.5 - (bw * n + 12.0 * (n - 1.0)) * 0.5
		_button("coop_share", Rect2(x0, by, bw, 54), "Link teilen", Color(1.0, 0.85, 0.35))
		_button("coop_go", Rect2(x0 + bw + 12.0, by, bw, 54), go_label, Color(0.4, 1.0, 0.6))
		_button("coop_leave", Rect2(x0 + (bw + 12.0) * 2.0, by, bw, 54), "Koop verlassen", Color(1.0, 0.45, 0.4))
		if paste:
			_button("coop_paste", Rect2(x0 + (bw + 12.0) * 3.0, by, bw, 54), "Link einfügen", Color(0.6, 0.8, 1.0))
	else:
		var x0 := vp.x * 0.5 - (bw * 2.0 + 12.0) * 0.5
		if Net.state == Net.State.ERROR:
			_button("coop_retry", Rect2(x0, by, bw, 54), "Nochmal", Color(0.4, 1.0, 0.6))
		_button("coop_back", Rect2(x0 + bw + 12.0, by, bw, 54), "Zurück", Color(0.6, 0.8, 1.0))


## Opens the phone's share sheet (WhatsApp etc.). Browsers only allow
## navigator.share inside a user-activation event (touchend/click/keyup), but
## Godot handles our tap one frame later on touchstart, which doesn't count.
## So the share runs right away if activation is still active, otherwise on
## the finger lifting (the same tap). No share API: copy the link instead.
const SHARE_JS := """(function(u){
  var data = {title: 'Spirit Clash Koop', text: 'Spiel mit mir Spirit Clash!', url: u};
  function copy(){ try { navigator.clipboard && navigator.clipboard.writeText(u); } catch(e){} }
  if (!navigator.share) { copy(); return; }
  var done = false;
  function go(){
    if (done) return; done = true;
    ['touchend','click','keyup','pointerup'].forEach(function(t){ document.removeEventListener(t, go, true); });
    try { navigator.share(data).catch(function(e){ if (e && e.name !== 'AbortError') copy(); }); } catch(e){ copy(); }
  }
  if (navigator.userActivation && navigator.userActivation.isActive) { go(); return; }
  ['touchend','click','keyup','pointerup'].forEach(function(t){ document.addEventListener(t, go, true); });
})(%s)"""


## App only: joins the room of an invite link (or bare code) that the
## player copied, e.g. from WhatsApp.
func _join_from_clipboard() -> void:
	var room := Net.room_from_text(DisplayServer.clipboard_get())
	_paste_t = 3.0
	if room == "":
		_paste_note = "Kein Einladungslink in der Zwischenablage. Link kopieren, dann nochmal."
		return
	if room == Net.code:
		_paste_note = "Das ist dein eigener Raum."
		return
	_paste_t = 0.0
	Net.leave()
	Net.url_room = room   # "Nochmal" retries this room
	Net.join(room)


func _share() -> void:
	var link := Net.invite_link()
	if OS.has_feature("web"):
		JavaScriptBridge.eval(SHARE_JS % JSON.stringify(link), true)
	else:
		DisplayServer.clipboard_set(link)
	_shared_t = 3.0
