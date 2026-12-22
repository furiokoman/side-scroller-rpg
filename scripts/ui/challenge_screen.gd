extends RefCounted
## Screen "Herausforderungen", opened from the title and the pause menu:
## today's random stage on the left, the challenges of one story stage on
## the right. Drawn on the menu's canvas; its buttons begin with "ch_", so
## menu_layer.gd hands their presses over to press().

var _menu: CanvasLayer      # menu_layer.gd: _text, _button, signals
var _stage := 1             # shown on the right
var _tight := false   # little height (bigger texts, Settings.ui_scale): closer rows


func _init(menu: CanvasLayer) -> void:
	_menu = menu


func opened() -> void:
	_stage = clampi(Challenges.story_stage() if Challenges.daily_running() else GameState.stage, 1, GameState.best_stage)


## Keyboard: A / D pick the stage, Esc goes back.
func key_choice(event: InputEvent) -> String:
	if event.is_action_pressed("pause"):
		return "ch_back"
	if event.is_action_pressed("move_left"):
		return "ch_prev"
	if event.is_action_pressed("move_right"):
		return "ch_next"
	return ""


func press(id: String) -> void:
	match id:
		"ch_prev":
			_stage = wrapi(_stage - 2, 0, GameState.best_stage) + 1
		"ch_next":
			_stage = wrapi(_stage, 0, GameState.best_stage) + 1
		"ch_daily":
			if can_play() and Challenges.daily_unlocked():
				_menu.daily_pressed.emit()
		"ch_stage":
			if can_play():
				_menu.stage_pressed.emit(_stage)
		"ch_back":
			_menu.open(_menu._challenges_from)


## In a co-op room the host's stage is everyone's stage.
func can_play() -> bool:
	return not Net.in_room()


func draw(canvas: Control, vp: Vector2) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.93))
	_tight = vp.y < 620.0
	var top := 48.0 if _tight else 86.0
	_menu._text(Vector2(vp.x * 0.5, 35 if _tight else 56), "HERAUSFORDERUNGEN", 28 if _tight else 38, Color(1, 0.85, 0.4), 8)
	var w := minf((vp.x - 60.0) * 0.5, 600.0)
	var h := vp.y - top - (62.0 if _tight else 94.0)
	_draw_daily(canvas, Rect2(vp.x * 0.5 - w - 10.0, top, w, h))
	_draw_stage(canvas, Rect2(vp.x * 0.5 + 10.0, top, w, h))
	_menu._button("ch_back", Rect2(vp.x * 0.5 - 100.0, vp.y - (54.0 if _tight else 70.0), 200, 46 if _tight else 50), "Zurück", Color(0.6, 0.8, 1.0))


func _panel(canvas: Control, r: Rect2, color: Color) -> void:
	canvas.draw_rect(r, Color(color, 0.07))
	canvas.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(color, 0.8))


func _draw_daily(canvas: Control, r: Rect2) -> void:
	var gold := Color(1.0, 0.85, 0.35)
	_panel(canvas, r, gold)
	var x := r.position.x + 24.0
	var w := r.size.x - 48.0
	var y := r.position.y
	var cx := r.get_center().x
	_menu._text(Vector2(cx, y + (32 if _tight else 44)), "Tagesstage", 26, gold, 5)
	if not Challenges.daily_unlocked():
		_menu._text(Vector2(cx, y + 110), "Jeden Tag eine neue Zufallsstage", 18, Color.WHITE, 3)
		_menu._text(Vector2(cx, y + 142), "Besiege zuerst den Boss von Stage 1", 16, Color(0.8, 0.85, 1.0, 0.8), 3)
		return
	var d := Challenges.today()
	_menu._text(Vector2(cx, y + (58 if _tight else 76)), "%s  ·  %s" % [ChallengeData.day_text(d.day), Lang.t(StageData.theme(d.look).name)], 18, Color.WHITE, 3)
	var yy := y + (94.0 if _tight else 122.0)
	for rule: Array in [[ChallengeData.HARD[d.hard], Color(1.0, 0.55, 0.45)], [ChallengeData.TWIST[d.twist], Color(0.55, 0.85, 1.0)]]:
		canvas.draw_rect(Rect2(x, yy - 20, 4, 44), rule[1])
		_menu._fit_text(Vector2(x + 16, yy), rule[0].name, 19, w - 16.0, rule[1])
		_menu._fit_text(Vector2(x + 16, yy + 21), rule[0].desc, 15, w - 16.0, Color(0.88, 0.9, 1.0))
		yy += 52.0 if _tight else 66.0
	var best := Challenges.today_best()
	var row := Challenges.streak()
	_menu._fit_text(Vector2(x, yy + (4 if _tight else 14)), Lang.t("Heute geschafft  ·  Bestzeit %s") % ChallengeData.time_text(best) if best > 0.0 else "Der erste Sieg des Tages gibt viel XP", 17, w, Color(0.5, 1.0, 0.6) if best > 0.0 else Color.WHITE)
	_menu._fit_text(Vector2(x, yy + (28 if _tight else 42)), Lang.t("Tage in Folge: %d  ·  Insgesamt geschafft: %d") % [row, Challenges.dailies()], 16, w, Color(0.8, 0.85, 1.0))
	_menu._fit_text(Vector2(x, yy + (50 if _tight else 68)), "Morgen wartet eine andere. Deine Story-Stage bleibt gespeichert.", 14, w, Color(0.8, 0.85, 1.0, 0.7))
	_play_button("ch_daily", r, "Tagesstage spielen", gold)


func _draw_stage(canvas: Control, r: Rect2) -> void:
	var green := Color(0.4, 1.0, 0.6)
	_panel(canvas, r, green)
	var x := r.position.x + 24.0
	var w := r.size.x - 48.0
	var y := r.position.y
	var cx := r.get_center().x
	_menu._text(Vector2(cx, y + (32 if _tight else 44)), Lang.t("Stage %d") % _stage, 26, green, 5)
	_menu._text(Vector2(cx, y + (58 if _tight else 76)), StageData.stage_title(_stage), 18, Color.WHITE, 3)
	if GameState.best_stage > 1:
		_menu._button("ch_prev", Rect2(x, y + (12 if _tight else 22), 64, 50), "◀", Color(0.6, 0.8, 1.0))
		_menu._button("ch_next", Rect2(r.end.x - 88.0, y + (12 if _tight else 22), 64, 50), "▶", Color(0.6, 0.8, 1.0))
	var yy := y + (90.0 if _tight else 118.0)
	for c: Dictionary in ChallengeData.CHALLENGES:
		var done := Challenges.is_done(_stage, c.id)
		canvas.draw_rect(Rect2(x, yy - 17, 26, 26), Color(green, 0.25 if done else 0.05))
		canvas.draw_rect(Rect2(x, yy - 17, 26, 26), Color(green, 0.9) if done else Color(1, 1, 1, 0.4), false, 2.0)
		if done:
			_menu._text(Vector2(x + 13, yy + 3), "✓", 19, green, 0)
		_menu._fit_text(Vector2(x + 42, yy - 2), c.name, 18, w - 42.0, Color.WHITE)
		_menu._fit_text(Vector2(x + 42, yy + 18), Challenges.desc(c.id, _stage), 15, w - 42.0, Color(0.8, 0.85, 0.95))
		yy += 44.0 if _tight else 54.0
	var best := Challenges.best_time(_stage)
	var info := Lang.t("Je Herausforderung +%d XP") % Challenges.reward(_stage)
	if best > 0.0:
		info += Lang.t("  ·  Bestzeit %s") % ChallengeData.time_text(best)
	_menu._fit_text(Vector2(x, yy + 2), info, 16, w, Color(0.8, 0.85, 1.0))
	_menu._fit_text(Vector2(x, yy + 26), Lang.t("Insgesamt geschafft: %d von %d") % [Challenges.count(), GameState.best_stage * ChallengeData.CHALLENGES.size()], 16, w, Color(0.8, 0.85, 1.0))
	_play_button("ch_stage", r, Lang.t("Stage %d spielen") % _stage, green)


func _play_button(id: String, r: Rect2, label: String, color: Color) -> void:
	if can_play():
		_menu._button(id, Rect2(r.get_center().x - 140.0, r.end.y - (52.0 if _tight else 70.0), 280, 44 if _tight else 52), label, color)
	else:
		_menu._text(Vector2(r.get_center().x, r.end.y - (24.0 if _tight else 38.0)), "Nur allein spielbar, nicht im Koop", 16, Color(1.0, 0.75, 0.5), 3)
