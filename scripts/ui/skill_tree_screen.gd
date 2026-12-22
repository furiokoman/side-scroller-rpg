extends CanvasLayer
## Skill tree screen (Tab / "BAUM" button). Pauses the game.
## Three tabs (keys 1 / 2 / 3 or tap):
##   Baum       : four trees, tier 1 at the bottom, evolution on top, path
##                fusions below. Only nodes you can acquire right now (tier
##                open + proficiency reached) or already own are shown.
##   Meisterung : proficiency of sword, fist and every skill (grows by use)
##   Fusion     : fuse 2-5 skills (keys 6 / 7) or 2-4 evolutions (U)
##   Mahlstrom  : own tree of the Mahlstrom (once learned), elements (key 4)
## Keyboard: arrows move, Enter / J / Space learn, E = evolution for U /
## element into the Mahlstrom,
## Tab / Esc close.
## Controller (pad_command): stick / D-pad select, A press, B back, LB / RB
## tabs, Y = what E does.

signal closed

const HEADER_H := 44.0
const FUSION_H := 46.0
const DETAIL_H := 100.0

var is_open := false
var _selected := "sword_crit"
var _t := 0.0
var _canvas: Control
var _node_rects := {}        # id -> Rect2
var _buttons := {}           # id -> Rect2
var _order: Array[String] = []  # node ids in reading order (keyboard)
var _flash := {}             # id -> time of last learn (pop effect)
var _tab := "tree"           # tree | prof | fusion | rasengan
var _fuse_pick: Array = []   # selected skills for a skill fusion
var _evo_pick: Array = []    # selected evolutions for a U fusion
var _focus := ""             # chip the controller has selected (Meisterung, Fusion)
var _prof_open := ""         # mastery whose unlock list is shown ("" = overview)


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	visible = false


func open() -> void:
	_prof_open = ""
	is_open = true
	visible = true
	_t = 0.0
	_flash.clear()   # pop times are relative to _t, which just reset
	_fuse_pick.clear()
	_evo_pick.clear()
	# Start on something learnable, if anything is.
	# Without a skill of their own yet, players start on one.
	var no_skill := GameState.learned_actives().is_empty()
	for u: Dictionary in SkillData.UPGRADES:
		if GameState.can_learn(u) and (u.kind == "active" or not no_skill):
			_selected = u.id
			break


func current_tab() -> String:
	return _tab


## Where a button was drawn last (empty = not on screen).
func button_rect(id: String) -> Rect2:
	return _buttons.get(id, Rect2())


func close() -> void:
	is_open = false
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open or _t < 0.15:
		return
	var tap := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		tap = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = event.position
	if tap.x >= 0.0:
		get_viewport().set_input_as_handled()
		for id: String in _buttons:
			if _buttons[id].has_point(tap):
				_press(id)
				return
		for id: String in _node_rects:
			if _node_rects[id].has_point(tap):
				if _selected == id and _t > 0.3:
					_press("learn")   # second tap on the same node learns it
				_selected = id
				Sfx.play("orb", 1.4)
				return
		return

	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("skill_tree"):   # maybe not on Tab any more
		_press("close")
		return
	var idx := _order.find(_selected)
	match event.physical_keycode:
		KEY_TAB, KEY_ESCAPE:
			_press("close")
		KEY_1:
			_press("tab_tree")
		KEY_2:
			_press("tab_prof")
		KEY_3:
			_press("tab_fusion")
		KEY_4:
			if GameState.has_skill("rasengan"):
				_press("tab_rasengan")
		KEY_ENTER, KEY_SPACE, KEY_J:
			_press("learn")
		KEY_E:
			_press("equip")
		KEY_RIGHT, KEY_D:
			_move(idx, 1)
		KEY_LEFT, KEY_A:
			_move(idx, -1)
		KEY_UP, KEY_W:
			_move_vertical(-1)
		KEY_DOWN, KEY_S:
			_move_vertical(1)


## Menu command from the controller (see core/gamepad.gd).
func pad_command(cmd: String) -> void:
	if _t < 0.15:
		return
	match cmd:
		"prev", "next":
			var tabs: Array = _buttons.keys().filter(func(id: String) -> bool: return id.begins_with("tab_"))
			if not tabs.is_empty():
				_press(tabs[posmod(tabs.find("tab_" + _tab) + (1 if cmd == "next" else -1), tabs.size())])
		"tree", "start":
			_press("close")
		"back":
			_press("prof_back" if _tab == "prof" and _prof_open != "" else "close")
		"alt":
			if _on_nodes():
				_press("equip")
		"ok":
			if _on_nodes():
				_press("learn")
			elif _chips().has(_pad_focus()):
				_press(_pad_focus())
		"up", "down", "left", "right":
			var from := _selected if _on_nodes() else _pad_focus()
			var to := Gamepad.neighbor(_node_rects if _on_nodes() else _chips(), from, cmd)
			if to == from:
				return
			Sfx.play("orb", 1.4)
			if _on_nodes():
				_selected = to
			else:
				_focus = to


## Tabs with skill nodes; the others only have chips.
func _on_nodes() -> bool:
	return _tab in ["tree", "rasengan"]


## Everything on this tab the controller can select, id -> Rect2.
func _chips() -> Dictionary:
	var out := {}
	for id: String in _buttons:
		if not id.begins_with("tab_") and id != "close":
			out[id] = _buttons[id]
	return out


func _pad_focus() -> String:
	var chips := _chips()
	if chips.has(_focus) or chips.is_empty():
		return _focus
	return String(chips.keys()[0])


func _move(idx: int, step: int) -> void:
	if _order.is_empty():
		return
	_selected = _order[posmod(idx + step, _order.size())]


## Moves to the nearest node above / below the selected one.
func _move_vertical(dir: int) -> void:
	if not _node_rects.has(_selected):
		return
	var from: Vector2 = _node_rects[_selected].get_center()
	var best := ""
	var best_d := INF
	for id: String in _node_rects:
		var c: Vector2 = _node_rects[id].get_center()
		var dy := (c.y - from.y) * dir
		if dy <= 1.0:
			continue
		var d := dy + absf(c.x - from.x) * 2.0
		if d < best_d:
			best_d = d
			best = id
	if best != "":
		_selected = best


func _press(id: String) -> void:
	if id.begins_with("tab_"):
		_tab = id.substr(4)
		_prof_open = ""
		Sfx.play("orb", 1.2)
		return
	if id.begins_with("prof_"):
		_prof_open = id.substr(5) if id != "prof_back" else ""
		Sfx.play("orb", 1.4)
		return
	if id.begins_with("chip_s_"):
		_toggle(_fuse_pick, id.substr(7), SkillData.FUSION_TRAITS.size())
		return
	if id.begins_with("chip_e_"):
		_toggle(_evo_pick, id.substr(7))
		return
	if id.begins_with("unfuse_"):
		GameState.remove_skill_fusion(int(id.substr(7)))
		Sfx.play("no", 1.2)
		return
	if id.begins_with("evo_"):
		GameState.set_evolution(id.substr(4))
		Sfx.play("pick", 1.2)
		return
	match id:
		"fuse_s":
			if GameState.fuse_skills(_fuse_pick):
				Sfx.play("levelup", 1.3)
				GameInput.vibrate(60)
				_fuse_pick.clear()
			else:
				Sfx.play("no", 1.0)
		"fuse_e":
			if GameState.fuse_evos(_evo_pick):
				Sfx.play("levelup", 0.9)
				GameInput.vibrate(80)
				_evo_pick.clear()
			else:
				Sfx.play("no", 1.0)
		"close":
			Sfx.play("pick", 1.0)
			close()
		"learn":
			if GameState.learn(_selected):
				Sfx.play("pick", 1.0)
				_flash[_selected] = _t
				GameInput.vibrate(25)
			else:
				Sfx.play("no", 1.0)
		"equip":
			var u := SkillData.find(_selected)
			if u.get("kind", "") == "evolution" and GameState.rank(u.id) > 0:
				GameState.set_evolution(u.mode)
				Sfx.play("pick", 1.2)
			elif u.get("kind", "") == "element" and GameState.rank(u.id) > 0:
				GameState.toggle_ras_element(u.element)
				Sfx.play("pick", 1.3)


func _toggle(pick: Array, id: String, limit := 2) -> void:
	if id in pick:
		pick.erase(id)
	else:
		if pick.size() >= limit:
			pick.pop_front()
		pick.append(id)
	Sfx.play("orb", 1.4)


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _str(pos: Vector2, text: String, size: int, color: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0) -> void:
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	if outline > 0:
		_canvas.draw_string_outline(font, pos, text, align, width, size, outline, Color(0, 0, 0, 0.8))
	_canvas.draw_string(font, pos, text, align, width, size, color)


## Like _str, but shrinks the font until the text fits `width`.
func _str_fit(pos: Vector2, text: String, size: int, color: Color, width: float) -> void:
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	var fs := size
	while fs > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _nodes_of(path: String, tier: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: Dictionary in SkillData.UPGRADES:
		if u.path == path and int(u.tier) == tier:
			out.append(u)
	return out


func _on_draw() -> void:
	_draw_screen()
	if Gamepad.active and not _on_nodes() and _buttons.has(_pad_focus()):
		Gamepad.draw_focus(_canvas, _buttons[_pad_focus()])


func _draw_screen() -> void:
	var vp := _canvas.get_viewport_rect().size
	_node_rects.clear()
	_buttons.clear()
	_order.clear()
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.03, 0.07, 0.985))

	# --- Header: tabs, points, close ---
	var tabs := [["tree", "Baum"], ["prof", "Meisterung"], ["fusion", "Fusion"]]
	if GameState.has_skill("rasengan"):
		tabs.append(["rasengan", "Mahlstrom"])
	elif _tab == "rasengan":
		_tab = "tree"
	var tx := 10.0
	for t: Array in tabs:
		var w := 128.0
		var r := Rect2(tx, 4, w, 36)
		_buttons["tab_" + t[0]] = r
		var on: bool = _tab == t[0]
		_canvas.draw_rect(r, Color(1.0, 0.85, 0.35, 0.28 if on else 0.08))
		_canvas.draw_rect(r, Color(1.0, 0.85, 0.35, 0.9 if on else 0.3), false, 2.0)
		_str(Vector2(r.position.x, r.position.y + 25), t[1], 17, Color(1, 1, 1, 1.0 if on else 0.6), w, HORIZONTAL_ALIGNMENT_CENTER)
		tx += w + 6.0
	var pts := GameState.skill_points
	var pts_col := Color(0.5, 1.0, 0.6) if pts > 0 else Color(0.7, 0.7, 0.75)
	var info := Lang.t("Punkte: %d  ·  Lv %d") % [pts, GameState.level]
	if GameState.level_capped():
		info += Lang.t(" (Höchstlevel der Demo)")
	if GameState.mastery > 0:
		info += Lang.t("  ·  Meisterschaft %d") % GameState.mastery
	if Gamepad.active:
		info += Lang.t("  ·  %s / %s: Reiter") % [Gamepad.command_label("prev"), Gamepad.command_label("next")]
	_str_fit(Vector2(tx + 10, 29), info, 16, pts_col, vp.x - 62.0 - tx - 10.0)
	var close_r := Rect2(vp.x - 52, 4, 44, 36)
	_buttons["close"] = close_r
	_canvas.draw_rect(close_r, Color(1, 1, 1, 0.12))
	_str(Vector2(close_r.position.x, close_r.position.y + 26), Gamepad.command_label("back") if Gamepad.active else "X", 22, Color.WHITE, close_r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if _tab == "prof":
		_draw_prof(Rect2(10, HEADER_H + 4, vp.x - 20, vp.y - HEADER_H - 12))
		return
	if _tab == "fusion":
		_draw_fusion(Rect2(10, HEADER_H + 4, vp.x - 20, vp.y - HEADER_H - 12))
		return
	if _tab == "rasengan":
		_draw_skill_tree("rasengan", Rect2(10, HEADER_H, vp.x - 20, vp.y - HEADER_H - DETAIL_H))
		if not _order.has(_selected) and not _order.is_empty():
			_selected = _order[0]
		_draw_detail(Rect2(10, vp.y - DETAIL_H + 2, vp.x - 20, DETAIL_H - 8))
		return

	# --- Trees ---
	if SkillData.SKILL_TREES.has(SkillData.find(_selected).get("path", "")):
		_selected = ""   # came from the Mahlstrom tab
	var paths: Array = SkillData.PATHS.keys()
	var col_w := (vp.x - 20.0) / paths.size()
	var top := HEADER_H
	var tree_h := vp.y - HEADER_H - FUSION_H - DETAIL_H
	var row_h := tree_h / 4.0
	for c in paths.size():
		var path: String = paths[c]
		var info_p: Dictionary = SkillData.PATHS[path]
		var col: Color = info_p.color
		var x0 := 10.0 + c * col_w
		_canvas.draw_rect(Rect2(x0 + 3, top, col_w - 6, tree_h), Color(col, 0.07))
		var spent := GameState.path_level(path)
		var hidden := 0
		for u: Dictionary in SkillData.UPGRADES:
			if u.path == path and not GameState.node_visible(u):
				hidden += 1
		_str(Vector2(x0 + 8, top + 16), "%s  %d" % [Lang.t(info_p.short), spent], 13, col.lightened(0.2))
		if hidden > 0:
			_str(Vector2(x0 + 8, top + 30), Lang.t("+%d verborgen") % hidden, 10, Color(1, 1, 1, 0.35))
		for tier: int in [4, 3, 2, 1]:
			var y0 := top + (4 - tier) * row_h
			var nodes := _nodes_of(path, tier)
			var n := nodes.size()
			var gap := 6.0
			var w := (col_w - 12.0 - gap * (n - 1)) / n if n > 1 else (col_w - 12.0) * 0.62
			var h := row_h - (22.0 if tier == 4 else 12.0)
			for i in n:
				var nx := x0 + 6.0 + i * (w + gap) if n > 1 else x0 + col_w - 6.0 - w
				var r := Rect2(nx, y0 + (18.0 if tier == 4 else 6.0), w, h)
				if GameState.node_visible(nodes[i]):
					_draw_node(nodes[i], r, col)
				else:
					_canvas.draw_rect(r, Color(1, 1, 1, 0.025))
	# Order for keyboard navigation: row by row, top to bottom
	for tier: int in [4, 3, 2, 1]:
		for path: String in paths:
			for u in _nodes_of(path, tier):
				if GameState.node_visible(u):
					_order.append(u.id)

	# --- Fusion row ---
	var fy := top + tree_h + 4.0
	var fusions := _nodes_of("fusion", 5)
	var fw := (vp.x - 20.0 - 6.0 * (fusions.size() - 1)) / fusions.size()
	for i in fusions.size():
		var u: Dictionary = fusions[i]
		var ps: Array = u.paths
		var fc: Color = SkillData.PATHS[ps[0]].color.lerp(SkillData.PATHS[ps[1]].color, 0.5)
		var fr := Rect2(10.0 + i * (fw + 6.0), fy, fw, FUSION_H - 8.0)
		if GameState.node_visible(u):
			_draw_node(u, fr, fc)
			_order.append(u.id)
		else:
			_canvas.draw_rect(fr, Color(1, 1, 1, 0.025))
	if not _order.has(_selected) and not _order.is_empty():
		_selected = _order[_order.size() - 1]

	# --- Detail panel ---
	_draw_detail(Rect2(10, vp.y - DETAIL_H + 2, vp.x - 20, DETAIL_H - 8))


func _draw_node(u: Dictionary, r: Rect2, col: Color) -> void:
	_node_rects[u.id] = r
	var rk := GameState.rank(u.id)
	var mx := int(u.max)
	var tier_open := GameState.tier_open(u)
	var learnable := GameState.can_learn(u)
	var maxed := rk >= mx
	var sel: bool = u.id == _selected

	var bg := Color(0.12, 0.11, 0.16)
	if rk > 0:
		bg = col.darkened(0.55)
	if not tier_open:
		bg = Color(0.08, 0.08, 0.1)
	# Pop after learning
	var pop := 0.0
	if _flash.has(u.id):
		var age := _t - float(_flash[u.id])
		if age >= 0.0 and age < 0.25:
			pop = (0.25 - age) * 16.0
	var rr := r.grow(pop)
	_canvas.draw_rect(rr, bg)
	var border := Color(1, 1, 1, 0.15)
	var bw := 1.5
	if maxed:
		border = Color(1.0, 0.85, 0.3)
		bw = 2.5
	elif learnable:
		border = Color(col, 0.6 + 0.4 * sin(_t * 5.0))
		bw = 2.5
	if sel:
		border = Color.WHITE
		bw = 3.0
	_canvas.draw_rect(rr, border, false, bw)

	var name_col := Color.WHITE if tier_open else Color(1, 1, 1, 0.35)
	var font := ThemeDB.fallback_font
	var fs := 12 if r.size.x < 120 else 14
	# Shrink long single words (e.g. "Schattenwacht") to fit.
	var node_name := Lang.t(u.name)
	var longest := 0.0
	for word: String in node_name.split(" "):
		longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	if longest > r.size.x - 10.0:
		fs = maxi(9, int(fs * (r.size.x - 10.0) / longest))
	_canvas.draw_multiline_string(font, r.position + Vector2(5, fs + 3), node_name, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 10, fs, 2, name_col)
	# Kind marker (top right)
	var tag := ""
	match u.kind:
		"active":
			for b: Array in SkillData.SKILL_BUTTONS:
				if b[1] == u.skill:
					tag = "[" + SkillData.key_label(b[0]) + "]"
		"evolution":
			tag = "[%s]" % SkillData.key_label("ultimate") + ("" if GameState.evolution != u.mode or rk == 0 else Lang.t(" aktiv"))
		"modifier":
			tag = "Mod"
		"element":
			tag = "im Mahlstrom" if u.element in GameState.ras_elements else "Element"
	if not tier_open:
		tag = "2 Bäume" if u.kind == "fusion" else (Lang.t("ab %d Pkt.") % SkillData.tier_points(u.path, int(u.tier)))
	if tag != "":
		tag = Lang.t(tag)
		_str(Vector2(r.position.x + r.size.x - 4 - font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, r.position.y + r.size.y - 5), tag, 11, Color(col.lightened(0.4), 0.9 if tier_open else 0.35))
	# Rank pips (bottom left)
	var pip_w := minf(10.0, (r.size.x - 40.0) / mx - 2.0) if mx > 1 else 10.0
	for k in mx:
		var pr := Rect2(r.position + Vector2(5 + k * (pip_w + 2), r.size.y - 9), Vector2(pip_w, 5))
		_canvas.draw_rect(pr, col if k < rk else Color(1, 1, 1, 0.15 if tier_open else 0.06))


func _equip_key() -> String:
	return "  (%s)" % (Gamepad.command_label("alt") if Gamepad.active else "E")


func _draw_detail(r: Rect2) -> void:
	_canvas.draw_rect(r, Color(0.1, 0.1, 0.14))
	var u := SkillData.find(_selected)
	if u.is_empty():
		return
	var rk := GameState.rank(u.id)
	var mx := int(u.max)
	var col := Color(0.8, 0.8, 0.9)
	if SkillData.PATHS.has(u.path):
		col = SkillData.PATHS[u.path].color
	elif SkillData.SKILL_TREES.has(u.path):
		col = SkillData.SKILL_TREES[u.path].color
	var font := ThemeDB.fallback_font
	var title := "%s   (%d / %d)" % [Lang.t(u.name), rk, mx]
	_str(r.position + Vector2(10, 22), title, 18, col.lightened(0.3))
	var desc := Lang.t(u.desc)
	if u.kind == "evolution":
		desc = SkillData.with_u_label(desc)
	if u.kind == "active":
		for b: Array in SkillData.SKILL_BUTTONS:
			if b[1] == u.skill:
				desc = Lang.t("Taste %s: %s") % [SkillData.key_label(b[0]), desc]
	_canvas.draw_multiline_string(font, r.position + Vector2(10, 44), desc + (Lang.t("  ·  pro Rang") if u.kind == "passive" and mx > 1 else ""), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 230, 14, 2, Color(0.88, 0.88, 0.92))
	# Requirement / status line
	var status := ""
	if rk >= mx:
		status = "Maximal"
	elif not GameState.tier_open(u):
		if u.kind == "fusion":
			var ps: Array = u.paths
			status = Lang.t("Braucht %d Punkte in %s und %d in %s") % [int(u.requires[ps[0]]), Lang.t(SkillData.PATHS[ps[0]].short), int(u.requires[ps[1]]), Lang.t(SkillData.PATHS[ps[1]].short)]
		else:
			var tree_name: String = SkillData.PATHS[u.path].short if SkillData.PATHS.has(u.path) else SkillData.SKILL_TREES[u.path].short
			status = Lang.t("Braucht %d Punkte im Baum %s (jetzt %d)") % [SkillData.tier_points(u.path, int(u.tier)), Lang.t(tree_name), GameState.path_level(u.path)]
	elif not GameState.prof_ok(u):
		var parts := []
		for d: String in u.prof:
			parts.append("%s %d" % [MasteryData.discipline_name(d), int(u.prof[d])])
		status = Lang.t("Braucht Meisterung: ") + ", ".join(parts)
	elif GameState.skill_points <= 0:
		status = "Keine Skillpunkte: Gegner besiegen und leveln"
	_str(r.position + Vector2(10, r.size.y - 10), status, 13, Color(1, 0.8, 0.5))

	# Buttons
	var bw := 200.0
	var learn_r := Rect2(r.position.x + r.size.x - bw - 8, r.position.y + 8, bw, 38)
	var can := GameState.can_learn(u)
	_buttons["learn"] = learn_r
	_canvas.draw_rect(learn_r, Color(0.3, 0.9, 0.5, 0.3 if can else 0.08))
	_canvas.draw_rect(learn_r, Color(0.4, 1.0, 0.6, 0.9 if can else 0.25), false, 2.0)
	_str(Vector2(learn_r.position.x, learn_r.position.y + 25), (Lang.t("Lernen (1 Punkt)") + ("  (%s)" % Gamepad.command_label("ok") if Gamepad.active else "")) if rk < mx else "Gemeistert", 16, Color(1, 1, 1, 1.0 if can else 0.4), bw, HORIZONTAL_ALIGNMENT_CENTER)
	if u.kind == "evolution" and rk > 0:
		var eq_r := Rect2(learn_r.position.x, learn_r.position.y + 44, bw, 34)
		_buttons["equip"] = eq_r
		var active: bool = GameState.evolution == u.mode
		_canvas.draw_rect(eq_r, Color(1.0, 0.8, 0.3, 0.3 if not active else 0.12))
		_canvas.draw_rect(eq_r, Color(1.0, 0.8, 0.3, 0.9), false, 2.0)
		_str(Vector2(eq_r.position.x, eq_r.position.y + 23), SkillData.with_u_label("Auf U aktiv" if active else "Für U wählen") + ("" if active else _equip_key()), 15, Color.WHITE, bw, HORIZONTAL_ALIGNMENT_CENTER)
	if u.kind == "element" and rk > 0:
		var el_r := Rect2(learn_r.position.x, learn_r.position.y + 44, bw, 34)
		_buttons["equip"] = el_r
		var inside: bool = u.element in GameState.ras_elements
		var ec: Color = SkillData.RAS_ELEMENTS[u.element].color
		_canvas.draw_rect(el_r, Color(ec, 0.12 if inside else 0.3))
		_canvas.draw_rect(el_r, Color(ec, 0.9), false, 2.0)
		_str(Vector2(el_r.position.x, el_r.position.y + 23), Lang.t("Herausnehmen" if inside else "In den Mahlstrom") + _equip_key(), 15, Color.WHITE, bw, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------------------
# Tab: own tree of one skill (Mahlstrom)
# ---------------------------------------------------------------------------

func _draw_skill_tree(tree_id: String, area: Rect2) -> void:
	var info: Dictionary = SkillData.SKILL_TREES[tree_id]
	var col: Color = info.color
	var spent := GameState.path_level(tree_id)
	# Header line: points and the elements in the ball now.
	var els := []
	for e: String in GameState.ras_elements:
		els.append(Lang.t(SkillData.RAS_ELEMENTS[e].name))
	var line := Lang.t("%s-Baum  ·  %d Punkte  ·  Elemente im Mahlstrom: %s") % [Lang.t(info.name), spent,
		", ".join(els) if not els.is_empty() else Lang.t("keins")]
	var bc := SkillData.ras_color(GameState.ras_elements)
	_canvas.draw_circle(area.position + Vector2(14, 16), 9.0, Color(bc, 0.9))
	_canvas.draw_circle(area.position + Vector2(14, 16), 4.0, Color.WHITE)
	_str_fit(area.position + Vector2(30, 22), line, 14, col.lightened(0.3), area.size.x - 40.0)
	var top := area.position.y + 32.0
	var row_h := (area.size.y - 36.0) / 4.0
	_canvas.draw_rect(Rect2(area.position.x, top, area.size.x, row_h * 4.0), Color(col, 0.05))
	for tier: int in [4, 3, 2, 1]:
		var y0 := top + (4 - tier) * row_h
		var nodes := _nodes_of(tree_id, tier)
		var n := nodes.size()
		if n == 0:
			continue
		var gap := 8.0
		var w := minf((area.size.x - 12.0 - gap * (n - 1)) / n, 260.0)
		var total := w * n + gap * (n - 1)
		var x0 := area.position.x + (area.size.x - total) * 0.5
		for i in n:
			var r := Rect2(x0 + i * (w + gap), y0 + 5.0, w, row_h - 10.0)
			var u: Dictionary = nodes[i]
			if GameState.node_visible(u):
				var nc: Color = SkillData.RAS_ELEMENTS[u.element].color if u.kind == "element" else col
				_draw_node(u, r, nc)
				_order.append(u.id)
			else:
				_canvas.draw_rect(r, Color(1, 1, 1, 0.025))
				_str(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5), "?", 16, Color(1, 1, 1, 0.2), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)



# ---------------------------------------------------------------------------
# Tab: proficiency
# ---------------------------------------------------------------------------

func _prof_color(id: String) -> Color:
	if SkillData.STYLES.has(id):
		return SkillData.STYLES[id].color
	if MasteryData.EXTRA_DISCIPLINES.has(id):
		return MasteryData.EXTRA_DISCIPLINES[id].color
	for b: Array in SkillData.SKILL_BUTTONS:
		if b[1] == id:
			return SkillData.PATHS[b[2]].color
	return Color(0.6, 0.8, 1.0)


func _can_fly() -> bool:
	return GameState.prof_level("flight") >= MasteryData.FLIGHT_LEVEL


## Current numbers of a mastery in one line.
func _prof_line(id: String, lvl: int) -> String:
	var effect := MasteryData.prof_effect(id, lvl, _can_fly())
	if id in ["flight", "energy_mastery", "super_saiyan"]:
		return effect
	return Lang.t("+%d %% Schaden  ·  %s") % [int(round((GameState.prof_mult(id) - 1.0) * 100.0)), effect]


func _draw_prof(area: Rect2) -> void:
	if _prof_open != "" and _prof_open in GameState.disciplines():
		_draw_prof_detail(area, _prof_open)
		return
	_str_fit(area.position + Vector2(4, 20), "Meisterung wächst durch Benutzen. Bis Stufe 100 gibt es immer wieder Neues, danach geht es endlos weiter. Auswählen zeigt alles Freigeschaltete.", 15, Color(0.85, 0.85, 0.95), area.size.x - 8.0)
	var list: Array = GameState.disciplines()
	var cols := 2
	var gap := 10.0
	var w := (area.size.x - gap) / cols
	var h := minf(76.0, (area.size.y - 34.0) / ceilf(list.size() / float(cols)) - 6.0)
	for i in list.size():
		var id: String = list[i]
		var r := Rect2(area.position + Vector2((i % cols) * (w + gap), 32.0 + (i / cols) * (h + 6.0)), Vector2(w, h))
		var col := _prof_color(id)
		var active_style: bool = id == GameState.style
		_buttons["prof_" + id] = r
		_canvas.draw_rect(r, Color(col, 0.1 if not active_style else 0.2))
		_canvas.draw_rect(r, Color(col, 0.5), false, 1.5)
		var lvl := GameState.prof_level(id)
		_str(r.position + Vector2(8, 20), MasteryData.discipline_name(id, lvl) + (Lang.t("  (aktiver Stil)") if active_style else ""), 16, Color.WHITE)
		var lv_w := ThemeDB.fallback_font.get_string_size(Lang.t("Stufe %d") % lvl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_str(r.position + Vector2(r.size.x - 8 - lv_w, 20), Lang.t("Stufe %d") % lvl, 16, col.lightened(0.3))
		var bar := Rect2(r.position + Vector2(8, 27), Vector2(r.size.x - 16, 5))
		_canvas.draw_rect(bar, Color(1, 1, 1, 0.1))
		_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * GameState.prof_progress(id), bar.size.y)), col)
		var next := _next_unlock(id, lvl)
		if h > 60.0:
			_str_fit(r.position + Vector2(8, 47), _prof_line(id, lvl), 12, Color(0.85, 0.85, 0.9, 0.85), r.size.x - 16.0)
			_str_fit(r.position + Vector2(8, 64), next, 13, col.lightened(0.5), r.size.x - 16.0)
		elif h > 44.0:
			_str_fit(r.position + Vector2(8, 46), next, 13, col.lightened(0.5), r.size.x - 16.0)


## The next unlock of a mastery, by name. Flying stays a surprise (Marcel:
## no spoilers).
func _next_unlock(id: String, lvl: int) -> String:
	if GameState.prof_capped(id):
		return "Höchste Stufe der Demo. In der Vollversion geht es weiter"
	for u: Dictionary in MasteryData.unlocks(id, _can_fly()):
		if int(u.lvl) > lvl:
			return Lang.t("Nächstes: Stufe %d, %s") % [u.lvl, _unlock_name(id, u)]
	return "Alles freigeschaltet, wird endlos stärker"


func _unlock_name(id: String, u: Dictionary) -> String:
	if id == "flight" and int(u.lvl) == MasteryData.FLIGHT_LEVEL and not _can_fly():
		return "???"
	return "%s: %s" % [Lang.t(u.name), Lang.t(u.desc)] if id == "clones" and u.name == "Klone können" else Lang.t(u.name)


## Unlock list of one mastery: what you have, what comes next; the rest
## only shows its level.
func _draw_prof_detail(area: Rect2, id: String) -> void:
	var lvl := GameState.prof_level(id)
	var col := _prof_color(id)
	var back := Rect2(area.position, Vector2(110, 32))
	_chip("prof_back", back, "Zurück", Color(1.0, 0.85, 0.35), false)
	_str(area.position + Vector2(124, 23), Lang.t("%s  ·  Stufe %d") % [MasteryData.discipline_name(id, lvl), lvl], 19, col.lightened(0.4))
	_str_fit(area.position + Vector2(4, 52), _prof_line(id, lvl), 14, Color(0.85, 0.85, 0.95), area.size.x - 8.0)
	var list: Array = MasteryData.unlocks(id, _can_fly())
	var cols := 2
	var rows := int(ceil(list.size() / float(cols)))
	var gap := 10.0
	var w := (area.size.x - gap) / cols
	var h := minf(52.0, (area.size.y - 62.0) / rows - 5.0)
	var next_shown := false
	for i in list.size():
		var u: Dictionary = list[i]
		# Reads top to bottom, then the second column.
		var r := Rect2(area.position + Vector2((i / rows) * (w + gap), 62.0 + (i % rows) * (h + 5.0)), Vector2(w, h))
		var have := lvl >= int(u.lvl)
		var is_next := not have and not next_shown
		next_shown = next_shown or is_next
		_canvas.draw_rect(r, Color(col, 0.2 if have else 0.05))
		_canvas.draw_rect(r, Color(col, 0.9 if is_next else (0.5 if have else 0.15)), false, 2.0 if is_next else 1.0)
		var tint := Color.WHITE if have else Color(1, 1, 1, 0.8 if is_next else 0.35)
		_str(r.position + Vector2(8, h * 0.5 + 6.0), str(u.lvl), 17, col.lightened(0.4) if have else tint, 34.0, HORIZONTAL_ALIGNMENT_CENTER)
		var title := "???"
		var desc := ""
		if have or (is_next and _unlock_name(id, u) != "???"):
			title = u.name
			desc = u.desc
		if desc == "":
			_str(r.position + Vector2(52, h * 0.5 + 6.0), title, 15, tint)
		elif h >= 36.0:
			_str_fit(r.position + Vector2(52, h * 0.5 - 3.0), title, 15, tint, r.size.x - 60.0)
			_str_fit(r.position + Vector2(52, h * 0.5 + 14.0), desc, 12, Color(tint, tint.a * 0.8), r.size.x - 60.0)
		else:
			_str_fit(r.position + Vector2(52, h * 0.5 + 5.0), "%s: %s" % [Lang.t(title), Lang.t(desc)], 14, tint, r.size.x - 60.0)


# ---------------------------------------------------------------------------
# Tab: fusion
# ---------------------------------------------------------------------------

func _chip(id: String, r: Rect2, label: String, col: Color, on: bool, enabled := true) -> void:
	label = Lang.t(label)
	_buttons[id] = r
	_canvas.draw_rect(r, Color(col, (0.4 if on else 0.12) * (1.0 if enabled else 0.4)))
	_canvas.draw_rect(r, Color(col, 0.95 if on else 0.4), false, 3.0 if on else 1.5)
	var fs := 15
	var font := ThemeDB.fallback_font
	while fs > 9 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 8:
		fs -= 1
	_str(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.35), label, fs, Color(1, 1, 1, 1.0 if enabled else 0.45), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_fusion(area: Rect2) -> void:
	var half := (area.size.x - 12.0) * 0.5
	var left := Rect2(area.position, Vector2(half, area.size.y))
	var right := Rect2(area.position + Vector2(half + 12.0, 0), Vector2(half, area.size.y))
	_canvas.draw_rect(left, Color(0.5, 0.75, 1.0, 0.05))
	_canvas.draw_rect(right, Color(1.0, 0.8, 0.3, 0.05))

	# --- Skill fusion: 2..6 skills become one fusion core ---
	var x := left.position.x + 8.0
	var y := left.position.y + 22.0
	_str(Vector2(x, y), Lang.t("Fusionskern  (Tasten %s / %s)") % SkillData.FUSION_BUTTONS.map(SkillData.key_label), 17, Color(0.6, 0.85, 1.0))
	var n := _fuse_pick.size()
	var info := "Wähle 2 bis 5 Skills: ein neuer Angriff, jeder Teil bringt einen Effekt. Mehr Teile = teurer, aber stärker."
	if n >= 2:
		info = Lang.t("%d Teile:  Schaden %d (x%.1f)  ·  %d Energie  ·  Preis %d Punkte") % [n, int(SkillData.fusion_damage(_fuse_pick)), SkillData.fusion_power(n), int(SkillData.fusion_energy(_fuse_pick)), SkillData.fusion_price(n)]
	_str_fit(Vector2(x, y + 20), info, 12, Color(0.85, 0.85, 0.9), left.size.x - 16.0)
	var actives: Array = []
	for id: String in GameState.learned_actives():
		if SkillData.FUSION_TRAITS.has(id):
			actives.append(id)
	var cw := (left.size.x - 16.0 - 2 * 6.0) / 3.0
	for i in actives.size():
		var id: String = actives[i]
		var r := Rect2(x + (i % 3) * (cw + 6.0), y + 32.0 + (i / 3) * 40.0, cw, 34)
		var col := Color(0.6, 0.8, 1.0)
		for b: Array in SkillData.SKILL_BUTTONS:
			if b[1] == id:
				col = SkillData.PATHS[b[2]].color
		_chip("chip_s_" + id, r, SkillData.SKILLS[id].name, col, id in _fuse_pick)
	if actives.size() < 2:
		_str(Vector2(x, y + 50), "Lerne mindestens zwei aktive Skills.", 14, Color(1, 0.8, 0.5))
	var by := y + 32.0 + 2 * 40.0 + 6.0
	var can := GameState.can_fuse_skills(_fuse_pick)
	var label := "Mindestens zwei Skills wählen"
	if n >= 2:
		label = Lang.t("%s verschmelzen  (%d Punkte)") % [Lang.t(SkillData.FUSION_TITLES.get(n, "Kern")), SkillData.fusion_price(n)]
		if GameState.has_skill_fusion(_fuse_pick):
			label = "Diese Fusion hast du schon"
		elif GameState.skill_fusions.size() >= SkillData.SKILL_FUSION_SLOTS:
			label = "Beide Plätze belegt: erst eine auflösen"
		elif GameState.skill_points < SkillData.fusion_price(n):
			label = Lang.t("Braucht %d Punkte (du hast %d)") % [SkillData.fusion_price(n), GameState.skill_points]
	_chip("fuse_s", Rect2(x, by, left.size.x - 16.0, 36), label, Color(0.4, 1.0, 0.6), can, can)
	var sy := by + 46.0
	for i in SkillData.SKILL_FUSION_SLOTS:
		var r := Rect2(x, sy + i * 40.0, left.size.x - 16.0 - 96.0, 34)
		var key: String = SkillData.key_label(SkillData.FUSION_BUTTONS[i])
		if i < GameState.skill_fusions.size():
			var f: Array = GameState.skill_fusions[i]
			_canvas.draw_rect(r, Color(SkillData.fusion_color(f), 0.2))
			_str_fit(Vector2(r.position.x + 8, r.position.y + 23), "[%s]  %s" % [key, SkillData.fusion_name(f)], 14, Color.WHITE, r.size.x - 12.0)
			_chip("unfuse_%d" % i, Rect2(r.end.x + 6.0, r.position.y, 90, 34), Lang.t("Auflösen (+%d)") % (SkillData.fusion_price(f.size()) / 2), Color(1.0, 0.45, 0.4), false)
		else:
			_canvas.draw_rect(r, Color(1, 1, 1, 0.04))
			_str(Vector2(r.position.x + 8, r.position.y + 23), Lang.t("[%s]  frei") % key, 15, Color(1, 1, 1, 0.4))
	# Effects of the current selection: one line per part + bonus tiers.
	var ly := sy + 2 * 40.0 + 14.0
	var lines := []
	for id: String in _fuse_pick:
		lines.append([SkillData.FUSION_TRAITS[id].trait, SkillData.FUSION_TRAITS[id].color.lightened(0.3)])
	for k: int in [3, 4, 5]:
		if n >= k:
			lines.append([SkillData.FUSION_TIERS[k], Color(1.0, 0.85, 0.4)])
	if n >= 2 and n < 5:
		lines.append([Lang.t("Nächster Bonus mit %d Teilen: %s") % [maxi(3, n + 1), Lang.t(SkillData.FUSION_TIERS[maxi(3, n + 1)])], Color(1, 1, 1, 0.45)])
	for line: Array in lines:
		if ly > area.end.y - 4.0:
			break
		_str_fit(Vector2(x, ly), "• " + Lang.t(line[0]), 12, line[1], left.size.x - 16.0)
		ly += 15.0

	# --- Evolution fusion + U choice ---
	x = right.position.x + 8.0
	y = right.position.y + 22.0
	_str(Vector2(x, y), SkillData.with_u_label("U-Fusion"), 17, Color(1.0, 0.85, 0.4))
	_str_fit(Vector2(x, y + 20), Lang.t("Zwei oder mehr Evolutionen gleichzeitig, mit allen Effekten. Preis: %d Punkte je weitere Evolution.") % SkillData.EVO_FUSION_PRICE, 12, Color(0.85, 0.85, 0.9), right.size.x - 16.0)
	var evos: Array = GameState.learned_evolutions()
	var ew := (right.size.x - 16.0 - 6.0) / 2.0
	for i in evos.size():
		var m: String = evos[i]
		var r := Rect2(x + (i % 2) * (ew + 6.0), y + 32.0 + (i / 2) * 40.0, ew, 34)
		_chip("chip_e_" + m, r, SkillData.MODES[m].name, SkillData.MODES[m].color, m in _evo_pick)
	if evos.size() < 2:
		_str(Vector2(x, y + 50), "Lerne mindestens zwei Evolutionen (Stufe 4).", 14, Color(1, 0.8, 0.5))
	var eby := y + 32.0 + 2 * 40.0 + 6.0
	var can_e := GameState.can_fuse_evos(_evo_pick)
	var elabel := "Mindestens zwei Evolutionen wählen"
	if _evo_pick.size() >= 2:
		var price := SkillData.evo_fusion_price(_evo_pick.size())
		elabel = Lang.t("%s verschmelzen (%d P.)") % [SkillData.evo_name(GameState.evo_key(_evo_pick)), price]
		if GameState.evo_fusions.has(GameState.evo_key(_evo_pick)):
			elabel = SkillData.with_u_label("Diese U-Fusion hast du schon")
		elif GameState.skill_points < price:
			elabel = Lang.t("Braucht %d Punkte (du hast %d)") % [price, GameState.skill_points]
	_chip("fuse_e", Rect2(x, eby, right.size.x - 16.0, 36), elabel, Color(1.0, 0.8, 0.3), can_e, can_e)
	var uy := eby + 50.0
	_str(Vector2(x, uy), SkillData.with_u_label("Auf U liegt:"), 14, Color(0.85, 0.85, 0.9))
	var choices: Array = GameState.evolution_choices()
	if choices.is_empty():
		_str(Vector2(x + 100, uy), "noch keine Evolution", 14, Color(1, 1, 1, 0.6))
	# Many fusions: three narrower columns so they still fit.
	var cols := 2 if choices.size() <= 6 else 3
	var ccw := (right.size.x - 16.0 - 6.0 * (cols - 1)) / cols
	var ch := 32.0 if cols == 2 else 26.0
	for i in choices.size():
		var c: String = choices[i]
		var r := Rect2(x + (i % cols) * (ccw + 6.0), uy + 10.0 + (i / cols) * (ch + 6.0), ccw, ch)
		if r.end.y > area.end.y:
			break
		var col: Color = SkillData.MODES[SkillData.evo_parts(c)[0]].color
		var evo_label := SkillData.evo_name(c)
		if SkillData.evo_parts(c).size() > 2:
			evo_label = evo_label.replace(Lang.t("SONNENFORM"), Lang.t("SONNE"))
		_chip("evo_" + c, r, evo_label, col, GameState.evolution == c)
