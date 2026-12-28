extends CanvasLayer
## What a match shows on top of the normal HUD: clock and score, who beat whom,
## arrows to the others, the own Haltung and Wachten, and the final table.

const V := preload("res://data/versus_data.gd")

var match_node

var _canvas: Control
var _arrows: Control       # moves with the picture, so it is drawn every frame
var _redraw_t := 0.0
var _t := 0.0
var _result := false
var _buttons := {}


func _ready() -> void:
	layer = 6
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	_arrows = _canvas.duplicate(0)
	_arrows.draw.connect(_draw_arrows)
	add_child(_arrows)
	add_child(_canvas)


func show_result() -> void:
	_result = true


func _process(delta: float) -> void:
	_t += delta
	visible = match_node.main.menu.screen == ""
	_arrows.queue_redraw()
	# The rest hardly changes, and texts are slow to draw.
	_redraw_t -= delta
	if _redraw_t <= 0.0:
		_redraw_t = 0.1 if not _result else 0.03
		_canvas.queue_redraw()


## The two Wachten while one is down: tap or key 1..5 changes them.
func _input(event: InputEvent) -> void:
	if not visible or not _choosing():
		return
	var id := ""
	if event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.keycode - KEY_1
		if n >= 0 and n < V.WARDS.size():
			id = V.WARDS.keys()[n]
	else:
		var at := Vector2(-1, -1)
		if event is InputEventScreenTouch and event.pressed:
			at = event.position
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			at = event.position
		for k: String in _buttons:
			if _buttons[k].has_point(at):
				id = k
	if id != "":
		Sfx.play("pick", 1.2)
		Versus.pick_ward(id)
		get_viewport().set_input_as_handled()


## Controller: left / right moves through the Wachten, ok takes one.
var _at := 0

func pad_command(cmd: String) -> bool:
	if not _choosing():
		return false
	match cmd:
		"left":
			_at = posmod(_at - 1, V.WARDS.size())
		"right":
			_at = posmod(_at + 1, V.WARDS.size())
		"ok":
			Versus.pick_ward(V.WARDS.keys()[_at])
			Sfx.play("pick", 1.2)
		_:
			return false
	return true


func _choosing() -> bool:
	var p = match_node.main.player
	return is_instance_valid(p) and not p.is_alive() and match_node.phase in ["fight", "pause"] and match_node.mode() != "last"


func _text(pos: Vector2, text: String, size: int, color: Color, center := false, outline := 5) -> float:
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if center:
		pos.x -= w * 0.5
	if outline > 0:
		_canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, color.a * 0.8))
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return w


## Sun or moon: the teams are told apart without the color, too.
static func team_sign(ci: CanvasItem, team: int, at: Vector2, r: float) -> void:
	var c: Color = V.TEAMS[team].color
	if team == 0:
		ci.draw_circle(at, r * 0.55, c)
		for k in 8:
			var d := Vector2.from_angle(k * TAU / 8.0)
			ci.draw_line(at + d * r * 0.72, at + d * r, c, maxf(1.5, r * 0.18))
	else:
		var pts := PackedVector2Array()
		for k in 13:
			pts.append(at + Vector2.from_angle(PI * 0.35 + PI * 1.3 * k / 12.0) * r * 0.95)
		for k in range(12, -1, -1):
			pts.append(at + Vector2(r * 0.42, 0) + Vector2.from_angle(PI * 0.42 + PI * 1.16 * k / 12.0) * r * 0.72)
		ci.draw_colored_polygon(pts, c)


func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size
	var m = match_node
	_draw_top(vp)
	_draw_feed(vp)
	if _result:
		_draw_result(vp)
		return
	_draw_guard()
	match String(m.phase):
		"load":
			_text(Vector2(vp.x * 0.5, vp.y * 0.42), "Warte auf Mitspieler ...", 24, Color.WHITE, true)
		"count":
			var left := int(ceil(V.COUNTDOWN - m.phase_t))
			if left > 0:
				_text(Vector2(vp.x * 0.5, vp.y * 0.5), str(left), 96, Color(1.0, 0.9, 0.5), true, 12)
	var p = m.main.player
	if is_instance_valid(p) and not p.is_alive() and m.phase == "fight":
		if m.mode() == "last":
			_text(Vector2(vp.x * 0.5, vp.y * 0.3), "Ausgeschieden, du schaust zu", 24, Color(1.0, 0.8, 0.75), true)
		elif m._respawn.has(m.me()):
			_text(Vector2(vp.x * 0.5, vp.y * 0.3), Lang.t("Zurück in %d") % int(ceil(m._respawn[m.me()])), 26, Color.WHITE, true)
	if _choosing():
		_draw_choice(vp)


func _draw_top(vp: Vector2) -> void:
	var m = match_node
	var x := maxf(vp.x * 0.5, 470.0)
	var s := int(ceil(m.time_left()))
	var hurry: bool = s <= 15 and m.phase == "fight"
	_text(Vector2(x, 40), "%d:%02d" % [s / 60, s % 60], 28, Color(1.0, 0.5, 0.4) if hurry else Color.WHITE, true, 6)
	match String(m.mode()):
		"duel":
			var ids: Array = m.fighters.keys()
			for i in mini(2, ids.size()):
				var side := -1.0 if i == 0 else 1.0
				var f: Dictionary = m.fighters[ids[i]]
				for k in V.DUEL_WINS:
					var at := Vector2(x + side * (62.0 + k * 20.0), 31)
					_canvas.draw_circle(at, 8.0, Color(0, 0, 0, 0.6))
					_canvas.draw_circle(at, 6.0, m.color_of(ids[i]) if k < f.wins else Color(1, 1, 1, 0.18))
				_text(Vector2(x + side * 90.0, 60), m.name_of(ids[i]), 14, m.color_of(ids[i]).lightened(0.25), true, 4)
		"fires":
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				var c: Color = V.TEAMS[i].color
				# On narrow screens shorter, so they stay clear of the own bars.
				var bw := minf(160.0, x - 60.0 - 372.0)
				var bar := Rect2(x + (60.0 if i == 1 else -60.0 - bw), 22, bw, 14)
				_canvas.draw_rect(bar.grow(2), Color(0, 0, 0, 0.6))
				var w: float = bw * clampf(m.team_points[i] / V.FIRES_GOAL, 0.0, 1.0)
				_canvas.draw_rect(Rect2(bar.position.x + (bw - w if i == 0 else 0.0), 22, w, 14), c)
				_text(Vector2(x + side * 78.0, 34), str(int(m.team_points[i])), 13, Color.WHITE, true, 4)
				team_sign(_canvas, i, Vector2(x + side * (78.0 + bw), 29), 12.0)
			for i in m.fires.size():
				var at := Vector2(x + (i - (m.fires.size() - 1) * 0.5) * 30.0, 58)
				var f: Array = m.fires[i]
				_canvas.draw_circle(at, 11.0, Color(0, 0, 0, 0.6))
				_canvas.draw_arc(at, 9.0, 0, TAU, 18, Color(1, 1, 1, 0.25), 2.0)
				if absf(f[1]) > 0.01:
					_canvas.draw_arc(at, 9.0, -PI * 0.5, -PI * 0.5 + TAU * absf(f[1]), 18, V.TEAMS[0 if f[1] > 0.0 else 1].color, 3.0)
				if f[0] >= 0:
					team_sign(_canvas, f[0], at, 7.0)
		"last":
			_text(Vector2(x, 62), Lang.t("Noch %d") % m._alive_ids().size(), 17, Color(0.85, 0.7, 1.0), true, 4)
	if m.mode() == "all":
		var list: Array = m.ranking()
		for i in mini(4, list.size()):
			var f: Dictionary = list[i]
			var y := 64.0 + i * 18.0
			_canvas.draw_rect(Rect2(x - 78, y - 13, 156, 17), Color(0, 0, 0, 0.45 if f.id != m.me() else 0.7))
			_canvas.draw_rect(Rect2(x - 78, y - 13, 4, 17), m.color_of(f.id))
			_text(Vector2(x - 68, y), m.name_of(f.id), 13, Color.WHITE, false, 3)
			_text(Vector2(x + 62, y), str(f.wins), 14, Color(1.0, 0.9, 0.5), true, 3)


func _draw_feed(vp: Vector2) -> void:
	var m = match_node
	var y := 92.0
	for e: Array in m.feed:
		var a := clampf(e[2], 0.0, 1.0)
		var x := vp.x - 200.0
		if e[0] != 0:
			x -= 0.0
			_canvas.draw_rect(Rect2(x - 8, y - 15, 196, 21), Color(0, 0, 0, 0.45 * a))
			var w := _text(Vector2(x, y), m.name_of(e[0]), 14, Color(m.color_of(e[0]).lightened(0.2), a), false, 3)
			_text(Vector2(x + w + 14, y), "›", 16, Color(1, 1, 1, a), true, 3)
			_text(Vector2(x + w + 26, y), m.name_of(e[1]), 14, Color(m.color_of(e[1]).lightened(0.2), a * 0.75), false, 3)
		else:
			_canvas.draw_rect(Rect2(x - 8, y - 15, 196, 21), Color(0, 0, 0, 0.45 * a))
			_text(Vector2(x, y), Lang.t("%s ist gefallen") % m.name_of(e[1]), 14, Color(m.color_of(e[1]).lightened(0.2), a), false, 3)
		y += 24.0


## At the edge of the screen: where the others are.
func _draw_arrows() -> void:
	var vp := _arrows.get_viewport_rect().size
	var m = match_node
	if _result or not is_instance_valid(m.main.player):
		return
	var xf := get_viewport().get_canvas_transform()
	var box := Rect2(Vector2.ZERO, vp).grow_individual(-34, -110, -34, -70)
	for id: int in m.figures:
		var p = m.figures[id]
		if id == m.me() or not is_instance_valid(p) or not p.is_alive():
			continue
		var at: Vector2 = xf * (p.global_position + Vector2(0, -50))
		if Rect2(Vector2.ZERO, vp).grow(20.0).has_point(at):
			continue
		var q := Vector2(clampf(at.x, box.position.x, box.end.x), clampf(at.y, box.position.y, box.end.y))
		var d := (at - q).normalized()
		var c: Color = Color(m.color_of(id), 0.8)
		Ink.poly(_arrows, PackedVector2Array([q + d * 14.0, q + d.orthogonal() * 8.0 - d * 6.0, q - d.orthogonal() * 8.0 - d * 6.0]), c)
	if m.mode() == "fires":
		for i in m.fires.size():
			var at: Vector2 = xf * (m.arena.fire_at(i) + Vector2(0, -100))
			if at.x > 0.0 and at.x < vp.x:
				continue
			var q := Vector2(22.0 if at.x < 0.0 else vp.x - 22.0, clampf(at.y, 150.0, vp.y - 130.0) + (i - 2) * 6.0)
			Ink.disc(_arrows, q, 9.0, Color(0, 0, 0, 0.55))
			Ink.disc(_arrows, q, 6.5, V.TEAMS[m.fires[i][0]].color if m.fires[i][0] >= 0 else Color(0.7, 0.7, 0.75))


## Haltung under the own bars (HUD: ENERGY / OVERDRIVE above it).
func _draw_guard() -> void:
	var p = match_node.main.player
	if not is_instance_valid(p) or p.guard == null:
		return
	var g = p.guard
	var full: float = g.posture / V.POSTURE
	var r := Rect2(20, 81, 240, 6)
	_canvas.draw_rect(r.grow(2), Color(0, 0, 0, 0.6))
	var c := Color(1.0, 0.45, 0.35).lerp(Color(0.75, 0.88, 1.0), clampf(full * 1.4, 0.0, 1.0))
	_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * full, r.size.y)), c)
	_text(Vector2(268, 90), "HALTUNG", 12, Color(0.8, 0.9, 1.0), false, 3)
	for i in g.wards.size():
		var at := Vector2(356.0 + i * 26.0, 82)
		_canvas.draw_circle(at, 11.0, Color(0, 0, 0, 0.6))
		g.sign_of(_canvas, g.wards[i], at, 17.0)


func _draw_choice(vp: Vector2) -> void:
	_buttons.clear()
	var ids: Array = V.WARDS.keys()
	var w := minf(190.0, (vp.x - 40.0) / ids.size() - 8.0)
	var x := vp.x * 0.5 - (w + 8.0) * ids.size() * 0.5 + 4.0
	var y := vp.y * 0.36
	_text(Vector2(vp.x * 0.5, y - 12), "Zwei Wachten für die nächste Runde", 17, Color(1, 1, 1, 0.9), true, 4)
	for i in ids.size():
		var id: String = ids[i]
		var d: Dictionary = V.WARDS[id]
		var on: bool = id in Versus.mine.wards
		var r := Rect2(x + i * (w + 8.0), y, w, 62)
		_buttons[id] = r
		_canvas.draw_rect(r, Color(0.04, 0.03, 0.08, 0.85))
		_canvas.draw_rect(r, Color(d.color, 1.0 if on else 0.35), false, 3.0 if on else 1.5)
		if Gamepad.active and i == _at:
			_canvas.draw_rect(r.grow(4), Color.WHITE, false, 2.0)
		load("res://scripts/versus/guard.gd").sign_of(_canvas, id, r.position + Vector2(w * 0.5, 20), 24.0, 1.0 if on else 0.5)
		_text(r.position + Vector2(w * 0.5, 50), d.name, 14, Color(1, 1, 1, 1.0 if on else 0.6), true, 3)


func _draw_result(vp: Vector2) -> void:
	var m = match_node
	var a := clampf(m.phase_t * 2.0, 0.0, 1.0)
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.62 * a))
	var title := "UNENTSCHIEDEN"
	var c := Color(0.9, 0.9, 1.0)
	if m.winner >= 0:
		if V.teams():
			title = Lang.t("TEAM %s GEWINNT") % Lang.t(V.TEAMS[m.winner].name).to_upper()
			c = V.TEAMS[m.winner].color
		else:
			title = Lang.t("DU GEWINNST") if m.winner == m.me() else Lang.t("%s GEWINNT") % m.name_of(m.winner).to_upper()
			c = m.color_of(m.winner)
	_text(Vector2(vp.x * 0.5, vp.y * 0.16), title, 46, Color(c.lightened(0.2), a), true, 9)
	var list: Array = m.ranking()
	var row := minf(30.0, (vp.y * 0.7 - 20.0) / maxf(1.0, list.size() + 1))
	var y := vp.y * 0.16 + 40.0
	var x := vp.x * 0.5 - 230.0
	_text(Vector2(x + 340, y), "Siege", 14, Color(1, 1, 1, 0.6 * a), true, 3)
	_text(Vector2(x + 425, y), "Gefallen", 14, Color(1, 1, 1, 0.6 * a), true, 3)
	for i in list.size():
		var f: Dictionary = list[i]
		y += row
		_canvas.draw_rect(Rect2(x, y - row * 0.68, 460, row - 3), Color(m.color_of(f.id), 0.3 if f.id == m.me() else 0.13))
		_text(Vector2(x + 20, y), str(i + 1), 17, Color(1, 1, 1, a), true, 3)
		if V.teams():
			team_sign(_canvas, f.team, Vector2(x + 50, y - 6), 9.0)
		else:
			_canvas.draw_circle(Vector2(x + 50, y - 6), 7.0, m.color_of(f.id))
		_text(Vector2(x + 70, y), m.name_of(f.id), 17, Color(1, 1, 1, a if not f.gone else 0.4), false, 3)
		_text(Vector2(x + 340, y), str(f.wins), 17, Color(1.0, 0.9, 0.5, a), true, 3)
		_text(Vector2(x + 425, y), str(f.falls), 17, Color(1, 1, 1, 0.8 * a), true, 3)
	_text(Vector2(vp.x * 0.5, vp.y - 30.0), Lang.t("Zurück zur Aufstellung in %d") % maxi(0, int(ceil(10.0 - m.phase_t))), 15, Color(1, 1, 1, 0.7 * a), true, 4)
