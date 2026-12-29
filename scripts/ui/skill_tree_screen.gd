extends CanvasLayer
## Skilltree screen (Tab / "BAUM" button). Pauses the game.
## One board ("Geflecht", data/weave_data.gd) with every mastery as a strand
## that grows upwards as far as it is trained:
##   circle            : something a mastery unlocks
##   circle with ring  : crossing of two strands (fusion or bonus)
##   diamond           : an evolution or one of its stages
## Names appear once something is unlocked; the next symbol of a strand shows
## a small picture and the level it needs. Strands of base skills that are not
## learned yet, and of sleeping evolutions, are not there at all.
## The panel on the right explains the selected symbol and holds the buttons
## N / M (fusions of base skills) and U (evolutions).
##
## Mouse / touch: drag or wheel to scroll, tap a symbol. Tapping several base
## skills, or several evolutions, picks them for a fusion.
## Keyboard: arrows move, Enter / J / Space = tap, N / M / U put the choice on
## that button, E = element in or out, 1 / 2 / 3 jump, Tab / Esc close.
## Controller (pad_command): stick / D-pad, A = tap, LB / RB = N / M or jump,
## Y = U or element, B back.

signal closed

const BG := Color("100e1c")
const LOCKED := Color("1c1930")
const GOLD := Color(1.0, 0.86, 0.45)
const R_PERK := 19.0
const R_STAGE := 30.0
const R_BASE := 38.0
const R_EVO := 44.0
const R_OUTER := 30.0
const R_FUSION := 35.0
const R_LINK := 27.0
const DRAG_START := 10.0      # px a finger moves before it scrolls
const VIEWS := [["low", "Skills"], ["high", "Evolutionen"], ["all", "Überblick"]]

## Controller: how far left / right may climb, the strands have no rows.
const SLOPE := 0.5

var is_open := false
var _t := 0.0
var _canvas: Control
var _selected := ""
var _pick: Array = []          # strands tapped for a fusion, all of one kind
var _nodes := {}               # id -> Rect2 on the board
var _paths := []               # per strand {"pts", "lvls"}: its line, with the level of every point
var _next := {}                # node id -> true: the next symbol of a strand
var _buttons := {}             # id -> Rect2 on the screen
var news := ""                 # last unlock, selected when the screen opens
var looked_around := false     # the player moved on the board (tutorial)
var _cam := Vector2.ZERO       # board point in the middle of the view
var _cam_to := Vector2.ZERO
var _scale := 0.8
var _overview := false
var _drag_from := Vector2.INF
var _dragging := false


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_screen)
	add_child(_canvas)
	visible = false
	GameState.build_changed.connect(func() -> void:
		if is_open:
			_collect())


func open() -> void:
	is_open = true
	visible = true
	looked_around = false
	_t = 0.0
	_pick.clear()
	_overview = false
	_dragging = false
	_drag_from = Vector2.INF
	_collect()
	if _nodes.has(news):
		_selected = news
	elif not _nodes.has(_selected):
		var own := GameState.learned_actives()
		_selected = "base:%s" % (own[0] if not own.is_empty() else "sword")
	news = ""
	_look_at(_selected, true)


## A mastery just unlocked this: show it the next time the screen opens.
## key = index in MasteryData.PERKS, or a crossing.
func announce(id: String) -> void:
	news = id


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
	_cam = _cam.lerp(_cam_to, 1.0 - exp(-14.0 * delta))
	_canvas.queue_redraw()


# ---------------------------------------------------------------------------
# What is on the board
# ---------------------------------------------------------------------------

static func perk_id(strand: String, i: int) -> String:
	return "perk:%s:%d" % [strand, i]


## Symbols, lines and which ones come next. Again whenever something changes.
func _collect() -> void:
	var lay := WeaveData.layout()
	_nodes.clear()
	_next.clear()
	_paths.clear()
	for t in WeaveData.STRANDS.size():
		var id: String = WeaveData.STRANDS[t]
		if not GameState.has_strand(id):
			_paths.append({"pts": PackedVector2Array(), "lvls": PackedFloat32Array()})
			continue
		_paths.append(_path_of(t, lay.lines[t]))
		var next := ""
		for p: Dictionary in lay.lines[t]:
			var node := ""
			if p.has("base"):
				_add_node("base:" + id, p.at, _base_radius(t))
			elif p.has("perk"):
				var perk: Dictionary = MasteryData.PERKS[id][p.perk]
				node = perk_id(id, p.perk)
				_add_node(node, p.at, R_STAGE if perk.has("stage") or perk.has("evo") else R_PERK)
				if GameState.prof_level(id) >= int(perk.lvl):
					node = ""
			elif p.has("cross") and _cross_visible(p.cross):
				node = "cross:%d" % p.cross
				_add_node(node, p.at, R_FUSION if WeaveData.is_fusion(p.cross) else R_LINK)
				if GameState.prof_level(id) >= _cross_level(p.cross, t):
					node = ""   # this strand has done its part
			if next == "" and node != "":
				next = node
		if next != "":
			_next[next] = true
	if GameState.learned_actives().size() == WeaveData.BASE:
		_nodes["all"] = Rect2(WeaveData._x(4) - 360.0, lay.all - 40.0, 720.0, 80.0)
	if GameState.learned_evolutions().size() == WeaveData.BASE:
		_add_node("top", lay.top, 64.0)
	if not _nodes.has(_selected):
		_selected = "base:sword"


func _add_node(id: String, at: Vector2, r: float) -> void:
	_nodes[id] = Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0)


static func _base_radius(t: int) -> float:
	return R_BASE if t < WeaveData.BASE else (R_EVO if t < WeaveData.EVO else R_OUTER)


static func _color(id: String) -> Color:
	return WeaveData.INFO[id].color


func _cross_visible(i: int) -> bool:
	var c: Array = WeaveData.CROSSINGS[i]
	return GameState.has_strand(WeaveData.STRANDS[c[0]]) and GameState.has_strand(WeaveData.STRANDS[c[1]])


static func _cross_level(i: int, strand: int) -> int:
	var c: Array = WeaveData.CROSSINGS[i]
	return int(c[2]) if c[0] == strand else int(c[3])


## The line of a strand as many small steps. Every step knows the level at
## which it lights up, so the strand grows with its mastery.
func _path_of(t: int, line: Array) -> Dictionary:
	var id: String = WeaveData.STRANDS[t]
	# A strand doesn't bend towards a crossing nobody can see yet.
	line = line.filter(func(p: Dictionary) -> bool: return not p.has("cross") or _cross_visible(p.cross))
	var pts := PackedVector2Array([line[0].at])
	var marks := {0: 0.0}      # index in pts -> level
	var highest := 0.0
	for k in range(1, line.size()):
		var a: Vector2 = line[k - 1].at
		var b: Vector2 = line[k].at
		if a.x == b.x:
			pts.append(b)
		else:
			# Into a crossing it bends out of the straight way, out of it back in.
			var bend := Vector2(a.x if line[k].has("cross") else b.x, (a.y + b.y) * 0.5)
			for s in range(1, 9):
				var u := s / 8.0
				if line[k].has("cross") or line[k - 1].has("cross"):
					pts.append(a.lerp(bend, u).lerp(bend.lerp(b, u), u))
				else:   # only changes its place
					pts.append(Vector2(lerpf(a.x, b.x, smoothstep(0.0, 1.0, u)), lerpf(a.y, b.y, u)))
		if line[k].has("perk"):
			highest = maxf(highest, float(MasteryData.PERKS[id][line[k].perk].lvl))
			marks[pts.size() - 1] = highest
		elif line[k].has("cross"):
			highest = maxf(highest, float(_cross_level(line[k].cross, t)))
			marks[pts.size() - 1] = highest
	# Between two symbols the level climbs with the way.
	var lvls := PackedFloat32Array()
	lvls.resize(pts.size())
	lvls.fill(highest)
	var from := 0
	for to: int in marks:
		var way := 0.0
		for i in range(from + 1, to + 1):
			way += pts[i].distance_to(pts[i - 1])
		var done := 0.0
		for i in range(from + 1, to + 1):
			done += pts[i].distance_to(pts[i - 1])
			lvls[i] = lerpf(marks[from], marks[to], done / maxf(way, 1.0))
		lvls[from] = marks[from]
		from = to
	return {"pts": pts, "lvls": lvls}


## Is what this symbol stands for unlocked?
func unlocked(id: String) -> bool:
	var parts := id.split(":")
	match parts[0]:
		"perk":
			return GameState.prof_level(parts[1]) >= int(MasteryData.PERKS[parts[1]][int(parts[2])].lvl)
		"cross":
			return GameState.crossing_open(int(parts[1]))
		"all":
			return GameState.can_fuse(WeaveData.EVO_OF.keys())
		"top":
			return GameState.can_fuse(WeaveData.EVO_OF.values())
	return true


## [unlocked, all] symbols the player can see.
func progress() -> Array:
	var ids: Array = _nodes.keys().filter(func(id: String) -> bool: return not id.begins_with("base:"))
	return [ids.filter(unlocked).size(), ids.size()]


## Base skills or evolutions the panel is about: what the player tapped
## together, or what the selected symbol brings together.
func parts() -> Array:
	var p := _selected.split(":")
	match p[0]:
		"base":
			if not _pick.is_empty():
				return _pick
			return [p[1]] if WeaveData.EVO_OF.has(p[1]) or SkillData.MODES.has(p[1]) else []
		"perk":
			var perk: Dictionary = MasteryData.PERKS[p[1]][int(p[2])]
			return [perk.evo] if perk.has("evo") and unlocked(_selected) else []
		"cross":
			if WeaveData.is_fusion(int(p[1])) and unlocked(_selected):
				var c: Array = WeaveData.CROSSINGS[int(p[1])]
				return [WeaveData.STRANDS[c[0]], WeaveData.STRANDS[c[1]]]
		"all":
			return WeaveData.EVO_OF.keys() if unlocked("all") else []
		"top":
			return WeaveData.EVO_OF.values() if unlocked("top") else []
	return []


## Can the current choice go on this button (0 = N, 1 = M, 2 = U)?
func fits(slot: int) -> bool:
	var list := parts()
	if list.is_empty() or SkillData.MODES.has(list[0]) != (slot == 2):
		return false
	return GameState.can_fuse(list) or (slot == 2 and list.size() == 1 and GameState.has_evolution(list[0]))


## Element of the selected symbol ("" = none).
func _element() -> String:
	var p := _selected.split(":")
	if p[0] != "perk" or not unlocked(_selected):
		return ""
	return MasteryData.PERKS[p[1]][int(p[2])].get("element", "")


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_open or _t < 0.15:
		return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		if event.pressed:
			_touch_down(event.position)
		else:
			_touch_up(event.position)
		return
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if _drag_from != Vector2.INF:
			get_viewport().set_input_as_handled()
			if _dragging or event.position.distance_to(_drag_from) > DRAG_START:
				_dragging = true
				looked_around = true
				_cam_to = _clamped(_cam_to - event.relative / _scale)
				_cam = _cam_to
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		_cam_to = _clamped(_cam_to + Vector2(0, 130.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -130.0))
		return
	if not (event is InputEventKey and event.pressed):
		return
	get_viewport().set_input_as_handled()
	match event.physical_keycode:   # these repeat while held
		KEY_RIGHT, KEY_D:
			_move("right")
			return
		KEY_LEFT, KEY_A:
			_move("left")
			return
		KEY_UP, KEY_W:
			_move("up")
			return
		KEY_DOWN, KEY_S:
			_move("down")
			return
	if event.echo:
		return
	if event.is_action_pressed("skill_tree"):   # maybe not on Tab any more
		_press("close")
		return
	for i in 3:
		if event.is_action_pressed(_slot_action(i)):
			_press("slot_%d" % i)
			return
	match event.physical_keycode:
		KEY_TAB, KEY_ESCAPE:
			_press("close")
		KEY_1, KEY_2, KEY_3:
			_press("view_" + VIEWS[event.physical_keycode - KEY_1][0])
		KEY_ENTER, KEY_SPACE, KEY_J:
			_tap(_selected)
		KEY_E:
			_press("element")


func _touch_down(at: Vector2) -> void:
	for id: String in _buttons:
		if _buttons[id].has_point(at):
			_press(id)
			return
	if at.x < board_width():
		_drag_from = at
		_dragging = false


## A finger that did not scroll was a tap.
func _touch_up(at: Vector2) -> void:
	var was_tap := _drag_from != Vector2.INF and not _dragging
	_drag_from = Vector2.INF
	_dragging = false
	if not was_tap:
		return
	var board := _to_board(at)
	var best := ""
	var best_d := 22.0 / _scale    # fingers are not precise
	for id: String in _nodes:
		var r: Rect2 = _nodes[id]
		var d := board.distance_to(board.clamp(r.position, r.end))
		if d < best_d:
			best_d = d
			best = id
	if best != "":
		_tap(best)


## Menu command from the controller (see core/gamepad.gd).
func pad_command(cmd: String) -> void:
	if _t < 0.15:
		return
	match cmd:
		"prev", "next":
			var slot := 0 if cmd == "prev" else 1
			if fits(slot):
				_press("slot_%d" % slot)
			else:
				_press("view_" + ("low" if cmd == "prev" else "high"))
		"tree", "start", "back":
			_press("close")
		"alt":
			_press("element" if _element() != "" else "slot_2")
		"ok":
			_tap(_selected)
		"up", "down", "left", "right":
			_move(cmd)


func _move(dir: String) -> void:
	var to := Gamepad.neighbor(_nodes, _selected, dir, SLOPE)
	if to != _selected:
		looked_around = true
		_selected = to
		Sfx.play("orb", 1.4)
		_look_at(to)


## A symbol was tapped (or Enter / A on it).
func _tap(id: String) -> void:
	looked_around = true
	_selected = id
	Sfx.play("orb", 1.4)
	if _overview:
		_overview = false
		_look_at(id, true)
	var strand := id.get_slice(":", 1)
	if not id.begins_with("base:") or not (SkillData.SKILLS.has(strand) or SkillData.MODES.has(strand)):
		_pick.clear()
		return
	if not _pick.is_empty() and SkillData.MODES.has(_pick[0]) != SkillData.MODES.has(strand):
		_pick.clear()
	if _pick.has(strand):
		_pick.erase(strand)
	else:
		_pick.append(strand)


func _press(id: String) -> void:
	if id.begins_with("slot_"):
		_assign(int(id.substr(5)))
	elif id.begins_with("view_"):
		Sfx.play("orb", 1.2)
		var which := id.substr(5)
		_overview = which == "all" and not _overview
		if which != "all":
			_jump(which)
	elif id == "element":
		if _element() != "":
			GameState.toggle_ras_element(_element())
			Sfx.play("pick", 1.3)
	elif id == "close":
		Sfx.play("pick", 1.0)
		close()


## Input action of a button in the panel: N, M, U.
static func _slot_action(slot: int) -> String:
	return "ultimate" if slot == 2 else SkillData.FUSION_BUTTONS[slot]


## Is the current choice on this button already?
func _on_slot(slot: int) -> bool:
	var list := parts()
	if slot == 2:
		return not list.is_empty() and GameState.evolution == GameState.evo_key(list)
	return not list.is_empty() and GameState.skill_fusion(slot) == GameState.fusion_key(list)


## Puts the choice on a button; pressing it again takes a fusion off.
func _assign(slot: int) -> void:
	var done := false
	if fits(slot):
		if slot == 2:
			done = GameState.set_evolution(GameState.evo_key(parts()))
		else:
			done = GameState.set_skill_fusion(slot, [] if _on_slot(slot) else parts())
	Sfx.play("levelup" if done else "no", 1.3 if done else 1.0)
	if done:
		GameInput.vibrate(60)


# ---------------------------------------------------------------------------
# Camera
# ---------------------------------------------------------------------------

func _view_size() -> Vector2:
	return _canvas.get_viewport_rect().size


func _panel_width() -> float:
	return clampf(_view_size().x * 0.29, 262.0, 380.0)


## Width of the board, the rest is the panel.
func board_width() -> float:
	return _view_size().x - _panel_width()


func _clamped(at: Vector2) -> Vector2:
	var half := Vector2(board_width(), _view_size().y) * 0.5 / _scale
	var size := Vector2(WeaveData.WIDTH, WeaveData.layout().height)
	return Vector2(
		size.x * 0.5 if half.x * 2.0 >= size.x else clampf(at.x, half.x, size.x - half.x),
		clampf(at.y, half.y, size.y - half.y))


func _update_scale() -> void:
	var fit := board_width() / WeaveData.WIDTH
	_scale = _view_size().y / float(WeaveData.layout().height) if _overview else clampf(fit, 0.72, 1.0)


## Scrolls until the symbol is well inside the view.
func _look_at(id: String, at_once := false) -> void:
	if not _nodes.has(id):
		return
	_update_scale()
	var c: Vector2 = _nodes[id].get_center()
	var room := Vector2(board_width(), _view_size().y) / _scale * 0.28
	_cam_to = _clamped(c if at_once else Vector2(clampf(_cam_to.x, c.x - room.x, c.x + room.x), clampf(_cam_to.y, c.y - room.y, c.y + room.y)))
	if at_once:
		_cam = _cam_to


## To the base skills or to the evolutions (while there are none: to the
## place where they will be).
func _jump(which: String) -> void:
	_overview = false
	_update_scale()
	var lay := WeaveData.layout()
	_cam_to = _clamped(Vector2(WeaveData.WIDTH * 0.5, lay.height if which == "low" else lay.evo - 60.0))
	var best := ""
	for id: String in _nodes:
		if id.begins_with("base:") and (SkillData.MODES.has(id.substr(5)) if which == "high" else not SkillData.MODES.has(id.substr(5))):
			if best == "" or absf(_nodes[id].get_center().x - _cam_to.x) < absf(_nodes[best].get_center().x - _cam_to.x):
				best = id
	if best != "":
		_selected = best
		_pick.clear()


func _to_board(p: Vector2) -> Vector2:
	return (p - Vector2(board_width(), _view_size().y) * 0.5) / _scale + _cam


func _to_screen(p: Vector2) -> Vector2:
	return (p - _cam) * _scale + Vector2(board_width(), _view_size().y) * 0.5


# ---------------------------------------------------------------------------
# Drawing: the board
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
	while size > 8 and ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	_str(pos, text, size, color)


## Text over several lines; returns the height it took.
func _text_block(pos: Vector2, text: String, size: int, color: Color, width: float) -> float:
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	_canvas.draw_multiline_string(font, pos + Vector2(0, size), text, HORIZONTAL_ALIGNMENT_LEFT, width, size, -1, color)
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size).y


func _draw_screen() -> void:
	var vp := _view_size()
	_buttons.clear()
	_update_scale()
	_cam_to = _clamped(_cam_to)
	if _overview:
		_cam = _cam_to
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.045, 0.04, 0.085))
	for t in WeaveData.STRANDS.size():
		_draw_strand(t)
	var seen := Rect2(_to_board(Vector2.ZERO), Vector2(board_width(), vp.y) / _scale).grow(60.0)
	for id: String in _nodes:
		if seen.intersects(_nodes[id]):
			_draw_node(id)
	_draw_panel(Rect2(vp.x - _panel_width(), 0, _panel_width(), vp.y))
	_draw_views()


## Faded, because something else is being fused?
func _dimmed(strand: String) -> bool:
	return _selected.begins_with("base:") and _pick.size() > 1 and not _pick.has(strand)


func _draw_strand(t: int) -> void:
	var id: String = WeaveData.STRANDS[t]
	var pts: PackedVector2Array = _paths[t].pts
	if pts.is_empty():
		return
	var lvls: PackedFloat32Array = _paths[t].lvls
	var lvl := GameState.prof_level(id) + GameState.prof_progress(id)
	var col := _color(id)
	var fade := 0.25 if _dimmed(id) else 1.0
	var low := _to_board(Vector2(0, _view_size().y)).y + 80.0
	var high := _to_board(Vector2.ZERO).y - 80.0
	var lit := PackedVector2Array()
	var rest := PackedVector2Array()
	for i in range(1, pts.size()):
		if pts[i].y > low or pts[i - 1].y < high:
			continue
		var a := _to_screen(pts[i - 1])
		var b := _to_screen(pts[i])
		# The piece where the light ends is lit in part.
		var k := clampf((lvl - lvls[i - 1]) / (lvls[i] - lvls[i - 1]), 0.0, 1.0) if lvls[i] > lvls[i - 1] else float(lvl >= lvls[i])
		if k > 0.0:
			if lit.is_empty():
				lit.append(a)
			lit.append(a.lerp(b, k))
		if k < 1.0:
			if rest.is_empty():
				rest.append(a.lerp(b, k))
			rest.append(b)
	var thick := 6.0 if t >= WeaveData.EVO else 9.0
	if rest.size() > 1:
		_canvas.draw_polyline(rest, Color(col, 0.25 * fade), maxf(4.0 * _scale, 1.5), true)
	if lit.size() > 1:
		_canvas.draw_polyline(lit, Color(BG, 0.9), (thick + 7.0) * _scale)
		_canvas.draw_polyline(lit, Color(col, 0.95 * fade), maxf(thick * _scale, 2.0), true)
	_draw_ways_on(t, col, fade)


## From a base skill up to its evolution, and from the evolutions to the top.
func _draw_ways_on(t: int, col: Color, fade: float) -> void:
	var pts: PackedVector2Array = _paths[t].pts
	var from := pts[pts.size() - 1]
	if t < WeaveData.BASE and not _paths[t + WeaveData.BASE].pts.is_empty():
		var to: Vector2 = _paths[t + WeaveData.BASE].pts[0]
		var n := int(from.distance_to(to) / 14.0)
		for i in n:
			_canvas.draw_circle(_to_screen(from.lerp(to, float(i) / n)), maxf(2.2 * _scale, 1.0), Color(col, 0.7 * fade))
	elif t >= WeaveData.BASE and _nodes.has("top"):
		var top: Vector2 = _nodes.top.get_center()
		var curve := PackedVector2Array()
		for s in 13:
			var u := s / 12.0
			var bend := Vector2(from.x, top.y + 30.0)
			curve.append(_to_screen(from.lerp(bend, u).lerp(bend.lerp(top, u), u)))
		_canvas.draw_polyline(curve, Color(col, (0.9 if GameState.prof_level(WeaveData.STRANDS[t]) >= 100 else 0.2) * fade), maxf(5.0 * _scale, 1.5), true)


func _diamond(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])


func _draw_icon(name: String, c: Vector2, size: float, col: Color) -> void:
	_canvas.draw_texture_rect(WeaveData.icon(name), Rect2(c - Vector2(size, size) * 0.5, Vector2(size, size)), false, col)


## One symbol. state: 2 = unlocked, 1 = the next one (picture), 0 = still dark.
func _draw_shape(diamond: bool, c: Vector2, r: float, col: Color, state: int, icon_name: String, fade: float) -> void:
	var a := fade * (1.0 if state > 0 else 0.45)
	var fill := Color(col if state == 2 else LOCKED, 1.0)
	fill = fill.lerp(LOCKED, 1.0 - fade)
	var ring := Color(Color.WHITE if state == 2 and diamond else col, a)
	if diamond:
		var pts := _diamond(c, r * 1.2)
		_canvas.draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		_canvas.draw_polyline(pts, ring, 3.0 * _scale, true)
	else:
		_canvas.draw_circle(c, r, fill)
		_canvas.draw_arc(c, r, 0, TAU, 32, ring, 3.0 * _scale, true)
	if state > 0:
		_draw_icon(icon_name, c, r * (1.15 if diamond else 1.3), Color(BG if state == 2 else col, a * (1.0 if state == 2 else 0.85)))


func _draw_node(id: String) -> void:
	var r: Rect2 = _nodes[id]
	var c := _to_screen(r.get_center())
	var rad := r.size.y * 0.5 * _scale
	var p := id.split(":")
	var on := unlocked(id)
	var state := 2 if on else (1 if _next.has(id) else 0)
	var fade := 1.0
	var label := ""
	var label_col := Color(0.95, 0.94, 1.0)
	var picked := false
	match p[0]:
		"base":
			var t := WeaveData.STRANDS.find(p[1])
			fade = 0.3 if _dimmed(p[1]) else 1.0
			picked = _pick.has(p[1])
			_draw_shape(t >= WeaveData.BASE and t < WeaveData.EVO, c, rad, _color(p[1]), 2, WeaveData.INFO[p[1]].icon, fade)
			label = MasteryData.discipline_name(p[1], GameState.prof_level(p[1]))
			_label(c + Vector2(0, rad * 1.2 + 34.0 * _scale), Lang.t("Lv %d") % GameState.prof_level(p[1]), 14, Color(0.75, 0.72, 0.88, fade))
		"perk":
			var perk: Dictionary = MasteryData.PERKS[p[1]][int(p[2])]
			fade = 0.3 if _dimmed(p[1]) else 1.0
			var shape_col := _color(perk.evo) if perk.has("evo") and on else _color(p[1])
			# Flying stays a secret until it is there.
			var secret: bool = p[1] == "flight" and int(perk.lvl) == MasteryData.FLIGHT_LEVEL and not on
			_draw_shape(perk.has("stage") or perk.has("evo"), c, rad, shape_col, state, "q" if secret else String(perk.icon), fade)
			if perk.has("element") and on and GameState.ras_off.has(perk.element):
				_canvas.draw_line(c + Vector2(-rad, rad) * 0.8, c + Vector2(rad, -rad) * 0.8, Color(1.0, 0.4, 0.4), 3.0)
			if state == 2:
				label = perk.name
			elif state == 1:
				label = Lang.t("ab %d") % int(perk.lvl)
				label_col = Color(_color(p[1]).lightened(0.3))
		"cross":
			var i := int(p[1])
			var cross: Array = WeaveData.CROSSINGS[i]
			var sa: String = WeaveData.STRANDS[cross[0]]
			var sb: String = WeaveData.STRANDS[cross[1]]
			fade = 0.3 if _dimmed(sa) or _dimmed(sb) else 1.0
			_draw_cross(i, c, rad, state, fade)
			if state == 2:
				label = cross[5]
				label_col = Color(1.0, 0.92, 0.66)
			elif state == 1:
				label = Lang.t("ab %d") % cross[2] if cross[2] == cross[3] else "%d / %d" % [cross[2], cross[3]]
		"all":
			fade = 0.3 if _pick.size() > 1 and _pick.size() < 5 else 1.0
			var box := Rect2(_to_screen(r.position), r.size * _scale)
			var style := StyleBoxFlat.new()
			style.bg_color = BG
			style.border_color = Color(1, 1, 1, (1.0 if on else 0.35) * fade)
			style.set_border_width_all(maxi(2, int(4.0 * _scale)))
			style.set_corner_radius_all(int(box.size.y * 0.5))
			_canvas.draw_style_box(style, box)
			for i in WeaveData.BASE:
				var s: String = WeaveData.STRANDS[i]
				_draw_icon(WeaveData.INFO[s].icon, Vector2(_to_screen(Vector2(WeaveData._x(2 + i), 0)).x, c.y), 40.0 * _scale, Color(_color(s), (1.0 if on else 0.4) * fade))
			if on:
				label = "Allkern"
				rad *= 1.1
		"top":
			_canvas.draw_circle(c, rad, BG)
			_canvas.draw_arc(c, rad, 0, TAU, 48, Color(1, 1, 1, 1.0 if on else 0.35), 4.0 * _scale, true)
			for i in WeaveData.BASE:
				var s: String = WeaveData.STRANDS[i + WeaveData.BASE]
				_draw_icon(WeaveData.INFO[s].icon, c + Vector2.from_angle(-PI * 0.5 + i * TAU / 5.0) * rad * 0.58, 30.0 * _scale, Color(_color(s), 1.0 if on else 0.4))
	if picked:
		_canvas.draw_arc(c, rad * 1.32, 0, TAU, 40, Color(1, 1, 1, 0.95), 3.0, true)
	if id == _selected:
		var pulse := 0.75 + 0.25 * sin(_t * 6.0)
		if id == "all":
			_canvas.draw_rect(Rect2(_to_screen(r.position), r.size * _scale).grow(8.0), Color(GOLD, pulse), false, 3.0)
		else:
			_canvas.draw_arc(c, rad * 1.32 + 6.0, 0, TAU, 40, Color(GOLD, pulse), 3.5, true)
	if label != "":
		_label(c + Vector2(0, rad * (1.2 if p[0] == "base" else 1.0) + 17.0 * _scale), label, 16, Color(label_col, fade))


## Centered text below a symbol. In the overview there is no room for it.
func _label(at: Vector2, text: String, size: int, col: Color) -> void:
	if _overview:
		return
	var fs := maxi(int(size * _scale), 12)
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	var most := (WeaveData.STEP - 4.0) * _scale
	while fs > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > most:
		fs -= 1
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_str(at + Vector2(-w * 0.5, fs * 0.35), text, fs, col, -1.0, HORIZONTAL_ALIGNMENT_LEFT, 5)


## Crossing: the two colors side by side in a second ring.
func _draw_cross(i: int, c: Vector2, rad: float, state: int, fade: float) -> void:
	var cross: Array = WeaveData.CROSSINGS[i]
	var a := fade * (1.0 if state > 0 else 0.45)
	_canvas.draw_circle(c, rad, BG)
	_canvas.draw_arc(c, rad, 0, TAU, 40, Color(Color.WHITE if state == 2 else Color("77708f"), a), (4.0 if state == 2 else 2.5) * _scale, true)
	var inner := rad * 0.71
	for side in 2:
		var col := _color(WeaveData.STRANDS[cross[side]])
		var half := PackedVector2Array()
		for k in 13:
			half.append(c + Vector2.from_angle(PI * 0.5 + (PI if side == 1 else 0.0) + k * PI / 12.0) * inner)
		_canvas.draw_colored_polygon(half, Color(col if state == 2 else LOCKED, 1.0).lerp(LOCKED, 1.0 - fade))
		half.append(half[0])
		_canvas.draw_polyline(half, Color(col, a), 2.5 * _scale, true)
	if state > 0:
		_draw_icon(cross[7], c, inner * 1.25, Color(BG if state == 2 else Color.WHITE, a))


# ---------------------------------------------------------------------------
# Drawing: buttons and panel
# ---------------------------------------------------------------------------

func _button(id: String, r: Rect2, text: String, size: int, col: Color, on: bool, usable := true) -> void:
	_buttons[id] = r
	_canvas.draw_rect(r, Color(0.045, 0.04, 0.085, 0.92))
	_canvas.draw_rect(r, Color(col, 0.34 if on else (0.14 if usable else 0.05)))
	_canvas.draw_rect(r, Color(col, 0.95 if on else (0.6 if usable else 0.25)), false, 2.0)
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	while size > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > r.size.x - 12.0:
		size -= 1
	_str(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + size * 0.36), text, size, Color(1, 1, 1, 1.0 if on or usable else 0.55), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_views() -> void:
	var x := 10.0
	for v: Array in VIEWS:
		if v[0] == "high" and GameState.learned_evolutions().is_empty():
			continue
		_button("view_" + v[0], Rect2(x, 8, 112, 34), v[1], 15, GOLD, v[0] == "all" and _overview)
		x += 120.0


func _draw_panel(r: Rect2) -> void:
	_canvas.draw_rect(r, Color(0.07, 0.06, 0.13, 0.98))
	_canvas.draw_line(r.position, Vector2(r.position.x, r.end.y), Color(1, 1, 1, 0.15), 2.0)
	var x := r.position.x + 14.0
	var w := r.size.x - 28.0
	_str(Vector2(x, 30), "Skilltree", 20, GOLD)
	_button("close", Rect2(r.end.x - 52, 6, 44, 34), Gamepad.command_label("back") if Gamepad.active else "X", 19, Color.WHITE, false)
	var count := progress()
	var line := Lang.t("Lv %d") % GameState.level + "  ·  " + Lang.t("%d von %d Symbolen") % count
	if GameState.level_capped():
		line = Lang.t("Lv %d") % GameState.level + Lang.t(" (Höchstlevel der Demo)")
	_str_fit(Vector2(x, 52), line, 14, Color(0.72, 0.7, 0.85), w)
	var hidden := WeaveData.BASE - GameState.learned_actives().size()
	if hidden > 0:
		_str_fit(Vector2(x, 70), Lang.t("Noch %d Skills zu lernen") % hidden if hidden > 1 else "Noch 1 Skill zu lernen", 13, Color(0.6, 0.58, 0.75), w)
	var slots_y := r.end.y - 3 * 38.0 - 26.0
	_draw_info(Rect2(x, 80, w, slots_y - 84.0))
	_draw_slots(Rect2(x, slots_y, w, r.end.y - slots_y))


## Title, text and what can be done with the selected symbol.
func _draw_info(r: Rect2) -> void:
	var info := describe()
	var y := r.position.y
	var small := r.size.y < 300.0
	y += _text_block(Vector2(r.position.x, y), info.title, 18 if small else 21, info.color, r.size.x) + 4.0
	var strand: String = info.get("strand", "")
	if strand != "":
		var bar := Rect2(r.position.x, y + 2.0, r.size.x, 7.0)
		_canvas.draw_rect(bar, Color(1, 1, 1, 0.12))
		_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * GameState.prof_progress(strand), bar.size.y)), _color(strand))
		y += 14.0
	for text: String in info.texts:
		y += _text_block(Vector2(r.position.x, y), text, 14 if small else 16, Color(0.86, 0.85, 0.95), r.size.x) + (4.0 if small else 8.0)
	if info.has("grows"):
		y = _draw_sources(info.grows, Vector2(r.position.x, y + 2.0), r.size.x, small)
	if info.has("hint") and y + 40.0 < r.end.y:
		_text_block(Vector2(r.position.x, y), info.hint, 14 if small else 16, Color(0.72, 0.7, 0.85), r.size.x)
	var el := _element()
	if el != "":
		var is_in: bool = not GameState.ras_off.has(el)
		var key := "  [%s]" % Gamepad.command_label("alt") if Gamepad.active else ("" if GameInput.touch_ui() else "  [E]")
		_button("element", Rect2(r.position.x, y + 2.0, r.size.x, 32), Lang.t("Im Mahlstrom: an" if is_in else "Im Mahlstrom: aus") + key, 15, SkillData.RAS_ELEMENTS[el].color, is_in)


## What gives this mastery points, one line each, and how many are missing.
func _draw_sources(id: String, at: Vector2, width: float, small: bool) -> float:
	var lvl := GameState.prof_level(id)
	var fuses: bool = WeaveData.EVO_OF.has(id) and WeaveData.EVO_OF.keys().any(func(o: String) -> bool: return o != id and GameState.can_fuse([id, o]))
	var size := 13 if small else 15
	var col := _color(id).lightened(0.25)
	var y := at.y
	_str_fit(Vector2(at.x, y + size), "Das bringt Erfahrung", size, col, width)
	y += size + 6.0
	var font := ThemeDB.fallback_font
	for row: Array in MasteryData.xp_sources(id, lvl, MasteryData.clone_count(GameState.prof_level("clones")), fuses):
		var w := font.get_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_str(Vector2(at.x + width - w, y + size), row[1], size, col)
		y += _text_block(Vector2(at.x, y), row[0], size, Color(0.86, 0.85, 0.95), width - w - 12.0) + 1.0
	_str_fit(Vector2(at.x, y + size), Lang.t("Noch %d Punkte bis Stufe %d") % [MasteryData.points_missing(int(GameState.prof.get(id, 0))), lvl + 1], size, Color(0.62, 0.6, 0.76), width)
	return y + size + 10.0


## {"title", "color", "texts"} of the selected symbol, and for a mastery
## "strand" (its bar), "grows" (what trains it) and "hint" (if there is room).
func describe() -> Dictionary:
	var p := _selected.split(":")
	var on := unlocked(_selected)
	var out := {"title": "Noch verborgen", "color": Color(0.7, 0.68, 0.82), "texts": []}
	match p[0]:
		"base":
			var lvl := GameState.prof_level(p[1])
			if _pick.size() > 1:
				return _describe_fusion(_pick)
			out.title = "%s  %d" % [MasteryData.discipline_name(p[1], lvl), lvl]
			out.color = _color(p[1]).lightened(0.25)
			out.strand = p[1]
			out.texts = [WeaveData.INFO[p[1]].desc, MasteryData.prof_effect(p[1], lvl)]
			if GameState.prof_capped(p[1]):
				out.texts.append("Mehr gibt es in der Vollversion")
				return out
			out.grows = p[1]
			if WeaveData.EVO_OF.has(p[1]) and GameState.learned_actives().size() > 1:
				out.hint = "Wähle weitere Skills dazu, um sie zu fusionieren."
			elif SkillData.MODES.has(p[1]) and GameState.learned_evolutions().size() > 1:
				out.hint = "Wähle weitere Evolutionen dazu, um sie zu fusionieren."
		"perk":
			var perk: Dictionary = MasteryData.PERKS[p[1]][int(p[2])]
			if on:
				out.title = perk.name
				out.color = _color(perk.get("evo", p[1])).lightened(0.25)
				out.texts = [perk.desc]
				if perk.has("evo"):
					out.texts.append("Ihr eigener Strang beginnt weiter oben.")
				elif perk.has("element"):
					out.texts.append(Lang.t("Stufe %d von 3") % GameState.ras_element_rank(perk.element))
			else:
				out.texts = [Lang.t("%s ab Meisterung %d, du bist auf %d.") % [MasteryData.discipline_name(p[1], GameState.prof_level(p[1])), int(perk.lvl), GameState.prof_level(p[1])]]
				out.grows = p[1]
		"cross":
			var c: Array = WeaveData.CROSSINGS[int(p[1])]
			var a: String = WeaveData.STRANDS[c[0]]
			var b: String = WeaveData.STRANDS[c[1]]
			var fusion := WeaveData.is_fusion(int(p[1]))
			if on:
				out.title = c[5]
				out.color = GOLD
				var names := [MasteryData.discipline_name(a, 999), MasteryData.discipline_name(b, 999)]
				out.texts = [" + ".join(names)]
				if c[6] != "":
					out.texts.append(Lang.t(c[6]) + ("" if fusion else " " + Lang.t("Wirkt von selbst.")))
				if fusion:
					out.texts.append(Lang.t(WeaveData.EVO_FUSION_DESC) % names if c[0] >= WeaveData.BASE else "Beide lassen sich zu einem Fusionskern verbinden.")
			else:
				out.title = "Verborgene Fusion" if fusion else "Verborgene Verbindung"
				out.texts = [Lang.t("Öffnet sich mit %s auf %d und %s auf %d.") % [MasteryData.discipline_name(a, GameState.prof_level(a)), c[2], MasteryData.discipline_name(b, GameState.prof_level(b)), c[3]],
					Lang.t("Du bist auf %d und %d.") % [GameState.prof_level(a), GameState.prof_level(b)]]
		"all", "top":
			var list: Array = WeaveData.EVO_OF.keys() if p[0] == "all" else WeaveData.EVO_OF.values()
			if on:
				return _describe_fusion(list)
			out.texts = [Lang.t("Kreuzungen offen: %d von %d") % _open_crossings(list)]
	return out


## [open, all] crossings between these parts.
func _open_crossings(list: Array) -> Array:
	var open := 0
	var all := 0
	for i in list.size():
		for k in i:
			all += 1
			open += int(GameState.crossing_open(WeaveData.between(list[i], list[k])))
	return [open, all]


func _describe_fusion(list: Array) -> Dictionary:
	var evo: bool = SkillData.MODES.has(list[0])
	var ready := GameState.can_fuse(list)
	var out := {"title": " × ".join(list.map(func(s: String) -> String: return MasteryData.discipline_name(s, 999))), "color": GOLD if ready else Color(0.7, 0.68, 0.82), "texts": []}
	if evo:
		if ready:
			out.texts.append("Alle laufen gleichzeitig.")
	else:
		out.title = Lang.t(SkillData.FUSION_TITLES[list.size()]) + ": " + " · ".join(list.map(SkillData.short_name))
		if ready:
			for part: String in list:
				out.texts.append(SkillData.FUSION_TRAITS[part].trait)
			if SkillData.FUSION_TIERS.has(list.size()):
				out.texts.append(SkillData.FUSION_TIERS[list.size()])
	if not ready:
		out.texts.append(Lang.t("Kreuzungen offen: %d von %d") % _open_crossings(list))
		out.texts.append("Für diese Fusion müssen alle offen sein.")
	return out


## The three buttons a fusion or an evolution can lie on.
func _draw_slots(r: Rect2) -> void:
	_str_fit(Vector2(r.position.x, r.position.y + 14), "Auf deinen Tasten", 14, Color(0.72, 0.7, 0.85), r.size.x)
	for i in 3:
		var text := "Noch frei"
		var col := GOLD
		if i == 2:
			if GameState.evolution != "":
				text = SkillData.evo_name(GameState.evolution)
				col = SkillData.MODES[SkillData.evo_parts(GameState.evolution)[0]].color
		elif not GameState.skill_fusion(i).is_empty():
			text = SkillData.fusion_name(GameState.skill_fusion(i))
			col = SkillData.fusion_color(GameState.skill_fusion(i))
		var usable := fits(i)
		var key := SkillData.key_label(_slot_action(i))
		var box := Rect2(r.position.x, r.position.y + 21.0 + i * 38.0, r.size.x, 34)
		if usable and not _on_slot(i):
			var pad_key := "  [%s]" % Gamepad.command_label(["prev", "next", "alt"][i]) if Gamepad.active else ""
			text = Lang.t("Hierher legen") + pad_key
		elif usable and i < 2:
			text = Lang.t(text) + "  ×"
		_button("slot_%d" % i, box, "", 15, col, usable, usable)
		_str(Vector2(box.position.x + 4, box.position.y + 23), key, 16, Color.WHITE, 40, HORIZONTAL_ALIGNMENT_CENTER)
		_str_fit(Vector2(box.position.x + 48, box.position.y + 23), text, 15, Color(1, 1, 1, 1.0 if usable or text != "Noch frei" else 0.5), box.size.x - 56.0)
