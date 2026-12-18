extends CanvasLayer
## Skill tree screen (Tab / B / "BAUM" button). Pauses the game.
## Four trees side by side, tier 1 at the bottom, evolution on top, fusions
## in the row below. Tap a node to see it, then "Lernen" to spend a point.
## Keyboard: arrows move, Enter / J / Space learn, E = evolution for U,
## Tab / B / Esc close.

signal closed

const HEADER_H := 44.0
const FUSION_H := 46.0
const DETAIL_H := 100.0

var is_open := false
var _selected := "sword_speed"
var _t := 0.0
var _canvas: Control
var _node_rects := {}        # id -> Rect2
var _buttons := {}           # id -> Rect2
var _order: Array[String] = []  # node ids in reading order (keyboard)
var _flash := {}             # id -> time of last learn (pop effect)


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
	is_open = true
	visible = true
	_t = 0.0
	_flash.clear()   # pop times are relative to _t, which just reset
	# Start on something learnable, if anything is.
	for u: Dictionary in SkillData.UPGRADES:
		if GameState.can_learn(u):
			_selected = u.id
			break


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
	var idx := _order.find(_selected)
	match event.physical_keycode:
		KEY_TAB, KEY_B, KEY_ESCAPE, KEY_P:
			_press("close")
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
	match id:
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
				GameState.evolution = u.mode
				GameState.build_changed.emit()
				Sfx.play("pick", 1.2)


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _str(pos: Vector2, text: String, size: int, color: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0) -> void:
	var font := ThemeDB.fallback_font
	if outline > 0:
		_canvas.draw_string_outline(font, pos, text, align, width, size, outline, Color(0, 0, 0, 0.8))
	_canvas.draw_string(font, pos, text, align, width, size, color)


func _nodes_of(path: String, tier: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: Dictionary in SkillData.UPGRADES:
		if u.path == path and int(u.tier) == tier:
			out.append(u)
	return out


func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	_node_rects.clear()
	_buttons.clear()
	_order.clear()
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.03, 0.07, 0.985))

	# --- Header ---
	_str(Vector2(14, 30), "SKILLBAUM", 24, Color(1, 0.85, 0.35), -1.0, HORIZONTAL_ALIGNMENT_LEFT, 4)
	var pts := GameState.skill_points
	var pts_col := Color(0.5, 1.0, 0.6) if pts > 0 else Color(0.7, 0.7, 0.75)
	var info := "Punkte: %d   ·   Level %d   ·   %d / %d gelernt" % [pts, GameState.level, GameState.spent_ranks(), GameState.total_ranks()]
	if GameState.mastery > 0:
		info += "   ·   Meisterschaft %d" % GameState.mastery
	_str(Vector2(170, 29), info, 16, pts_col)
	var close_r := Rect2(vp.x - 52, 4, 44, 36)
	_buttons["close"] = close_r
	_canvas.draw_rect(close_r, Color(1, 1, 1, 0.12))
	_str(Vector2(close_r.position.x, close_r.position.y + 26), "X", 22, Color.WHITE, close_r.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	# --- Trees ---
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
		_str(Vector2(x0 + 8, top + 16), "%s  %d" % [info_p.short, spent], 13, col.lightened(0.2))
		for tier: int in [4, 3, 2, 1]:
			var y0 := top + (4 - tier) * row_h
			var nodes := _nodes_of(path, tier)
			var open := spent >= int(SkillData.TIER_POINTS[tier])
			var n := nodes.size()
			var gap := 6.0
			var w := (col_w - 12.0 - gap * (n - 1)) / n if n > 1 else (col_w - 12.0) * 0.62
			var h := row_h - (22.0 if tier == 4 else 12.0)
			for i in n:
				var nx := x0 + 6.0 + i * (w + gap) if n > 1 else x0 + col_w - 6.0 - w
				var r := Rect2(nx, y0 + (18.0 if tier == 4 else 6.0), w, h)
				_draw_node(nodes[i], r, col)
	# Order for keyboard navigation: row by row, top to bottom
	for tier: int in [4, 3, 2, 1]:
		for path: String in paths:
			for u in _nodes_of(path, tier):
				_order.append(u.id)

	# --- Fusion row ---
	var fy := top + tree_h + 4.0
	var fusions := _nodes_of("fusion", 5)
	var fw := (vp.x - 20.0 - 6.0 * (fusions.size() - 1)) / fusions.size()
	for i in fusions.size():
		var u: Dictionary = fusions[i]
		var ps: Array = u.paths
		var fc: Color = SkillData.PATHS[ps[0]].color.lerp(SkillData.PATHS[ps[1]].color, 0.5)
		_draw_node(u, Rect2(10.0 + i * (fw + 6.0), fy, fw, FUSION_H - 8.0), fc)
		_order.append(u.id)

	# --- Detail panel ---
	_draw_detail(Rect2(10, vp.y - DETAIL_H + 2, vp.x - 20, DETAIL_H - 8))


func _draw_node(u: Dictionary, r: Rect2, col: Color) -> void:
	_node_rects[u.id] = r
	var rk := GameState.rank(u.id)
	var mx := int(u.max)
	var open := GameState.tier_open(u)
	var learnable := GameState.can_learn(u)
	var maxed := rk >= mx
	var sel: bool = u.id == _selected

	var bg := Color(0.12, 0.11, 0.16)
	if rk > 0:
		bg = col.darkened(0.55)
	if not open:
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

	var name_col := Color.WHITE if open else Color(1, 1, 1, 0.35)
	var font := ThemeDB.fallback_font
	var fs := 12 if r.size.x < 120 else 14
	# Shrink long single words (e.g. "Schattendoppelgänger") to fit.
	var longest := 0.0
	for word: String in String(u.name).split(" "):
		longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	if longest > r.size.x - 10.0:
		fs = maxi(9, int(fs * (r.size.x - 10.0) / longest))
	_canvas.draw_multiline_string(font, r.position + Vector2(5, fs + 3), u.name, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 10, fs, 2, name_col)
	# Kind marker (top right)
	var tag := ""
	match u.kind:
		"active":
			for b: Array in SkillData.SKILL_BUTTONS:
				if b[1] == u.skill:
					tag = "[" + str(b[2]) + "]"
		"evolution":
			tag = "[U]" if GameState.evolution != u.mode or rk == 0 else "[U] aktiv"
		"modifier":
			tag = "Mod"
	if not open:
		tag = ("je %d Pkt." % SkillData.FUSION_POINTS) if u.kind == "fusion" else ("ab %d Pkt." % int(SkillData.TIER_POINTS[int(u.tier)]))
	if tag != "":
		_str(Vector2(r.position.x + r.size.x - 4 - font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, r.position.y + r.size.y - 5), tag, 11, Color(col.lightened(0.4), 0.9 if open else 0.35))
	# Rank pips (bottom left)
	var pip_w := minf(10.0, (r.size.x - 40.0) / mx - 2.0) if mx > 1 else 10.0
	for k in mx:
		var pr := Rect2(r.position + Vector2(5 + k * (pip_w + 2), r.size.y - 9), Vector2(pip_w, 5))
		_canvas.draw_rect(pr, col if k < rk else Color(1, 1, 1, 0.15 if open else 0.06))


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
	var font := ThemeDB.fallback_font
	var title := "%s   (%d / %d)" % [u.name, rk, mx]
	_str(r.position + Vector2(10, 22), title, 18, col.lightened(0.3))
	_canvas.draw_multiline_string(font, r.position + Vector2(10, 44), u.desc + ("  ·  pro Rang" if u.kind == "passive" and mx > 1 else ""), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 230, 14, 2, Color(0.88, 0.88, 0.92))
	# Requirement / status line
	var status := ""
	if rk >= mx:
		status = "Maximal"
	elif not GameState.tier_open(u):
		if u.kind == "fusion":
			var ps: Array = u.paths
			status = "Braucht je %d Punkte in %s und %s" % [SkillData.FUSION_POINTS, SkillData.PATHS[ps[0]].short, SkillData.PATHS[ps[1]].short]
		else:
			status = "Braucht %d Punkte im Baum %s (jetzt %d)" % [int(SkillData.TIER_POINTS[int(u.tier)]), SkillData.PATHS[u.path].short, GameState.path_level(u.path)]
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
	_str(Vector2(learn_r.position.x, learn_r.position.y + 25), "Lernen (1 Punkt)" if rk < mx else "Gemeistert", 16, Color(1, 1, 1, 1.0 if can else 0.4), bw, HORIZONTAL_ALIGNMENT_CENTER)
	if u.kind == "evolution" and rk > 0:
		var eq_r := Rect2(learn_r.position.x, learn_r.position.y + 44, bw, 34)
		_buttons["equip"] = eq_r
		var active: bool = GameState.evolution == u.mode
		_canvas.draw_rect(eq_r, Color(1.0, 0.8, 0.3, 0.3 if not active else 0.12))
		_canvas.draw_rect(eq_r, Color(1.0, 0.8, 0.3, 0.9), false, 2.0)
		_str(Vector2(eq_r.position.x, eq_r.position.y + 23), "Auf U aktiv" if active else "Für U wählen (E)", 15, Color.WHITE, bw, HORIZONTAL_ALIGNMENT_CENTER)
