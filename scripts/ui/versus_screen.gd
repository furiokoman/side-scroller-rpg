extends RefCounted
## Screen "Versus" (menu_layer.gd): the room before a match. Three pages: the
## match (mode, map, bots), the powers in percent, and the own fighter. Guests
## see the first two, only the host changes them. Also the pause menu of a
## running match. Its buttons begin with "vs_".

const V := preload("res://data/versus_data.gd")
const Guard := preload("res://scripts/versus/guard.gd")
const PAGES := [["room", "Spiel"], ["powers", "Kräfte"], ["me", "Dein Kämpfer"]]
const GOLD := Color(1, 0.85, 0.4)
const BLUE := Color(0.6, 0.8, 1.0)
const GREEN := Color(0.4, 1.0, 0.6)
const SKILL_IDS := ["getsuga", "kamehameha", "rasengan", "clones", "haoshoku"]

var _menu: CanvasLayer
var _page := "room"
var _canvas: Control


func _init(menu: CanvasLayer) -> void:
	_menu = menu


func opened() -> void:
	_page = "room"


func key_choice(event: InputEvent) -> String:
	if event.is_action_pressed("pause"):
		return "vs_back"
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ENTER, KEY_KP_ENTER:
				return "vs_start" if _menu._buttons.has("vs_start") else ""
			KEY_LEFT, KEY_A:
				return "vs_page_" + _turned(-1)
			KEY_RIGHT, KEY_D, KEY_TAB:
				return "vs_page_" + _turned(1)
	return ""


func _turned(by: int) -> String:
	var ids := PAGES.map(func(p: Array) -> String: return p[0])
	return ids[posmod(ids.find(_page) + by, ids.size())]


func press(id: String) -> void:
	id = id.trim_prefix("vs_")
	if id.begins_with("page_"):
		_page = id.trim_prefix("page_")
	elif id.begins_with("mode_"):
		Versus.set_room("mode", id.trim_prefix("mode_"))
	elif id.begins_with("map_"):
		Versus.set_room("map", id.trim_prefix("map_"))
	elif id.begins_with("less_") or id.begins_with("more_"):
		var power := id.substr(5)
		Versus.set_power(power, int(Versus.room.powers[power]) + (V.POWER_STEP if id.begins_with("more_") else -V.POWER_STEP))
	elif id.begins_with("all_"):
		Versus.set_power("", int(id.trim_prefix("all_")))
	elif id.begins_with("clones_"):
		Versus.set_clones("count", int(id.trim_prefix("clones_")))
	elif id.begins_with("clonelvl_"):
		Versus.set_clones("level", int(id.trim_prefix("clonelvl_")))
	elif id.begins_with("style_"):
		Versus.set_mine("style", id.trim_prefix("style_"))
	elif id.begins_with("evo_"):
		Versus.set_mine("evo", id.trim_prefix("evo_"))
	elif id.begins_with("ward_"):
		Versus.pick_ward(id.trim_prefix("ward_"))
	elif id.begins_with("part_"):
		_pick_part(id.trim_prefix("part_"))
	else:
		match id:
			"back":
				if _page != "room" and Net.in_room():
					_page = "room"
				else:
					Versus.leave()
					_menu.open("friends")
			"start":
				Versus.start()
			"suggest":
				Versus.set_room("map", V.suggest_map(Versus.room.mode, Versus.humans().size() + Versus.bot_count(), Versus.room.map))
			"bots_less":
				Versus.set_room("bots", maxi(0, Versus.bot_count() - 1))
			"bots_more":
				Versus.set_room("bots", Versus.bot_count() + 1)
			"bots_level":
				Versus.set_room("bot_level", (int(Versus.room.bot_level) + 1) % Versus.BOT_LEVELS.size())
			"invite":
				Net.host()
			"share":
				_menu._share()
			"quit":
				_menu.versus_leave_pressed.emit()
			"stop":
				_menu.versus_end_pressed.emit()


## The fusion has two parts: the older one goes.
func _pick_part(id: String) -> void:
	var parts: Array = Versus.mine.fusion.duplicate()
	if id in parts:
		return
	parts.append(id)
	parts = parts.slice(-2)
	if parts.size() == 2:
		parts.sort()
	Versus.set_mine("fusion", parts)


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

## A choice: filled when it is on, without a button when it can't be pressed.
func _chip(id: String, r: Rect2, label: String, c: Color, on: bool, enabled := true, size := 17) -> void:
	if enabled:
		_menu._buttons[id] = r
	var a := 1.0 if enabled or on else 0.35
	_canvas.draw_rect(r, Color(c, (0.36 if on else 0.08) * a))
	_canvas.draw_rect(r, Color(c, (1.0 if on else 0.4) * a), false, 3.0 if on else 1.5)
	_menu._fit_text_centered(Vector2(r.get_center().x, r.get_center().y + size * 0.36), label, size, r.size.x - 14.0, Color(1, 1, 1, a if on else 0.8 * a))


func draw(canvas: Control, vp: Vector2) -> void:
	_canvas = canvas
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.02, 0.07, 0.94))
	_menu._text(Vector2(vp.x * 0.5, 36), "VERSUS" + ("  ·  " + Lang.t("Raum %s") % Net.code if Net.in_room() else ""), 30, Color(1.0, 0.55, 0.45), 8)
	var w := 190.0
	var x := vp.x * 0.5 - w * PAGES.size() * 0.5
	for p: Array in PAGES:
		var r := Rect2(x + 3.0, 46, w - 6.0, 32)
		_menu._buttons["vs_page_" + p[0]] = r
		var on: bool = p[0] == _page
		canvas.draw_rect(r, Color(BLUE, 0.3 if on else 0.08))
		if on:
			canvas.draw_rect(Rect2(r.position + Vector2(0, 29), Vector2(r.size.x, 3)), GOLD)
		_menu._fit_text_centered(Vector2(r.get_center().x, 68), p[1], 17, r.size.x - 12.0, Color(1, 1, 1, 1.0 if on else 0.7))
		x += w
	var width := minf(vp.x - 40.0, 980.0)
	var area := Rect2(vp.x * 0.5 - width * 0.5, 90, width, vp.y - 90.0 - 70.0)
	match _page:
		"room":
			_draw_room(area)
		"powers":
			_draw_powers(area)
		_:
			_draw_me(area)
	_draw_bottom(vp)


func _draw_bottom(vp: Vector2) -> void:
	var by := vp.y - 60.0
	var host := Versus.is_host()
	var keys := not GameInput.touch_ui() and not Gamepad.active
	var list := [["vs_back", "Verlassen" if Net.in_room() else "Zurück", BLUE]]
	if Net.in_room():
		list.append(["vs_share", "Link teilen", GOLD])
	elif Net.state != Net.State.CONNECTING:
		list.append(["vs_invite", "Raum öffnen", GOLD])
	# Against bots nobody has to wait for the own room.
	if host and Versus.fits() and (Net.state != Net.State.CONNECTING or not Net.joining):
		list.append(["vs_start", Lang.t("Los geht's") + ("  (Enter)" if keys else ""), GREEN])
	var bw := minf(230.0, (vp.x - 40.0) / list.size() - 12.0)
	var x := vp.x * 0.5 - (bw + 12.0) * list.size() * 0.5 + 6.0
	for b: Array in list:
		_menu._button(b[0], Rect2(x, by, bw, 46), b[1], b[2])
		x += bw + 12.0
	var line := ""
	var c := Color(0.85, 0.88, 1.0)
	if _menu._shared_t > 0.0:
		line = "Link kopiert / geteilt"
		c = Color(0.5, 1.0, 0.6)
	elif not Versus.fits():
		line = Lang.t("%s geht nur mit %d Spielern") % [Lang.t(V.MODES[Versus.room.mode].name), V.MODES[Versus.room.mode].max]
		c = Color(1.0, 0.75, 0.4)
	elif Versus.match_runs:
		line = "Es läuft gerade ein Kampf. Beim nächsten bist du dabei."
	elif Net.state == Net.State.ROOM and not Net.partner:
		line = "Freunde kommen über „Join“ mit der Raumnummer dazu, freie Plätze füllen Bots."
	elif Net.state == Net.State.ROOM:
		line = Lang.t("Raum %s  ·  %d Spieler") % [Net.code, Versus.humans().size()] + ("" if host else Lang.t("  ·  Der Gastgeber startet"))
	elif Net.state != Net.State.OFF:
		line = Net.status_text()
		if Net.state == Net.State.ERROR and host:
			line += "  ·  " + Lang.t("Mit Bots geht es trotzdem")
	if line != "":
		_menu._text(Vector2(vp.x * 0.5, by - 10.0), line, 15, c, 3)


func _draw_room(a: Rect2) -> void:
	var host := Versus.is_host()
	var room: Dictionary = Versus.room
	var tight := a.size.y < 400.0
	var y := a.position.y
	var h := 40.0 if tight else 50.0
	var gap := 8.0
	var w := (a.size.x + gap) / V.MODES.size() - gap
	var i := 0
	for id: String in V.MODES:
		_chip("vs_mode_" + id, Rect2(a.position.x + (w + gap) * i, y, w, h), V.MODES[id].name, V.MODES[id].color, room.mode == id, host, 19)
		i += 1
	y += h + (19.0 if tight else 25.0)
	_menu._text(Vector2(a.get_center().x, y), V.MODES[room.mode].desc, 16, Color(0.95, 0.93, 1.0), 3)
	y += 10.0 if tight else 18.0
	# Maps: one column per size
	var cw := (a.size.x + gap) / 3.0 - gap
	var mh := 32.0 if tight else 42.0
	var col := 0
	for size: String in VersusMaps.SIZES:
		var cx := a.position.x + (cw + gap) * col
		var info: Dictionary = VersusMaps.SIZES[size]
		_menu._text(Vector2(cx + cw * 0.5, y + 15.0), Lang.t("%s  ·  %s Spieler") % [Lang.t(info.name), Lang.t(info.players)], 14, Color(0.8, 0.85, 1.0, 0.85), 3)
		var k := 0
		for id: String in VersusMaps.MAPS:
			var m: Dictionary = VersusMaps.MAPS[id]
			if m.size != size:
				continue
			var ok: bool = size in V.MODES[room.mode].sizes
			_chip("vs_map_" + id, Rect2(cx, y + 22.0 + (mh + 6.0) * k, cw, mh), m.name, StageData.theme(m.stage).edge.lightened(0.25), room.map == id, host and ok, 17)
			k += 1
		col += 1
	y += 22.0 + (mh + 6.0) * 3.0 + 15.0
	_menu._text(Vector2(a.get_center().x, y), VersusMaps.MAPS[room.map].desc, 15, Color(0.95, 0.93, 1.0), 3)
	y += 10.0 if tight else 20.0
	# Bots
	var bh := 34.0 if tight else 40.0
	var x := a.position.x
	_menu._fit_text(Vector2(x, y + bh * 0.65), Lang.t("Bots: %d") % Versus.bot_count(), 18, 90.0, Color.WHITE)
	x += 96.0
	if host:
		_chip("vs_bots_less", Rect2(x, y, 44, bh), "−", BLUE, false, true, 22)
		_chip("vs_bots_more", Rect2(x + 50, y, 44, bh), "+", BLUE, false, true, 22)
		x += 102.0
	_chip("vs_bots_level", Rect2(x, y, 120, bh), Versus.BOT_LEVELS[room.bot_level], Color(1.0, 0.7, 0.4), false, host)
	x += 128.0
	if host:
		_chip("vs_suggest", Rect2(x, y, 170, bh), "Andere Map", GREEN, false)
		x += 178.0
	# Who is here
	var ids: Array = Versus.humans()
	var room_w := a.end.x - x
	var pw := minf(96.0, room_w / maxf(1.0, ids.size()))
	for n in ids.size():
		var at := Vector2(a.end.x - pw * (ids.size() - n) + pw * 0.5, y + bh * 0.5)
		var c: Color = V.COLORS[(int(ids[n]) - 1) % V.COLORS.size()]
		_canvas.draw_circle(at + Vector2(0, -6), 8.0, c)
		_menu._fit_text_centered(at + Vector2(0, 17), Lang.t("Du") if ids[n] == Versus.my_id() else Lang.t("Spieler %d") % ids[n], 13, pw - 4.0, Color.WHITE)
		if Net.direct.ping.has(ids[n]):
			var near: bool = Net.direct.ready_to(ids[n])
			_menu._fit_text_centered(at + Vector2(0, 32), (Lang.t("%d ms direkt") if near else "%d ms") % int(Net.direct.ping[ids[n]]), 12, pw - 4.0, Color(0.6, 1.0, 0.65) if near else Color(0.8, 0.8, 0.85))


func _draw_powers(a: Rect2) -> void:
	var host := Versus.is_host()
	var powers: Dictionary = Versus.room.powers
	_menu._text(Vector2(a.get_center().x, a.position.y + 12.0), "Gilt für alle. 100 % = Meisterung 100, 0 % = ohne diese Kraft.", 15, Color(0.9, 0.9, 1.0), 3)
	var y := a.position.y + 22.0
	if host:
		var presets := [50, 100, 150, 200]
		var bw := 116.0
		var x := a.get_center().x - (bw + 8.0) * presets.size() * 0.5 + 4.0
		for p: int in presets:
			var all: bool = powers.values().all(func(v: Variant) -> bool: return int(v) == p)
			_chip("vs_all_%d" % p, Rect2(x, y, bw, 30), Lang.t("Alle %d %%") % p, GOLD, all, true, 15)
			x += bw + 8.0
		y += 38.0
	else:
		y += 8.0
	y = _draw_clones(a, y, host and int(powers.clones) > 0)
	var rows := ceili(V.POWERS.size() / 2.0)
	var rh := minf((a.end.y - y - 24.0) / rows, 48.0)
	var cw := a.size.x * 0.5 - 8.0
	for i in V.POWERS.size():
		var id: String = V.POWERS[i].id
		var v := int(powers[id])
		var x := a.position.x + (cw + 16.0) * (i / rows)
		var r := Rect2(x, y + rh * (i % rows), cw, rh - 4.0)
		var c: Color = _power_color(id)
		_canvas.draw_rect(r, Color(c, 0.1))
		_canvas.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), c)
		var mid := r.get_center().y
		_menu._fit_text(Vector2(x + 14.0, mid + 6.0), V.power_name(id), 16, cw * 0.4, Color(1, 1, 1, 1.0 if v > 0 else 0.45))
		var bar := Rect2(x + cw * 0.45, mid - 5.0, cw * 0.55 - 164.0, 10)
		_canvas.draw_rect(bar, Color(0, 0, 0, 0.5))
		_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * v / V.POWER_MAX, 10)), c)
		_canvas.draw_rect(Rect2(bar.position.x + bar.size.x * 0.5 - 1.0, bar.position.y - 3.0, 2, 16), Color(1, 1, 1, 0.5))
		_menu._text(Vector2(r.end.x - 126.0, mid + 6.0), ("%d %%" % v) if v > 0 or V.POWERS[i].has("base") else "aus", 16, Color.WHITE if v == 100 else GOLD, 2)
		if host:
			_chip("vs_less_" + id, Rect2(r.end.x - 90.0, r.position.y + 1.0, 42, r.size.y - 2.0), "−", c, false, v > 0, 20)
			_chip("vs_more_" + id, Rect2(r.end.x - 44.0, r.position.y + 1.0, 42, r.size.y - 2.0), "+", c, false, v < V.POWER_MAX, 20)


## How many clones each has at most, and how much they can do.
func _draw_clones(a: Rect2, y: float, can_change: bool) -> float:
	var clones: Dictionary = Versus.room.clones
	var c := _power_color("clones")
	var w := a.size.x / 10.0
	_menu._fit_text(Vector2(a.position.x, y + 21.0), "Klone, höchstens", 16, w * 2.0 - 12.0, Color.WHITE)
	var x := a.position.x + w * 2.0
	for n in range(1, V.CLONES_MAX + 1):
		_chip("vs_clones_%d" % n, Rect2(x, y, w * 0.7 - 6.0, 30), str(n), c, int(clones.count) == n, can_change, 16)
		x += w * 0.7
	x += w * 0.2
	_menu._fit_text(Vector2(x, y + 21.0), "Können", 16, w - 12.0, Color.WHITE)
	x += w
	for i in V.CLONE_LEVELS.size():
		_chip("vs_clonelvl_%d" % i, Rect2(x, y, w * 4.0 / 3.0 - 6.0, 30), V.CLONE_LEVELS[i][0], c, int(clones.level) == i, can_change, 16)
		x += w * 4.0 / 3.0
	return y + 38.0


func _power_color(id: String) -> Color:
	if SkillData.MODES.has(id):
		return SkillData.MODES[id].color
	if SkillData.STYLES.has(id):
		return SkillData.STYLES[id].color
	if SkillData.FUSION_TRAITS.has(id):
		return SkillData.FUSION_TRAITS[id].color
	return MasteryData.EXTRA_DISCIPLINES[id].color


func _draw_me(a: Rect2) -> void:
	var s: Dictionary = Versus.mine
	var powers: Dictionary = Versus.room.powers
	var h := minf(40.0, a.size.y * 0.1)
	var lw := minf(150.0, a.size.x * 0.17)
	var y := a.position.y + 2.0
	var rows := [["Stil", SkillData.STYLES.keys(), "vs_style_", [s.style]],
		["Evolution", V.POWERS.filter(func(p: Dictionary) -> bool: return p.has("of")).map(func(p: Dictionary) -> String: return p.id), "vs_evo_", [s.evo]],
		["Fusion", SKILL_IDS, "vs_part_", s.fusion]]
	for row: Array in rows:
		_menu._fit_text(Vector2(a.position.x, y + h * 0.65), row[0], 18, lw - 10.0, GOLD)
		var w: float = (a.size.x - lw) / row[1].size() - 6.0
		for i in row[1].size():
			var id: String = row[1][i]
			var ok: bool = V.POWERS.any(func(p: Dictionary) -> bool: return p.id == id and p.has("base")) or (int(powers[id]) > 0 and (row[2] != "vs_evo_" or id in V.evolutions(powers)))
			_chip(row[2] + id, Rect2(a.position.x + lw + (w + 6.0) * i, y, w, h), V.power_name(id), _power_color(id), id in row[3] and ok, ok, 16)
		y += h + 9.0
	_menu._text(Vector2(a.get_center().x, y + 14.0), Lang.t("Deine zwei Wachten: halte %s und blocke, dann richtet diese Kraft nichts aus.") % SkillData.key_label("guard"), 15, Color(0.9, 0.9, 1.0), 3)
	y += 24.0
	var wh := minf((a.end.y - y - 24.0) / V.WARDS.size(), 58.0)
	for id: String in V.WARDS:
		var d: Dictionary = V.WARDS[id]
		var on: bool = id in s.wards
		var r := Rect2(a.position.x, y, a.size.x, wh - 5.0)
		_menu._buttons["vs_ward_" + id] = r
		_canvas.draw_rect(r, Color(d.color, 0.28 if on else 0.06))
		_canvas.draw_rect(r, Color(d.color, 1.0 if on else 0.35), false, 3.0 if on else 1.5)
		var mid := r.get_center().y
		Guard.sign_of(_canvas, id, Vector2(r.position.x + 28.0, mid), 24.0)
		_menu._fit_text(Vector2(r.position.x + 56.0, mid + 6.0), d.name, 18, 150.0, Color.WHITE)
		_menu._fit_text(Vector2(r.position.x + 216.0, mid + 6.0), d.desc, 15, a.size.x - 270.0, Color(0.9, 0.92, 1.0, 1.0 if on else 0.75))
		if on:
			_menu._text(Vector2(r.end.x - 24.0, mid + 7.0), "✓", 20, d.color, 0)
		y += wh


# ---------------------------------------------------------------------------
# Pause menu of a match
# ---------------------------------------------------------------------------

func pause_list() -> Array:
	var list := [["resume", "Weiter", GREEN], ["controls", "Steuerung", Color(0.85, 0.85, 1.0)], ["options", "Optionen", Color(0.85, 0.85, 1.0)],
		["sound", "Ton: aus" if Sfx.muted else "Ton: an", BLUE]]
	if Versus.is_host():
		list.append(["vs_stop", "Kampf beenden", Color(1.0, 0.7, 0.4)])
	list.append(["vs_quit", "Versus verlassen", Color(1.0, 0.45, 0.4)])
	return list


func draw_pause(canvas: Control, vp: Vector2) -> void:
	_canvas = canvas
	var m = Versus.match_node
	if not is_instance_valid(m):
		return
	var x := vp.x * 0.62
	_menu._text(Vector2(x, 56), "PAUSE", 48, GOLD, 10)
	var line: String = Lang.t(V.mode().name) + "  ·  " + Lang.t(VersusMaps.MAPS[V.running.map].name)
	_menu._text(Vector2(x, 88), line, 20, Color.WHITE, 4)
	if Net.is_coop():
		_menu._text(Vector2(x, 112), "Der Kampf läuft weiter, du bist angreifbar.", 15, Color(1.0, 0.8, 0.5), 3)
	var list: Array = m.ranking()
	var h := minf(30.0, (vp.y - 170.0) / list.size())
	for i in list.size():
		var f: Dictionary = list[i]
		var y := 136.0 + h * i
		canvas.draw_rect(Rect2(x - 220, y, 440, h - 3.0), Color(m.color_of(f.id), 0.25 if f.id == m.me() else 0.1))
		canvas.draw_circle(Vector2(x - 200, y + h * 0.45), 6.0, m.color_of(f.id))
		_menu._fit_text(Vector2(x - 184, y + h * 0.68), m.name_of(f.id), 16, 200.0, Color(1, 1, 1, 0.4 if f.gone else 1.0))
		_menu._text(Vector2(x + 120, y + h * 0.68), str(f.wins), 16, Color(1.0, 0.9, 0.5), 2)
		_menu._text(Vector2(x + 180, y + h * 0.68), str(f.falls), 16, Color(1, 1, 1, 0.75), 2)
