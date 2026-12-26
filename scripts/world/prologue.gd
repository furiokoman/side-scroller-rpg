extends Node2D
## Plays the prologue (data/prologue_data.gd): one scene after the other, step
## by step, on a map of its own (StageData.prologue, GameState.start_prologue).
## main.gd adds this node instead of telling the story of a stage; the stage
## director has no waves here and only lends its arena walls.
##
## Nobody can die, nothing is trained and nothing dropped. Finished scenes are
## saved, so an interrupted prologue goes on with the scene it stopped in.

signal finished

const Teacher := preload("res://scripts/enemies/teacher.gd")
const Puppet := preload("res://scripts/enemies/straw_puppet.gd")
const Gate := preload("res://scripts/world/temple_gate.gd")
const Night := preload("res://scripts/ui/prologue_night.gd")

const MEET_DISTANCE := 340.0
const HEAL_PER_SEC := 10.0
const ENERGY_PER_SEC := 30.0
## A skill's hit counts for its goal this long after it was used.
const HIT_WINDOW := 1.4
const STUDENTS := 6
const ROLLERS := 6

var main: Node            # set by main.gd
var teacher: Teacher
var night: CanvasLayer

var _scene := 0
var _step := -1
var _what := ""
var _arg: Variant
var _t := 0.0             # seconds in this step
var _gates := {}          # scene -> gate
var _puppets := {}        # scene -> [puppets]
var _students: Array = []
var _bubble := ""
var _bubble_t := 0.0
var _bubble_len := 1.0
var _hits := 0
var _style := ""
var _used := {}           # skill -> seconds since it was last used
var _cooldowns := {}
var _cut := {}            # puppets hit by the running Leerenschnitt
var _goal_done := false
var _beaten := false
var _canvas: Control


func _ready() -> void:
	_scene = GameState.prologue_from()
	main.player.undying = true
	var scene: Dictionary = PrologueData.SCENES[_scene]
	main.player.global_position = Vector2(scene.from, MapGen.floor_at(scene.from) - 4.0)
	main.camera.global_position = main.player.global_position
	for i in PrologueData.SCENES.size():
		if float(PrologueData.SCENES[i].gate) <= 0.0:
			continue
		var g := Gate.new()
		g.position = Vector2(PrologueData.SCENES[i].gate, 0.0)
		add_child(g)
		_gates[i] = g
		if i < _scene:
			g.open(false, true)
	for p: Array in PrologueData.PUPPETS:
		_add_puppet(p[0], p[1], p[2])
	teacher = Teacher.new()
	teacher.setup("boss", 1.0)
	teacher.position = Vector2(float(scene.from) + 160.0, 0.0)
	teacher.beaten.connect(func() -> void: _beaten = true)
	add_child(teacher)
	_style = GameState.style
	var layer := CanvasLayer.new()
	layer.layer = 6   # above the HUD, below the touch buttons and menus
	add_child(layer)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_bubble)
	layer.add_child(_canvas)
	main.hud.story(PrologueData.TITLE, PrologueData.INTRO, 6.0)
	_next_step()


func _add_puppet(scene: int, x: float, kind: String) -> Puppet:
	var p := Puppet.new()
	p.kind = kind
	var y := MapGen.floor_at(x)
	if kind == "roof":
		y = -46.0
	p.position = Vector2(x, y - 2.0)
	p.struck.connect(_on_struck)
	add_child(p)
	if scene < _scene:
		p.topple()
	if not _puppets.has(scene):
		_puppets[scene] = []
	_puppets[scene].append(p)
	return p


# ---------------------------------------------------------------------------
# Steps
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if delta <= 0.0 or night != null:
		return
	_t += delta
	_bubble_t = maxf(0.0, _bubble_t - delta)
	_canvas.queue_redraw()
	_help_player(delta)
	_watch_skills(delta)
	if _step_done():
		_next_step()


func _next_step() -> void:
	_step += 1
	if _step >= PrologueData.SCENES[_scene].steps.size():
		for p: Puppet in _puppets.get(_scene, []):
			p.topple()
		_scene += 1
		_step = 0
		GameState.prologue_scene_done(_scene)
	var s: Array = PrologueData.SCENES[_scene].steps[_step]
	_what = s[0]
	_arg = s[1] if s.size() > 1 else null
	_t = 0.0
	_start_step()


func _start_step() -> void:
	match _what:
		"walk":
			teacher.walk_to(_arg)
		"say":
			_bubble = Lang.t(_arg)
			# Long enough to read, and shown a bit longer than it holds up.
			_bubble_len = (1.4 + 0.045 * String(_arg).length()) * (1.8 if Settings.long_texts else 1.0)
			_bubble_t = _bubble_len + 1.5
		"demo":
			_demo(_arg)
		"learn":
			GameState.learn_skill(_arg)
		"goal":
			_start_goal(_arg)
		"lock":
			var a: Vector2 = PrologueData.ARENAS[_scene]
			main.director._lock_arena(a.x, a.y)
		"open":
			main.director._unlock_arena()
			_gates[_scene].open()
		"topple":
			for p: Puppet in _puppets.get(_scene, []):
				p.topple()
		"fight":
			var a: Vector2 = PrologueData.ARENAS[_scene]
			teacher.start_fight(Vector2(a.x - a.y, a.x + a.y))
			main.hud.boss = teacher
			Music.play_boss(GameState.stage)
		"bow":
			main.hud.boss = null
			main.director._unlock_arena()
			Music.play_stage(GameState.stage)
			teacher.bowing = true
		"night":
			_start_night()


func _step_done() -> bool:
	match _what:
		"meet":
			return absf(main.player.global_position.x - teacher.global_position.x) < MEET_DISTANCE and not teacher.walking()
		"say":
			return _t >= _bubble_len
		"demo":
			return _t >= 1.1
		"goal":
			if not _goal_done and _reached(_arg):
				_goal_done = true
				_t = 0.0
				Sfx.play("orb", 1.6)
				main.tutorial.finish_lesson()
			return _goal_done and _t >= 0.9
		"topple":
			return _t >= 0.5
		"bow":
			return _t >= 1.0
		"night":
			return false
	return true


## Vael does it first (drawn only, like a partner's skill in co-op).
func _demo(id: String) -> void:
	teacher.swing()
	var at := teacher.global_position + Vector2(40, -52)
	match id:
		"sword":
			Sfx.play("swing", 1.0)
			GameFeel.hit_spark(at + Vector2(30, 0), 1.0, Color.WHITE, 1.2)
			return
		"getsuga":
			Sfx.play("wave", 1.0)
			main.coop._on_fx({"k": "proj", "s": "getsuga", "x": at.x, "y": at.y, "vx": MasteryData.GETSUGA_SPEED, "l": 0.8})
		"rasengan":
			main.coop._on_fx({"k": "ras", "x": at.x, "y": at.y, "dx": 1.0, "rg": 300.0})
		"kamehameha":
			var cols: Array = MasteryData.kame_colors(0)
			main.coop._on_fx({"k": "beam", "x": at.x, "y": at.y, "len": 900.0, "h": 60.0, "c": cols[0].to_html(false), "cc": cols[1].to_html(false), "l": 0.7})
			return   # doesn't shake the puppet that waits for the player
		"clones":
			teacher.show_clones()
			Sfx.play("dash", 1.4)
		"haoshoku":
			main.coop._on_fx({"k": "ring", "x": teacher.global_position.x, "y": at.y, "r": 170.0, "c": "8ce6f2", "th": true})
			Sfx.play("aura", 0.6)
	for p: Puppet in _puppets.get(_scene, []):
		p.wobble(8.0)


# ---------------------------------------------------------------------------
# Goals
# ---------------------------------------------------------------------------

func _start_goal(id: String) -> void:
	_goal_done = false
	_hits = 0
	_cut.clear()
	_style = GameState.style
	match id:
		"energy":
			main.player.energy = minf(main.player.energy, main.player.stats.max_energy * 0.1)
		"students":
			for i in STUDENTS:
				_add_student(1.0 if i % 2 == 0 else -1.0, i / 2)
		"will":
			var a: Vector2 = PrologueData.ARENAS[_scene]
			for i in ROLLERS:
				var side := 1.0 if i % 2 == 0 else -1.0
				var p := _add_puppet(_scene, a.x + side * (a.y - 40.0 - 60.0 * (i / 2)), "wheels")
				p.rolls = true
	main.tutorial.show_lesson(PrologueData.GOALS[id])


func _reached(id: String) -> bool:
	var p: Node = main.player
	match id:
		"move":
			return p.global_position.x > 540.0
		"jump":
			return p.is_on_floor() and p.global_position.x > 860.0
		"double":
			return p.is_on_floor() and p.global_position.x > 1300.0
		"dash":
			return p.state == p.State.DASH
		"combo":
			main.tutorial.lesson_progress("%d / %d" % [mini(_hits, PrologueData.COMBO_HITS), PrologueData.COMBO_HITS])
			return _hits >= PrologueData.COMBO_HITS
		"style":
			return GameState.style != _style
		"energy":
			return p.energy >= p.stats.max_energy * 0.8
		"cut":
			return _cut.size() >= PrologueData.CUT_PUPPETS
		"push":
			var gate: Node2D = _gates[_scene]
			if _puppets[_scene][0].global_position.x + 38.0 < gate.position.x - 26.0:
				return false
			gate.open(true)
			_puppets[_scene][0].topple()
			return true
		"bolt", "beam":
			return _hits > 0
		"clones":
			return p.skills._live_clones() > 0
		"students":
			_students = _students.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.ai != e.AI.DEAD)
			main.tutorial.lesson_progress("%d / %d" % [STUDENTS - _students.size(), STUDENTS])
			return _students.is_empty()
		"will":
			var held: int = _puppets[_scene].filter(func(q: Puppet) -> bool: return q.stunned > 0.0).size()
			return held >= PrologueData.WILL_PUPPETS and _fresh("haoshoku")
		"spar":
			return _beaten
	return true


func _on_struck(p: Puppet) -> void:
	if _what != "goal" or _goal_done:
		return
	match _arg:
		"combo":
			_hits += 1
		"cut":
			if _fresh("getsuga"):
				_cut[p] = true
		"bolt":
			if _fresh("kamehameha"):
				_hits += 1
		"beam":
			if p.kind == "roof":
				_hits += 1


func _fresh(skill: String) -> bool:
	return float(_used.get(skill, 99.0)) < HIT_WINDOW


## Notices every use of a skill by its cooldown going up.
func _watch_skills(delta: float) -> void:
	for id: String in SkillData.SKILLS:
		var cd := float(main.player.skills.cooldowns.get(id, 0.0))
		_used[id] = float(_used.get(id, 99.0)) + delta
		if cd > float(_cooldowns.get(id, 0.0)):
			_used[id] = 0.0
			_cut.clear()
		_cooldowns[id] = cd


## Practice hurts nobody for long, and there is always enough to try again.
func _help_player(delta: float) -> void:
	main.player.heal(HEAL_PER_SEC * delta)
	if _scene >= 2:
		main.player.add_energy(ENERGY_PER_SEC * delta)


## One of Ren's students. They only have practice weapons, and leave in a
## puff of mist.
func _add_student(side: float, row: int) -> void:
	var a: Vector2 = PrologueData.ARENAS[_scene]
	var e := Enemy.new()
	e.setup("student", 1.0)
	var d: Dictionary = e.data.duplicate()
	d.substitute = false
	d.damage = 4
	d.hp = 34
	e.data = d
	e.position = Vector2(a.x + side * (a.y - 60.0 - 70.0 * row), -260.0 - 120.0 * row)
	e.facing = -side
	e._spawn_t = Enemy.SPAWN_TIME   # they jump down, they don't come out of a rift
	e.arena = Vector2(a.x - a.y, a.x + a.y)
	add_child(e)
	_students.append(e)


# ---------------------------------------------------------------------------
# The night after it
# ---------------------------------------------------------------------------

func _start_night() -> void:
	main.hide_for_scene()
	night = Night.new()
	night.finished.connect(func() -> void: finished.emit())
	add_child(night)


# ---------------------------------------------------------------------------
# Speech bubble
# ---------------------------------------------------------------------------

func _draw_bubble() -> void:
	if _bubble_t <= 0.0 or not is_instance_valid(teacher) or main.menu.screen != "" or main.tree.is_open:
		return
	var vp := _canvas.get_viewport_rect().size
	if vp.y > vp.x:
		return
	var font := ThemeDB.fallback_font
	var fs := 19
	var room := minf(430.0, vp.x * 0.42)
	var box := font.get_multiline_string_size(_bubble, HORIZONTAL_ALIGNMENT_LEFT, room, fs)
	var size := Vector2(minf(box.x, room) + 32.0, box.y + 44.0)
	var head: Vector2 = teacher.get_global_transform_with_canvas() * Vector2(0, -float(teacher.data.size.y) - 26.0)
	# Stays on the screen, also when he is further ahead, and below the goal card.
	var at := Vector2(clampf(head.x - size.x * 0.5, 16.0, vp.x - size.x - 16.0), maxf(head.y - size.y - 12.0, main.hud.info_bottom() + 84.0))
	var a := clampf(_bubble_t * 3.0, 0.0, 1.0)
	var r := Rect2(at, size)
	_canvas.draw_rect(r, Color(0.05, 0.06, 0.1, 0.88 * a))
	_canvas.draw_rect(Rect2(at, Vector2(size.x, 3)), Color(0.86, 0.8, 0.66, a))
	var tip := clampf(head.x, r.position.x + 20.0, r.end.x - 20.0)
	if head.y > r.end.y:
		_canvas.draw_colored_polygon(PackedVector2Array([Vector2(tip - 9, r.end.y), Vector2(tip + 9, r.end.y), Vector2(tip, r.end.y + 11)]), Color(0.05, 0.06, 0.1, 0.88 * a))
	_canvas.draw_string(font, at + Vector2(16, 22), PrologueData.VAEL.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.85, 0.6, a))
	_canvas.draw_multiline_string(font, at + Vector2(16, 30 + font.get_ascent(fs)), _bubble, HORIZONTAL_ALIGNMENT_LEFT, room, fs, -1, Color(0.96, 0.96, 1.0, a))
