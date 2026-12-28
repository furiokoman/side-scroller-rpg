extends CanvasLayer
## Tutorial: small hint cards during the normal game (data/tutorial_data.gd).
## It never stops the game and never blocks an input. It only watches: a hint
## disappears once the player did it, and what was done stays done
## (GameState.tutorial). Skip / repeat: button on the controls screen.

const MapObject := preload("res://scripts/world/objects/map_object.gd")

const COLOR := Color(0.45, 0.9, 1.0)
const DONE_COLOR := Color(0.5, 1.0, 0.6)
## How long a finished hint stays, with a check mark.
const DONE_TIME := 0.8
const FINAL_TIME := 6.0
## Running this long completes "move", this many hits "attack".
const MOVE_TIME := 0.7
const ATTACK_HITS := 3
const KEY_SIZE := 20

var main: Node            # set by main.gd

var _canvas: Control
var _t := 0.0
var _step := {}           # hint on screen ({} = none)
var _done_t := 0.0        # > 0: _step was just completed
var _final_t := 0.0       # > 0: closing card
var _moved := 0.0
var _jumps := 0
var _hits := 0
var _style := ""
var _progress := ""       # lesson: "2 / 6"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # also runs while the tree pauses the game
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	_reset_counts()
	main.player.hit_landed.connect(func(_target: Node, _damage: int, _crit: bool) -> void: _hits += 1)
	main.tree.closed.connect(_on_tree_closed)
	main.player.skills.mode_started.connect(func(_name: String) -> void:
		if _step.get("id", "") == "evolution":
			_complete()
		_mark("evolution"))


## Controls screen: skips the introduction while it runs, else repeats it.
func toggle() -> void:
	if GameState.tutorial_running():
		GameState.tutorial_set(TutorialData.ids())
	else:
		_reset_counts()
		GameState.tutorial_set([])
	_step = {}
	_done_t = 0.0
	_final_t = 0.0


func _reset_counts() -> void:
	_moved = 0.0
	_jumps = 0
	_hits = 0
	MapObject.uses = 0
	_style = GameState.style


# --- lessons of the prologue (scripts/world/prologue.gd decides what and when) ---

## Shows a goal of PrologueData.GOALS until finish_lesson().
func show_lesson(goal: Dictionary) -> void:
	_step = goal
	_progress = ""
	_done_t = 0.0


func lesson_progress(text: String) -> void:
	_progress = text


func finish_lesson() -> void:
	_done_t = DONE_TIME


func _process(delta: float) -> void:
	_t += delta
	if StageData.prologue:
		visible = main.menu.screen == "" and not main.tree.is_open and main.hud.visible
		if _done_t > 0.0:
			_done_t -= delta
			if _done_t <= 0.0:
				_step = {}
		_canvas.queue_redraw()
		return
	var place := _place()
	visible = place != ""
	if not visible:
		return
	# Above the Skilltree (25) while it is open, else above the touch buttons.
	layer = 26 if place == "tree" else 11
	_canvas.queue_redraw()
	_watch(delta, place)
	if _done_t > 0.0:
		_done_t -= delta
		if _done_t > 0.0:
			return
		if _step.id == "close":
			_final_t = FINAL_TIME
		_step = {}
	_step = _pick(place)
	if _step.is_empty() and place == "run":
		_final_t = maxf(0.0, _final_t - delta)
	elif not _step.is_empty() and _is_done(_step):
		_complete()


## Where the player is: "run", "fight", "tree" or "" (menu, game over).
func _place() -> String:
	if VersusData.on():
		return ""
	if main.tree.is_open:
		return "tree"
	if main.menu.screen != "" or not main.mode in [main.GameMode.PLAYING, main.GameMode.BOSS_WARNING]:
		return ""
	return "fight" if main.director.in_arena() else "run"


## Counts what the player does, also for hints that come later: whoever
## already jumps and dashes isn't told how.
func _watch(delta: float, place: String) -> void:
	if place == "tree":
		_mark("learn")
	if place == "tree" or get_tree().paused:
		return
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"):
		_moved += delta
	if Input.is_action_just_pressed("jump"):
		_jumps += 1
	if _moved >= MOVE_TIME:
		_mark("move")
	if _jumps >= 2:
		_mark("jump")
	if Input.is_action_just_pressed("dash"):
		_mark("dash")
	if _hits >= ATTACK_HITS:
		_mark("attack")
	if MapObject.uses > 0:
		_mark("object")
	if GameState.style != _style:
		_mark("style")


## Something to hit close by (world/objects)?
func _object_near() -> bool:
	for o in get_tree().get_nodes_in_group(MapObject.GROUP):
		if o.can_use() and o.global_position.distance_to(main.player.global_position) < 300.0:
			return true
	return false


## An enemy with wards close by? broken = only one whose wards were just broken.
func _ward_near(broken := false) -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.wards.is_empty() and (e.ward_open > 0.0 or not broken) and e.global_position.distance_to(main.player.global_position) < 600.0:
			return true
	return false


## Marks a hint nobody is looking at; the visible one goes through _complete.
func _mark(id: String) -> void:
	if _step.get("id", "") != id:
		GameState.tutorial_mark(id)


func _pick(place: String) -> Dictionary:
	for s: Dictionary in TutorialData.STEPS:
		if not GameState.tutorial.has(s.id) and _fits(s, place):
			return s
	return {}


func _fits(s: Dictionary, place: String) -> bool:
	if s.when != place and not (s.when == "play" and place != "tree"):
		return false
	match s.id:
		"learn":
			return not GameState.learned_actives().is_empty()
		"mastery":
			return GameState.tutorial.has("learn")
		"close":
			return GameState.tutorial.has("mastery")
		"style":
			return GameState.tutorial.has("attack")
		"skill":
			return _first_skill().size() > 0
		"object":
			return GameState.tutorial.has("attack") and _object_near()
		"ward":
			return _ward_near()
		"evolution":
			return GameState.evolution != "" and main.player.skills.mode == "" and main.player.overdrive >= 100.0
	return true


func _is_done(s: Dictionary) -> bool:
	match s.id:
		"move":
			return _moved >= MOVE_TIME
		"jump":
			return _jumps >= 2
		"dash":
			return Input.is_action_just_pressed("dash")
		"attack":
			return _hits >= ATTACK_HITS
		"style":
			return GameState.style != _style
		"mastery":
			return main.tree.looked_around
		"skill":
			return main.player.skills.ready_ratio(_first_skill()[1]) < 1.0
		"object":
			return MapObject.uses > 0
		"ward":
			return _ward_near(true)
	return false   # "learn": _watch, "close": _on_tree_closed, "evolution": mode_started


func _complete() -> void:
	GameState.tutorial_mark(_step.id)
	_done_t = DONE_TIME
	Sfx.play("orb", 1.6)


func _on_tree_closed() -> void:
	if _step.get("id", "") == "close" and _done_t <= 0.0:
		_complete()


## Entry of SkillData.SKILL_BUTTONS for the first skill the player has.
func _first_skill() -> Array:
	for b: Array in SkillData.SKILL_BUTTONS:
		if GameState.has_skill(b[1]):
			return b
	return []


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size
	if vp.y > vp.x:
		return   # portrait phone: only the request to rotate it
	if StageData.prologue:
		if not _step.is_empty():
			if _done_t <= 0.0:
				_highlight("run")
			var head := tr(_step.title) + ("  ·  " + _progress if _progress != "" else "")
			_card(vp, main.hud.info_bottom() + 10.0, ["✓"] if _done_t > 0.0 else _caps(_step), head, tr(_step.text), DONE_COLOR if _done_t > 0.0 else COLOR, 1.0)
		return
	var place := _place()
	if _step.is_empty():
		if _final_t > 0.0 and place == "run":
			var a := clampf(_final_t * 2.0, 0.0, 1.0)
			_card(vp, main.hud.info_bottom() + 10.0, [], tr(TutorialData.DONE_TITLE), tr(TutorialData.DONE_TEXT), DONE_COLOR, a)
		return
	var done := _done_t > 0.0
	if not done:
		_highlight(place)
	if place == "fight" and GameInput.touch_ui() and main.hud.banner_shown():
		return   # small screen: under the banner the card would cover the fight
	var y: float = main.hud.info_bottom() + 10.0
	if place == "tree":
		y = 56.0
		vp.x = main.tree.board_width()   # not over the panel
	var title: String = tr(_step.title)
	if _step.id == "skill":
		title = title % tr(SkillData.SKILLS[_first_skill()[1]].name)
	elif _step.id == "evolution":
		title = title % tr(SkillData.evo_name(GameState.evolution))
	_card(vp, y, ["✓"] if done else _caps(_step), title, tr(_step.text), DONE_COLOR if done else COLOR, 1.0)


## Names of the buttons a hint is about, for the device in use.
func _caps(s: Dictionary) -> Array:
	var touch := GameInput.touch_ui()
	match s.get("command", ""):
		"look":
			return [] if touch else ["Stick"] if Gamepad.active else ["←", "↑", "→"]
		"close":
			return ["X"] if touch else [Gamepad.command_label("back") if Gamepad.active else "Tab"]
	if s.actions.has("move_left") and Gamepad.active:
		return ["Stick"]
	var actions: Array = [_first_skill()[0]] if s.get("id", "") == "skill" else s.actions
	return actions.map(func(a: String) -> String:
		return tr(main.touch.button(a).label) if touch else SkillData.key_label(a))


## Pulsing frame around the thing a hint is about.
func _highlight(place: String) -> void:
	var glow := Color(COLOR, 0.55 + 0.45 * sin(_t * 6.0))
	if place == "tree":
		var r: Rect2 = main.tree.button_rect(_step.id)
		if r.has_area():
			_canvas.draw_rect(r.grow(4.0), glow, false, 3.0)
		return
	var id: String = _step.get("id", "")
	if id == "skill" or _step.get("bar", false):
		_canvas.draw_rect(main.hud.ENERGY_BAR.grow(5.0), glow, false, 2.0)
	elif id == "evolution":
		_canvas.draw_rect(main.hud.OVERDRIVE_BAR.grow(5.0), glow, false, 2.0)
	if GameInput.touch_ui():
		for a: String in ([_first_skill()[0]] if id == "skill" else _step.actions):
			var b: Control = main.touch.button(a)
			_canvas.draw_arc(b.position + b.size * 0.5, b.radius + 7.0 + 3.0 * sin(_t * 6.0), 0.0, TAU, 40, glow, 4.0)


## One card, centered: key caps on the left, title and text beside them.
func _card(vp: Vector2, y: float, caps: Array, title: String, text: String, color: Color, alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var cap_w := 0.0
	var widths: Array[float] = []
	for c: String in caps:
		widths.append(maxf(_width(font, c, KEY_SIZE) + 20.0, 38.0))
		cap_w += widths.back() + 6.0
	if not caps.is_empty():
		cap_w += 10.0
	# Long texts (translations) get smaller instead of leaving the screen.
	var fs := 16
	while fs > 11 and _width(font, text, fs) + cap_w + 32.0 > vp.x - 24.0:
		fs -= 1
	var w := maxf(_width(font, title, 20), _width(font, text, fs)) + cap_w + 32.0
	var r := Rect2(vp.x * 0.5 - w * 0.5, y, w, 62.0)
	_canvas.draw_rect(r, Color(0.02, 0.05, 0.1, 0.92 * alpha))
	_canvas.draw_rect(Rect2(r.position, Vector2(4.0, r.size.y)), Color(color, alpha))
	var x := r.position.x + 18.0
	for i in caps.size():
		var k := Rect2(x, y + 12.0, widths[i], 38.0)
		_canvas.draw_rect(k, Color(color, 0.18 * alpha))
		_canvas.draw_rect(k, Color(color, (0.7 + 0.3 * sin(_t * 6.0)) * alpha), false, 2.0)
		_canvas.draw_string(font, Vector2(x, y + 38.0), caps[i], HORIZONTAL_ALIGNMENT_CENTER, widths[i], KEY_SIZE, Color(1, 1, 1, alpha))
		x += widths[i] + 6.0
	x = r.position.x + 18.0 + cap_w
	_canvas.draw_string(font, Vector2(x, y + 25.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(color.lightened(0.3), alpha))
	_canvas.draw_string(font, Vector2(x, y + 48.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.93, 0.95, 1.0, alpha))


static func _width(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
