extends SceneTree
## Films the scenes of the trailer (tools/trailer/make_trailer.py starts it,
## once per scene). The scenes are played by script, so every take is the same.
##
##   TRAILER_SCENE=beam godot --write-movie beam.avi --fixed-fps 60 \
##       --script res://tools/trailer/record.gd
##
## Every scene first sets itself up; "TRAILER MARK <frame>" in the output tells
## where the part for the trailer begins. Runs only as a script, the game
## itself never loads this file.
##
## No class_name of the game may appear in type hints here: this script
## compiles before the autoloads those classes use.
##
## The shot_ scenes at the end are the screenshots for the store. They save a
## row of pictures into TRAILER_SHOTS, make_trailer.py keeps the best one.

const MAIN := "res://scenes/main.tscn"
const FPS := 60.0
## Free play frames after each freeze, see _keep().
const HITSTOP_GAP := 14

var main: Node
var p: Node
var gs: Node
var lang := "en"
var _started := false
var _frame := 0
var _since_freeze := 99
var _hud_on := true
var _zoom := 0.95
var _quiet := true


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		process_frame.connect(_keep)
		_run()
	return false


func _run() -> void:
	gs = root.get_node("GameState")
	if OS.get_environment("TRAILER_LANG") != "":
		lang = OS.get_environment("TRAILER_LANG")
	var lang_script: GDScript = load("res://scripts/core/lang.gd")
	for i in 10:
		if lang_script.current() != lang:
			lang_script.next()
	seed(11)
	# The music is added in the edit, so the cuts can follow it.
	var music := root.get_node("Music")
	music.process_mode = Node.PROCESS_MODE_DISABLED
	# Everything is unlocked already, so no message covers the picture.
	for a: Dictionary in load("res://data/achievement_data.gd").LIST:
		root.get_node("Achievements").done[a.id] = 1
	var scene := OS.get_environment("TRAILER_SCENE")
	await call("_scene_" + scene)
	quit()


## Runs before every frame: what the game measures in real time (shake, gap
## between freezes) has to follow the film's clock, because recording is slower
## than playing. Also keeps the player alive and texts out of the picture.
func _keep() -> void:
	_frame += 1
	var feel := root.get_node("GameFeel")
	if Engine.time_scale < 0.01:
		_since_freeze = 0
	else:
		_since_freeze += 1
	feel._hitstop_end_ms = Time.get_ticks_msec() if _since_freeze < HITSTOP_GAP else -100000
	if not is_instance_valid(main) or not is_instance_valid(p):
		return
	main.camera._last_us = Time.get_ticks_usec() - 16667
	main.camera.base_zoom = _zoom
	p.hp = p.stats.max_hp
	p._iframes = 0.2   # nothing interrupts a take
	p.energy = maxf(p.energy, p.stats.max_energy * 0.45)
	main.hud._time = maxf(main.hud._time, 20.0)
	main.hud.visible = _hud_on
	main.menu.visible = main.menu.screen != ""
	if _quiet:
		root.get_node("Challenges")._in_boss = false   # no challenge line under the boss bar
		main.hud._story_t = 0.0
		main.hud._banner_t = 0.0
		main.hud._warning_t = 0.0


# ---------------------------------------------------------------------------
# Tools
# ---------------------------------------------------------------------------

## A character that knows everything, at the given masteries. No flying: that
## stays a surprise for the players.
func _build(masteries := {}, everything_else := 30) -> void:
	gs.reset()
	gs.show_title = false
	gs.level = 40
	gs.tutorial = ["off"]
	var sd: GDScript = load("res://data/skill_data.gd")
	var md: GDScript = load("res://data/mastery_data.gd")
	for u: Dictionary in sd.UPGRADES:
		var stats: Dictionary = u.get("stats", {})
		# Klingendruck draws a red ring over the character; dodging by luck
		# and its popup would only distract.
		if stats.has("aura_damage") or stats.has("dodge"):
			continue
		gs.build[u.id] = int(u.max)
		if u.kind in ["modifier", "fusion"]:
			gs.flags[u.flag] = true
	for id: String in md.PERKS.keys() + sd.SKILLS.keys() + sd.STYLES.keys() + gs.disciplines():
		gs.prof[id] = md.prof_xp_total(int(masteries.get(id, everything_else)))
	gs.prof["flight"] = md.prof_xp_total(12)


func _load(stage: int) -> void:
	gs.stage = stage
	gs.best_stage = maxi(gs.best_stage, stage)
	change_scene_to_file(MAIN)
	await process_frame
	await process_frame
	main = current_scene
	p = main.player
	main.director.set_physics_process(false)
	main.tutorial.process_mode = Node.PROCESS_MODE_DISABLED
	main.tutorial.visible = false


func _wave_x(i: int) -> float:
	return float(main.director._layout.waves[i].at)


func _floor(x: float) -> float:
	return load("res://data/map_gen.gd").floor_at(x)


func _put(x: float, face := 1.0) -> void:
	p.global_position = Vector2(x, _floor(x) - 2.0)
	p.velocity = Vector2.ZERO
	p.facing = face
	main.camera._look = face * main.camera.look_ahead
	main.camera._ground = _floor(x)
	main.camera.global_position = p.global_position + Vector2(face * 90.0, -80.0)


## An enemy at x. tough = its HP times this.
func _foe(key: String, x: float, tough := 1.0, up := 0.0) -> Node:
	var e: Node = load("res://scripts/enemies/enemy.gd").new()
	e.setup(key, gs.enemy_mult())
	e.data = e.data.duplicate(true)
	e.data.xp = 3
	e.data.hp = float(e.data.hp) * tough
	e.theme_tint = load("res://data/enemy_data.gd").enemy_tint(gs.stage)
	e.position = Vector2(x, _floor(x) - 4.0 - up)
	e.facing = -1.0 if x > p.global_position.x else 1.0
	e.arena = Vector2(x - 1500.0, x + 1500.0)
	e.died.connect(main.director._on_enemy_died)
	main.director.add_child(e)
	main.director._alive.append(e)
	return e


## The boss of the stage, landed and ready, `dist` px away from the player.
func _boss(dist: float, bar := 0) -> Node:
	var d: Node = main.director
	d._boss_started = true
	var at := float(d._layout.boss_at)
	_put(at - dist * 0.5)
	d._lock_arena(at)
	d._spawn_boss()
	var b: Node = main.hud.boss
	for i in bar:
		b._break_bar()
		b._shift_t = 0.05
	b.global_position = Vector2(at + dist * 0.5, _floor(at) - 4.0)
	await _frames(50)
	for m: Node in main.get_tree().get_nodes_in_group("enemies"):
		if m != b and bar > 0:
			m.queue_free()
	b.global_position.x = at + dist * 0.5
	_put(at - dist * 0.5)
	b.hp = b.max_hp * 0.8
	b._shift_t = 0.0
	return b


func _attack(b: Node, what: String) -> void:
	b.stunned = 0.0
	b.facing = signf(p.global_position.x - b.global_position.x)
	b._attack = what
	b._set_ai(b.AI.WINDUP)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## The part for the trailer starts here.
func _mark() -> void:
	print("TRAILER MARK %d" % _frame)


## Saves `count` pictures, one every `every` frames.
func _shots(count: int, every: int) -> void:
	for i in count:
		root.get_texture().get_image().save_png("%s/%s_%02d.png" % [
			OS.get_environment("TRAILER_SHOTS"), OS.get_environment("TRAILER_SCENE"), i])
		await _frames(every)


func _down(action: String) -> void:
	Input.action_press(action)


func _up(action: String) -> void:
	Input.action_release(action)


func _tap(action: String, wait := 0) -> void:
	_down(action)
	await _frames(4)
	_up(action)
	await _frames(wait)


## Waits until the player has fallen below y.
func _until_low(y: float) -> void:
	for i in 200:
		if p.global_position.y > y:
			return
		await process_frame


## Waits until a shot of that style is this close to the player.
func _until_near(style: String, dist: float) -> void:
	for i in 200:
		for s: Node in get_nodes_in_group("enemy_projectiles"):
			if s.style == style and absf(s.global_position.x - p.global_position.x) < dist:
				return
		await process_frame


# ---------------------------------------------------------------------------
# Scenes, in the order of the trailer
# ---------------------------------------------------------------------------

## 3 s. Runs into a group, combo, Leerenschnitt through everyone.
func _scene_open() -> void:
	_build({"getsuga": 25, "sword": 15})
	_zoom = 1.4
	await _load(1)
	var x := _wave_x(0) - 150.0
	_put(x - 330.0)
	for i in 3:
		_foe("grunt", x + 210.0 + i * 50.0, 2.2)
	for i in 5:
		_foe(["grunt", "archer"][i % 2], x + 470.0 + i * 70.0, 3.0)
	await _frames(34)
	_down("move_right")
	await _frames(8)
	_mark()
	await _frames(54)
	_up("move_right")
	for i in 3:
		await _tap("attack", 12)
	await _frames(6)
	await _tap("skill_1", 14)
	_down("move_left")
	await _tap("dash", 8)
	_up("move_left")
	for i in 3:
		await _tap("attack", 11)
	await _frames(60)


## 4.5 s. Lands on a roof that breaks away, then fights in the crowd below.
func _scene_roofs() -> void:
	_build({"sword": 45})
	_zoom = 1.3
	await _load(6)
	var roof: Node = null
	for c in main.find_children("*", "StaticBody2D", true, false):
		if String(c.get_script().resource_path if c.get_script() else "").ends_with("crumble_platform.gd") and c.rect.position.x > 5000.0:
			roof = c
			break
	var r: Rect2 = roof.rect
	var x := r.get_center().x
	_put(x - 260.0)
	for i in 7:
		_foe(["grunt", "assassin", "grunt", "lancer"][i % 4], x - 130.0 + i * 75.0, 1.8)
	for e in main.director._alive:
		e.stunned = 1.6
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = Vector2(x - 230.0, r.position.y - 60.0)
	await _frames(40)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.velocity = Vector2(300.0, -520.0)
	_down("move_right")
	_mark()
	await _frames(34)
	_up("move_right")
	await _until_low(r.end.y + 60.0)
	await _frames(18)
	for i in 3:
		await _tap("attack", 12)
	_down("move_right")
	await _tap("dash", 14)
	_up("move_right")
	for i in 4:
		await _tap("attack", 12)
	await _tap("skill_1", 90)


## 3 s. Sonnenlanze: charge, then the beam through a whole row.
func _scene_beam() -> void:
	_build({"kamehameha": 30})
	_zoom = 1.25
	await _load(2)
	var x := _wave_x(1)
	_put(x - 380.0)
	for i in 7:
		_foe(["grunt", "shield", "bomber", "grunt", "brute"][i % 5], x + 60.0 + i * 85.0, 0.8)
	await _frames(10)
	_down("skill_2")
	await _frames(20)
	_mark()
	await _frames(70)
	_up("skill_2")
	await _frames(6)
	_down("skill_2")
	await _frames(62)
	_up("skill_2")
	await _frames(60)


## 1.5 s. Mahlstrom with fire and lightning pushes a group.
func _scene_whirl() -> void:
	_build({"rasengan": 60})
	_zoom = 1.25
	gs.ras_elements = ["fire", "lightning"]
	await _load(3)
	var x := _wave_x(1)
	_put(x - 420.0)
	for i in 6:
		_foe(["grunt", "charger", "grunt", "archer"][i % 4], x - 80.0 + i * 62.0, 9.0)
	await _frames(26)
	_mark()
	await _frames(12)
	await _tap("skill_3", 120)


## 3 s. Schattenwacht: the clones appear and attack.
func _scene_clones() -> void:
	_build({"clones": 45})
	_zoom = 1.3
	await _load(4)
	var x := _wave_x(2)
	_put(x - 220.0)
	for i in 8:
		_foe(["grunt", "assassin", "archer"][i % 3], x + 60.0 + i * 70.0, 9.0)
	await _frames(30)
	_mark()
	await _frames(8)
	await _tap("skill_4", 20)
	_down("move_right")
	await _frames(20)
	_up("move_right")
	for i in 2:
		await _tap("attack", 12)
	# The next group rises on both sides, right in the middle of the clones.
	for i in 8:
		_foe(["grunt", "archer", "assassin", "brute"][i % 4], p.global_position.x + (110.0 + 55.0 * (i / 2)) * (1.0 if i % 2 == 0 else -1.0), 9.0)
	for i in 6:
		await _tap("attack", 12)
	await _frames(40)


## 1.5 s. Wille der Wacht: everyone around falls.
func _scene_will() -> void:
	_build({"haoshoku": 70})
	_zoom = 1.3
	gs.level = 140
	await _load(5)
	var x := _wave_x(1)
	_put(x)
	for i in 8:
		_foe(["grunt", "duelist", "grunt", "leaper"][i % 4], x + (90.0 + 62.0 * (i / 2)) * (1.0 if i % 2 == 0 else -1.0), 1.0)
	await _frames(30)
	_mark()
	await _frames(16)
	await _tap("skill_5", 110)


## 1.5 s. The skill tree, a node is learned.
func _scene_tree() -> void:
	_build()
	await _load(1)
	_put(_wave_x(0))
	var sd: GDScript = load("res://data/skill_data.gd")
	gs.skill_points = 12
	var open := []
	for u: Dictionary in sd.UPGRADES:
		if u.path != "rasengan" and u.kind == "passive" and int(u.max) >= 3 and gs.build.has(u.id):
			open.append(u.id)
	for i in open.size():
		if i % 3 == 1:
			gs.build[open[i]] = 1
	await _frames(10)
	main._open_tree()
	var nodes := [open[1], open[4], open[7]]
	main.tree._selected = nodes[0]
	await _frames(20)
	_mark()
	for id: String in nodes:
		main.tree._selected = id
		await _frames(12)
		main.tree._press("learn")
		await _frames(16)
	await _frames(60)


## 1.5 s. Three skills are picked and become a fusion core.
func _scene_fuse() -> void:
	_build()
	gs.skill_points = 60
	await _load(1)
	_put(_wave_x(0))
	await _frames(10)
	main._open_tree()
	main.tree._tab = "fusion"
	main.tree.scale = Vector2.ONE * 1.9   # the left half, big enough to read
	await _frames(20)
	_mark()
	await _frames(10)
	for id: String in ["getsuga", "kamehameha", "rasengan"]:
		main.tree._press("chip_s_" + id)
		await _frames(14)
	await _frames(8)
	main.tree._press("fuse_s")
	await _frames(80)


## 3 s. The core in a fight.
func _scene_core() -> void:
	_build({"rasengan": 50, "kamehameha": 50})
	_zoom = 1.2
	gs.skill_points = 500
	gs.fuse_skills(["getsuga", "kamehameha", "rasengan", "haoshoku"])
	gs.skill_points = 0
	await _load(3)
	var x := _wave_x(2)
	_put(x - 420.0)
	for i in 7:
		_foe(["grunt", "charger", "archer", "grunt", "flyer"][i % 5], x - 40.0 + i * 75.0, 5.0)
	await _frames(24)
	_mark()
	await _frames(14)
	await _tap("skill_6", 74)
	_down("move_right")
	await _tap("dash", 12)
	await _tap("dash", 10)
	_up("move_right")
	await _tap("skill_1", 20)
	for i in 3:
		await _tap("attack", 11)
	await _frames(60)


## 3 s. Schwarzglut: transform, then ember waves with every swing.
func _scene_ember() -> void:
	_build({"sword": 40, "getsuga": 45})
	gs.set_evolution("bankai")
	_zoom = 1.4
	await _load(1)
	var x := _wave_x(2)
	_put(x - 260.0)
	for i in 6:
		_foe(["grunt", "brute", "archer"][i % 3], x + 30.0 + i * 80.0, 1.2)
	await _frames(20)
	p.overdrive = 100.0
	_mark()
	await _frames(18)
	await _tap("ultimate", 34)
	for i in 3:
		await _tap("attack", 11)
	await _tap("skill_1", 90)


## 3 s. Sonnenform: held through its stages up to Korona.
func _scene_sun() -> void:
	_build({"super_saiyan": 70})
	gs.set_evolution("super_saiyan")
	_zoom = 1.7
	await _load(2)
	var x := _wave_x(2)
	_put(x - 100.0)
	for i in 3:
		_foe("grunt", x + 120.0 + i * 70.0, 1.0)
		_foe("grunt", x - 330.0 - i * 70.0, 1.0)
	for e in main.director._alive:
		e.stunned = 3.0
	p.overdrive = 100.0
	await _frames(6)
	_down("ultimate")
	await _frames(22)
	_mark()
	await _frames(116)
	_up("ultimate")
	await _frames(110)


## 1.5 s. Wurzelwacht.
func _scene_root() -> void:
	_build({"fist": 40})
	gs.set_evolution("sage")
	gs.style = "fist"
	_zoom = 1.6
	await _load(4)
	var x := _wave_x(2)
	_put(x - 200.0)
	for i in 5:
		_foe(["grunt", "archer"][i % 2], x - 90.0 + i * 70.0, 2.0)
	await _frames(20)
	p.overdrive = 100.0
	_mark()
	await _frames(6)
	await _tap("ultimate", 26)
	for i in 5:
		await _tap("attack", 9)
	await _frames(30)


## 1.5 s. Flutform.
func _scene_tide() -> void:
	_build({"fist": 60})
	gs.set_evolution("gear")
	gs.style = "fist"
	_zoom = 1.6
	await _load(2)
	var x := _wave_x(1)
	_put(x - 200.0)
	for i in 5:
		_foe(["shield", "grunt"][i % 2], x - 80.0 + i * 70.0, 1.6)
	await _frames(20)
	p.overdrive = 100.0
	_mark()
	await _frames(6)
	await _tap("ultimate", 26)
	for i in 5:
		await _tap("attack", 9)
	await _frames(30)


func _scene_vael() -> void:
	_build()
	_zoom = 1.5
	await _load(1)
	var b: Node = await _boss(420.0, 1)
	_attack(b, "crescent")
	await _frames(20)
	_mark()
	await _frames(26)
	await _tap("jump", 10)
	await _tap("dash", 90)


## 3 s. Korrag's flood rolls in, the player jumps over it.
func _scene_korrag() -> void:
	_build()
	_zoom = 1.25
	await _load(2)
	var b: Node = await _boss(620.0, 1)
	_attack(b, "tide")
	await _frames(40)
	_mark()
	await _until_near("tide", 190.0)
	_down("move_right")
	await _tap("jump", 12)
	_down("jump")
	await _frames(26)
	_up("jump")
	await _tap("dash", 10)
	_up("move_right")
	for i in 5:
		await _tap("attack", 13)
	await _frames(60)


func _scene_sarukh() -> void:
	_build()
	_zoom = 1.4
	await _load(3)
	var b: Node = await _boss(400.0, 1)
	_attack(b, "drink")
	await _frames(40)
	_mark()
	await _frames(26)
	_down("move_left")
	await _tap("dash", 6)
	_up("move_left")
	_down("move_right")
	await _frames(4)
	_up("move_right")
	await _tap("skill_1", 90)


func _scene_ren() -> void:
	_build()
	_zoom = 1.4
	await _load(4)
	var b: Node = await _boss(380.0, 1)
	_attack(b, "afterimages")
	await _frames(20)
	_mark()
	await _frames(30)
	await _tap("jump", 6)
	await _tap("skill_1", 90)


func _scene_nihil() -> void:
	_build()
	_zoom = 1.45
	await _load(5)
	var b: Node = await _boss(380.0, 0)
	for m: Node in get_nodes_in_group("enemies"):
		if m != b:
			m.queue_free()
	b.hp = b.max_hp * 0.2
	_mark()
	await _frames(20)
	b._break_bar()
	await _frames(140)


## 3 s. One guardian and the whole Schattenwacht against a full wave.
func _scene_crowd() -> void:
	_build({"clones": 55, "getsuga": 30, "rasengan": 40}, 30)
	_zoom = 1.05
	await _load(5)
	var x := _wave_x(2)
	_put(x - 100.0)
	_down("skill_4")
	await _frames(4)
	_up("skill_4")
	for i in 12:
		_foe(["grunt", "duelist", "charger", "archer", "flyer", "brute"][i % 6],
			x + (200.0 + 60.0 * (i / 2)) * (1.0 if i % 2 == 0 else -1.0), 7.0, 200.0 if i % 6 == 4 else 0.0)
	await _frames(22)
	_mark()
	for i in 4:
		await _tap("attack", 12)
	await _tap("skill_3", 30)
	await _tap("skill_1", 110)


## 1.5 s. The fully charged lance meets Nihil.
func _scene_final() -> void:
	_build({"kamehameha": 65, "super_saiyan": 70}, 40)
	gs.set_evolution("super_saiyan")
	_zoom = 1.2
	await _load(5)
	var b: Node = await _boss(640.0, 1)
	b.hp = b.max_hp
	b.max_hp *= 100.0
	b.hp = b.max_hp
	b.process_mode = Node.PROCESS_MODE_DISABLED
	p.overdrive = 100.0
	_down("ultimate")
	await _frames(125)
	_up("ultimate")
	await _frames(40)
	_down("skill_2")
	await _frames(100)
	_mark()
	await _frames(50)
	_up("skill_2")
	await _frames(6)
	_down("skill_2")
	await _frames(60)


## 3 s. The torn sky, nobody in the picture: background for the title.
func _scene_title() -> void:
	_build()
	_hud_on = false
	await _load(5)
	p.visible = false
	p.process_mode = Node.PROCESS_MODE_DISABLED
	_put(_wave_x(1) - 200.0)
	await _frames(20)
	_mark()
	for i in 220:
		p.global_position += Vector2(1.2, -0.5)
		await _frames(1)


# ---------------------------------------------------------------------------
# Screenshots for the store
# ---------------------------------------------------------------------------

## Korrag's flood, the player jumps over it, Nebelhafen.
func _scene_shot_1() -> void:
	_build()
	_zoom = 1.4
	await _load(2)
	var b: Node = await _boss(520.0, 1)
	_attack(b, "tide")
	await _until_near("tide", 200.0)
	_down("move_right")
	_down("jump")
	await _frames(8)
	await _shots(12, 3)


## Sonnenlanze through a whole row of masks, Ascheheim.
func _scene_shot_2() -> void:
	_build({"kamehameha": 30})
	_zoom = 1.35
	await _load(1)
	var x := _wave_x(1)
	_put(x - 330.0)
	for i in 7:
		_foe(["grunt", "archer", "grunt", "brute"][i % 4], x - 20.0 + i * 74.0, 9.0)
	await _frames(10)
	_down("skill_2")
	await _frames(26)   # a short charge: a big sun would hide the player
	_up("skill_2")
	await _frames(6)
	_down("skill_2")
	await _shots(6, 4)


## Sonnenform Korona faces Nihil, Himmelsriss.
func _scene_shot_3() -> void:
	_build({"super_saiyan": 70})
	gs.set_evolution("super_saiyan")
	_zoom = 1.6
	await _load(5)
	var b: Node = await _boss(330.0, 1)
	b.hp = b.max_hp
	b.facing = -1.0
	b.process_mode = Node.PROCESS_MODE_DISABLED
	p.overdrive = 100.0
	_down("ultimate")
	await _frames(125)
	_up("ultimate")
	await _shots(12, 10)


## Mahlstrom with fire and lightning pushes a group, Sonnenfeste.
func _scene_shot_4() -> void:
	_build({"rasengan": 60})
	_zoom = 1.45
	gs.ras_elements = ["fire", "lightning"]
	await _load(3)
	var x := _wave_x(1)
	_put(x - 360.0)
	for i in 6:
		_foe(["grunt", "charger", "grunt", "archer"][i % 4], x - 110.0 + i * 62.0, 12.0)
	await _frames(26)
	await _tap("skill_3", 6)
	await _shots(12, 5)


## The skill tree, most of it learned.
func _scene_shot_5() -> void:
	_build()
	await _load(1)
	_put(_wave_x(0))
	for u: Dictionary in load("res://data/skill_data.gd").UPGRADES:
		gs.build[u.id] = int(u.max)
	for id: String in ["tech_dodge", "power_stun"]:
		gs.build[id] = 3
	gs.skill_points = 4
	await _frames(10)
	main._open_tree()
	main.tree._selected = "evo_ssj"
	await _frames(20)
	await _shots(1, 1)


## Up the sky tower to the Leerenkristall, flyers attack, Waldtempel.
func _scene_shot_6() -> void:
	_build()
	_zoom = 1.15
	await _load(4)
	var shard: Vector2 = main.director._layout.shards[0]
	var near: Array = main.director._layout.platforms.filter(func(q: Rect2) -> bool:
		return absf(q.get_center().x - shard.x) < 260.0 and q.position.y > shard.y + 100.0 and q.position.y < shard.y + 230.0)
	var r: Rect2 = near[0]
	_put(shard.x)
	for i in 4:
		var e: Node = _foe("flyer", shard.x + [-330.0, 300.0, 420.0, -430.0][i], 6.0)
		e.global_position.y = shard.y + [40.0, -10.0, 190.0, 210.0][i]
	p.global_position = Vector2(r.get_center().x, r.position.y - 40.0)
	main.camera.global_position = p.global_position
	main.camera._ground = r.position.y
	await _frames(50)
	_down("jump")
	await _frames(6)
	await _shots(12, 4)


## Schwarzglut with the Schattenwacht in the ruins of act II.
func _scene_shot_7() -> void:
	_build({"sword": 60, "getsuga": 60, "clones": 25})
	gs.set_evolution("bankai")
	_zoom = 1.4
	await _load(6)
	var x := _wave_x(2)
	_put(x - 280.0)
	for i in 6:
		_foe(["grunt", "brute", "archer", "duelist"][i % 4], x + 20.0 + i * 80.0, 12.0)
	await _frames(20)
	p.overdrive = 100.0
	await _tap("ultimate", 40)
	await _tap("skill_4", 6)
	await _tap("attack", 0)
	await _shots(12, 4)


## Flutform against the Koloss der Namen, Sonnenfeste.
func _scene_shot_8() -> void:
	_build({"fist": 60})
	gs.set_evolution("gear")
	gs.style = "fist"
	_zoom = 1.25
	await _load(8)
	var b: Node = await _boss(420.0, 0)
	p.overdrive = 100.0
	await _tap("ultimate", 40)
	_attack(b, "slam")
	await _shots(14, 6)
