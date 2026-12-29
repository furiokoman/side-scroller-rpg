extends CanvasLayer
## Heads-up display: HP / Energy / Overdrive bars, hit counter, banners,
## boss bar, boss warning and the game over / victory overlay.
## Everything is drawn procedurally on one Control.

var player: Node        # set by main.gd
var boss: Node          # set while a boss is alive
var director: Node      # knows how many enemies are left
var _left := 0
var _left_pop := 0.0

var _hits := 0
var _hit_timer := 0.0
var _pop := 0.0
var _canvas: Control
var _redraw_t := 0.0
var _time := 0.0

var _banner_title := ""
var _banner_sub := ""
var _banner_t := 0.0
var _banner_len := 2.2
var _warning_t := 0.0
## Story card (chapter intro, boss line): title, lines, time left.
var _story_title := ""
var _story_lines: Array = []
var _story_t := 0.0
var _story_len := 1.0
var _overlay_title := ""
var _overlay_sub := ""
## Checklist under the overlay's buttons: [done, name, description, reward].
var overlay_rows: Array = []
var _overlay_buttons := []     # [id, label, color]
var _button_rects := {}        # id -> Rect2 (screen space)

# Smoothly trailing values for the "damage chunk" effect on bars.
var _hp_trail := 1.0
var _boss_trail := 1.0
var _boss_bar := 0
## Color of the boss bar by how many bars wait behind it (0 = the last).
const BOSS_BAR_COLORS := [Color(0.8, 0.15, 0.3), Color(0.9, 0.5, 0.15), Color(0.85, 0.8, 0.25), Color(0.35, 0.75, 0.4), Color(0.3, 0.6, 0.9)]


## Also used by the tutorial, which points at them.
const ENERGY_BAR := Rect2(20, 44, 240, 12)
const OVERDRIVE_BAR := Rect2(20, 62, 240, 10)


func _ready() -> void:
	layer = 5
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)


## A short black blink (walking through a door).
var _blink := 0.0

func blink() -> void:
	_blink = 1.0


## Called by main.gd whenever the player lands a hit.
func register_hit(_damage: int, _crit: bool) -> void:
	_hits += 1
	_hit_timer = 1.6
	_pop = 1.0


## Hits of the running streak.
func hits() -> int:
	return _hits


## Something new in the Skilltree the player has not looked at yet
## (set by main.gd).
var tree_news := false


func banner(title: String, sub: String, seconds := 2.2) -> void:
	_banner_title = title
	_banner_sub = sub
	_banner_len = seconds * (1.8 if Settings.long_texts else 1.0)
	_banner_t = _banner_len


## Story card under the stage title. Doesn't stop the game; fades out.
func story(title: String, lines: Array, seconds := 6.5) -> void:
	_story_title = title
	_story_lines = lines
	_story_len = seconds * (1.8 if Settings.long_texts else 1.0)
	_story_t = _story_len


func warning() -> void:
	_warning_t = 2.2


func overlay(title: String, sub: String, buttons := []) -> void:
	_overlay_title = title
	_overlay_sub = sub
	_overlay_buttons = buttons


func has_button(id: String) -> bool:
	return _overlay_title != "" and _button_rects.has(id)


## Id of the overlay button at a screen position ("" = none).
func button_at(pos: Vector2) -> String:
	for id: String in _button_rects:
		if _button_rects[id].grow(8).has_point(pos):
			return id
	return ""


func _process(delta: float) -> void:
	# HUD animations run in real time (not slowed by hitstop / slow motion).
	var dt := delta / maxf(Engine.time_scale, 0.05) if Engine.time_scale > 0.0 else 0.016
	_time += dt
	_hit_timer -= dt
	if _hit_timer <= 0.0:
		_hits = 0
	_pop = maxf(0.0, _pop - dt * 6.0)
	_left_pop = maxf(0.0, _left_pop - dt * 3.0)
	_banner_t = maxf(0.0, _banner_t - dt)
	_story_t = maxf(0.0, _story_t - dt)
	_warning_t = maxf(0.0, _warning_t - dt)
	_blink = maxf(0.0, _blink - dt * 3.5)
	if is_instance_valid(player):
		_hp_trail = move_toward(_hp_trail, player.hp / player.stats.max_hp, dt * 0.5)
	if is_instance_valid(boss):
		if boss.bar_i != _boss_bar:
			_boss_bar = boss.bar_i
			_boss_trail = 1.0
		_boss_trail = move_toward(_boss_trail, boss.hp / boss.max_hp, dt * 0.4)
	# A match has enough to draw as it is: 20 times per second will do.
	_redraw_t -= dt
	if _redraw_t <= 0.0 or not VersusData.on():
		_redraw_t = 0.05
		_canvas.queue_redraw()


func banner_shown() -> bool:
	return _banner_t > 0.0


## Lower edge of the texts in the upper middle (story card, banner, warning).
func info_bottom() -> float:
	var vp := _canvas.get_viewport_rect().size
	var y := 102.0   # below the player bars
	if _story_t > 0.0:
		y = maxf(y, vp.y * 0.13 + 42.0 + 24.0 * _story_lines.size())
	if _banner_t > 0.0:
		y = (y + 54.0) if _story_t > 0.0 else maxf(y, vp.y * 0.2 + 44.0)
	if _warning_t > 0.0:
		y = maxf(y, vp.y * 0.2 + 58.0)
	return y


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _text(pos: Vector2, text: String, size: int, color: Color, center := false, outline := 6) -> void:
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	var p := pos
	if center:
		# Translations can be longer than the German text: never wider than the screen.
		var room := _canvas.get_viewport_rect().size.x - 24.0
		while size > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
			size -= 1
		p.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	if outline > 0:
		_canvas.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, color.a * 0.8))
	_canvas.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _bar(rect: Rect2, ratio: float, color: Color, trail := -1.0, glow := false, keep_back := false) -> void:
	if not keep_back:
		_canvas.draw_rect(rect.grow(3), Color(0, 0, 0, 0.6))
		_canvas.draw_rect(rect, Color(0.15, 0.12, 0.18, 0.9))
	if trail > ratio:
		_canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x * trail, rect.size.y)), Color(1, 1, 1, 0.6))
	var fill := Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0.0, 1.0), rect.size.y))
	var c := color
	if glow:
		c = color.lightened(0.25 + 0.25 * sin(_time * 8.0))
	_canvas.draw_rect(fill, c)
	_canvas.draw_rect(Rect2(fill.position, Vector2(fill.size.x, rect.size.y * 0.35)), Color(1, 1, 1, 0.18))


func _stage_label() -> String:
	if VersusData.on():
		return ""   # versus_hud.gd has the clock there
	if StageData.prologue:
		return Lang.t("PROLOG  ·  %s") % Lang.t(StageData.theme(GameState.stage).name)
	if StageData.village:
		return Lang.t("DORF  ·  %s") % Lang.t(StageData.theme(GameState.stage).name)
	if Challenges.daily_running():
		return Lang.t("TAGESSTAGE  ·  %s") % Lang.t(StageData.theme(GameState.stage).name)
	return Lang.t("STAGE %d  ·  %s") % [GameState.stage, StageData.stage_title(GameState.stage)]


## Potions on the belt and Glutsplitter, below the level.
func _draw_belt(at: Vector2) -> void:
	var low: bool = player.hp < player.stats.max_hp * 0.35 and Economy.state().potions > 0 and not StageData.village
	var pulse := (1.0 if Settings.reduce_flashes else 0.6 + 0.4 * sin(_time * 7.0)) if low else 0.0
	var x := at.x + 7.0
	for i in Economy.belt():
		var c := Vector2(x, at.y - 6.0)
		var full: bool = i < Economy.state().potions
		if low and i == Economy.state().potions - 1:
			_canvas.draw_circle(c, 11.0, Color(0.5, 1.0, 0.6, 0.35 * pulse))
		_canvas.draw_circle(c + Vector2(0, 1), 6.5, Color(0, 0, 0, 0.6))
		_canvas.draw_rect(Rect2(c + Vector2(-2.5, -10), Vector2(5, 6)), Color(0.85, 0.8, 0.7) if full else Color(0.4, 0.4, 0.45, 0.8))
		_canvas.draw_circle(c + Vector2(0, 1), 5.0, Color(0.35, 0.95, 0.5) if full else Color(0.25, 0.25, 0.3, 0.8))
		x += 18.0
	if not GameInput.touch_ui():
		_text(Vector2(x - 4.0, at.y), SkillData.key_label("potion"), 13, Color(1, 1, 1, 0.75), false, 3)
		x += ThemeDB.fallback_font.get_string_size(SkillData.key_label("potion"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 6.0
	x = maxf(x + 8.0, 134.0)
	var c := Vector2(x, at.y - 5.0)
	_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 0), c + Vector2(0, 8), c + Vector2(-6, 0)]), EconomyData.EMBER)
	_text(Vector2(x + 11.0, at.y), str(Economy.embers()), 15, Color(1.0, 0.85, 0.65), false, 4)


## Challenges that are decided in the boss fight: still possible or lost.
func _draw_live_challenges(center: Vector2) -> void:
	var rows := Challenges.live_rows()
	if rows.is_empty():
		return
	var font := ThemeDB.fallback_font
	var texts := rows.map(func(r: Array) -> String: return ("✓ " if r[1] else "✕ ") + Lang.t(r[0]))
	var widths := texts.map(func(t: String) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	var total := 18.0 * (rows.size() - 1)
	for w: float in widths:
		total += w
	var x := center.x - total * 0.5
	for i in rows.size():
		_text(Vector2(x, center.y), texts[i], 12, Color(0.6, 1.0, 0.7, 0.9) if rows[i][1] else Color(1.0, 0.55, 0.5, 0.55), false, 3)
		x += widths[i] + 18.0


func _draw_overlay_rows(center_x: float, top: float) -> void:
	var w := 700.0
	var x := center_x - w * 0.5
	_canvas.draw_rect(Rect2(x, top, w, 16.0 + 28.0 * overlay_rows.size()), Color(0.02, 0.01, 0.06, 0.55))
	for i in overlay_rows.size():
		var r: Array = overlay_rows[i]
		var y := top + 27.0 + 28.0 * i
		_canvas.draw_rect(Rect2(x + 14, y - 14, 16, 16), Color(0.5, 1.0, 0.6, 0.9) if r[0] else Color(1, 1, 1, 0.35), false, 2.0)
		if r[0]:
			_text(Vector2(x + 22, y), "✓", 15, Color(0.5, 1.0, 0.6), true, 0)
		_text(Vector2(x + 42, y), r[1], 16, Color.WHITE if r[0] else Color(1, 1, 1, 0.55), false, 3)
		_text(Vector2(x + 200, y), r[2], 15, Color(0.85, 0.87, 0.98, 0.9 if r[0] else 0.55), false, 3)
		if r[3] != "":
			_text(Vector2(x + w - 86, y), r[3], 16, Color(0.6, 1.0, 0.75), false, 3)


## How many enemies of the stage are still alive. Returns the height it takes.
func _draw_enemies_left(at: Vector2) -> float:
	if director == null or VersusData.on() or StageData.peaceful() or (Net.is_guest() and director.groups.net_left < 0):
		return 0.0
	var n: int = director.groups.left()
	if n != _left:
		_left_pop = 1.0 if n < _left else 0.0
		_left = n
	if n == 0 and is_instance_valid(boss):
		return 0.0
	var text := Lang.t("Gegner: %d") % n
	var size := 16 + int(3.0 * _left_pop)
	var w := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var c := Color(1.0, 0.72, 0.6).lerp(Color.WHITE, _left_pop) if n > 0 else Color(0.6, 1.0, 0.75)
	# A small mask in front of it, like the ones they wear.
	var m := at + Vector2(-w * 0.5 - 6.0, -6.0)
	_canvas.draw_colored_polygon(PackedVector2Array([m + Vector2(-8, -7), m + Vector2(8, -7), m + Vector2(7, 3), m + Vector2(0, 9), m + Vector2(-7, 3)]), Color(0.95, 0.93, 0.88, 0.95))
	for s: float in [-1.0, 1.0]:
		_canvas.draw_colored_polygon(PackedVector2Array([m + Vector2(s * 1.5, -1), m + Vector2(s * 6.0, -4), m + Vector2(s * 5.0, 1)]), Color(0.15, 0.05, 0.08))
	_text(at + Vector2(10.0, 0.0), text, size, c, true, 4)
	return 21.0


func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size
	if _blink > 0.0:
		_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.01, 0.04, _blink))

	# --- Player bars (top left) ---
	if is_instance_valid(player):
		var x := 20.0
		var y := 18.0
		_bar(Rect2(x, y, 300, 18), player.hp / player.stats.max_hp, Color(0.9, 0.25, 0.3), _hp_trail)
		_text(Vector2(x + 6, y + 15), "HP %d" % int(ceil(player.hp)), 14, Color.WHITE, false, 4)
		_bar(ENERGY_BAR, player.energy / player.stats.max_energy, Color(0.3, 0.6, 1.0))
		_text(Vector2(x + 248, y + 38), "ENERGY", 12, Color(0.7, 0.85, 1.0), false, 3)
		var od_full: bool = player.overdrive >= 100.0 and GameState.evolution != "" and not (player.skills and player.skills.forms_shown_sealed())
		_bar(OVERDRIVE_BAR, player.overdrive / 100.0, Color(1.0, 0.75, 0.2), -1.0, od_full)
		var od_label := "OVERDRIVE" + (Lang.t("  [%s] BEREIT!") % SkillData.key_label("ultimate") if od_full else "")
		if player.skills and player.skills.mode != "":
			od_label = Lang.t(player.skills.mode_name()) + Lang.t("  (%s halten = beenden)") % SkillData.key_label("ultimate")
		_text(Vector2(x + 248, y + 55), od_label, 12, Color(1.0, 0.85, 0.4), false, 3)

	# --- Level / XP + skill slots ---
	if is_instance_valid(player):
		var y2 := 92.0
		var list_y := y2 + 22.0   # the skill slots
		if not VersusData.on():
			_text(Vector2(20, y2), Lang.t("LV %d") % GameState.level, 16, Color(0.6, 1.0, 0.75), false, 4)
			if not StageData.prologue:
				_draw_belt(Vector2(20, y2 + 22))
				list_y += 20.0
			_bar(Rect2(64, y2 - 10, 176, 8), 1.0 if GameState.level_capped() else float(GameState.xp) / float(GameState.xp_needed()), Color(0.4, 1.0, 0.65))
		var sk = player.skills
		var slots := []
		# On touch every skill has its own button with name + cooldown, so
		# the list would only cover the fight.
		var show_list := not GameInput.touch_ui()
		for b: Array in (SkillData.SKILL_BUTTONS if show_list else []):
			if GameState.has_skill(b[1]):
				slots.append([SkillData.key_label(b[0]), SkillData.SKILLS[b[1]].name, sk.ready_ratio(b[1]) if sk else 1.0, SkillData.PATHS[b[2]].color, SealData.shown(b[1]), SealData.glow(b[1])])
		if show_list:
			if GameState.evolution != "":
				slots.append([SkillData.key_label("ultimate"), sk.mode_name() if sk and sk.mode != "" else SkillData.evo_name(GameState.evolution), player.overdrive / 100.0, Color(1.0, 0.75, 0.2), sk != null and sk.forms_shown_sealed(), 0.0])
			slots.append([SkillData.key_label("switch_style"), Lang.t("%s (Meisterung %d)") % [Lang.t(SkillData.STYLES[GameState.style].name), GameState.prof_level(GameState.style)], 1.0, SkillData.STYLES[GameState.style].color, SealData.shown(GameState.style), SealData.glow(GameState.style)])
		# Controller buttons ("RB") need wider boxes than single keys.
		var box_w := 30.0 if Gamepad.active else 18.0
		for s: Array in slots:   # the player's own keys can have long names
			box_w = maxf(box_w, ThemeDB.fallback_font.get_string_size(s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 6.0)
		for i in slots.size():
			var sy := list_y + i * 19.0
			var ratio: float = slots[i][2]
			var sealed: bool = slots[i].size() > 4 and slots[i][4]
			var glow: float = slots[i][5] if slots[i].size() > 5 else 0.0
			if sealed:
				ratio = 0.0
			var is_ready := ratio >= 1.0
			var col := Color(1, 1, 1, 0.9) if is_ready else Color(1, 1, 1, 0.4)
			_canvas.draw_rect(Rect2(20, sy - 13, box_w, 16), Color(0, 0, 0, 0.5))
			_canvas.draw_rect(Rect2(20, sy + 3 - 16 * ratio, box_w, 16 * ratio), Color(slots[i][3], 0.65))
			_text(Vector2(20 + box_w * 0.5, sy), slots[i][0], 13, Color.WHITE, true, 3)
			_text(Vector2(26 + box_w, sy), slots[i][1], 14, col.lerp(Color(1.0, 0.95, 0.6), glow), false, 3)
			if sealed:
				_canvas.draw_line(Vector2(21, sy + 2), Vector2(19 + box_w, sy - 12), Color(0.72, 0.62, 0.95), 2.0)
			elif glow > 0.0:
				_canvas.draw_rect(Rect2(18, sy - 15, box_w + 4, 20), Color(1.0, 0.95, 0.6, glow), false, 2.0)
		if tree_news:
			var blink := 0.65 + 0.35 * sin(_time * 5.0)
			_text(Vector2(250, y2), Lang.t("Neu im Skilltree") + ("" if GameInput.touch_ui() else "  [%s]" % SkillData.key_label("skill_tree")), 15, Color(0.5, 1.0, 0.6, blink), false, 4)
		var mode_y := list_y + slots.size() * 19.0 - 8.0
		if sk and sk.mode != "":
			_bar(Rect2(20, mode_y, 220, 6), sk.mode_time / sk.mode_duration, SkillData.MODES[sk.mode].color, -1.0, true)
		if sk and sk.charge_t >= (0.1 if sk.charge_skill in SkillData.CHARGED_SHOTS else 0.0):
			# One ring per second of charge, plus the current power.
			var k := fposmod(sk.charge_t, 1.0)
			var laps := int(sk.charge_t)
			var pp: Vector2 = player.get_global_transform_with_canvas().origin
			var col := Color(0.5, 0.85, 1.0).lerp(Color(1.0, 0.95, 0.5), clampf(laps / 5.0, 0.0, 1.0))
			if laps > 0:
				_canvas.draw_arc(pp + Vector2(0, -110), 18, 0, TAU, 24, Color(col, 0.35), 4.0)
			_canvas.draw_arc(pp + Vector2(0, -110), 18, -PI / 2, -PI / 2 + TAU * k, 24, col, 4.0)
			if sk.charge_t >= 0.25:
				_text(pp + Vector2(0, -136), "x%.1f" % sk.charge_power(), 16, col, true, 4)

	# --- Stage label (top center) ---
	var stage_text := _stage_label()
	var stage_w := ThemeDB.fallback_font.get_string_size(stage_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	# Big texts (Settings.ui_scale): keep right of the HP bar.
	_text(Vector2(maxf(vp.x * 0.5, 334.0 + stage_w * 0.5), 28), stage_text, 18, Color(1, 1, 1, 0.7), true, 4)
	var fight_y := 92.0 if is_instance_valid(boss) and boss.hp > 0.0 else 50.0
	fight_y += _draw_enemies_left(Vector2(vp.x * 0.5, fight_y))
	if Net.in_room() and not VersusData.on():
		var col := Color(0.5, 1.0, 0.6, 0.8) if Net.is_coop() else Color(1.0, 0.85, 0.4, 0.8)
		_text(Vector2(vp.x * 0.5, fight_y), Net.status_text(), 14, col, true, 3)

	# --- Boss bar: slim, right under the stage title (out of the fight) ---
	if is_instance_valid(boss) and boss.hp > 0.0:
		# Keep clear of the skill list on the left and the pause button.
		var w := minf(460.0, vp.x - 260.0 - 110.0)
		var bx := maxf((vp.x - w) * 0.5, 260.0)
		var r := Rect2(bx, 50, w, 8)
		# One life bar at a time; the color tells which one, the diamonds
		# next to the name how many are still waiting behind it.
		var total: int = boss.bars.size()
		var left: int = total - 1 - boss.bar_i
		var col: Color = BOSS_BAR_COLORS[clampi(left, 0, BOSS_BAR_COLORS.size() - 1)]
		if left > 0:
			_canvas.draw_rect(r, BOSS_BAR_COLORS[clampi(left - 1, 0, BOSS_BAR_COLORS.size() - 1)].darkened(0.45))
		_bar(r, boss.hp / boss.max_hp, col, _boss_trail, false, left > 0)
		_text(Vector2(bx + w * 0.5, 46), "%s  ·  LV %d" % [Lang.t(boss.display_name), boss.level()], 14, Color(1.0, 0.8, 0.85), true, 3)
		for i in total - 1:
			var c := Vector2(bx + w - 8.0 - 14.0 * i, 40)
			var on := i < left
			_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)]),
				Color(0, 0, 0, 0.7))
			_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)]),
				BOSS_BAR_COLORS[clampi(i, 0, BOSS_BAR_COLORS.size() - 1)] if on else Color(0.3, 0.28, 0.33))
		_draw_live_challenges(Vector2(bx + w * 0.5, 74))

	# --- Combo counter (right side) ---
	if _hits >= 2:
		var size := int(46 + _pop * 14)
		var a := clampf(_hit_timer * 2.0, 0.0, 1.0)
		var text := "%d HITS" % _hits
		var w2 := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_text(Vector2(vp.x - w2 - 40, 170), text, size, Color(1, 0.8, 0.3, a), false, 8)

	# --- Banner (a group is met, beaten, ...) ---
	if _banner_t > 0.0:
		var a := clampf(_banner_t * 2.0, 0.0, 1.0) * clampf((_banner_len - _banner_t) * 6.0, 0.0, 1.0)
		# High up, out of the fight; below the story card while one shows.
		var y := vp.y * 0.2 + 20.0
		if _story_t > 0.0 and _overlay_title == "":
			y = vp.y * 0.13 + 30.0 + 46.0 + 24.0 * _story_lines.size() + 20.0
		_canvas.draw_rect(Rect2(0, y - 38, vp.x, 62 if _banner_sub != "" else 48), Color(0, 0, 0, 0.3 * a))
		# Lines of the story are longer than titles.
		var size := 32
		while size > 18 and ThemeDB.fallback_font.get_string_size(Lang.t(_banner_title), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > vp.x - 160.0:
			size -= 2
		_text(Vector2(vp.x * 0.5, y), _banner_title, size, Color(1, 1, 1, a), true)
		if _banner_sub != "":
			_text(Vector2(vp.x * 0.5, y + 18), _banner_sub, 15, Color(1, 0.9, 0.7, a), true, 4)

	# --- Story card ---
	if _story_t > 0.0 and _overlay_title == "":
		var a := clampf(_story_t * 1.5, 0.0, 1.0) * clampf((_story_len - _story_t) * 3.0, 0.0, 1.0)
		var y := vp.y * 0.13 + 30.0
		var h := 46.0 + 24.0 * _story_lines.size()
		# As wide as the longest line needs.
		var w := 640.0
		for l in _story_lines:
			w = maxf(w, ThemeDB.fallback_font.get_string_size(String(l), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 48.0)
		_canvas.draw_rect(Rect2(vp.x * 0.5 - w * 0.5, y - 34, w, h), Color(0.02, 0.01, 0.06, (0.6 if Settings.ui_scale <= 1.0 else 0.92) * a))   # big texts: it covers the skill list
		_canvas.draw_rect(Rect2(vp.x * 0.5 - w * 0.5, y - 34, w, 3), Color(0.7, 0.55, 1.0, 0.8 * a))
		_text(Vector2(vp.x * 0.5, y), _story_title, 26, Color(1.0, 0.88, 0.55, a), true, 5)
		for i in _story_lines.size():
			_text(Vector2(vp.x * 0.5, y + 28 + i * 24), String(_story_lines[i]), 17, Color(0.92, 0.9, 1.0, a), true, 4)

	# --- Boss warning ---
	if _warning_t > 0.0:
		var blink := 0.5 if Settings.reduce_flashes else 0.5 + 0.5 * sin(_time * 14.0)
		var y := vp.y * 0.2 + 30.0
		_canvas.draw_rect(Rect2(0, y - 46, vp.x, 72), Color(0.6, 0.0, 0.1, 0.4))
		_canvas.draw_rect(Rect2(0, y - 50, vp.x, 3), Color(1, 0.2, 0.2, 0.9))
		_canvas.draw_rect(Rect2(0, y + 25, vp.x, 3), Color(1, 0.2, 0.2, 0.9))
		_text(Vector2(vp.x * 0.5, y), "! WARNING !", 42, Color(1, 0.3 + 0.5 * blink, 0.3, 1), true, 6)
		_text(Vector2(vp.x * 0.5, y + 19), "Ein mächtiger Gegner nähert sich", 15, Color(1, 0.85, 0.85), true, 4)

	# --- Game over / victory overlay ---
	if _overlay_title != "":
		_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.6))
		# Higher up when the challenges below would not fit (big texts).
		var ty := vp.y * 0.45
		if not overlay_rows.is_empty():
			ty = minf(ty, vp.y - 186.0 - 28.0 * overlay_rows.size())
		_text(Vector2(vp.x * 0.5, ty), _overlay_title, 64, Color(1, 0.85, 0.4), true, 10)
		var a := 0.6 + 0.4 * sin(_time * 4.0)
		_text(Vector2(vp.x * 0.5, ty + 50), _overlay_sub, 22, Color(1, 1, 1, a), true, 4)
		_button_rects.clear()
		var gap := 24.0
		var n := _overlay_buttons.size()
		# Optional 4th entry: button width (default 230).
		var total := gap * (n - 1)
		for b: Array in _overlay_buttons:
			total += float(b[3]) if b.size() > 3 else 230.0
		var fit := minf(1.0, (vp.x - 24.0) / total)   # big texts: narrower buttons
		total *= fit
		gap *= fit
		var bx := vp.x * 0.5 - total * 0.5
		var by := minf(ty + 80.0, vp.y - 70.0)
		for i in n:
			var b: Array = _overlay_buttons[i]
			var bw: float = (float(b[3]) if b.size() > 3 else 230.0) * fit
			var r := Rect2(bx, by, bw, 54)
			bx += bw + gap
			_button_rects[b[0]] = r
			var c: Color = b[2]
			_canvas.draw_rect(r, Color(c, 0.25 if i == 0 else 0.15))
			_canvas.draw_rect(r, Color(c, 0.9), false, 3.0)
			var bs := 22
			while bs > 11 and ThemeDB.fallback_font.get_string_size(b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x > bw - 14.0:
				bs -= 1
			_text(Vector2(r.get_center().x, r.position.y + 35), b[1], bs, Color.WHITE, true, 4)

	# (Challenges sit below the buttons.)
		if not overlay_rows.is_empty():
			_draw_overlay_rows(vp.x * 0.5, by + 78.0)

	# --- Controls help (keyboard / controller, first seconds) ---
	if not GameInput.touch_ui() and _time < 12.0 and not VersusData.on() and not GameState.tutorial_running() and not StageData.peaceful():
		var a := clampf(12.0 - _time, 0.0, 1.0) * 0.75
		var help := ""
		if Gamepad.active:
			help = Lang.t("Stick: Laufen  %s: Springen  %s: Dash  %s: Kombo  %s: Evolution  %s: Skilltree  %s: Pause, alle Tasten unter Steuerung") % ["jump", "dash", "attack", "ultimate", "skill_tree", "pause"].map(SkillData.key_label)
		else:
			help = Lang.t("%s/%s: Laufen  %s: Springen  %s: Dash  %s: Kombo  %s: Schwert/Faust  %s %s %s %s %s: Skills  %s: Klone weg  %s: Evolution  %s: Skilltree") % ["move_left", "move_right", "jump", "dash", "attack", "switch_style", "skill_1", "skill_2", "skill_3", "skill_4", "skill_5", "clones_dismiss", "ultimate", "skill_tree"].map(SkillData.key_label)
		var fs := 15
		while fs > 9 and ThemeDB.fallback_font.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > vp.x - 40.0:
			fs -= 1
		_text(Vector2(20, vp.y - 40), help, fs, Color(1, 1, 1, a), false, 4)

	# --- Portrait phone: ask to rotate ---
	if vp.y > vp.x:
		_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.85))
		_text(Vector2(vp.x * 0.5, vp.y * 0.5), "Bitte Handy quer halten", 40, Color.WHITE, true)
