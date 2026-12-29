extends RefCounted
## "Weltkarte": the map of Aurem, where a run begins. One picture per act (or
## round of the endless watch), one marker per stage; next to it what the
## chosen stage still holds: its boss, challenges, secrets, best time.
## Drawn on the menu's canvas; its buttons begin with "map_", so
## menu_layer.gd hands their presses over to press().
##
## What nobody has reached yet lies under clouds and has no name.

const MapArt := preload("res://scripts/ui/map_art.gd")
const REGIONS := 5
const GOLD := Color(1.0, 0.85, 0.35)
const GREEN := Color(0.4, 1.0, 0.6)
const BLUE := Color(0.6, 0.8, 1.0)

var _menu: CanvasLayer      # menu_layer.gd: _text, _button, signals
var _art := MapArt.new()
var stage := 1              # chosen stage
var _t := 0.0


func _init(menu: CanvasLayer) -> void:
	_menu = menu


func opened() -> void:
	stage = clampi(Challenges.story_stage() if Challenges.daily_running() else GameState.stage, 1, reached())


## The furthest stage one can start at.
static func reached() -> int:
	return maxi(1, GameState.best_stage)


func process(delta: float) -> void:
	_t += delta


## Keyboard: A / D go along the road, W / S turn the page, J / Enter start,
## V goes to the village.
func key_choice(event: InputEvent) -> String:
	if event.is_action_pressed("pause"):
		return "map_back"
	if event.is_action_pressed("move_left"):
		return "map_prev"
	if event.is_action_pressed("move_right"):
		return "map_next"
	if event.is_action_pressed("fly_up"):
		return "map_page_next"
	if event.is_action_pressed("fly_down"):
		return "map_page_prev"
	if event.is_action_pressed("attack") or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_ENTER):
		return "map_play" if can_play() else ""
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_V and village_open():
		return "map_village"
	return ""


## Controller: the stick goes along the road, LB / RB turn the page.
func pad_command(cmd: String) -> void:
	var id: String = {"left": "map_prev", "right": "map_next", "up": "map_page_next", "down": "map_page_prev",
		"next": "map_page_next", "prev": "map_page_prev", "ok": "map_play", "start": "map_play", "alt": "map_village", "back": "map_back"}.get(cmd, "")
	if id != "" and (id != "map_play" or can_play()) and (id != "map_village" or village_open()):
		_menu._press(id)


func press(id: String) -> void:
	match id:
		"map_prev":
			stage = wrapi(stage - 2, 0, reached()) + 1
		"map_next":
			stage = wrapi(stage, 0, reached()) + 1
		"map_page_prev":
			if _page() > 0:
				stage -= REGIONS
		"map_page_next":
			if _page() < (reached() - 1) / REGIONS:
				stage = mini(stage + REGIONS, reached())
		"map_play":
			if can_play():
				_menu.stage_pressed.emit(stage)
		"map_village":
			if village_open():
				_menu.village_pressed.emit()
		"map_back":
			_menu.map_back()
		_:
			var st := _page() * REGIONS + int(id.trim_prefix("map_at_")) + 1
			if st <= reached():
				stage = st


## In a co-op room the host's stage is everyone's stage.
func can_play() -> bool:
	return not Net.in_room()


## Not before the story has begun, and not from where one already is.
func village_open() -> bool:
	return can_play() and not StageData.village and not GameState.prologue_due()


func _page() -> int:
	return (stage - 1) / REGIONS


func draw(canvas: Control, vp: Vector2) -> void:
	canvas.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vp.x, 0), vp, Vector2(0, vp.y)]),
		PackedColorArray([Color(0.08, 0.1, 0.17), Color(0.06, 0.08, 0.15), Color(0.02, 0.03, 0.06), Color(0.04, 0.05, 0.09)]))
	var tight := vp.y < 620.0
	var head := 46.0 if tight else 66.0
	var side := clampf(vp.x * 0.33, 270.0, 420.0)
	var room := Rect2(14.0, head, vp.x - side - 42.0, vp.y - head - 14.0)
	# The picture keeps its shape, give or take a little.
	var size := MapArt.SIZE * minf(room.size.x / MapArt.SIZE.x, room.size.y / MapArt.SIZE.y)
	size = (size * 1.06).min(room.size)
	var r := Rect2(room.get_center() - size * 0.5, size)
	var first := _page() * REGIONS + 1
	var known := clampi(reached() - first + 1, 1, REGIONS)
	_art.draw(canvas, r, mini(StoryData.act(first), 5), known, 0.0 if Settings.reduce_flashes else _t)
	_header(canvas, room, first, head, tight)
	for i in REGIONS:
		_marker(canvas, MapArt.at(r, MapArt.SPOTS[i]), i, first + i, tight)
	_panel(canvas, Rect2(vp.x - side - 14.0, 14.0, side, vp.y - 28.0), tight)


func _header(canvas: Control, room: Rect2, first: int, head: float, tight: bool) -> void:
	var y := head * 0.68
	var bw := 54.0
	_menu._fit_text_centered(Vector2(room.get_center().x, y), StoryData.act_title(first), 21 if tight else 28, room.size.x - bw * 2.0 - 30.0, GOLD)
	# A line that fades out to both sides, with a jewel in the middle.
	var m := Vector2(room.get_center().x, head - 7.0)
	var half := room.size.x * 0.26
	for dir: float in [-1.0, 1.0]:
		canvas.draw_polygon(PackedVector2Array([m + Vector2(dir * 10.0, -1.5), m + Vector2(dir * half, 0), m + Vector2(dir * 10.0, 1.5)]),
			PackedColorArray([GOLD, Color(GOLD, 0.0), GOLD]))
	canvas.draw_colored_polygon(PackedVector2Array([m + Vector2(-6, 0), m + Vector2(0, -4), m + Vector2(6, 0), m + Vector2(0, 4)]), GOLD)
	if _page() > 0:
		_menu._button("map_page_prev", Rect2(room.position.x, 6, bw, head - 12.0), "◀", BLUE)
	if _page() < (reached() - 1) / REGIONS:
		_menu._button("map_page_next", Rect2(room.end.x - bw, 6, bw, head - 12.0), "▶", BLUE)


## State of one stage: a flag, the watchfire, a lock of clouds.
func _marker(canvas: Control, c: Vector2, i: int, st: int, tight: bool) -> void:
	var open := st <= reached()
	var beaten := st < reached()
	var k := 0.8 if tight else 1.0
	var pulse := 0.0 if Settings.reduce_flashes else sin(_t * 4.0)
	if open:
		_menu._buttons["map_at_%d" % i] = Rect2(c - Vector2(38, 38) * k, Vector2(76, 76) * k)
	if not open:
		canvas.draw_circle(c, 21.0 * k, Color(0.2, 0.25, 0.38, 0.55))
		canvas.draw_arc(c, 20.0 * k, 0.0, TAU, 30, Color(1, 1, 1, 0.5), 2.0, true)
		_menu._text(c + Vector2(0, 7.0 * k), "?", int(20 * k), Color(1, 1, 1, 0.85), 0)
		return
	# A coin: shadow, metal rim, dark face, light from above.
	var rim := Color(0.36, 0.86, 0.52) if beaten else Color(1.0, 0.8, 0.34)
	canvas.draw_circle(c + Vector2(2, 5) * k, 27.0 * k, Color(0, 0, 0, 0.4))
	if st == stage:
		canvas.draw_circle(c, (34.0 + pulse * 2.0) * k, Color(1.0, 0.92, 0.6, 0.3))
		canvas.draw_arc(c, (32.0 + pulse * 2.0) * k, 0.0, TAU, 40, Color(1, 1, 1, 0.95), 3.0, true)
	canvas.draw_circle(c, 27.0 * k, rim.darkened(0.55))
	canvas.draw_circle(c, 25.5 * k, rim)
	canvas.draw_arc(c, 24.0 * k, PI * 1.05, PI * 1.75, 16, rim.lightened(0.6), 2.5 * k, true)
	canvas.draw_circle(c, 21.0 * k, rim.darkened(0.6))
	canvas.draw_circle(c, 20.0 * k, Color(0.08, 0.1, 0.18))
	canvas.draw_circle(c + Vector2(0, -3) * k, 15.5 * k, Color(0.14, 0.18, 0.3))
	_menu._text(c + Vector2(0, 7.0 * k), str(st), int(22 * k), Color.WHITE, 0)
	if StoryData.watchfire(st) != "":
		_fire(canvas, c + Vector2(30, -20) * k, k, StoryData.watchfire(st) == "lit" or beaten)
	_plate(canvas, c + Vector2(0, 39.0 * k), StageData.theme(st).name, int(17 * k) + 1, k)
	# Small dots: secrets of the stage, the found ones filled.
	var n := total_secrets(st)
	var found := GameState.secrets_found(st)
	for d in n:
		var p := c + Vector2((d - (n - 1) * 0.5) * 13.0, 60.0) * k
		canvas.draw_circle(p, 5.4 * k, Color(0, 0, 0, 0.7))
		canvas.draw_circle(p, 4.0 * k, GOLD if d < found else Color(0.45, 0.45, 0.52))


## The name of the region on a dark band that fades out at both ends.
func _plate(canvas: Control, c: Vector2, text: String, size: int, k: float) -> void:
	var half: float = ThemeDB.fallback_font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5 + 4.0
	var h := 11.5 * k
	var tail := 16.0 * k
	var dark := Color(0.07, 0.06, 0.1, 0.78)
	canvas.draw_rect(Rect2(c.x - half, c.y - h, half * 2.0, h * 2.0), dark)
	for dir: float in [-1.0, 1.0]:
		var x := c.x + half * dir
		canvas.draw_polygon(PackedVector2Array([Vector2(x, c.y - h), Vector2(x + tail * dir, c.y - h), Vector2(x + tail * dir, c.y + h), Vector2(x, c.y + h)]),
			PackedColorArray([dark, Color(dark, 0.0), Color(dark, 0.0), dark]))
	_menu._text(c + Vector2(0, 6.0 * k), text, size, Color(1, 0.97, 0.88), 3)


func _fire(canvas: Control, c: Vector2, k: float, lit: bool) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 3) * k, c + Vector2(9, 3) * k, c + Vector2(5, 11) * k, c + Vector2(-5, 11) * k]), Color(0.55, 0.5, 0.5))
	if not lit:
		return
	var sway := 0.0 if Settings.reduce_flashes else sin(_t * 7.0 + c.x) * 2.0
	canvas.draw_circle(c + Vector2(0, -4) * k, 15.0 * k, Color(1.0, 0.6, 0.2, 0.3))
	canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 3) * k, c + Vector2(8, 3) * k, c + Vector2(sway, -20) * k]), Color(1.0, 0.55, 0.18))
	canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 3) * k, c + Vector2(4, 3) * k, c + Vector2(sway * 0.6, -10) * k]), Color(1.0, 0.92, 0.55))


static func total_secrets(st: int) -> int:
	return ObjectData.secrets(StageData.story_layout(st)).size()


## What the chosen stage has and what is still missing there.
func _panel(canvas: Control, r: Rect2, tight: bool) -> void:
	canvas.draw_rect(r, Color(1.0, 0.9, 0.6, 0.06))
	canvas.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(GOLD, 0.8))
	var x := r.position.x + 16.0
	var w := r.size.x - 32.0
	var cx := r.get_center().x
	var y := r.position.y + (30.0 if tight else 42.0)
	var gap := clampf((r.size.y - (190.0 if tight else 250.0)) / 8.0, 21.0, 46.0)
	_menu._fit_text_centered(Vector2(cx, y), Lang.t("Stage %d") % stage, 24 if tight else 30, w, GOLD)
	_menu._fit_text_centered(Vector2(cx, y + (24 if tight else 32)), StageData.theme(stage).name, 18 if tight else 22, w, Color.WHITE)
	y += 56.0 if tight else 80.0
	var beaten := stage < reached()
	_row(canvas, x, y, w, beaten, Lang.t("Boss: %s") % Lang.t(StageData.boss_name(stage)) if beaten else "Boss noch nicht besiegt")
	y += gap
	var n := total_secrets(stage)
	var found := mini(GameState.secrets_found(stage), n)
	_row(canvas, x, y, w, found == n, Lang.t("Geheimnisse: %d von %d") % [found, n])
	y += gap
	for c: Dictionary in ChallengeData.CHALLENGES:
		_row(canvas, x, y, w, Challenges.is_done(stage, c.id), Lang.t(c.name))
		y += gap
	var act := StoryData.memory_act(stage)
	var list := StoryData.memory_list(act).size()
	var known := 0
	for i in list:
		known += int(GameState.memories.has(StoryData.memory_id(act, i)))
	_row(canvas, x, y, w, known == list, Lang.t("Erinnerungen dieses Akts: %d von %d") % [known, list])
	y += gap
	var best := Challenges.best_time(stage)
	if best > 0.0:
		_menu._fit_text(Vector2(x + 30.0, y), Lang.t("Bestzeit %s") % ChallengeData.time_text(best), 19, w - 30.0, Color(0.8, 0.85, 1.0))
	var h := 44.0 if tight else 54.0
	var by := r.end.y - h * 2.0 - 20.0
	if can_play():
		_menu._button("map_play", Rect2(x, by, w, h), Lang.t("Stage %d spielen") % stage, GREEN)
	else:
		_menu._fit_text_centered(Vector2(cx, by + h * 0.6), "Nur allein spielbar, nicht im Koop", 16, w, Color(1.0, 0.75, 0.5))
	if not village_open():
		_menu._button("map_back", Rect2(x, by + h + 10.0, w, h), "Zurück", BLUE)
		return
	var key := "" if GameInput.touch_ui() else "  (%s)" % (Gamepad.command_label("alt") if Gamepad.active else "V")
	_menu._button("map_village", Rect2(x, by + h + 10.0, w * 0.58 - 5.0, h), Lang.t("Ins Dorf") + key, EconomyData.EMBER)
	_menu._button("map_back", Rect2(x + w * 0.58 + 5.0, by + h + 10.0, w * 0.42 - 5.0, h), "Zurück", BLUE)


func _row(canvas: Control, x: float, y: float, w: float, done: bool, text: String) -> void:
	var box := Rect2(x, y - 15, 19, 19)
	canvas.draw_rect(box, Color(GREEN, 0.25 if done else 0.05))
	canvas.draw_rect(box, Color(GREEN, 0.9) if done else Color(1, 1, 1, 0.4), false, 2.0)
	if done:
		_menu._text(Vector2(x + 9.5, y), "✓", 15, GREEN, 0)
	_menu._fit_text(Vector2(x + 30.0, y), text, 19, w - 30.0, Color.WHITE if not done else Color(0.75, 1.0, 0.82))
