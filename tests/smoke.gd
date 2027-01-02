extends SceneTree
## Smoke test: plays through the whole game by script and fails on the first
## script error. It does not judge balance, it only proves that every stage,
## enemy, boss, skill and menu still starts and runs.
##
## Run it with tests/run_smoke.sh (CI does the same). The runner also fails
## when Godot prints an error, so a broken script shows up even where no
## check() below looks.
##
## Notes for whoever extends this:
## - Autoloads don't exist yet in _init, so everything starts in the first
##   _process.
## - No class_name of the game may appear in the type hints here: this script
##   compiles before the autoloads those classes use.

const MAIN := "res://scenes/main.tscn"
## Stages played with their boss: the whole story (25 different bosses) and a
## few of the endless stages after it.
const BOSS_STAGES := 25
const LATE_STAGES := [26, 33, 47, 60]
const SKILL_ACTIONS := ["skill_1", "skill_2", "skill_3", "skill_4", "skill_5"]

var _started := false
var _failed := 0
var _checks := 0
## Keeps the player alive and full of energy while a scenario runs.
var _godmode := false
var _gs: Node
var _skill_data: GDScript
var _enemy_data: GDScript
var _stage_data: GDScript
var _mastery_data: GDScript
var _challenge_data: GDScript
var _weave_data: GDScript
var _lang: GDScript


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	_gs = root.get_node("GameState")
	_skill_data = load("res://data/skill_data.gd")
	_enemy_data = load("res://data/enemy_data.gd")
	_stage_data = load("res://data/stage_data.gd")
	_mastery_data = load("res://data/mastery_data.gd")
	_challenge_data = load("res://data/challenge_data.gd")
	_weave_data = load("res://data/weave_data.gd")
	_lang = load("res://scripts/core/lang.gd")
	root.get_node("Sfx").muted = true
	root.get_node("Net")._url = "ws://127.0.0.1:9/ws"   # nobody there: tests stay off the real server

	# One unit = one scenario or one stage. SMOKE_SHARD="2/4" runs every
	# fourth unit starting with the second, so the runner can split the work
	# over several processes.
	var units: Array[Callable] = [_fresh_player, _prologue, _tutorial, _death_and_new_run, _pictures, _all_enemies, _all_skills, _charged_shots, _weave, _old_tree, _stages_of_evolutions, _links, _menus, _controller, _memories, _ending, _demo, _challenges, _daily_stage, _saves, _slots, _difficulties, _wards, _seals, _blocking, _clones_hurt, _clones_burn_out, _characters, _error_reports, _options, _world_map, _achievements, _map_objects, _places, _forks, _groups, _groups_follow, _arenas, _doors, _mixes, _versus_clones, _versus_room, _versus_defence, _versus_modes, _versus_maps, _friends, _economy, _village, _menu_ways, _to_main_menu]
	for stage: int in [2, 11, 12, 13, 14, 15, 17]:   # nothing sealed, and what can be left
		units.append(_sealed_stage.bind(stage))
	for stage: int in range(1, BOSS_STAGES + 1) + LATE_STAGES:
		units.append(_boss.bind(stage))
	var shard := OS.get_environment("SMOKE_SHARD").split("/")
	var part := int(shard[0]) if shard.size() == 2 else 1
	var parts := int(shard[1]) if shard.size() == 2 else 1
	var only := OS.get_environment("SMOKE_ONLY")   # name of one scenario
	for i in units.size():
		if only != "" and String(units[i].get_method()) != only:
			continue
		if i % parts == part - 1:
			_lang.next()   # so every language gets its turn
			await units[i].call()

	print("SMOKE: %d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------------------
# Scenarios
# ---------------------------------------------------------------------------

## A new save: title screen, start, walk into the first group and fight with
## nothing but the basic combo (locked skills must only say "locked").
func _fresh_player() -> void:
	print("SMOKE fresh player")
	_gs.reset()
	_gs.show_title = true
	var main := await _load_stage(1, false)
	check(main.menu.screen == "title", "title screen is shown on start")
	await _frames(20)
	main._on_start_pressed()
	check(main.menu.screen == "difficulty" and _gs.difficulty == "", "a new game asks for the difficulty")
	await _frames(20)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	main = await _reloaded()
	check(main.menu.screen == "" and _gs.difficulty == "hard" and main.prologue != null, "the prologue follows the title screen")
	_gs.set_difficulty("easy")
	check(_gs.difficulty == "hard", "the difficulty can't be changed any more")
	Input.action_press("move_right")
	await _frames(240)
	Input.action_release("move_right")
	await _mash(main, 240)
	check(is_instance_valid(main.player), "player survives the first seconds")


## The prologue from the first step to stage 1, played like a new player
## would, interrupted once on the way.
func _prologue() -> void:
	print("SMOKE prologue")
	_gs.reset()
	_gs.show_title = true
	var main := await _load_stage(1, false)
	_gs.set_difficulty("normal")
	await _frames(20)
	main._on_start_pressed()
	main = await _reloaded()
	check(_stage_data.prologue and main.prologue != null, "a new game begins with the prologue")
	check(_gs.saved_stage() == 1 and _gs.learned_actives().is_empty(), "the save stays at stage 1, without a skill")
	await _play_scenes(main, 3)
	check(_gs.learned_actives() == ["getsuga"] and _gs.prologue == 3, "the first skill is learned in the third scene")
	main.player.take_hit(99999, Vector2.ZERO)
	check(main.player.is_alive(), "nobody dies in the prologue")
	# The game is closed and started again.
	_gs.load_progress()
	check(_gs.stage == 1 and _gs.prologue == 3 and _gs.prologue_due(), "an interrupted prologue is saved")
	_gs.show_title = false
	main = await _load_stage(1)
	main._start_game()
	main = await _reloaded()
	check(main.prologue._scene == 3 and main.player.global_position.x > 4000.0, "it goes on with the next scene")
	await _play_scenes(main, 8)
	check(_gs.learned_actives().size() == _skill_data.SKILLS.size(), "all base skills are learned")
	check(_gs.prof.is_empty() and _gs.level == 1, "straw puppets train nothing")
	check(main.prologue.night != null, "the prologue ends with the night")
	main._set_paused(true)
	check(not paused, "nothing opens over the night")
	await _frames(60)
	for i in 6:
		if is_instance_valid(main) and main.prologue.night != null:
			await _key_tap(KEY_J)
		await _frames(6)
	main = await _reloaded()
	check(not _stage_data.prologue and main.prologue == null and _gs.stage == 1 and not _gs.prologue_due(), "then stage 1 begins")
	check(_gs.best_stage == 1 and int(_gs.stats.get("beaten", 0)) == 0, "the prologue counts as no stage")
	check(main.tutorial._step.get("id", "") in ["", "learn"] and _gs.tutorial.has("attack"), "the hints leave out what was taught")
	# Again from the Chronik in the middle of a later stage, then skipped.
	_gs.level = 40
	_gs.prof.getsuga = _mastery_data.prof_xp_total(60)
	main = await _load_stage(12)
	main._set_paused(true)
	main.menu._press("chronicle")
	await _frames(3)
	main.menu._press("prologue")
	main = await _reloaded()
	check(main.prologue != null and main.prologue._scene == 0 and _gs.saved_stage() == 12, "the Chronik plays it again")
	await _play_scenes(main, 1)
	main._set_paused(true)
	await _frames(3)
	check(not main.menu._buttons.has("friends") and not main.menu._buttons.has("challenges"), "no co-op and no challenges in the prologue")
	main.menu._press("restart")
	main = await _reloaded()
	check(not _stage_data.prologue and _gs.stage == 12 and _gs.best_stage == 12, "skipping leads back to the story")
	# Skipped by a new player, and older saves.
	_gs.reset()
	_gs.set_difficulty("normal")
	_gs.start_prologue()
	main = await _load_stage(_gs.stage)
	main.menu.restart_pressed.emit()
	main = await _reloaded()
	check(_gs.stage == 1 and _gs.learned_actives().size() == _skill_data.SKILLS.size(), "skipping gives all base skills")
	_gs.reset()
	_gs.level = 5
	_gs.stage = 2
	var cfg: ConfigFile = _gs.to_config()
	cfg.erase_section_key("story", "prologue")
	_gs._apply(cfg)
	check(not _gs.prologue_due(), "older saves are not sent back to it")
	_gs.reset()
	_gs.best_stage = 3
	check(not _gs.prologue_due(), "nor is somebody who got further in co-op")
	_gs._apply(cfg)
	main = await _load_stage(2)
	check(_gs.learned_actives().size() == _skill_data.SKILLS.size(), "but have every base skill")


func _reloaded() -> Node:
	await process_frame
	await process_frame
	await _frames(5)
	return current_scene


## Does what the prologue asks for until `scenes` of it are done.
func _play_scenes(main: Node, scenes: int) -> void:
	var pro: Node = main.prologue
	var last := ""
	var since := 0
	for i in 60 * 400:
		if not is_instance_valid(pro) or _gs.prologue >= scenes and (scenes < 8 or pro.night != null) or pro.night != null:
			break
		if scenes < 8 and pro._scene >= scenes:
			break
		var now := "%d %s %s" % [pro._scene, pro._what, pro._arg]
		if now != last and pro._what == "goal":
			print("SMOKE   goal ", now)
		since = since + 1 if now == last else 0
		last = now
		if since > 400:   # about 6 frames each
			check(false, "prologue hangs at " + now)
			break
		await _play_goal(main, pro)
	_release_all()


func _play_goal(main: Node, pro: Node) -> void:
	var p: Node = main.player
	var goal: String = pro._arg if pro._what == "goal" and not pro._goal_done else ""
	var x: float = pro.teacher.global_position.x - 120.0
	var tap := ""
	match goal:
		"move", "jump", "double":
			x = {"move": 600.0, "jump": 1000.0, "double": 1450.0}[goal]
			tap = "jump" if goal != "move" else ""
		"dash":
			x = 2400.0
			tap = "dash"
		"combo", "energy":
			x = 2940.0
			tap = "attack"
		"style":
			tap = "switch_style"
		"cut":
			x = 3860.0
			tap = "skill_1"
		"push":
			x = 4830.0
			tap = "skill_3"
		"bolt":
			x = 5520.0
			tap = "skill_2"
		"beam":
			x = 5700.0
		"clones":
			tap = "skill_4"
		"students", "spar":
			var foes: Array = pro._students if goal == "students" else [pro.teacher]
			for e: Variant in foes:
				if is_instance_valid(e) and e.ai != e.AI.DEAD:
					x = e.global_position.x - 50.0 * signf(e.global_position.x - p.global_position.x)
					break
			tap = ["attack", "attack", "attack", "skill_1"].pick_random()
		"will":
			x = p.global_position.x
			var near: int = pro._puppets[6].filter(func(q: Node) -> bool: return absf(q.global_position.x - p.global_position.x) < 110.0).size()
			tap = "skill_5" if near >= 3 else ""
	var way: float = x - p.global_position.x
	Input.action_release("move_left")
	Input.action_release("move_right")
	if absf(way) > 25.0:
		Input.action_press("move_right" if way > 0.0 else "move_left")
		if goal == "" and p.is_on_floor() and (p.is_on_wall() or p.global_position.x > 1960.0 and p.global_position.x < 2040.0):
			tap = "jump"
		elif goal == "dash" and p.global_position.x < 1950.0 or goal in ["cut", "push", "bolt", "combo"]:
			tap = ""
	elif goal in ["cut", "push", "bolt", "beam", "combo", "energy", "students", "spar"] and p.facing < 0.0 and not goal in ["students", "spar"]:
		tap = ""
		Input.action_press("move_right")
		await _frames(1)
		Input.action_release("move_right")
	elif goal == "beam":
		Input.action_press("skill_2")
		await _frames(70)
		Input.action_release("skill_2")
		await _frames(40)
	if tap == "jump":
		for i in 2:   # held, for the full height
			Input.action_press("jump")
			await _frames(20)
			Input.action_release("jump")
			await _frames(4)
	elif tap != "":
		await _tap(tap, 6)
	else:
		await _frames(4)


## The hints of the first stages for somebody who skipped the prologue; then
## skipping them, repeating them, and old saves without them.
func _tutorial() -> void:
	print("SMOKE tutorial")
	_gs.reset()
	var main := await _load_stage(1)
	_godmode = true
	var hint := func() -> String: return main.tutorial._step.get("id", "")
	check(_gs.tutorial_running() and hint.call() == "learn", "a new player hears about the Skilltree")
	main._open_tree()
	await _frames(20)
	check(await _until(func() -> bool: return hint.call() == "mastery", 120), "it explains the masteries")
	main.tree._move("up")
	check(await _until(func() -> bool: return hint.call() == "close", 120), "then back to the fight")
	main.tree._press("close")
	check(await _until(func() -> bool: return hint.call() == "move", 120), "then how to walk")
	Input.action_press("move_right")
	await _frames(50)
	Input.action_release("move_right")
	check(await _until(func() -> bool: return hint.call() == "jump", 90), "then how to jump")
	await _tap("jump", 6)
	await _tap("jump", 40)
	check(await _until(func() -> bool: return hint.call() == "dash", 90), "then how to dash")
	await _tap("dash", 60)
	check(await _until(func() -> bool: return hint.call() == "skill", 120), "then the first skill")
	await _tap_until("skill_1", func() -> bool: return _gs.tutorial.has("skill"))
	check(_gs.tutorial.has("skill"), "using it completes the hint")
	main.player.global_position.x = float(_stage_data.layout(1).waves[0].at) + 5.0
	check(await _until(func() -> bool: return hint.call() == "attack", 120), "the first group explains the combo")
	for i in 60:
		if _gs.tutorial.has("attack"):
			break
		var foe: Node = _nearest_enemy(main)
		if foe:
			Input.action_press("move_right" if foe.global_position.x > main.player.global_position.x else "move_left")
		await _tap("attack", 12)
		Input.action_release("move_left")
		Input.action_release("move_right")
	check(_gs.tutorial.has("attack"), "three hits complete it")
	_alone(main)
	check(await _until(func() -> bool: return hint.call() == "style", 240), "after the fight: the two styles")
	await _tap_until("switch_style", func() -> bool: return _gs.tutorial.has("style"))
	check(not _gs.tutorial_running(), "switching the style ends the introduction")
	_gs.load_progress()
	check(_gs.tutorial.has("skill"), "finished hints are saved")
	main.tutorial.toggle()
	check(_gs.tutorial_running(), "the tutorial can be repeated")
	main.tutorial.toggle()
	check(not _gs.tutorial_running(), "and skipped")
	# A save from before the tutorial existed.
	var cfg := ConfigFile.new()
	cfg.load(_gs.SAVE_PATH)
	cfg.erase_section_key("meta", "tutorial")
	cfg.erase_section("check")   # such a save has no checksum yet
	cfg.save(_gs.SAVE_PATH)
	_gs.load_progress()
	check(not _gs.tutorial_running(), "old saves are not bothered with it")
	_godmode = false


## Dying shows the game over screen, picking a stage starts a new run.
func _death_and_new_run() -> void:
	print("SMOKE death and new run")
	_gs.reset()
	_gs.best_stage = 4
	var main := await _load_stage(2)
	var runs: int = _gs.runs
	main.player.take_hit(999999, Vector2.ZERO)
	await _frames(120)
	check(main.mode == main.GameMode.GAME_OVER, "death leads to game over")
	main._restart(false, 1)
	await _frames(10)
	check(_gs.runs == runs + 1 and _gs.stage == 1, "a new run starts at the picked stage")


## Rules of the village economy, and what playing brings in.
func _economy() -> void:
	print("SMOKE economy")
	var eco: GDScript = load("res://scripts/core/economy.gd")
	var data: GDScript = load("res://data/economy_data.gd")
	_gs.reset()
	_gs.set_difficulty("normal")
	var main := await _load_stage(2)
	var v: Dictionary = _gs.village
	check(v.potions == 1 and eco.belt() == 1, "the first bottle is on the belt")
	# A fallen enemy leaves Glutsplitter, an elite material.
	_alone(main)
	main.director.spawn_minion("grunt" if _enemy_data.TYPES.has("grunt") else _enemy_data.TYPES.keys()[0], main.player.global_position.x + 60.0)
	var e: Node = main.director._alive.back()
	if not e.elite:
		e.make_elite(_enemy_data.ELITE_AFFIXES.keys()[0])
	main._on_enemy_killed(e)
	main._vacuum_orbs()
	await _frames(90)
	check(_gs.village.embers > 0 and _gs.village.mats[1] == 1, "enemies drop Glutsplitter, elites material")
	# Potion
	main.player.invulnerable = true
	main.player.hp = 10.0
	main.player.drink_potion()
	check(_gs.village.potions == 0 and main.player.hp > 40.0, "a potion heals")
	main.player.hp = 10.0
	main.player._potion_cd = 0.0
	main.player.drink_potion()
	check(main.player.hp == 10.0, "no potion left")
	# Machines run per beaten group.
	v.embers = 100000
	v.mats = [90, 90, 90, 90, 90]
	check(not eco.build("echo"), "the Echospeicher comes later in the story")
	check(eco.build("mill") and eco.build("forge"), "machines can be built")
	check(eco.craft("iron_sword") and not eco.craft("iron_fists"), "one weapon at a time in the Schmelzofen")
	for i in data.MACHINES.forge.steps[0]:
		check(eco.collect_forge() == "", "the weapon takes its time")
		main._on_group_beaten(0)
	check(v.mill_store > 0 and eco.collect_mill() > 0 and v.mill_store == 0, "the mill makes Glutsplitter")
	check(eco.collect_forge() == "iron_sword" and v.sword == "iron_sword" and eco.damage_mult("sword") > 1.09, "the weapon is ready and in use")
	for i in 3:
		check(eco.refine("iron_sword"), "refining")
	check(not eco.refine("iron_sword"), "three refinements are the end")
	check(eco.craft("ember_fists") and eco.has_trait("fist", "burn") and eco.damage_mult("sword") < eco.damage_mult("fist"), "the smith's weapons are better")
	for i in 40:
		main._on_group_beaten(0)
	check(v.mill_store == eco.room("mill"), "the store of the mill is full at some point")
	# Belt
	check(not eco.buy_belt(), "a bigger belt needs stage 4")
	_gs.best_stage = 16
	while eco.buy_belt():
		pass
	check(eco.belt() == 5, "five places are the most")
	_gs.difficulty = "merciless"
	check(eco.belt() == 1 and eco.potion_block() != "", "one potion per run on Gnadenlos")
	_gs.difficulty = "normal"
	# Echospeicher: a small part of what one trains, on top of it.
	check(eco.build("echo"), "the Echospeicher can be built")
	var before: int = _gs.prof.get("sword", 0)
	_gs.add_prof("sword", 1000)
	var trained: int = _gs.prof.sword - before
	main._on_group_beaten(0)
	check(v.echo_store > 0 and v.echo_store < trained * 0.2, "playing brings far more than the Echospeicher")
	var fist: int = _gs.prof.get("fist", 0)
	var stored: int = v.echo_store
	check(eco.pour_echo("fist") == stored and _gs.prof.fist == fist + stored and v.echo_store == 0, "it goes into the chosen mastery")
	# Kept on death, and in the save.
	main.player.invulnerable = false
	main._drop_embers(main.player.global_position + Vector2(400, -40), 50)
	var had: int = v.embers
	main.player._iframes = 0.0
	main.player.take_hit(999999, Vector2.ZERO)
	await _frames(170)
	check(_gs.village.embers == had + 50 and _gs.village.weapons.has("iron_sword"), "Mira brings everything home")
	check(main.hud.has_button("village") and not main.player.visible, "the owl took the player away")
	var kept: Dictionary = _gs.village.duplicate(true)
	_gs._apply(_gs.to_config())
	check(_gs.village.hash() == kept.hash(), "the village is saved")
	check(eco.load_state({"embers": -5, "mats": "x", "weapons": {"nonsense": 1}, "sword": "iron_sword", "mill": 99}).sword == "", "a broken save does no harm")


## The village: walking there, talking to everybody, the shops, the way out.
func _village() -> void:
	print("SMOKE village")
	var data: GDScript = load("res://data/village_data.gd")
	_max_out()
	for best: int in [1, 6, 16]:
		_gs.reset()
		_gs.set_difficulty("normal")
		_gs.finish_prologue(false)
		_gs.best_stage = best
		_gs.village.embers = 5000
		_gs.village.mats = [50, 50, 50, 50, 50]
		var main := await _load_stage(best)
		main._enter_village()
		await _frames(10)
		main = current_scene
		check(main.village != null and _gs.saved_stage() == best and _gs.power_stage() == 1, "the village opens, the story stays at stage %d" % best)
		check(main.director.groups.left() == 0, "no enemies there")
		var here: Array = data.PEOPLE.filter(func(p: Dictionary) -> bool: return data.here(p))
		check(main.village._people.size() == here.size(), "everybody is there")
		for who: Dictionary in here:
			main.player.global_position = Vector2(who.x, -2.0)
			await _frames(3)
			check(not main.village._near.is_empty(), "somebody is near %s" % who.id)
			main._on_village_talk(who)
			await _frames(16)
			check(paused and main.menu.screen == "village" and main.menu._village._line != "", "%s talks" % who.id)
			main.menu._press("vi_ask_0")
			main.menu._press("vi_ask_1")
			# Press everything there is, twice: build, make, take, use, refine.
			for n in 2:
				await _frames(2)
				for id: String in main.menu._buttons.keys():
					if id != "vi_back":
						main.menu._press(id)
			main.menu._press("vi_back")
			await _frames(16)
			check(not paused and main.menu.screen == "", "the conversation ends")
		check(_gs.village.embers < 5000 and _gs.village.embers >= 0, "something was bought")
		# With the attack button, and out through the gate.
		main.player.global_position = Vector2(data.PEOPLE[1].x, -2.0)
		await _frames(20)
		await _tap("attack", 3)
		await _frames(3)
		check(main.menu.screen == "village", "the attack button starts a conversation")
		main.menu._press("vi_back")
		await _frames(20)
		main.player.global_position = Vector2(data.GATE, -2.0)
		await _frames(20)
		await _tap("attack", 3)
		await _frames(10)
		check(current_scene.village == null and _gs.stage == best and not _stage_data.village, "the gate leads to stage %d" % best)
	# From the screens after a stage and from the map.
	var main := await _load_stage(16)
	main.player.take_hit(999999, Vector2.ZERO)
	await _frames(260)
	main._end_choice("village")
	await _frames(10)
	main = current_scene
	check(main.village != null and _gs.village.potions == _gs.village.belt, "after a fall the belt is full again")
	main._set_paused(true)
	await _frames(20)
	check(main.menu._buttons.has("restart") and not main.menu._buttons.has("coop"), "pause menu in the village")
	main.menu._press("restart")
	await _frames(10)
	check(current_scene.village == null, "Aufbrechen in the pause menu")
	current_scene.menu.open("map")
	await _frames(20)
	check(current_scene.menu._buttons.has("map_village"), "the map leads to the village")
	current_scene.menu._press("map_village")
	await _frames(10)
	check(current_scene.village != null, "from the map to the village")
	_gs.reset()
	check(not _stage_data.village, "a new game does not start in the village")


## Every enemy type, plain and as each kind of elite, fights and dies.
## There are no drawn stand-ins: what has no picture can't be seen.
func _pictures() -> void:
	print("SMOKE everything has its picture")
	var bank: GDScript = load("res://foto/bank.gd")
	var look: GDScript = load("res://foto/enemy_look.gd")
	for key: String in _enemy_data.TYPES:
		if not key in ["boss", "decoy"]:
			check(bank.has("brood" if key == "broodling" else key), "picture of the enemy " + key)
	for n: String in ["hero", "hero_f", "puppet", "owl", "gm_vael"]:
		check(bank.has(n), "picture of " + n)
	for v: Array in look.VILLAGERS.values():
		check(bank.has(v[0]), "picture of " + String(v[0]))
	for def: Dictionary in load("res://data/boss_data.gd").BOSSES:
		for bar: Dictionary in def.bars:
			var n: String = look.boss_fig(String(bar.get("body", def.body)), def.get("id", ""), bar.get("form", ""))
			check(bank.has(n), "picture of the boss %s (%s)" % [def.id, n])
	var world: GDScript = load("res://foto/world_look.gd")
	for theme: Dictionary in _stage_data.THEMES:
		var sky: String = theme.skyline
		check(world.kit(sky) != null and world.kit(sky).has("ground"), "pictures of the region " + sky)
		check(not world.distance(sky).is_empty(), "backdrop of the region " + sky)
		check(world.picture(sky + "_sky") != null, "sky of the region " + sky)
	# Names of the objects, as the scripts write them.
	var names := RegEx.create_from_string("FotoThings\\.(?:put|turn)\\(b, \"(\\w+)\"")
	var found := 0
	for dir: String in ["res://scripts/world/", "res://scripts/world/objects/"]:
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				for m in names.search_all(FileAccess.get_file_as_string(dir + file)):
					found += 1
					check(world.kit("things").has(m.get_string(1)), "picture of the object " + m.get_string(1))
	check(found > 20, "found the names of the objects")


func _all_enemies() -> void:
	print("SMOKE enemies")
	_max_out()
	var main := await _load_stage(7)
	_godmode = true
	var director: Node = main.director
	var lay: Dictionary = _stage_data.layout(7)
	main.player.global_position.x = float(lay.waves[0].at) + 10.0
	await _frames(10)
	_alone(main)
	var affixes: Array = _enemy_data.ELITE_AFFIXES.keys()
	var keys: Array = _enemy_data.TYPES.keys()
	keys.erase("boss")
	keys.erase("puppet")   # only in the prologue
	var n := 0
	for key: String in keys:
		print("SMOKE   enemy ", key)
		for dir: float in [-1.0, 1.0]:
			director.spawn_minion(key, main.player.global_position.x + dir * 300.0)
		if not director._alive.back().elite:
			director._alive.back().make_elite(affixes[n % affixes.size()])
		n += 1
		# Let them act untouched first, then fight them, then finish them.
		await _frames(150)
		await _mash(main, 150)
		for e: Node in director._alive:
			if is_instance_valid(e) and e.ai != e.AI.DEAD:
				e.apply_burn(5.0, 1.0)
				e.apply_bleed(5.0, 1.0)
				e.stunned = 0.3
		await _frames(30)
		_kill_all(director)
		await _frames(50)
	check(director._alive.is_empty(), "all spawned enemies are gone")
	_godmode = false


## Every skill, every aim direction, every evolution, both fighting styles,
## and the shadow clones, against a crowd.
func _all_skills() -> void:
	print("SMOKE skills")
	_max_out()
	var main := await _load_stage(1)   # nothing is sealed there
	_godmode = true
	var director: Node = main.director
	var lay: Dictionary = _stage_data.layout(1)
	main.player.global_position.x = float(lay.waves[0].at) + 10.0
	await _frames(10)
	var evos: Array = _gs.learned_evolutions()
	evos += [_gs.evo_key(evos.slice(0, 2)), _gs.evo_key(evos)]
	for style: String in _skill_data.STYLES:
		_gs.set_style(style)
		for evo: String in evos:
			print("SMOKE   style %s, evolution %s" % [style, evo])
			_gs.set_evolution(evo)
			if director._alive.size() < 4:
				for key: String in ["grunt", "archer", "brute", "flyer"]:
					director.spawn_minion(key, main.player.global_position.x + 300.0)
			main.player.overdrive = 100.0
			await _tap("ultimate", 30)
			for aim: String in ["", "fly_up", "fly_down"]:
				if aim != "":
					Input.action_press(aim)
				for action: String in SKILL_ACTIONS:
					await _tap(action, 25)
				# Sonnenlanze: hold to charge, release for the beam.
				Input.action_press("skill_2")
				await _frames(50)
				Input.action_release("skill_2")
				await _frames(40)
				if aim != "":
					Input.action_release(aim)
			await _mash(main, 90)
			await _tap("clones_dismiss", 10)
			main.player.skills.power_down()
			await _frames(20)
	check(is_instance_valid(main.player) and main.player.hp > 0.0, "player survives the skill run")
	_kill_all(director)
	await _frames(50)
	_godmode = false


## What the masteries unlock: skills, evolutions, crossings and fusions.
func _weave() -> void:
	print("SMOKE weave")
	var xp := func(lvl: int) -> int: return _mastery_data.prof_xp_total(lvl)
	_gs.reset()
	check(_gs.learned_actives().is_empty() and _gs.disciplines().size() == 4, "a new player has no skill yet")
	check(not _gs.set_evolution("bankai"), "no evolution yet")
	# Learning twice changes nothing.
	for id: String in _skill_data.SKILLS:
		_gs.learn_skill(id)
		_gs.learn_skill(id)
		check(_gs.skills.count(id) == 1, "%s is learned once" % id)
	# Skill -> evolution -> its own strand.
	_gs.reset()
	_gs.learn_skill("getsuga")
	_gs.prof.getsuga = xp.call(49)
	check(not _gs.has_strand("bankai"), "no evolution at mastery 49")
	_gs.add_prof("getsuga", _mastery_data.prof_xp_for(49) + 1)
	check(_gs.has_strand("bankai") and _gs.evolution == "bankai", "mastery 50 wakes the evolution and puts it on its button")
	# Every crossing opens exactly when both strands are there.
	for i in _weave_data.CROSSINGS.size():
		var c: Array = _weave_data.CROSSINGS[i]
		var a: String = _weave_data.STRANDS[c[0]]
		var b: String = _weave_data.STRANDS[c[1]]
		_gs.reset()
		_gs.skills = _skill_data.SKILLS.keys()
		for mode: String in [a, b]:
			if _skill_data.MODES.has(mode):
				_gs.prof[_weave_data.skill_of_evo(mode)] = xp.call(50)
		_gs.prof[a] = xp.call(int(c[2]))
		_gs.prof[b] = xp.call(int(c[3]) - 1)
		check(not _gs.linked(c[4]), "%s stays closed one level before" % c[4])
		_gs.prof[b] = xp.call(int(c[3]))
		check(_gs.linked(c[4]), "%s opens" % c[4])
		check(_gs.can_fuse([a, b]) == _weave_data.is_fusion(i), "%s is a fusion or not" % c[4])
	# Three parts need all three crossings between them.
	_gs.reset()
	_gs.skills = _skill_data.SKILLS.keys()
	for id: String in _skill_data.SKILLS:
		_gs.prof[id] = xp.call(50)
	for id: String in ["super_saiyan", "gear"]:
		_gs.prof[id] = xp.call(20)
	_gs.prof.sage = xp.call(5)
	check(_gs.can_fuse(["super_saiyan", "gear"]) and _gs.can_fuse(["super_saiyan", "sage"]), "two pairs are open")
	check(not _gs.can_fuse(["super_saiyan", "gear", "sage"]), "the third crossing is missing")
	check(not _gs.can_fuse(["getsuga", "kamehameha"]) and _gs.linked("light_blade"), "base skills cross, but don't fuse")
	_gs.prof.sage = xp.call(60)
	_gs.prof.gear = xp.call(60)
	check(_gs.set_evolution("super_saiyan+gear+sage"), "with it the three fuse")
	# Elements of the Mahlstrom.
	_gs.prof.rasengan = xp.call(10)
	check(_gs.ras_elements() == ["wind", "fire"], "the mastery brings the elements")
	_gs.toggle_ras_element("fire")
	_gs.save_progress()
	_gs.load_progress()
	check(_gs.ras_elements() == ["wind"], "an element that is switched off stays off")
	check(_gs.evolution == "gear+sage+super_saiyan" and _gs.skills.size() == 5, "skills and fusions are saved")
	# Three stages of an element, and when the next one comes.
	for step: Array in [[9, 0], [10, 1], [34, 1], [35, 2], [59, 2], [60, 3], [100, 3]]:
		_gs.prof.rasengan = xp.call(step[0])
		check(_gs.ras_element_rank("fire") == step[1], "fire is on stage %d at mastery %d" % [step[1], step[0]])
	# More mastery is never worse.
	var low: Dictionary = _gs.compute_stats()
	_max_out()
	var high: Dictionary = _gs.compute_stats()
	for key: String in ["max_hp", "damage_mult", "crit_chance", "armor"]:
		check(high[key] > low[key], "%s grows (%s -> %s)" % [key, low[key], high[key]])
	# What the Skilltree says about experience is what really happens.
	_gs.prof.sword = xp.call(20)
	_gs._prof_carry.clear()
	for n in _mastery_data.points_missing(_gs.prof.sword) - 1:
		_gs.add_prof("sword", 1)
	check(_gs.prof_level("sword") == 20, "one point before the next level")
	_gs.add_prof("sword", 2)
	check(_gs.prof_level("sword") == 21, "the missing points are enough for it")
	for id: String in _weave_data.STRANDS:
		for lvl: int in [0, 100]:
			check(not _mastery_data.xp_sources(id, lvl).is_empty(), "%s says what trains it" % id)
	# Choosing on the screen: two taps and a button.
	var main := await _load_stage(1)
	main._open_tree()
	await _frames(12)
	main.tree._tap("base:super_saiyan")
	main.tree._tap("base:gear")
	check(main.tree.fits(), "two evolutions fit on their button")
	main.tree._press("evo")
	check(_gs.evolution == "gear+super_saiyan", "two taps and a button fuse two evolutions")
	main.tree._tap("base:rasengan")
	main.tree._tap("base:haoshoku")
	check(not main.tree.fits() and main.tree._pick.is_empty(), "base skills can't be fused")
	# Everything with stages says when the next one comes.
	for want: Array in [["rasengan", 40, "perk:rasengan:1", 60], ["getsuga", 25, "base:getsuga", 60], ["gear", 30, "base:gear", 60], ["super_saiyan", 70, "perk:super_saiyan:1", 100]]:
		_gs.prof[want[0]] = xp.call(want[1])
		main.tree._collect()
		main.tree._tap(want[2])
		var line: String = main.tree._next_stage("rasengan", 10)[0] if want[0] == "rasengan" else main.tree._next_stage(want[0])[0]
		check(line.contains(str(want[3])) and main.tree.describe().texts.has(line), "%s says it comes at %d" % [want[2], want[3]])
	await _frames(5)
	main.tree.close()
	await _frames(5)


## Saves from the old skill tree with its points and nodes.
func _old_tree() -> void:
	print("SMOKE old tree")
	_gs.reset()
	_gs.level = 31
	_gs.prof = {"sword": 9000, "kamehameha": _mastery_data.prof_xp_total(60)}
	var cfg: ConfigFile = _gs.to_config()
	cfg.set_value("meta", "version", 2)
	cfg.erase_section_key("progress", "skills")
	cfg.erase_section_key("progress", "ras_off")
	cfg.set_value("progress", "skill_points", 7)
	cfg.set_value("progress", "mastery", {"sword": 12})
	cfg.set_value("progress", "build", {"kamehameha": 1, "rasengan": 1, "ras_fire": 1, "ras_wind": 1, "evo_bankai": 1, "power_hp": 5})
	cfg.set_value("progress", "ras_elements", ["fire"])
	cfg.set_value("progress", "skill_fusions", [["getsuga", "kamehameha"]])
	cfg.set_value("progress", "evo_fusions", [["bankai", "super_saiyan"]])
	cfg.set_value("progress", "evolution", "bankai")
	_gs._take_over(cfg)
	check(_gs.level == 31 and _gs.prof_level("kamehameha") == 60, "level and masteries stay")
	check(_gs.learned_actives() == ["getsuga", "kamehameha", "rasengan"], "bought skills are learned (%s)" % [_gs.learned_actives()])
	check(_gs.has_evolution("bankai") and _gs.evolution == "bankai", "a bought evolution stays")
	check(_gs.has_evolution("super_saiyan"), "a mastery that is far enough wakes its evolution")
	check(_gs.ras_elements() == ["fire"] and _gs.ras_element_rank("wind") > 0, "bought elements stay, chosen ones are on")
	_gs.save_progress()
	_gs.load_progress()
	check(_gs.learned_actives().size() == 3 and _gs.prof_level("getsuga") == 50, "and all of it survives the next start")


## Every stage of every evolution, alone against a crowd that hits back.
func _stages_of_evolutions() -> void:
	print("SMOKE evolution stages")
	for lvl: int in [5, 30, 65, 100]:
		_max_out()
		for mode: String in _skill_data.MODES:
			_gs.prof[mode] = _mastery_data.prof_xp_total(lvl)
		var main := await _load_stage(2)
		_godmode = true
		main.player.global_position.x = float(_stage_data.layout(3).waves[0].at) + 10.0
		await _frames(10)
		for mode: String in _skill_data.MODES:
			_gs.set_evolution(mode)
			if main.director._alive.size() < 4:
				for key: String in ["grunt", "archer", "brute", "flyer"]:
					main.director.spawn_minion(key, main.player.global_position.x + 300.0)
			main.player.overdrive = 100.0
			await _tap("ultimate", 30)
			await _until(func() -> bool: return main.player.skills.has_mode(mode), 200)   # Sonnenform charges up first
			check(main.player.skills.has_mode(mode), "%s runs at mastery %d" % [mode, lvl])
			for action: String in ["dash", "jump", "jump", "skill_1", "skill_3", "skill_5"]:
				await _tap(action, 15)
			await _mash(main, 60)
			main.player._iframes = 0.0
			main.player.take_hit(5, Vector2.ZERO)
			await _frames(10)
			main.player.skills.power_down()
			await _frames(10)
			check(not main.player.skills.has_mode(mode), "%s ends" % mode)
		_kill_all(main.director)
		await _frames(20)
	_godmode = false


## A few effects of the evolutions and crossings that can be measured.
## Leerenschnitt and Mahlstrom: weak and small on a tap, stronger and bigger
## the longer they are held.
func _charged_shots() -> void:
	print("SMOKE charged shots")
	_max_out()
	_gs.prof.energy_mastery = _mastery_data.prof_xp_total(50)   # later skills are free now and then
	var main := await _load_stage(1)
	var p: Node = main.player
	var sk: Node = p.skills
	_alone(main)
	await _until(func() -> bool: return p.is_on_floor(), 200)
	for skill: Array in [["getsuga", "skill_1", "damage", "size_scale"], ["rasengan", "skill_3", "damage", "radius"]]:
		var shots := []
		for frames: int in [4, 60, 150]:
			await _until(func() -> bool: return float(sk.cooldowns.get(skill[0], 0.0)) <= 0.0, 200)
			for old in main.fx.get_children():
				old.queue_free()
			p.energy = p.stats.max_energy
			p.facing = 1.0
			await _frames(2)
			var xp: int = _gs.prof[skill[0]]
			Input.action_press(skill[1])
			await _frames(frames)
			check(sk.charge_t > 0.0 and p.charging == (frames > 10), "%s: held it charges, a tap doesn't stop the player" % skill[0])
			var energy: float = p.energy
			var size: float = sk.shot_preview()
			Input.action_release(skill[1])
			var found: Array = []
			for i in 6:   # (a strong one freezes the picture for a moment)
				await physics_frame
				found = main.fx.get_children().filter(func(n: Node) -> bool: return skill[3] in n and skill[2] in n)
				if not found.is_empty():
					break
			check(not found.is_empty() and not p.charging and sk.charge_t < 0.0, "%s flies off on release" % skill[0])
			if found.is_empty():
				continue
			shots.append([float(found[0].get(skill[2])), float(found[0].get(skill[3])), energy - p.energy, int(_gs.prof[skill[0]]) - xp, size])
			await _frames(20)
		check(shots.size() == 3 and shots[0][0] < shots[1][0] * 0.4 and shots[1][0] * 1.5 < shots[2][0], "%s: damage grows with the charge %s" % [skill[0], shots])
		check(shots[0][1] < shots[1][1] * 0.7 and shots[1][1] * 1.2 < shots[2][1], "%s: size too" % skill[0])
		# (all abilities learned: still no more than a light bolt, plus rounding)
		var bolt: float = _skill_data.tap_damage() * _gs.prof_mult(skill[0])
		check(shots[0][0] <= bolt * 1.01 and shots[0][1] < shots[1][1] * 0.6, "%s: a tap is as weak as a light bolt (%s) and small" % [skill[0], bolt])
		check(shots[0][2] < shots[1][2] and shots[0][3] < shots[1][3] and shots[1][3] <= shots[2][3], "%s: a tap costs less and trains less" % skill[0])
		# Evenly from the tap on: every quarter of a second adds the same.
		sk.charge_skill = skill[0]
		var steps := []
		for i in 9:
			sk.charge_amount = _skill_data.TAP_TIME + 0.25 * i
			steps.append([sk.shot_preview(), _skill_data.shot_power(sk.charge_amount)])
		var even := true
		for i in range(1, 9):
			for j in 2:
				even = even and is_equal_approx(steps[i][j] - steps[i - 1][j], steps[1][j] - steps[0][j]) and steps[1][j] > steps[0][j]
		sk.charge_amount = 0.0
		check(even and is_equal_approx(sk.shot_preview(), steps[0][0]), "%s: charging grows evenly from the tap on %s" % [skill[0], steps])
	# A hit breaks the charge, and the Richterhieb waits for it.
	await _frames(120)
	sk._judge_t = 1.0
	p.energy = p.stats.max_energy
	Input.action_press("skill_1")
	await _frames(100)
	check(sk._judge_t > 0.8, "Richterhieb waits while the cut is charged")
	p.charging = false   # what a hit does
	await _frames(2)
	check(sk.charge_t < 0.0 and float(sk.cooldowns.get("getsuga", 0.0)) <= 0.0, "a hit breaks the charge")
	Input.action_release("skill_1")
	await _frames(4)
	# Not enough for a charged one: the small one flies at once.
	p.energy = 12.0 * _gs.energy_cost_mult()
	Input.action_press("skill_1")
	await _frames(3)
	check(sk.charge_t < 0.0 and float(sk.cooldowns.get("getsuga", 0.0)) > 0.0, "with little energy the small cut flies at once")
	Input.action_release("skill_1")


func _links() -> void:
	print("SMOKE links")
	_max_out()
	var main := await _load_stage(3)
	var p: Node = main.player
	p.global_position.x = float(_stage_data.layout(3).waves[0].at) + 10.0
	await _frames(10)
	_alone(main)
	await _frames(20)
	# Nobody is hurt just by standing close.
	_gs.evolution = ""
	main.director.spawn_minion("brute", p.global_position.x + 300.0)
	await _frames(5)
	var near: Node = main.director._alive.back()
	near.global_position = p.global_position + Vector2(60, 0)
	near.set_physics_process(false)
	var life: float = near.hp
	for i in 100:
		p._iframes = 1.0
		near.global_position = p.global_position + Vector2(60, 0)
		await _frames(1)
	check(near.hp == life, "standing near the player does no damage")
	near.set_physics_process(true)
	# Whoever falls into a pit comes back, or nobody could beat it.
	near.global_position.y += 5000.0
	await _frames(5)
	check(absf(near.global_position.y - p.global_position.y) < 400.0 and near.hp > 0.0 and near.hp < life, "an enemy climbs out of a pit")
	_kill_all(main.director)
	await _frames(20)
	# Letzter Funke: one deadly hit doesn't kill.
	_gs.set_evolution("bankai")
	p.overdrive = 100.0
	await _tap("ultimate", 30)
	p.stats.dodge = 0.0
	p._iframes = 0.0
	p.hp = 20.0
	p.take_hit(99999, Vector2.ZERO)
	check(p.is_alive() and p.hp >= 1.0, "the last spark saves from a deadly hit")
	p.skills.power_down()
	p.hp = p.stats.max_hp
	await _frames(60)
	# Zwielicht: the clones go into the player and come back out.
	_gs.set_evolution("dusk")
	p.overdrive = 100.0
	await _tap("ultimate", 30)
	check(p.skills.has_mode("dusk"), "Zwielicht starts")
	await _tap("skill_4", 20)
	check(p.skills.squad().is_empty(), "no clones while they are part of the player")
	# Nachhall: the enemy next to the one that was hit gets half.
	var two := []
	for i in 2:
		two.append(main.director.spawn_minion("brute", p.global_position.x + 300.0))
	await _frames(5)
	for i in 2:
		two[i].set_physics_process(false)
		two[i].wards = []
		two[i].global_position = p.global_position + Vector2(300 + 90 * i, 0)
	var other: float = two[1].hp
	p.skills.on_damage(two[0], 100)
	p.skills._flush_echo()
	check(two[1].hp < other, "the echo carries to the next enemy")
	for e: Node in two:
		e.set_physics_process(true)
	_kill_all(main.director)
	# Flinke Klone: from mastery 80 on their skills are ready sooner.
	var waits := []
	for lvl: int in [79, 80]:
		_gs.prof.clones = _mastery_data.prof_xp_total(lvl)
		p.is_clone = true
		p.skills._set_cooldown("getsuga", 10.0)
		p.is_clone = false
		waits.append(p.skills.cooldowns.getsuga)
	check(is_equal_approx(waits[1], waits[0] * _mastery_data.CLONE_QUICK), "quick clones (%s)" % [waits])
	p.skills.power_down()
	await _frames(10)
	check(not p.skills.has_mode("dusk"), "Zwielicht ends")
	p.hp = p.stats.max_hp


## Skilltree with every symbol, pause, controls and co-op screen.
func _menus() -> void:
	print("SMOKE menus")
	_max_out()
	var main := await _load_stage(1)
	main._open_tree()
	check(main.tree.is_open, "Skilltree opens")
	for view: String in ["low", "high", "all", "all"]:
		main.tree._press("view_" + view)
		await _frames(8)
	for id: String in main.tree._nodes:
		main.tree._tap(id)
		check(main.tree.describe().title != "", "%s has a description" % id)
		await _frames(1)
	var seen: Array = main.tree.progress()
	check(seen[0] == seen[1], "with every mastery at 100 all symbols are unlocked (%d of %d)" % seen)
	main.tree.close()
	await _frames(5)
	check(not main.tree.is_open and not paused, "skill tree closes and the game goes on")
	main._set_paused(true)
	for screen: String in ["pause", "controls", "achievements", "coop", "title"]:
		main.menu.open(screen)
		await _frames(8)
	main.menu.open("pause")
	main._set_paused(false)
	await _frames(5)
	check(not paused, "pause ends")
	# A fresh save sees nothing of the skills and only the teasers of the rest.
	_gs.reset()
	main = await _load_stage(1)
	_gs.skills.clear()   # as in the prologue
	main._open_tree()
	for view: String in ["low", "high", "all"]:
		main.tree._press("view_" + view)
		await _frames(8)
	check(main.tree.progress()[0] == 0, "a new player has nothing unlocked")
	for id: String in main.tree._nodes:
		var strand: String = id.get_slice(":", 1)
		check(not _skill_data.SKILLS.has(strand) and not _skill_data.MODES.has(strand), "%s stays hidden before its skill is learned" % id)
	main.tree.close()
	await _frames(5)


## Erinnerungssplitter: story order, no repeats, nothing from later acts,
## kept in the save, shown in the Chronik.
func _memories() -> void:
	print("SMOKE memories")
	var story: GDScript = load("res://data/story_data.gd")
	_gs.reset()
	_gs.stage = 1
	var per_act: int = story.memory_list(1).size()
	for i in per_act:
		check(_gs.find_memory() == [1, i], "memory %d of act 1 comes in order" % (i + 1))
	check(_gs.find_memory().is_empty(), "act 1 gives nothing twice and nothing from act 2")
	_gs.stage = 60
	var n := 0
	while not _gs.find_memory().is_empty() and n < 200:
		n += 1
	check(n == story.memory_total() - per_act and _gs.memories.size() == story.memory_total(), "every memory can be found")
	_gs.memories = [100, 101, 102]
	_gs.stats.kills = 7
	_gs.stage = 6
	_gs.best_stage = 7
	_gs.save_progress()
	_gs.memories = []
	_gs.stats.kills = 0
	_gs.load_progress()
	check(_gs.memories == [100, 101, 102] and _gs.stats.kills == 7, "memories and statistics are saved")
	var main := await _load_stage(6)
	main.show_memory()
	check(_gs.memories.size() == 4, "a crystal gives the next memory")
	await _frames(5)
	main._set_paused(true)
	main.menu._press("chronicle")
	await _frames(5)
	check(main.menu._chronicle.act == 2 and main.menu._buttons.has("act_2") and not main.menu._buttons.has("act_3"), "the Chronik shows the acts reached")
	check(not main.menu._buttons.has("ending"), "the Chronik doesn't give the ending away")
	_check_reach(root.get_node("Gamepad"), main.menu._buttons, "chronicle")
	main.menu._press("act_1")
	await _frames(3)
	_gs.best_stage = 21
	await _frames(3)
	main.menu._press("ending")
	check(main.ending.is_open(), "the Chronik replays the ending")
	await _frames(20)
	main.ending.pad_command("back")
	await _frames(20)
	main.ending.pad_command("back")
	await _frames(3)
	check(not main.ending.is_open() and main.menu.screen == "chronicle", "the replay leads back to the Chronik")
	main.menu._press("chronicle_back")
	main._set_paused(false)
	await _frames(3)
	check(not paused, "the game goes on after the Chronik")


## Beating stage 20: scenes, credits, statistics, then stage 21. Only once.
func _ending() -> void:
	print("SMOKE ending")
	_max_out()
	var main := await _load_stage(20)
	main._on_boss_defeated()
	await _frames(150)
	main._end_choice("next")
	check(_gs.stage == 20, "nothing skips the ending by accident")
	if not await _until(func() -> bool: return main.ending.is_open(), 200):
		check(false, "stage 20 leads to the ending")
		return
	check(_gs.ending_seen and paused, "the ending is remembered and stops the game")
	# Watch all of it without touching anything.
	var seen := {}
	if not await _until(func() -> bool:
			seen[main.ending.page] = true
			return main.ending.page == "stats", 60 * 150):
		check(false, "the ending runs to the statistics by itself")
	check(seen.has("scenes") and seen.has("credits"), "scenes and credits are shown")
	await _frames(20)
	# Every line has to fit on the narrowest screen (nothing wraps).
	for scene: Dictionary in load("res://data/ending_data.gd").SCENES:
		for line: String in scene.lines:
			for locale: String in ["de", "en", "es", "pt_BR", "zh_CN"]:
				var text := String(TranslationServer.get_translation_object(locale).get_message(line)) if locale != "de" else line
				check(ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x < 1240.0, "fits: " + text)
	await _key_tap(KEY_J)
	await _frames(10)
	check(_gs.stage == 21 and not paused, "the ending leads to stage 21")


func _key_tap(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


## The free demo (scripts/core/demo.gd): limits, end screen, own save file,
## and the full version taking that save over.
func _demo() -> void:
	print("SMOKE demo")
	var demo: GDScript = load("res://scripts/core/demo.gd")
	check(not demo.on(), "the demo is off by default")
	_gs.reset()
	demo._on = true
	_gs.reset()
	_gs.show_title = true
	var main := await _load_stage(1, false)
	await _frames(20)
	for id: String in ["friends", "coop", "versus", "join"]:
		main.menu._press(id)
	check(main.menu.screen == "title", "demo: no co-op")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	check(main.menu._focus in ["challenges", "options"], "demo: challenges and options take the place of co-op")
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_A)
	await _frames(20)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_A)
	main = await _reloaded()
	check(main.prologue != null and _gs.difficulty == "hard", "demo: the controller picks a difficulty and starts the prologue")
	main.menu.restart_pressed.emit()
	main = await _reloaded()
	check(main.prologue == null and _gs.stage == 1, "demo: stage 1 follows the prologue")
	main._set_paused(true)
	await _frames(5)
	main._set_paused(false)
	_gs.add_xp(1000000)
	check(_gs.level == demo.MAX_LEVEL and _gs.add_xp(100) == 0, "demo: level limit")
	for id: String in _gs.disciplines() + ["kamehameha"]:
		_gs.add_prof(id, 1000000)
		check(_gs.prof_level(id) == demo.MAX_MASTERY, "demo: mastery limit of %s" % id)
	check(_gs.has_skill("kamehameha"), "demo: skills are learned")
	main._open_tree()
	await _frames(5)
	main.tree.close()
	await _frames(5)
	main = await _load_stage(demo.STAGES)
	await main._on_boss_defeated()
	check(_gs.demo_done and main.hud.button_at(Vector2.ZERO) == "", "demo: the last boss ends it")
	main._mode_time = 2.0
	await _frames(3)
	var key := InputEventAction.new()
	key.action = "attack"
	key.pressed = true
	main._end_screen_input(key)
	check(main.mode == main.GameMode.GAME_OVER and _gs.stage == demo.STAGES, "demo: back to the stage picker")
	_gs.next_stage()
	check(_gs.stage == demo.STAGES, "demo: no stage after the last one")
	# Full version: an existing save wins, without one the demo's is taken over.
	demo._on = false
	_gs.load_progress()
	check(_gs.level == 1, "the demo never touches the full save")
	for end: String in ["", ".bak"]:
		DirAccess.remove_absolute(_gs.SAVE_PATH + end)
	_gs.load_progress()
	check(_gs.level == demo.MAX_LEVEL and _gs.has_skill("kamehameha"), "the full version takes over the demo save")
	check(_gs.stage == demo.STAGES + 1, "the full version goes on after the demo")
	check(FileAccess.file_exists(_gs.SAVE_PATH), "the taken over save is stored")
	_gs.reset()


## Controller: plays with stick, buttons and triggers, then walks through every
## menu without touching a key.
func _controller() -> void:
	print("SMOKE controller")
	var pad: Node = root.get_node("Gamepad")
	_max_out()
	_gs.finish_prologue(false)
	_gs.show_title = true
	_gs.best_stage = 4
	var main := await _load_stage(1, false)
	await _frames(20)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	check(main.menu._focus in ["challenges", "friends"], "D-pad selects a button in the row on the title")
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_A)
	check(main.menu.screen == "" and pad.active, "A starts the game")
	check(not Input.is_action_pressed("jump"), "confirming a menu doesn't jump")
	# Playing.
	_godmode = true
	await _frames(30)
	var x: float = main.player.global_position.x
	await _stick(Vector2(0.9, 0.3))
	await _frames(30)
	check(main.player.global_position.x > x + 50.0, "stick runs")
	check(not Input.is_action_pressed("fly_down"), "a sloppy stick doesn't press down")
	await _stick(Vector2(0.7, -0.7))
	check(Input.is_action_pressed("move_right") and Input.is_action_pressed("fly_up"), "stick aims diagonally")
	await _stick(Vector2.ZERO)
	check(not Input.is_action_pressed("move_right"), "stick lets go")
	_pad_event(JOY_BUTTON_A, true)
	await _frames(4)
	check(main.player.velocity.y < 0.0, "A jumps")
	_pad_event(JOY_BUTTON_A, false)
	await _frames(60)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(20)
	check(main.player.skills.charge_t > 0.0, "right trigger charges")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(60)
	for b: int in [JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER,
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN,
			JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_Y]:
		await _pad(b, 30)
	# Pause menu -> controls -> back -> resume, with the stick held.
	await _pad(JOY_BUTTON_START, 20)
	check(main.menu.screen == "pause" and paused, "Start pauses")
	await _check_pause_list(main.menu)
	main.menu._focus = "options"
	await _pad(JOY_BUTTON_A, 20)
	main.menu.options.focus = "controls"
	await _pad(JOY_BUTTON_A, 20)
	check(main.menu.screen == "controls", "A opens the controls screen")
	check(main.menu._controls_tab == "pad" and main.menu._control_rows("pad")[1][0] == ["A"], "with a controller its tab is open")
	_check_reach(pad, main.menu._buttons, "controls")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	check(main.menu._controls_tab == "keys" and "A" in main.menu._control_rows("keys")[0][0], "LB shows the keyboard, with its keys")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _pad(JOY_BUTTON_B, 20)
	check(main.menu.screen == "options", "B goes back to the options")
	await _pad(JOY_BUTTON_B, 20)
	check(main.menu.screen == "pause", "B goes back")
	await _stick(Vector2(1, 0))
	check(not Input.is_action_pressed("move_right"), "the stick doesn't run in a menu")
	await _pad(JOY_BUTTON_B, 10)
	check(not paused and Input.is_action_pressed("move_right"), "B resumes, the held stick runs on")
	await _stick(Vector2.ZERO)
	# Skilltree: every view, every direction.
	await _pad(JOY_BUTTON_BACK, 20)
	check(main.tree.is_open, "View opens the skill tree")
	main.tree._selected = "cross:%d" % _weave_data.between("bankai", "gear")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	check(_skill_data.SKILLS.has(main.tree._selected.get_slice(":", 1)), "LB jumps to the skills")
	main.tree._selected = "cross:%d" % _weave_data.between("bankai", "gear")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(_skill_data.MODES.has(main.tree._selected.get_slice(":", 1)), "RB jumps to the evolutions")
	for b: int in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT]:
		await _pad(b)
	await _pad(JOY_BUTTON_A)
	main.tree._pick.clear()
	main.tree._selected = "cross:%d" % _weave_data.between("bankai", "gear")
	await _pad(JOY_BUTTON_Y)
	check(_gs.evolution == "bankai+gear", "Y puts a fusion on its button")
	await _pad(JOY_BUTTON_B, 20)
	check(not main.tree.is_open and not paused, "B closes the skill tree")
	# Everything the controller can select is reachable.
	main._open_tree()
	await _frames(3)
	_check_reach(pad, main.tree._nodes, "the Skilltree", main.tree.SLOPE)
	main.tree.close()
	await _frames(3)
	main._set_paused(true)
	await _frames(3)
	await _check_pause_list(main.menu)
	# Unplugged while playing: the game pauses.
	main._set_paused(false)
	await _frames(3)
	await _stick(Vector2.ZERO)
	await _pad(JOY_BUTTON_X, 20)
	pad._on_connection_changed(0, false)
	await _frames(3)
	check(main.menu.screen == "pause" and not pad.active, "losing the controller pauses")
	main._set_paused(false)
	_godmode = false
	# Game over: pick a stage and go.
	# (Hit until it lands: with everything learned a hit can be dodged.)
	if not await _until(func() -> bool:
			if main.player.is_alive():
				main.player.take_hit(999999, Vector2.ZERO)
			return main.mode == main.GameMode.GAME_OVER, 400):
		check(false, "the player dies")
	await _frames(240)   # Mira comes first
	await _pad(JOY_BUTTON_DPAD_RIGHT, 20)
	check(main.menu.screen == "map", "D-pad opens the world map")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	check(main.menu._map.stage == 2, "D-pad picks the stage")
	await _pad(JOY_BUTTON_A, 20)
	check(_gs.stage == 2 and current_scene.mode == current_scene.GameMode.PLAYING, "A starts the new run")
	# Names of the buttons.
	check(pad.family_of("Sony DualSense") == "playstation" and pad.family_of("Xbox Series Controller") == "xbox", "controller names are recognized")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F12
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(2)
	check(not pad.active, "a key switches back to the keyboard")
	# Steam Deck: its trackpads click, and Steam may send keys only.
	pad.on_deck = true
	check(pad.family_of("Microsoft X-Box 360 pad 0") == "deck" and pad.family_of("Sony DualSense") == "playstation", "Deck controls behind Steam's virtual controller")
	pad._button_seen = false
	check(pad.steam_sends_keys(), "keys without any button: Steam sends keys")
	current_scene._set_paused(true)
	current_scene.menu.open("controls")
	await _frames(5)
	current_scene.menu.open("title")
	await _frames(5)
	current_scene.menu.open("pause")
	current_scene._set_paused(false)
	await _pad(JOY_BUTTON_X)
	check(pad.active and not pad.steam_sends_keys(), "a button proves it wrong")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await _frames(2)
	check(pad.active, "a trackpad click keeps the controller names on the Deck")
	pad.on_deck = false
	pad._set_active(false)


## Challenges of a stage: done once, kept in the save, lost by a hit or a skill.
func _challenges() -> void:
	print("SMOKE challenges")
	var ch: Node = root.get_node("Challenges")
	_max_out()
	var main := await _load_stage(2)
	for c: Dictionary in _challenge_data.CHALLENGES:
		check(not ch.is_done(2, c.id), "%s starts open" % c.id)
	await _boss_fight_start(main, 2)
	check(ch.live_rows().size() == 2, "the boss fight shows its two challenges")
	main.player._iframes = 0.0
	_gs.prof.clear()   # nothing dodges or blocks this hit
	main.player.refresh_stats()
	main.player.take_hit(1, Vector2.ZERO)
	check(not ch.open_now("flawless") and ch.open_now("pure"), "a hit loses only the no-damage challenge")
	await _win_boss(main)
	check(not ch.is_done(2, "flawless"), "no-damage challenge is not given after a hit")
	check(ch.is_done(2, "pure") and ch.is_done(2, "swift"), "combo and time challenges are done")
	check(not ch.is_done(2, "crystals"), "crystals were not collected")
	check(main.hud.overlay_rows.size() == 4, "the victory screen lists the challenges")
	check(ch.best_time(2) > 0.0, "best time is kept")
	_gs.challenges = {}
	_gs.load_progress()
	check(ch.is_done(2, "pure") and ch.count() == 2, "challenges survive saving and loading")
	check(int(root.get_node("Achievements").stats.get("challenges", 0)) >= 2, "challenges count for the achievements")
	# The other way round, with a skill.
	_max_out()
	main = await _load_stage(2)
	for i in (_stage_data.layout(2).shards as Array).size():
		ch.crystal_taken()
	await _boss_fight_start(main, 2)
	main.player._iframes = 999.0
	main.player.state = main.player.State.NORMAL
	main.player.energy = main.player.stats.max_energy
	await _tap("skill_1", 10)
	check(not ch.open_now("pure") and ch.open_now("flawless"), "a skill loses only the combo challenge")
	await _win_boss(main)
	check(ch.is_done(2, "flawless") and ch.is_done(2, "crystals") and not ch.is_done(2, "pure"), "no damage and all crystals count")
	# Screen, from the pause menu and back.
	main = await _load_stage(2)
	main._set_paused(true)
	main.menu._press("progress")
	main.menu._press("challenges")
	await _frames(5)
	check(main.menu.screen == "challenges", "challenge screen opens")
	_check_reach(root.get_node("Gamepad"), main.menu._buttons, "challenges")
	for id: String in ["ch_next", "ch_prev", "ch_back"]:
		main.menu._press(id)
		await _frames(3)
	check(main.menu.screen == "progress", "challenge screen goes back to where it was opened")
	main.menu._press("progress_back")
	check(main.menu.screen == "pause", "and from there to the pause menu")
	main._set_paused(false)


## The daily stage: every rule once, won and lost, and the story untouched.
func _daily_stage() -> void:
	print("SMOKE daily stage")
	var ch: Node = root.get_node("Challenges")
	_max_out()
	_gs.best_stage = 1
	check(not ch.start_daily(), "no daily stage before the first boss")
	var main := await _load_stage(12)
	var first: Dictionary = ch.today()
	_gs.best_stage = 30
	check(ch.today() == first, "today's stage stays the same all day")
	# A save code taken in during the daily stage: the code's story stage counts.
	_gs.challenges = {"done": {"3": ["pure"]}, "times": {"3": 200.5}, "streak": 2}
	var kept: Dictionary = _gs.challenges.duplicate(true)
	var code: String = _gs.save_code()
	_gs.challenges = {}
	_gs.stage = 5
	check(ch.start_daily(), "daily stage starts from stage 5")
	check(_gs.import_save(_gs.check_code(code).cfg), "a code is taken in during the daily stage")
	check(not ch.daily_running() and _gs.stage == 12 and _gs.challenges == kept, "the code brings its stage and its challenges")
	# Every rule, a different day each.
	var seen := {}
	var day: int = _challenge_data.today() - 400
	while seen.size() < _challenge_data.HARD.size() + _challenge_data.TWIST.size() and day < _challenge_data.today():
		day += 1
		var d: Dictionary = _challenge_data.daily(day, 25)
		check(d.look <= 25 and d.boss <= 25 and d.look != d.boss, "daily stage uses known stages")
		if seen.has(d.hard) and seen.has(d.twist):
			continue
		seen[d.hard] = true
		seen[d.twist] = true
		print("SMOKE   rules %s + %s, look %d, boss %d" % [d.hard, d.twist, d.look, d.boss])
		ch.stop_daily()
		check(ch.start_daily(), "daily stage starts")
		_stage_data.daily = d
		main = await _load_stage(d.look)
		_godmode = true
		await _to_wave(main, 1)
		await _mash(main, 160)
		await _boss_fight_start(main, d.look)
		await _mash(main, 100)
		await _win_boss(main)
		check(main._daily_end == ["daily_back", "daily_again"], "winning ends the daily stage")
		_godmode = false
	ch.stop_daily()
	# Today's: lose, again, win, back to the story.
	_max_out()
	main = await _load_stage(12)
	_gs.kills = 7
	main._set_paused(true)
	main.menu._press("challenges")
	main.menu._press("ch_daily")
	await _frames(8)
	main = current_scene
	check(ch.daily_running() and not paused, "the button starts today's stage")
	_gs.save_progress()
	var cfg := ConfigFile.new()
	cfg.load(_gs.save_path())
	check(cfg.get_value("progress", "stage") == 12, "the save keeps the story stage")
	await _until(func() -> bool:
			if main.player.is_alive():
				main.player.take_hit(999999, Vector2.ZERO)
			return main.mode == main.GameMode.GAME_OVER, 400)
	await _frames(150)
	var runs: int = _gs.runs
	await _tap("attack", 10)   # J: polled actions don't reach menus, so press the choice
	main._end_choice(main._daily_end[0])
	await _frames(8)
	main = current_scene
	check(ch.daily_running() and _gs.runs == runs, "once more, and no story run is counted")
	_godmode = true
	await _boss_fight_start(main, _gs.stage)
	var level_xp: float = _gs.level + float(_gs.xp) / _gs.xp_needed()
	await _win_boss(main)
	_godmode = false
	check(int(root.get_node("Achievements").stats.get("dailies", 0)) >= 1, "the daily stage counts for the achievements")
	check(ch.dailies() == 1 and ch.streak() == 1 and ch.today_best() > 0.0, "the win is counted")
	check(_gs.level + float(_gs.xp) / _gs.xp_needed() > level_xp + 0.4, "the first win gives XP")
	main._end_choice("daily_back")
	await _frames(8)
	check(not ch.daily_running() and _gs.stage == 12 and _gs.kills == 7 and _gs.best_stage == 12, "the story goes on where it was")


func _boss_fight_start(main: Node, stage: int) -> void:
	var director: Node = main.director
	var lay: Dictionary = _stage_data.layout(stage)
	_alone(main)
	for i in lay.waves.size():
		director.net_beaten(i)
	main.player.global_position = Vector2(float(lay.boss_at) + 10.0, -4.0)
	main.player._iframes = 999.0
	if not await _until(func() -> bool: return is_instance_valid(main.hud.boss), 600):
		check(false, "boss appears")


func _win_boss(main: Node) -> void:
	var boss: Node = main.hud.boss
	main.player._iframes = 999.0
	for step in 900:
		if not is_instance_valid(boss) or boss.ai == boss.AI.DEAD:
			break
		boss.take_hit(int(boss.max_hp) + 1, Vector2.ZERO, false)
		await _frames(4)
	if not await _until(func() -> bool: return main.hud._overlay_title != "", 900):
		check(false, "beating the boss wins")
	await _frames(100)


## Options screen: every setting stepped through, keys and buttons rebound,
## everything saved and loaded again.
func _options() -> void:
	print("SMOKE options")
	var st: Node = root.get_node("Settings")
	var inp: Node = root.get_node("GameInput")
	var pad: Node = root.get_node("Gamepad")
	_gs.show_title = true
	var main := await _load_stage(1, false)
	await _frames(20)
	await _key(KEY_O)
	var opt: RefCounted = main.menu.options
	check(main.menu.screen == "options", "O opens the options from the title")
	await _frames(20)
	for tab: Array in opt._tabs():
		opt._open_tab(tab[0])
		await _frames(3)
		_check_reach(pad, opt.selectable(), "options " + tab[0])
		for row: Array in opt._rows():
			var before: int = opt._index(row)
			opt._press("row:" + row[0])
			await _frames(2)
			check(opt._index(row) != before, "%s changes" % row[0])
			for i in row[3].size() - 1:
				opt._press("row:" + row[0])
				await _frames(2)
			check(opt._index(row) == before, "%s comes around again" % row[0])
	# Volume by keyboard.
	opt._open_tab("sound")
	await _frames(3)
	await _key(KEY_LEFT)
	check(is_equal_approx(st.volume_master, 0.9), "left turns the volume down")
	check(AudioServer.get_bus_volume_db(0) < -1.0, "the volume reaches the audio bus")
	# A key: Y on the attack, then K, which belongs to a skill.
	opt._open_tab("keys")
	await _frames(3)
	opt._press("key:attack:0")
	await _key(KEY_Y)
	check(inp.keys.attack == [KEY_Y] and opt.capturing.is_empty(), "attack is on Y")
	opt._press("key:attack:0")
	await _key(KEY_K)
	check(inp.keys.attack == [KEY_K] and inp.keys.skill_1 == [KEY_Y], "a used key is swapped")
	opt._press("key:attack:0")
	await _key(KEY_ESCAPE)
	check(main.menu.screen == "options" and inp.keys.attack == [KEY_K], "Esc cancels")
	# A controller button.
	opt._press("key:jump:0")
	await _pad(JOY_BUTTON_X)
	check(opt.capturing.is_empty() and pad.label("jump") == "A", "a button cancels waiting for a key")
	opt._open_tab("pad")
	await _frames(3)
	opt._press("key:jump:0")
	await _key(KEY_Z)
	check(not opt.capturing.is_empty(), "a key is no controller button")
	await _pad(JOY_BUTTON_X)
	check(pad.label("jump") == "X" and pad.label("attack") == "A", "controller buttons swap")
	opt._press("key:jump:0")
	await _pad(JOY_BUTTON_START)
	check(opt.capturing.is_empty() and main.menu.screen == "options", "Start cancels")
	# Saved and loaded; other sections of the file survive.
	var cf := ConfigFile.new()
	cf.load(st.SAVE_PATH)
	cf.set_value("general", "language", "de")
	cf.save(st.SAVE_PATH)
	st.change("shake", 1.0)
	inp.reset_keys()
	pad.actions = pad.default_actions()
	st.shake = 0.0
	st._load()
	inp._register()
	check(is_equal_approx(st.shake, 1.0) and inp.keys.attack == [KEY_K] and pad.label("jump") == "X", "settings are loaded again")
	cf.load(st.SAVE_PATH)
	check(cf.get_value("general", "language", "") == "de", "saving keeps other sections")
	# Holding the attack does the whole combo.
	await _pad(JOY_BUTTON_B, 20)
	check(main.menu.screen == "title", "B leads back to the title")
	st.change("hold_combo", true)
	_gs.finish_prologue(false)
	main._on_start_pressed()
	await _frames(20)
	var reached := 0
	_key_event(KEY_K, true)
	for i in 90:
		await _frames(1)
		reached = maxi(reached, main.player._combo_index)
	_key_event(KEY_K, false)
	check(reached >= 2, "holding the attack plays the whole combo")
	# Back to standard.
	inp.reset_keys()
	pad.actions = pad.default_actions()
	for section: String in st.SAVED:
		st.reset(st.SAVED[section])
	check(st.shake == 0.5 and not st.hold_combo and inp.keys == inp.BINDINGS, "everything back to standard")


func _key(code: int) -> void:
	_key_event(code, true)
	await _frames(3)
	_key_event(code, false)
	await _frames(3)


func _key_event(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.keycode = code as Key
	e.pressed = down
	Input.parse_input_event(e)


## Error reports: written once per error, shown in the menus, copied, deleted.
## (Fed by hand: a real error would fail the test run.)
func _error_reports() -> void:
	print("SMOKE error reports")
	var crash_log: Node = root.get_node("CrashLog")
	var pad: Node = root.get_node("Gamepad")
	_max_out()
	var main := await _load_stage(3)
	while not crash_log.reports.is_empty():
		crash_log.remove(0)
	for i in 5:
		crash_log._listener._log_error("_draw", "res://scripts/x.gd", 7, "Broken at C:\\Users\\Someone\\x?raum=ABCD", "", false, 2, [] as Array[ScriptBacktrace])
	crash_log._listener._log_error("connect", "net.cpp", 1, "No network", "", false, 0, [] as Array[ScriptBacktrace])
	await _frames(5)
	check(crash_log.reports.size() == 1 and int(crash_log.reports[0].count) == 5, "the same error makes one report that counts")
	var text: String = crash_log.as_text(crash_log.reports[0])
	check("Stage 3" in text and "x.gd:7" in text, "a report says where it happened")
	check(not "Someone" in text and not "ABCD" in text, "a report holds no user name and no room code")
	crash_log.on_crash_found(JSON.stringify({"state": "Stage 9", "version": "1.0", "trail": ["00:01 Stage 9"]}))
	crash_log.on_crash_found("{broken")
	check(crash_log.reports.size() == 3 and crash_log.has_unread(), "a crash of the last run makes a report")
	crash_log.reports.clear()
	crash_log._load()
	check(crash_log.reports.size() == 3 and crash_log.reports[1].state == "Stage 9", "reports survive a restart")
	main._set_paused(true)
	await _frames(20)
	await _check_pause_list(main.menu)
	main.menu._press("options")
	await _frames(3)
	check(main.menu.options.selectable().has("reports"), "the options offer the reports")
	_check_reach(pad, main.menu.options.selectable(), "options with reports")
	main.menu.options._press("reports")
	await _frames(5)
	check(main.menu.screen == "reports" and not crash_log.has_unread(), "looking at the reports marks them as read")
	main.menu._press("report_next")
	await _frames(3)
	_check_reach(pad, main.menu._buttons, "reports")
	main.menu._press("report_copy")
	for i in 3:
		main.menu._press("report_delete")
		await _frames(3)
	check(crash_log.reports.is_empty() and main.menu._buttons.keys() == ["reports_back"], "reports can be deleted")
	main.menu._press("reports_back")
	check(main.menu.screen == "options", "back leads to the options")
	main.menu.options._press("back")
	check(main.menu.screen == "pause", "and then to the pause menu")
	main._set_paused(false)
	await _frames(3)


## The controller's way through every menu, on a wide screen and on a small one.
func _menu_ways() -> void:
	print("SMOKE menu ways")
	_max_out()
	_gs.show_title = true
	_gs.best_stage = 12
	var pad := root.get_node("Gamepad")
	var before := root.content_scale_size
	for size: Vector2i in [Vector2i(1280, 800), Vector2i(853, 480)]:
		root.content_scale_size = size
		var main := await _load_stage(1, false)
		var menu: Node = main.menu
		for screen: String in ["title", "controls", "achievements", "challenges", "coop", "chronicle", "save", "confirm_run", "confirm_title", "slots", "difficulty", "reports", "friends", "join"]:
			menu.open(screen)
			await _frames(3)
			_check_reach(pad, menu._buttons, "%s %s" % [screen, size])
		menu.open("versus")
		for page: String in ["room", "powers", "me"]:
			menu._versus._page = page
			await _frames(3)
			_check_reach(pad, menu._buttons, "versus %s %s" % [page, size])
		menu._versus._page = "room"
		await _frames(20)
		menu._focus = "vs_mode_duel"
		menu.pad_command("right")
		check(menu._focus == "vs_mode_all", "right of the duel is the free for all")
		# "−" is gone at 0 %.
		menu._versus._page = "powers"
		var vs := root.get_node("Versus")
		var power: int = vs.room.powers.rasengan
		vs.set_power("rasengan", 50)
		await _frames(3)
		menu._focus = "vs_less_rasengan"
		check(menu._pad_focus() == "vs_less_rasengan", "a power can be lowered")
		vs.set_power("rasengan", 0)
		await _frames(3)
		check(menu._pad_focus() == "vs_more_rasengan", "the selection stays at its power, not %s" % menu._pad_focus())
		vs.set_power("rasengan", power)
		vs.leave()
		_gs.village = load("res://scripts/core/economy.gd").load_state({"embers": 90000, "mats": [99, 99, 99, 99, 99], "forge": 3, "mill": 2, "echo": 2,
			"echo_store": 500, "mill_store": 50, "weapons": {"iron_sword": 1, "steel_fists": 0, "sun_fists": 2}, "sword": "iron_sword", "fist": "steel_fists"})
		for who: Dictionary in load("res://data/village_data.gd").PEOPLE:
			menu.open_village(who)
			await _frames(3)
			_check_reach(pad, menu._buttons, "village %s %s" % [who.id, size])
			for id: String in menu._buttons:
				check(Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size)).encloses(menu._buttons[id]), "%s of %s is on the screen %s" % [id, who.id, size])
		menu.open_options()
		for tab: Array in menu.options._tabs():
			menu.options._open_tab(tab[0])
			await _frames(3)
			_check_reach(pad, menu.options.selectable(), "options %s %s" % [tab[0], size])
		menu.close()
	root.content_scale_size = before


## "Hauptmenü" in the pause menu, from everywhere it can be pressed, and the
## ways between options, controls and pause menu.
func _to_main_menu() -> void:
	print("SMOKE to the main menu")
	_max_out()
	_gs.prologue = 99
	var main := await _load_stage(8)
	main._set_paused(true)
	await _check_pause_list(main.menu)
	check(not main.menu._buttons.has("quit") and main.menu._buttons.has("to_title"), "the pause menu leads to the main menu")
	main.menu._press("progress")
	await _check_pause_list(main.menu)
	for id: String in ["achievements", "chronicle"]:
		main.menu._press(id)
		await _frames(20)
		main.menu.pad_command("back")
		check(main.menu.screen == "progress", "%s goes back to Fortschritt" % id)
		await _frames(3)
	main.menu._press("progress_back")
	# Options -> controls -> change keys -> options, and out again.
	main.menu._press("options")
	main.menu.options._press("controls")
	main.menu._press("rebind")
	check(main.menu.screen == "options" and main.menu.options.tab in ["keys", "pad"], "the keys are changed in the options")
	main.menu.options._press("back")
	check(main.menu.screen == "pause", "the options still lead to the pause menu")
	# As in versus: controls opened from the pause menu.
	main.menu._press("controls")
	main.menu._press("rebind")
	main.menu.options._press("controls")
	main.menu._press("controls_back")
	check(main.menu.screen == "pause", "controls and options don't go round in circles")
	main.menu._press("to_title")
	await _frames(20)
	main.menu.pad_command("back")
	check(main.menu.screen == "" and not paused, "the question can be left")
	main._set_paused(true)
	var level: int = _gs.level
	var runs: int = _gs.runs
	main.menu._press("to_title")
	await _frames(20)
	await _key(KEY_ENTER)
	main = await _reloaded()
	check(main.menu.screen == "title" and _gs.stage == 8 and _gs.level == level and _gs.runs == runs, "main menu, with stage and level kept")
	await _frames(20)
	main._on_start_pressed()
	check(main.menu.screen == "" and not paused and _gs.stage == 8, "and on with the same stage")
	# Out of the daily stage: the story goes on where it was.
	main._start_daily()
	main = await _reloaded()
	main._set_paused(true)
	await _frames(3)
	main.menu._press("to_title")
	await _frames(3)
	main.menu._press("title_yes")
	main = await _reloaded()
	check(main.menu.screen == "title" and _stage_data.daily.is_empty() and _gs.stage == 8, "main menu from the daily stage")
	# Out of the village.
	_gs.show_title = false
	main = await _load_stage(8)
	main._enter_village()
	main = await _reloaded()
	main._set_paused(true)
	await _frames(3)
	await _check_pause_list(main.menu)
	main.menu._press("to_title")
	await _frames(3)
	main.menu._press("title_yes")
	main = await _reloaded()
	check(main.menu.screen == "title" and not _stage_data.village and _gs.stage == 8, "main menu from the village")
	# Out of the prologue: it goes on with the scene that was reached.
	_gs.reset()
	_gs.difficulty = "normal"
	main = await _load_stage(1, false)
	main._on_start_pressed()
	main = await _reloaded()
	_gs.prologue_scene_done(2)
	main._set_paused(true)
	await _frames(3)
	await _check_pause_list(main.menu)
	main.menu._press("to_title")
	await _frames(3)
	main.menu._press("title_yes")
	main = await _reloaded()
	check(main.menu.screen == "title" and not _stage_data.prologue and _gs.prologue_from() == 2, "main menu from the prologue, which goes on later")


## Pause menu: down goes through the list in the order one sees, left and right
## never move inside it.
func _check_pause_list(menu: Node) -> void:
	await _frames(20)
	var pad := root.get_node("Gamepad")
	var list: Array = menu._pause_list.duplicate()
	menu._focus = list[0]
	var y := -INF
	for id: String in list:
		check(menu._focus == id and menu._buttons[id].position.y > y, "down reaches %s next" % id)
		y = menu._buttons[id].end.y - 0.1
		menu.pad_command("left")
		check(menu._focus == id, "left stays on %s" % id)
		menu.pad_command("right")
		check(menu._focus == id or pad.same_row(menu._buttons[id], menu._buttons[menu._focus]), "right from %s doesn't leave its row" % id)
		menu._focus = id
		menu.pad_command("down")
	check(menu._focus == list[0], "the list starts over at its end")
	menu.pad_command("up")
	check(menu._focus == list.back(), "up leads back to the end of the list")
	check(list.size() == menu._buttons.size(), "nothing in the pause menu is out of reach")


## Can the controller get from the first rectangle to every other one?
## Left and right must stay in the row (`slope` as in Gamepad.neighbor).
func _check_reach(pad: Node, rects: Dictionary, what: String, slope := 0.0) -> void:
	if rects.is_empty():
		check(false, "%s has something to select" % what)
		return
	var seen := [rects.keys()[0]]
	var i := 0
	var askew := []
	while i < seen.size():
		for dir: String in ["up", "down", "left", "right"]:
			var to: String = pad.neighbor(rects, seen[i], dir, slope)
			var way: Vector2 = (rects[to].get_center() - rects[seen[i]].get_center()).abs()
			if to != seen[i] and pad.same_row(rects[seen[i]], rects[to]) != (dir in ["left", "right"]) and way.y > way.x * slope:
				askew.append("%s %s %s" % [seen[i], dir, to])
			if to not in seen:
				seen.append(to)
		i += 1
	var missing := rects.keys().filter(func(id: String) -> bool: return id not in seen)
	check(askew.is_empty(), "left and right stay in the row in %s, wrong: %s" % [what, askew])
	check(missing.is_empty(), "controller reaches everything in %s, missing: %s" % [what, missing])


func _pad(button: int, wait := 6) -> void:
	_pad_event(button, true)
	await _frames(3)
	_pad_event(button, false)
	await _frames(wait)


func _pad_event(button: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button as JoyButton
	e.pressed = down
	e.pressure = 1.0 if down else 0.0
	Input.parse_input_event(e)


func _axis(axis: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis as JoyAxis
	e.axis_value = value
	Input.parse_input_event(e)


func _stick(v: Vector2) -> void:
	_axis(JOY_AXIS_LEFT_X, v.x)
	_axis(JOY_AXIS_LEFT_Y, v.y)
	await _frames(3)


## Save file: damaged files, the code for another device, and the restart key
## that has to ask first.
func _saves() -> void:
	print("SMOKE saves")
	var path: String = _gs.SAVE_PATH
	var read := func() -> String: return FileAccess.get_file_as_string(path)
	var put := func(file: String, text: String) -> void:
		var f := FileAccess.open(file, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	_gs.reset()
	_gs.level = 29
	_gs.prof = {"sword": 9000, "fist": 500}
	_gs.skills = ["getsuga"]
	_gs.save_progress()
	_gs.level = 30
	_gs.save_progress()
	var whole: String = read.call()
	# Cut off anywhere, or one digit changed: the backup steps in and the
	# next save doesn't lose it.
	var broken: Array[String] = [whole.replace("level=30", "level=31")]
	for i in 20:
		broken.append(whole.left(whole.length() * i / 20))
	var bak: String = FileAccess.get_file_as_string(path + ".bak")
	for text in broken:
		put.call(path, text)
		put.call(path + ".bak", bak)
		_gs.level = 1
		_gs.prof = {}
		_gs.load_progress()
		_gs.save_progress()
		_gs.level = 1
		_gs.load_progress()
		check(_gs.level == 29 and int(_gs.prof.get("sword", 0)) == 9000, "damaged save (%d characters): backup is loaded" % text.length())
	# Crash between the two renames: only .tmp and .bak are there.
	put.call(path + ".tmp", whole)
	put.call(path + ".bak", bak)
	DirAccess.remove_absolute(path)
	_gs.load_progress()
	check(_gs.level == 30, "interrupted save: the new file counts")
	# A save from before the checksum.
	DirAccess.remove_absolute(path + ".tmp")
	put.call(path, whole.substr(whole.find("[meta]")))
	_gs.level = 1
	_gs.load_progress()
	check(_gs.level == 30, "saves without a checksum are still read")

	# Code for another device.
	_max_out()
	_gs.save_progress()
	var before: String = _gs.to_config().encode_to_text()
	var code: String = _gs.save_code()
	_gs.reset()
	_gs.level = 3
	var res: Dictionary = _gs.check_code("Mein Stand:\n" + code.insert(40, "\n ") + "\nbis gleich")
	check(res.has("cfg"), "the code is found in a message")
	check(_gs.level == 3, "checking a code changes nothing")
	check(_gs.import_save(res.cfg) and _gs.to_config().encode_to_text() == before, "the code brings back the whole save")
	_gs.undo_import()
	check(_gs.level == 3 and not _gs.can_undo_import(), "an import can be undone")
	for bad: String in ["", "hallo", code.left(-3), code.replace(code[60], "A" if code[60] != "A" else "B")]:
		check(_gs.check_code(bad).has("error"), "a broken code is refused")
	var cfg: ConfigFile = _gs.to_config()
	cfg.set_value("meta", "version", 999)
	check(_gs.check_code(load("res://scripts/core/save_file.gd").to_code(cfg)).has("error"), "a code from a newer version is refused")
	cfg = _gs.to_config()
	cfg.set_value("progress", "prof", {"sword": "viel"})
	check(_gs.check_code(load("res://scripts/core/save_file.gd").to_code(cfg)).has("error"), "a code with wrong values is refused")

	# Achievements travel along and are merged, not replaced.
	var ach: Node = root.get_node("Achievements")
	var old_ach := [ach.done, ach.stats]
	_gs.reset()
	ach.done = {"KILLS_100": 1000, "FIRST_WAVE": 5000}
	ach.stats = {"kills": 150, "waves": 7}
	var with_ach: String = _gs.save_code()
	ach.done = {"KILLS_100": 2000, "KILLS_1000": 3000}
	ach.stats = {"kills": 1200, "waves": 2}
	for i in 2:
		check(_gs.import_save(_gs.check_code(with_ach).cfg), "a code with achievements is taken over")
	check(ach.done == {"KILLS_100": 1000, "KILLS_1000": 3000, "FIRST_WAVE": 5000}, "achievements of both devices count, the earlier unlock wins")
	check(ach.stats == {"kills": 1200, "waves": 7}, "the higher counter wins")
	ach.done = {}
	ach._load()
	check(ach.done.size() == 3, "merged achievements are saved")
	_gs.undo_import()
	check(ach.done.size() == 3, "undoing an import keeps the achievements")
	check(not _gs.to_config().has_section("achievements"), "the save itself holds no achievements")
	cfg = _gs.to_config()   # a code from before the achievements
	check(_gs.import_save(_gs.check_code(load("res://scripts/core/save_file.gd").to_code(cfg)).cfg) and ach.done.size() == 3, "a code without achievements changes none")
	for bad: Variant in [5, {"done": []}, {"done": {"KILLS_100": "gestern"}}, {"stats": {"kills": 1.5}}]:
		cfg.set_value("achievements", "data", bad)
		check(_gs.check_code(load("res://scripts/core/save_file.gd").to_code(cfg)).has("error"), "wrong achievements in a code are refused")
	_gs.undo_import()
	ach.done = old_ach[0]
	ach.stats = old_ach[1]

	# Screens and the restart key.
	_gs.stage = 6
	_gs.best_stage = 6
	var main := await _load_stage(6)
	var runs: int = _gs.runs
	var key := InputEventAction.new()
	key.action = "restart"
	key.pressed = true
	main._unhandled_input(key)
	await _frames(20)
	check(main.menu.screen == "confirm_run" and paused and _gs.stage == 6, "the restart key asks first")
	main.menu.pad_command("back")
	await _frames(3)
	check(not paused and main.menu.screen == "" and _gs.runs == runs, "no: the run goes on")
	main._unhandled_input(key)
	await _frames(20)
	main.menu._press("confirm_yes")
	await _frames(10)
	check(_gs.runs == runs + 1 and _gs.stage == 4 and not paused, "yes: new run at the checkpoint")
	main = current_scene
	main._set_paused(true)
	main.menu.open("save")
	await _frames(20)
	main.menu._transfer.check(code)
	await _frames(5)
	check(main.menu._buttons.has("save_use"), "the save screen asks before it replaces the save")
	main.menu._press("save_use")
	await _frames(10)
	_gs.stats.time = 0.0   # the game is running again, so is the play time
	check(_gs.to_config().encode_to_text() == before and not paused, "the save screen takes over the code")
	_gs.undo_import()
	_gs.reset()


## Save slots: every slot keeps its own game, old saves are in slot 1.
func _slots() -> void:
	print("SMOKE slots")
	var slots: GDScript = load("res://scripts/core/save_slots.gd")
	_gs.reset()
	_gs.level = 12
	_gs.stage = 5
	_gs.best_stage = 5
	# A save from before the slots and the difficulty.
	var cfg: ConfigFile = _gs.to_config()
	cfg.erase_section_key("meta", "difficulty")
	load("res://scripts/core/save_file.gd").save_cfg(cfg, _gs.SAVE_PATH)
	_gs.load_progress()
	check(slots.current() == 1 and _gs.level == 12 and _gs.difficulty == "normal", "an old save is in slot 1 and counts as normal")
	_gs.show_title = true
	var main := await _load_stage(5, false)
	await _frames(20)
	main.menu._press("slots")
	await _frames(20)
	check(main.menu._buttons.has("slot_del_1") and not main.menu._buttons.has("slot_del_2"), "only used slots can be deleted")
	main.menu._press("slot_use_2")
	await _frames(20)
	main = current_scene
	check(slots.current() == 2 and _gs.level == 1 and _gs.stage == 1 and main.menu.screen == "difficulty", "an empty slot starts a new game")
	main.menu._press("diff_merciless")
	main.menu._press("diff_go")
	await _frames(20)
	main = current_scene
	check(main.menu.screen == "" and _gs.difficulty == "merciless" and main.prologue != null and not paused, "the new game runs")
	main.menu.restart_pressed.emit()
	main = await _reloaded()
	_gs.level = 3
	_gs.save_progress()
	# An import can only be undone in the slot it was made in.
	check(_gs.import_save(_gs.check_code(_gs.save_code()).cfg) and _gs.can_undo_import(), "a code goes into the slot in use")
	main._set_paused(true)
	main.menu._press("slots")
	await _frames(20)
	main.menu._press("slot_use_1")
	await _frames(20)
	main = current_scene
	check(_gs.level == 12 and _gs.stage == 5 and _gs.difficulty == "normal" and not _gs.can_undo_import(), "slot 1 is as it was")
	check(main.menu.screen == "title", "switching leads to the title")
	slots._current = 0
	check(slots.current() == 1, "the slot in use is remembered")
	main.menu._press("slots")
	await _frames(20)
	main.menu._press("slot_del_2")
	check(slots.read(2) != null, "deleting asks first")
	main.menu._press("slot_del_2")
	check(slots.read(2) == null and _gs.level == 12, "another slot is deleted, the game in use stays")
	main.menu._press("slot_del_1")
	main.menu._press("slot_del_1")
	await _frames(20)
	check(_gs.level == 1 and _gs.difficulty == "" and current_scene.menu.screen == "title", "deleting the slot in use leads to a new game")
	_gs.reset()


## The four difficulties change enemies, damage and healing.
func _difficulties() -> void:
	print("SMOKE difficulties")
	var hp := []
	var hurt := []
	for id: String in ["easy", "normal", "hard", "merciless"]:
		_gs.reset()
		_gs.set_difficulty(id)
		var main := await _load_stage(3)
		main.director._spawn_boss()
		await _frames(3)
		hp.append(main.hud.boss.max_hp)
		main.player.invulnerable = false
		main.player._iframes = 0.0
		main.player.stats.dodge = 0.0
		var before: float = main.player.hp
		main.player.take_hit(50, Vector2.ZERO)
		hurt.append(before - main.player.hp)
		main._on_group_beaten(1)
	check(hp[0] < hp[1] and hp[1] < hp[2] and hp[2] < hp[3], "enemies hold more on higher difficulties %s" % [hp])
	check(hurt[0] < hurt[1] and hurt[1] < hurt[2] and hurt[2] < hurt[3], "and hit harder %s" % [hurt])
	_gs.reset()


## Wards: what is warded does nothing, everything else breaks it, and bosses
## learn the skill that is used too often.
func _wards() -> void:
	print("SMOKE wards")
	var dd: GDScript = load("res://data/defense_data.gd")
	for key: String in dd.TYPES:
		check(_enemy_data.TYPES.has(key), "wards of %s belong to an enemy" % key)
	for def: Dictionary in load("res://data/boss_data.gd").BOSSES:
		check(dd.BOSSES.has(def.id) and dd.BOSSES[def.id].size() <= def.bars.size(), "boss %s has its wards" % def.id)
	check(dd.chance(0, -30.0) == 0.0 and dd.chance(0, 0.0) > 0.5 and dd.chance(1, 30.0) == 1.0, "the gap between the levels decides")
	check(dd.roll("knight", 50.0, true, 1).is_empty(), "no wards in the first stage")
	check(dd.boss_wards("namenlos", 2, -50.0, 20).size() == 1 and dd.boss_wards("namenlos", 2, 20.0, 20).size() == 3, "bosses keep one, or all of them")
	_max_out()
	var main := await _load_stage(10)
	_godmode = true
	var director: Node = main.director
	var p: Node = main.player
	p.global_position.x = float(_stage_data.layout(10).waves[0].at) + 10.0
	await _frames(10)
	_alone(main)
	await _frames(60)
	var sk: Node = p.skills
	for skill: String in dd.WARDS:
		var e: Node = director.spawn_minion("brute", p.global_position.x + 200.0, 500.0)
		await _frames(50)
		e.wards = [skill]
		e.counters = []
		e.ward_open = 0.0
		e._ward_left = dd.POINTS
		var hp: float = e.hp
		check(p.deal_damage(e, 50.0, Vector2.ZERO, "skill", false, "", [skill]) == 0 and e.hp == hp, "%s is stopped" % skill)
		check(p.deal_damage(e, 50.0, Vector2.ZERO, "skill", false, "", [skill, "other"]) > 0, "a core with another part gets through")
		check(e.ward_open > 0.0, "and breaks the ward")
		check(p.deal_damage(e, 50.0, Vector2.ZERO, "skill", false, "", [skill]) > 0, "broken: %s hits" % skill)
		e.ward_open = 0.0
		e._ward_left = dd.POINTS
		for i in 3:
			check(p.deal_damage(e, 1.0, Vector2.ZERO) > 0, "a swing is never warded")
		check(e.ward_open > 0.0, "swings break it too")
		await _frames(15)   # echoes of the swings (multi hit)
		# The real thing, with the ward held up.
		e.stunned = 0.0
		e._bleed_t = 0.0
		e._burn_t = 0.0
		e.velocity = Vector2.ZERO
		e.rooted = 10.0          # out of reach of the auras around the player
		e.global_position.x = p.global_position.x + 220.0
		hp = e.hp
		var x: float = e.global_position.x
		for i in 70:
			e.ward_open = 0.0
			e._ward_left = 1000.0
			p.energy = p.stats.max_energy
			p.facing = 1.0
			if i == 5:
				match skill:
					"clones":
						sk._projectile("shadow", p.global_position + Vector2(40, -50), Vector2(700, 0), 20.0, false, 1.0)
					"kamehameha":
						sk._beam(p.global_position + Vector2(0, -48), 1.0, 900.0, 40.0, 50.0, Color.WHITE, Color.WHITE)
					_:
						sk._fire(skill, 1.0)
			await physics_frame
		check(e.hp == hp and e.stunned <= 0.0, "%s does nothing to its ward (%s HP, stun %s)" % [skill, e.hp - hp, e.stunned])
		if skill == "rasengan":
			check(absf(e.global_position.x - x) < 200.0, "and doesn't push")
		_kill_all(director)
		await _frames(60)
	for type: String in dd.TYPE_COUNTERS:
		check(dd.TYPES.has(type), "%s answers what it wards" % type)
	check(dd.roll_counter("knight", 50.0, true, 3).is_empty() and dd.roll_counter("brute", 50.0, true, 20).is_empty()
		and dd.roll_counter("knight", 50.0, false, 20).size() == 1 and dd.roll_counter("knight", -30.0, false, 20).is_empty(), "the gap and the type decide who answers")
	check(dd.boss_counters("koloss", 50.0, 20).is_empty() and dd.boss_counters("namenlos", 20.0, 20).size() == 3, "so it is with the bosses")
	for how: String in dd.COUNTERS:
		for skill: String in ["getsuga", "rasengan", "kamehameha"]:
			await _counter(main, how, skill)
	director._spawn_boss()
	await _frames(100)
	var boss: Node = main.hud.boss
	boss.set_physics_process(false)
	boss.ai = boss.AI.CHASE
	boss.stunned = 0.0
	boss._counter_cd = 0.0
	boss.counters = ["strike"]
	boss.wards = ["getsuga"]
	boss.ward_open = 0.0
	check(p.deal_damage(boss, 50.0, Vector2.ZERO, "skill", false, "", ["getsuga"]) == 0 and boss.ai == boss.AI.WINDUP and boss._quick, "a boss answers with a quick move of its own")
	boss.set_physics_process(true)
	boss.wards = ["getsuga"]
	boss._bar_wards = ["getsuga"]
	boss.study(["rasengan"], int(boss.max_hp * 0.6), false)
	check("rasengan" in boss.wards and "getsuga" in boss.wards, "a boss learns the skill that hits too often")
	var copy: Dictionary = boss.net_state()
	boss.net_apply(copy)
	check(boss.wards.size() == 2, "co-op guests see the same wards")
	boss._learned["rasengan"] = 0.01
	await _frames(5)
	check(boss.wards == ["getsuga"], "and forgets it again")
	_godmode = false


## Seals (SealData): what is left on a stage, and that a sealed attack does
## nothing, costs nothing and is not given away before the first try.
func _seals() -> void:
	print("SMOKE seals")
	var sd: GDScript = load("res://data/seal_data.gd")
	var mg: GDScript = load("res://data/map_gen.gd")
	var all: Array = sd.SKILLS + sd.SWINGS
	# Rules: the endless stages, always the same, never the same seal twice.
	var free := 0
	var row := 0
	for stage: int in range(21, 421):
		var r: Dictionary = sd.rule(stage)
		free += 1 if r.is_empty() else 0
		row = 0 if r.is_empty() else row + 1
		check(row <= sd.MAX_IN_A_ROW, "stage %d: a free stage in time" % stage)
		check(r.is_empty() or r != sd.rule(stage - 1), "stage %d: another seal than before" % stage)
		for cleared in 10:
			var l: Array = sd.locks_of(r, cleared)
			check(l.all(all.has) and not ["sword", "fist", "getsuga", "kamehameha", "rasengan"].all(l.has), "stage %d: something is left to hurt with" % stage)
	check(free > 120 and free < 220, "enough endless stages are free (%d of 400)" % free)
	var story_free := range(1, 21).filter(func(s: int) -> bool: return sd.rule(s).is_empty())
	check(story_free == [1, 2, 5, 8, 10, 16], "the free stages of the story")
	check(sd.locks_of(sd.STORY[9], 0).is_empty() and sd.locks_of(sd.STORY[9], 7).size() == 5, "stage 9 loses one skill after the other")
	check(sd.locks_of(sd.STORY[9], 0, 0, 2).size() == 5 and sd.locks_of(sd.STORY[9], 8, 1, 2).is_empty(), "the shadow gives them back")
	check(sd.locks_of(sd.STORY[20], 0).size() == 5 and sd.locks_of(sd.STORY[20], 9).is_empty(), "the fires give everything back")
	# Where only one skill is left, nobody wards it. Clones go when they are sealed.
	_max_out()
	var main := await _load_stage(13)
	_godmode = true
	var e: Node = main.director.spawn_minion("shaman", main.player.global_position.x + 300.0, 500.0)
	await _frames(20)
	e.wards = ["kamehameha"]
	check(not e.wards_off(["kamehameha"]), "stage 13: the lance can't be warded")
	check(root.get_node("Challenges").desc("pure", 13) != root.get_node("Challenges").desc("pure", 12), "stage 13 has its own challenge")
	_max_out()
	main = await _load_stage(9)
	main.player.skills._summon_clones()
	_gs.set_evolution("dusk")
	await _frames(20)
	check(not main.player.clones.is_empty(), "stage 9 starts with everything")
	mg.cleared = 1
	await _frames(20)
	check(main.player.clones.is_empty() and sd.locked("clones") and not sd.locked("rasengan"), "the shadow takes the clones first")
	mg.cleared = 0
	check(not sd.locked("clones") and sd.glow("clones") > 0.0, "what comes back glows")
	_godmode = false


## Every sealed attack does nothing and costs nothing, the others work.
func _sealed_stage(stage: int) -> void:
	print("SMOKE seals of stage %d" % stage)
	var sd: GDScript = load("res://data/seal_data.gd")
	_max_out()
	var main := await _load_stage(stage)
	_godmode = true
	var p: Node = main.player
	await _to_wave(main, 0)
	_alone(main)   # nobody else comes
	await _frames(60)
	var e: Node = main.director.spawn_minion("brute", p.global_position.x + 60.0, 0.0)
	await _frames(50)
	e.max_hp = 9999999.0
	for id: String in sd.SKILLS:
		e.wards = []
		e.hp = e.max_hp
		var done: int = p.deal_damage(e, 5.0, Vector2.ZERO, "skill", false, "", [id])
		check((done == 0) == sd.locked(id), "stage %d: damage of %s" % [stage, id])
	for style: String in sd.SWINGS:
		_gs.set_style(style)
		await _frames(40)   # echoes of the last swings
		e._bleed_t = 0.0
		e._burn_t = 0.0
		e.wards = []
		e.stunned = 9.0
		e.hp = e.max_hp
		for i in 6:   # a swing can miss
			if e.hp < e.max_hp or sd.shown(style):
				break
			p.state = p.State.NORMAL
			Input.action_press("attack")
			for k in 24:
				e.global_position = p.global_position + Vector2(44.0 * p.facing, -2.0)
				await _frames(1)
				if k == 2:
					Input.action_release("attack")
		check((e.hp == e.max_hp) == sd.locked(style), "stage %d: a swing with the %s" % [stage, style])
		check(sd.shown(style) == sd.locked(style), "stage %d: %s turns grey after the try" % [stage, style])
	_godmode = false
	e.queue_free()   # too much life for _kill_all, and a hit would swallow a press
	_kill_all(main.director)
	await _frames(120)
	for b: Array in _skill_data.SKILL_BUTTONS:
		p.state = p.State.NORMAL
		p.energy = p.stats.max_energy * 0.5
		p.skills.cooldowns.clear()
		check(not sd.shown(b[1]), "stage %d: %s is not given away" % [stage, b[1]])
		var before: int = _gs.prof.get(b[1], 0)
		var clones: int = p.clones.size()
		await _tap(b[0], 4)
		if sd.locked(b[1]):
			check(p.energy >= p.stats.max_energy * 0.5 and int(_gs.prof.get(b[1], 0)) == before and p.clones.size() == clones, "stage %d: %s costs nothing" % [stage, b[1]])
		check(sd.shown(b[1]) == sd.locked(b[1]), "stage %d: %s turns grey after the try" % [stage, b[1]])
		await _frames(50)
	p.skills.dismiss_clones()
	var evo_skills: Dictionary = _weave_data.EVO_OF
	for skill: String in evo_skills:
		_gs.set_evolution(evo_skills[skill])
		p.overdrive = 100.0
		p.state = p.State.NORMAL
		await _tap("ultimate", 90)
		check((p.skills.mode == "") == sd.locked(skill), "stage %d: %s" % [stage, evo_skills[skill]])
		if sd.locked(skill):
			check(p.overdrive >= 100.0, "stage %d: the bar stays full" % stage)
		p.skills.power_down()
		await _frames(20)


## An enemy answers a warded skill: flung off, thrown back or a strike.
func _counter(main: Node, how: String, skill: String) -> void:
	var p: Node = main.player
	var sk: Node = p.skills
	for shot in get_nodes_in_group("enemy_projectiles"):
		shot.queue_free()
	for ball in root.find_children("*", "Node2D", true, false):   # a whirl of the step before
		if ball.get_script() == load("res://scripts/player/rasengan_ball.gd"):
			ball.queue_free()
	await _frames(2)   # or it sets the next one on fire
	var e: Node = main.director.spawn_minion("knight", p.global_position.x + 260.0, 500.0)
	await _frames(50)
	e.level_mult = 0.1   # lots of HP, but gentle hits
	e.wards = ["getsuga", "rasengan", "kamehameha", "haoshoku"]
	e.counters = [how]
	e.stunned = 0.0
	e.rooted = 0.0
	e._carry = 0.0
	e._set_ai(e.AI.RECOVER)
	e._counter_cd = 0.0
	e.global_position.x = p.global_position.x + 220.0
	p.facing = 1.0
	p.energy = p.stats.max_energy
	var hp: float = e.hp
	match skill:
		"kamehameha":
			sk._beam(p.global_position + Vector2(0, -48), 1.0, 900.0, 40.0, 50.0, Color.WHITE, Color.WHITE)
		_:
			sk._fire(skill, 1.0)
	var seen := false
	var struck: bool = e._lunge > 0.0
	for i in 60:
		await physics_frame
		e.ward_open = 0.0
		e._ward_left = 1000.0
		seen = seen or e._counter_cd > 0.0
		struck = struck or e._lunge > 0.0
		for shot in get_nodes_in_group("enemy_projectiles"):
			struck = struck or (how == "return" and shot.style in ["rift", "whirl", "ray"])
	var what := "%s against %s" % [how, skill]
	check(seen, "%s happens" % what)
	# (The auras around the player may scratch it.)
	check(hp - e.hp < 100.0, "%s: no damage (%s)" % [what, hp - e.hp])
	if how != "deflect":
		check(struck, "%s: something comes back" % what)
	_kill_all(main.director)
	await _frames(45)


## Stands in for the GodotSteam add-on.
class FakeSteam extends Object:
	signal overlay_toggled(active: bool, user_initiated: bool, app_id: int)
	var there := {"KILLS_1000": true}
	var stored := 0
	func steamInitEx(_app_id := 0, _embed := false) -> Dictionary:
		return {"status": 0, "verbal": "ok"}
	func run_callbacks() -> void:
		pass
	func getAchievement(id: String) -> Dictionary:
		return {"ret": true, "achieved": there.has(id)}
	func setAchievement(id: String) -> bool:
		there[id] = true
		return true
	func storeStats() -> bool:
		stored += 1
		return true


## The world map: opens from everywhere, shows only what was reached, and a
## run starts where one points.
func _world_map() -> void:
	print("SMOKE world map")
	_gs.reset()
	_gs.show_title = true
	_gs.difficulty = "normal"
	_gs.prologue = 99
	_gs.best_stage = 8
	_gs.stage = 8
	_gs.secrets = {"7": 1}
	change_scene_to_file(MAIN)
	await process_frame
	await process_frame
	var main := current_scene
	var menu: Node = main.menu
	menu._press("map")
	await _frames(20)
	var map: RefCounted = menu._map
	check(menu.screen == "map" and map.stage == 8, "the title leads to the map, at the current stage")
	check(menu._buttons.has("map_at_2") and not menu._buttons.has("map_at_3"), "what was not reached can't be chosen")
	menu._press("map_at_3")
	check(map.stage == 8, "not even by its button")
	var art: RefCounted = map._art
	for i in range(3, 5):
		var over: int = art._puffs.filter(func(p: Array) -> bool: return p[0].distance_to(art.SPOTS[i]) < 90.0).size()
		check(over >= 3, "clouds hide region %d" % i)
	check(art._puffs.all(func(p: Array) -> bool: return p[0].distance_to(art.SPOTS[2]) > 90.0), "but not where one has been")
	menu.pad_command("left")
	check(map.stage == 7, "one step back along the road")
	menu.pad_command("prev")
	check(map.stage == 2, "one page back is the act before")
	menu.pad_command("next")
	menu.pad_command("next")
	check(map.stage == 7, "forth again, and no further than one got")
	menu.pad_command("back")
	check(menu.screen == "title", "back to the title")
	menu._press("map")
	menu._press("map_at_0")
	menu._press("map_play")
	await _frames(10)
	main = current_scene
	check(_gs.stage == 6 and main.menu.screen == "" and not paused, "the run starts at the chosen stage")
	# Game over: same stage again, or the map.
	main._set_paused(true)
	main.menu._press("restart")
	await _frames(5)
	check(main.mode == main.GameMode.GAME_OVER and main.hud.has_button("pick_map"), "the end of a run offers the map")
	main._end_choice("pick_map")
	await _frames(20)
	check(main.menu.screen == "map" and main.menu._map.stage == 6, "it opens there too")
	main.menu._press("map_back")
	check(main.menu.screen == "" and main.mode == main.GameMode.GAME_OVER, "and closes again")
	main._end_choice("pick_map")
	main.menu._press("map_at_2")
	main.menu._press("map_play")
	await _frames(10)
	check(_gs.stage == 8, "a new run from the map")


## Conditions, counters, saving, and the exchange with Steam.
func _achievements() -> void:
	print("SMOKE achievements")
	var ach: Node = root.get_node("Achievements")
	var steam: Node = root.get_node("SteamBridge")
	var data: GDScript = load("res://data/achievement_data.gd")
	_gs.reset()
	ach.done = {}
	ach.stats = {}
	var ids := {}
	for a: Dictionary in data.LIST:
		check(not ids.has(a.id), "achievement id %s exists once" % a.id)
		ids[a.id] = true
		var p: Vector2i = ach.progress(a)
		check(p.y > 0 and p.x < p.y, "%s is locked on a fresh save" % a.id)
	var main := await _load_stage(1)
	await _frames(60)
	var had: int = ach.done.size()   # the base skills count as learned
	ach.add("kills", 100)
	await _frames(60)
	check(ach.is_done("KILLS_100") and ach.done.size() == had + 1, "100 kills unlock exactly one achievement")
	# Wiping the progress keeps them, reloading finds them.
	_gs.reset()
	ach.done = {}
	ach._load()
	check(ach.is_done("KILLS_100") and int(ach.stats.kills) == 100, "achievements survive a wipe and a restart")
	# Steam: off without an app id, both sides meet once it is there.
	check(not steam.on, "Steam is off without an app id")
	var fake := FakeSteam.new()
	Engine.register_singleton("Steam", fake)
	steam._app_id = 480
	steam.start()
	await _frames(5)
	check(steam.on and fake.there.has("KILLS_100") and fake.stored == 1, "Steam gets what was reached before")
	check(ach.is_done("KILLS_1000"), "what Steam knows counts here")
	fake.overlay_toggled.emit(true, true, 480)
	check(main.menu.screen == "pause", "the Steam overlay pauses the game")
	main._set_paused(false)
	_max_out()
	_gs.best_stage = 60
	_gs.runs = 2
	_gs.memories = range(load("res://data/story_data.gd").memory_total())
	for s: Array in [["kills", 10000], ["bosses", 50], ["combo", 200], ["waves", 1], ["coop_bosses", 1],
			["flawless", 10], ["full_stages", 1], ["challenges", 25], ["dailies", 1], ["daily_streak", 7]]:
		ach.best(s[0], s[1])
	await _frames(60)
	for a: Dictionary in data.LIST:
		check(ach.is_done(a.id) and fake.there.has(a.id), "%s unlocks here and on Steam" % a.id)
	steam.on = false
	steam.set_process(false)
	Engine.unregister_singleton("Steam")
	fake.free()


## One stage from its last wave to the victory screen: a normal wave, the
## boss with all its life bars, then on to the next stage.
func _boss(stage: int) -> void:
	print("SMOKE stage %d" % stage)
	_max_out()
	_gs.ending_seen = true   # the ending has its own scenario
	var main := await _load_stage(stage)
	_godmode = true
	var director: Node = main.director
	var lay: Dictionary = _stage_data.layout(stage)
	check(not (lay.waves as Array).is_empty(), "stage %d has enemies" % stage)
	var map_gen: GDScript = load("res://data/map_gen.gd")
	# The last group, as the map generator planned it.
	await _to_wave(main, lay.waves.size() - 1)
	await _mash(main, 200)
	for i in 12:   # some hide under the ground and only come out near the player
		_kill_all(director)
		for e: Node in director.groups._members[lay.waves.size() - 1]:
			if is_instance_valid(e) and e.ai != e.AI.DEAD:
				main.player.global_position = e.global_position + Vector2(60.0, -4.0)
				main.player.velocity = Vector2.ZERO
		if await _until(func() -> bool: return map_gen.won.has(lay.waves.size() - 1), 50):
			break
	check(map_gen.won.has(lay.waves.size() - 1), "stage %d: the last group can be beaten" % stage)
	_beat(main, range(lay.waves.size()))
	# Boss.
	main.player.global_position = Vector2(float(lay.boss_at) + 10.0, -4.0)
	if not await _until(func() -> bool: return is_instance_valid(main.hud.boss), 600):
		check(false, "stage %d: boss appears" % stage)
		_godmode = false
		return
	var boss: Node = main.hud.boss
	var bars: int = boss.bars.size()
	# Fight every life bar for a while, then break it.
	for i in bars + 2:
		if not is_instance_valid(boss) or boss.ai == boss.AI.DEAD:
			break
		await _mash(main, 160)
		for step in 400:
			if not is_instance_valid(boss) or boss.ai == boss.AI.DEAD or boss.bar_i > i:
				break
			boss.take_hit(int(boss.max_hp) + 1, Vector2.ZERO, false)
			await _frames(4)
	if not await _until(func() -> bool: return main.mode == main.GameMode.VICTORY, 900):
		check(false, "stage %d: beating the boss wins the stage" % stage)
	_godmode = false
	await _frames(120)
	main._restart(true)
	await _frames(10)
	check(_gs.stage == stage + 1, "stage %d leads to stage %d" % [stage, stage + 1])


## Everything on the map that answers to a hit does what it should, in every
## region, and the cellar and the ropes work.
func _map_objects() -> void:
	print("SMOKE map objects")
	_max_out()
	var tried := {}
	var wanted := ["log", "fruit", "bell", "mirror", "crane", "crystal", "vine"]
	for stage in range(1, 21):
		var there: Array = _stage_data.layout(stage).objects.map(func(o: Dictionary) -> String: return o.kind)
		if stage > 1 and not wanted.any(func(k: String) -> bool: return there.has(k) and not tried.has(k)):
			continue
		var main := await _load_stage(stage)
		_godmode = true
		main.director.set_physics_process(false)
		var objects := get_nodes_in_group("map_objects")
		check(not objects.is_empty(), "stage %d has things to hit" % stage)
		var kinds: Array = _stage_data.layout(stage).objects
		for o in objects:
			var kind: String = kinds[o.id].kind
			if tried.has(kind) or not kind in wanted or kind == "vine":
				continue
			tried[kind] = true
			await _try_object(main, o, kind)
		var cellars := objects.filter(func(o: Node) -> bool: return kinds[o.id].kind == "cellar")
		if not tried.has("cellar") and not cellars.is_empty():
			tried["cellar"] = true
			await _try_cellar(main, cellars[0])
		if not tried.has("vine") and kinds.any(func(o: Dictionary) -> bool: return o.kind == "vine"):
			tried["vine"] = true
			await _try_rope(main)
		_godmode = false
	for kind: String in wanted + ["cellar"]:
		check(tried.has(kind), "%s stands in one of the story stages" % kind)


func _try_object(main: Node, o: Node, kind: String) -> void:
	# An enemy next to it, and the player's blow from the other side.
	var e: Node = load("res://scripts/enemies/enemy.gd").new()
	e.setup("brute", 50.0)
	e.position = o.global_position + Vector2(5.0 if kind == "crane" else 60.0, -4.0)
	e.arena = Vector2(o.global_position.x - 500.0, o.global_position.x + 500.0)
	main.director.add_child(e)
	e.rooted = 9.0
	main.player.global_position = o.global_position + Vector2(-700.0, -300.0)
	await _frames(3)
	var hp: float = e.hp
	var hit: Rect2 = o.hit_rect()
	main.player.global_position = Vector2(hit.position.x - 20.0, o.global_position.y - 4.0)
	main.player.velocity = Vector2.ZERO
	main.player.facing = 1.0
	await _frames(2)
	Input.action_press("attack")
	var used := await _until(func() -> bool: return not o.can_use(), 30)
	Input.action_release("attack")
	check(used, "%s: a blow sets it off" % kind)
	# (The blow itself may reach the enemy too, so a share is asked for.)
	if kind == "bell":
		check(await _until(func() -> bool: return is_instance_valid(e) and e.stunned > 1.0, 30), "the bell stuns")
	else:
		check(await _until(func() -> bool: return not is_instance_valid(e) or e.hp < hp - e.max_hp * 0.12, 150), "%s: hurts the enemy beside it" % kind)
	if is_instance_valid(e):
		e.queue_free()
	await _frames(5)


func _try_cellar(main: Node, o: Node) -> void:
	var p: Node = main.player
	p.global_position = o.global_position + Vector2(125.0, -4.0)
	await _frames(20)
	check(absf(p.global_position.y - o.global_position.y) < 6.0, "the slab over a cellar carries")
	for i in 3:
		o.struck(1.0, false)
		await _frames(20)
	check(o.is_open(), "three hits break it")
	await _frames(40)
	check(p.global_position.y > o.global_position.y + 100.0, "the way down is free")
	Input.action_press("move_right")
	check(await _until(func() -> bool: return o._opened, 120), "the chest opens")
	Input.action_release("move_right")
	# A partner in co-op hit something: the same thing happens here.
	for f in get_nodes_in_group("map_objects"):
		if f.look == "pot" and f.can_use():
			main.coop._on_message({"t": "obj", "i": f.id, "d": 1.0, "h": false})
			check(not f.can_use(), "a partner's blow counts here too")
			break


func _try_rope(main: Node) -> void:
	var p: Node = main.player
	for c in main.find_children("*", "Node2D", true, false):
		if not c.has_method("grip"):
			continue
		p.global_position = c.grip() + Vector2(-20.0, 80.0)
		p.velocity = Vector2(200.0, 0.0)
		check(await _until(func() -> bool: return p.hang == c, 10), "a jump at a rope holds on")
		Input.action_press("move_right")
		await _frames(30)
		Input.action_release("move_right")
		check(p.hang == c and p.global_position.y < c.global_position.y, "it carries")
		await _tap("jump", 1)
		check(p.hang == null and p.velocity.y < -300.0, "jumping lets go")
		return
	check(false, "the rope is there")


## The five big places, each in the one story stage that has it, crossed the
## way a player does.
func _places() -> void:
	print("SMOKE big places")
	_max_out()
	for home: Array in [[1, "fire_tower"], [2, "storm_ship"], [5, "rift_fall"], [13, "mirror_hall"], [19, "giant_tree"]]:
		var stage: int = home[0]
		_gs.level = 1
		_gs.prof.clear()
		var main := await _load_stage(stage)
		_godmode = true
		main.director.set_physics_process(false)
		var found: Array = _stage_data.layout(stage).places.filter(func(q: Dictionary) -> bool: return q.kind == home[1])
		check(found.size() == 1, "stage %d has its %s" % home)
		if found.is_empty():
			continue
		var place: Dictionary = found[0]
		var p: Node = main.player
		match place.kind:
			"fire_tower":
				p.global_position = Vector2(place.x0 - 60.0, place.y - 4.0)
				Input.action_press("move_right")
				await _until(func() -> bool: return p.global_position.x > place.x0 + 300.0, 120)
				Input.action_release("move_right")
				check(p.global_position.x > place.x0 + 300.0, "the door of the bell tower is open")
				var steps: Array = _stage_data.layout(stage).platforms.filter(func(r: Rect2) -> bool:
					return r.position.x > place.x0 and r.end.x < place.x1 and r.size.x >= 190.0)
				steps.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y > b.position.y)
				check(steps.size() == 6, "the bell tower has six floors")
				for r: Rect2 in steps:
					check(await _hop(p, r), "the bell tower can be climbed (height %d)" % int(place.y - r.position.y))
				Input.action_press("move_right")
				check(await _until(func() -> bool: return p.global_position.x > place.x1 + 40.0 and p.is_on_floor(), 300), "and left at the top")
				Input.action_release("move_right")
			"giant_tree":
				p.global_position = Vector2(place.x0 - 60.0, place.y - 4.0)
				for k in 3:
					var goal: Vector2 = place.bounce[k + 1] if k < 2 else Vector2(place.x1 - 120.0, place.y - place.h)
					check(await _bounce_to(p, place.bounce[k], goal), "mushroom %d throws up to the next branch" % (k + 1))
				Input.action_press("move_right")
				check(await _until(func() -> bool: return p.global_position.x > place.x1 + 40.0 and p.is_on_floor(), 400), "the way out of the giant tree is open")
				Input.action_release("move_right")
			"rift_fall":
				p.global_position = Vector2(place.x0 - 60.0, place.y - 4.0)
				Input.action_press("move_right")
				await _until(func() -> bool: return p.global_position.y > place.y + 200.0, 200)
				Input.action_release("move_right")
				check(p.global_position.y > place.y + 200.0, "one can jump into the rift")
				check(await _until(func() -> bool: return p.global_position.x > place.x1 and p.is_on_floor(), 700), "and comes out on the other side")
			"storm_ship":
				p.global_position = Vector2(place.x0 + 700.0, place.y - 4.0)
				check(await _until(func() -> bool: return p.velocity.y < -250.0, 800), "a breaker sweeps the deck")
			"mirror_hall":
				var e: Node = load("res://scripts/enemies/enemy.gd").new()
				e.setup("brute", 50.0)
				e.position = Vector2(place.x0 + 250.0, place.y - 4.0)
				e.arena = Vector2(place.x0, place.x1)
				main.director.add_child(e)
				e.rooted = 60.0
				p.global_position = Vector2(place.x0 + 500.0, place.y - 4.0)
				await _frames(20)
				var hp: float = e.hp
				check(await _until(func() -> bool: return e.hp < hp, 90), "the sunbeam burns enemies")
				var hall: Node
				for c in main.find_children("*", "Node2D", true, false):
					if c.has_method("_trace"):
						hall = c
				for o in get_nodes_in_group("map_objects"):
					if o.has_method("aim"):
						for turn in 3:
							o.struck(1.0, false)
							await _frames(26)
							check(hall._path.size() >= 3, "the beam goes somewhere, however the mirrors stand")
		_godmode = false


## Jumps (twice if need be) onto a platform.
func _hop(p: Node, r: Rect2) -> bool:
	for attempt in 6:
		var goal := clampf(p.global_position.x, r.position.x + 40.0, r.end.x - 40.0)
		var twice := false
		Input.action_press("jump")
		for i in 90:
			var d: float = goal - p.global_position.x
			Input.action_release("move_left")
			Input.action_release("move_right")
			if absf(d) > 14.0:
				Input.action_press("move_right" if d > 0.0 else "move_left")
			if not twice and p.velocity.y > -60.0 and i > 8 and p.global_position.y > r.position.y - 20.0:
				twice = true
				Input.action_release("jump")
				await _frames(1)
				Input.action_press("jump")
			await _frames(1)
			if i > 8 and p.is_on_floor():
				break
		Input.action_release("jump")
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(p.global_position.y - r.position.y) < 6.0:
			return true
	return false


## Onto the mushroom at `from`, then steers to `goal` above.
func _bounce_to(p: Node, from: Vector2, goal: Vector2) -> bool:
	for attempt in 4:
		var thrown := false
		for i in 260:
			var to: float = (goal.x if thrown else from.x) - p.global_position.x
			Input.action_release("move_left")
			Input.action_release("move_right")
			if absf(to) > 12.0:
				Input.action_press("move_right" if to > 0.0 else "move_left")
			elif not thrown and p.is_on_floor():
				_tap("jump", 0)
			await _frames(1)
			if p.velocity.y < -1000.0:
				thrown = true
			if thrown and p.global_position.y < goal.y - 2.0 and absf(to) < 60.0:
				Input.action_release("move_left")
				Input.action_release("move_right")
				return true
	return false


## Where the path splits: every one of the three ways can be gone, and the
## walled-up room keeps its treasure for the first visit.
func _forks() -> void:
	print("SMOKE forks")
	_max_out()
	var secrets: GDScript = load("res://data/object_data.gd")
	for stage: int in [18]:
		_gs.level = 1
		_gs.prof = {"sword": 500}
		_gs.secrets = {}
		_gs.memories = []
		var main := await _load_stage(stage)
		_godmode = true
		main.director.set_physics_process(false)
		var lay: Dictionary = _stage_data.layout(stage)
		var f: Dictionary = lay.forks[0]
		var p: Node = main.player
		# Above: always to the right, one jump at every light gate.
		p.global_position = Vector2(f.gates[0].x - 140.0, f.gates[0].y + 50.0)
		await _frames(10)
		Input.action_press("move_right")
		var low := false
		var hold := 0
		for i in 900:
			await _frames(1)
			hold -= 1
			if hold == 0:
				Input.action_release("jump")
			for g: Vector2 in f.gates:
				if p.is_on_floor() and absf(p.global_position.x - g.x) < 14.0:
					Input.action_press("jump")
					hold = 24
			low = low or p.global_position.y > f.y - 200.0
			if low or p.global_position.x > f.x1 - 200.0:
				break
		Input.action_release("jump")
		check(not low and p.global_position.x > f.x1 - 200.0, "stage %d: the upper way can be run" % stage)
		# Below: through the hole, along the tunnel, up the steps.
		p.global_position = Vector2(f.hole - 60.0, f.y - 4.0)
		p.velocity = Vector2.ZERO
		check(await _until(func() -> bool: return p.global_position.x > f.out - 60.0, 700) and p.global_position.y > f.y + 200.0,
			"stage %d: the tunnel can be walked" % stage)
		Input.action_release("move_right")
		p.global_position = Vector2(f.out + 115.0, f.y + 266.0)
		await _frames(10)
		for r: Rect2 in lay.platforms.filter(func(q: Rect2) -> bool: return q.position.x >= f.out - 1.0 and q.end.x <= f.out + 231.0 and q.position.y > f.y - 5.0):
			check(await _hop(p, r), "stage %d: the way out of the tunnel (height %d)" % [stage, int(f.y - r.position.y)])
		# The middle: over the hole and the slab.
		p.global_position = Vector2(f.tunnel + 200.0, f.y - 4.0)
		await _frames(20)
		check(absf(p.global_position.y - f.y) < 6.0, "stage %d: the path carries over the tunnel" % stage)
		# The walled-up room.
		var wall: Node = get_nodes_in_group("map_objects").filter(func(o: Node) -> bool: return o.has_method("chest"))[0]
		var out: float = 1.0 if f.room_left else -1.0
		p.global_position = wall.global_position + Vector2(out * 90.0, -4.0)
		var key := "move_left" if f.room_left else "move_right"
		Input.action_press(key)
		await _frames(60)
		check((p.global_position.x - wall.global_position.x) * out > 0.0, "stage %d: the wall is in the way" % stage)
		for i in 3:
			await _frames(20)
			wall.struck(-out, false)
		check(wall.is_open(), "stage %d: three hits break the wall" % stage)
		var xp: int = _gs.prof.sword
		check(await _until(func() -> bool: return wall._opened, 200), "stage %d: the way to the treasure is free" % stage)
		Input.action_release(key)
		check(_gs.secrets_found(stage) == 1, "stage %d: the secret counts" % stage)
		check(_gs.memories.size() == 1 or _gs.prof.sword > xp, "stage %d: a memory or a push for a mastery" % stage)
		check(not _gs.find_secret(secrets.secrets(lay).find(wall.id)), "stage %d: but only once" % stage)
	# It is saved, and a new game forgets it.
	var cfg: ConfigFile = _gs.to_config()
	_gs.reset()
	check(_gs.secrets_found(18) == 0, "a new game has found nothing")
	_gs._apply(cfg)
	check(_gs.secrets_found(18) == 1, "found secrets are saved")
	_godmode = false


## The enemies stand on the map from the start, are counted, follow whoever runs
## past them, and only what a map needs beaten holds one up.
func _groups() -> void:
	print("SMOKE groups")
	_max_out()
	var map_gen: GDScript = load("res://data/map_gen.gd")
	for stage: int in range(1, 21) + [23, 27]:
		var main := await _load_stage(stage)
		var g: Node = main.director.groups
		var lay: Dictionary = _stage_data.layout(stage)
		var planned := 0
		for w: Dictionary in lay.waves:
			for key: String in w.enemies:
				planned += int(_enemy_data.TYPES[key.trim_suffix("!")].get("swarm", 1))
		check(g.left() == planned and planned > 0, "stage %d: all %d enemies are there (%d)" % [stage, planned, g.left()])
		var bad := []
		for members: Array in g._members:
			for e: Node in members:
				var at: Vector2 = e.home
				if e._is_flyer():
					continue
				var piece: Dictionary = map_gen.built_at(at.x, at.y - 40.0)
				var held: bool = not piece.is_empty() and absf(float(piece.get("lid", piece.y)) - at.y) < 3.0 \
					or lay.platforms.any(func(r: Rect2) -> bool: return r.grow(3.0).has_point(at))
				if not held or lay.solids.any(func(r: Rect2) -> bool: return r.grow(-4.0).has_point(at + Vector2(0, -30))):
					bad.append("%s of group %d at %s" % [e.type_key, e.grp, at])
				if (lay.start as Vector2).distance_to(at) < 600.0:
					bad.append("%s waits at the start" % e.type_key)
		check(bad.is_empty(), "stage %d: %s" % [stage, bad.slice(0, 4)])
		# Hit in the very frame they are taken off the map.
		var last: Node = g._members[-1][0]
		var known: int = g.met.size()
		g.clear()
		last.wake(true)
		check(g.met.size() == known, "stage %d: whoever is gone wakes nobody" % stage)


func _groups_follow() -> void:
	print("SMOKE groups that follow")
	_max_out()
	var map_gen: GDScript = load("res://data/map_gen.gd")
	# Straight to the boss, everybody comes along.
	var main := await _load_stage(2)
	_godmode = true
	var d: Node = main.director
	var all: int = d.groups.left()
	var kills: int = _gs.kills
	var to := Vector2(float(map_gen.current.boss_at) + 10.0, -4.0)
	main.player.global_position = to
	check(await _until(func() -> bool: return is_instance_valid(main.hud.boss), 400), "one can run straight to the boss")
	check(d.groups.left() == all, "nobody is lost on the way")
	main.hud.boss.set_physics_process(false)
	var here := func() -> int:
		return get_nodes_in_group("enemies").filter(func(e: Node) -> bool:
			return e.grp >= 0 and e.awake and e.global_position.distance_to(to) < 1500.0).size()
	check(await _until(func() -> bool: return here.call() >= all * 0.8, 3600), "those left behind come after the player (%d of %d)" % [here.call(), all])
	check(get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return e.grp >= 0 and not e.waiting).size() <= 16, "but not all at once")
	kills = _gs.kills
	main.hud.boss.net_kill(Vector2.ZERO)
	await _frames(5)
	check(d.groups.left() == 0 and _gs.kills == kills + 1, "the boss's end drives the others away, they don't count as beaten")
	# A stage with gates: the boss waits for them.
	main = await _load_stage(3)
	d = main.director
	main.player.global_position = Vector2(float(map_gen.current.boss_at) + 10.0, -4.0)
	await _frames(120)
	check(not d._boss_started and d.open_groups() == [0], "the gates of stage 3 need their groups beaten")
	# The hall that rebuilds itself: one group after the other.
	main = await _load_stage(10)
	d = main.director
	all = d.groups.left()
	await _to_wave(main, 0)
	check(await _until(func() -> bool: return d.groups.met.has(0), 120) and not d.groups.met.has(1), "the first group of the hall is there")
	for i in 20:
		if map_gen.won.has(0):
			break
		_kill_all(d)
		await _frames(20)
	check(await _until(func() -> bool: return d.groups.met.has(1), 400), "then the second one comes")
	check(d.groups.left() < all, "the counter goes down")
	var run: Array = d.net_run()
	d.net_set_run(run)
	check(map_gen.won.has(0) and d.groups.met.has(1) and d.groups.left() == 0, "a guest takes over what is beaten and meets the enemies of the host")
	_godmode = false


## Every stage has its own idea, arenas of many widths, and enemies get up
## the steps in them.
func _arenas() -> void:
	print("SMOKE arenas")
	_max_out()
	var map_gen: GDScript = load("res://data/map_gen.gd")
	var seen := {}
	for stage in range(1, 21):
		var m: Dictionary = map_gen.build(stage)
		check(m.ideas == [stage], "stage %d has its own idea" % stage)
		for i in m.arenas.size():
			var a: Dictionary = m.arenas[i]
			var kind := int(a.half) / 60
			if seen.has(kind):
				continue
			seen[kind] = true
			var main := await _load_stage(stage)
			_godmode = true
			await _to_wave(main, i)
			check(await _until(func() -> bool: return main.director.groups.met.has(i), 150), "stage %d group %d wakes" % [stage, i + 1])
			await _mash(main, 150)
			_godmode = false
	check(seen.size() >= 4, "arenas come in several widths")
	# Up a step in the ground.
	var hall := await _load_stage(14)
	_godmode = true
	hall.director.set_physics_process(false)
	var arena: Dictionary = map_gen.current.arenas[1]
	var foe: Node = load("res://scripts/enemies/enemy.gd").new()
	foe.setup("grunt", 50.0)
	foe.position = Vector2(float(arena.x) - 300.0, float(arena.y) + 20.0)
	foe.arena = Vector2(arena.x - 590.0, arena.x + 590.0)
	hall.director.add_child(foe)
	var goal := Vector2(float(arena.x) + 260.0, float(arena.y) - 68.0)
	var up := false
	for t in 500:
		hall.player.global_position = goal
		hall.player.velocity = Vector2.ZERO
		await _frames(1)
		if foe.is_on_floor() and foe.global_position.y < goal.y + 12.0:
			up = true
			break
	check(up, "enemies climb a step")
	_godmode = false


## Doors only open at the press of a button: running past never takes one in.
func _doors() -> void:
	print("SMOKE doors")
	_max_out()
	var main := await _load_stage(4)
	_godmode = true
	var p: Node = main.player
	var door: Node = null
	for n: Node in main.find_children("*", "Node2D", true, false):
		if door == null and n.has_method("_draw_sign") and n.is_open() and not n.place.has("arena"):
			door = n
	check(door != null, "a door stands open")
	if door == null:
		return
	var at := Vector2((door.x0 + door.x1) * 0.5, door.y - 4.0)
	p.global_position = at - Vector2(110.0, 0.0)
	p.velocity = Vector2.ZERO
	await _frames(20)
	check(p.door == null and not door._sign.visible, "no sign from afar")
	Input.action_press("move_right")
	var seen := false
	var far := 0.0
	for i in 60:
		var was: Vector2 = p.global_position
		await _frames(1)
		seen = seen or p.door == door and door._sign.visible
		far = maxf(far, was.distance_to(p.global_position))
	Input.action_release("move_right")
	check(seen and far < 60.0 and p.global_position.x > at.x, "running past an open door shows the button and goes on")
	p.global_position = at
	p.velocity = Vector2.ZERO
	await _frames(60)
	check(p.global_position.distance_to(at) < 60.0 and p.door == door, "standing at it does nothing")
	Engine.time_scale = 0.0   # a hit in that very moment must not swallow it
	Input.action_press("use")
	await _frames(3)
	Engine.time_scale = 1.0
	await _frames(5)
	Input.action_release("use")
	check(p.global_position.distance_to(door.place.to) < 60.0, "the button goes through")
	check(p.door != door and not door._sign.visible, "the sign is gone behind it")
	_godmode = false
	# Settings saved before there was the button get it on a free one.
	var inp: GDScript = load("res://scripts/core/game_input.gd")
	var keys: Dictionary = inp.BINDINGS.duplicate(true)
	keys.erase("use")
	keys.potion = [KEY_V]
	inp.load_keys(keys)
	check(inp.keys.potion == [KEY_V] and inp.keys.use == [KEY_H], "old keys: the door button takes a free one")
	inp.reset_keys()
	var pad: GDScript = load("res://scripts/core/gamepad.gd")
	var acts: Dictionary = pad.default_actions()
	acts[JOY_BUTTON_DPAD_RIGHT] = "potion"
	acts[JOY_BUTTON_DPAD_LEFT] = ""
	pad.load_actions(acts)
	check(pad.actions[JOY_BUTTON_DPAD_LEFT] == "use" and pad.actions[JOY_BUTTON_DPAD_RIGHT] == "potion", "old buttons: the door button takes the free one")
	pad.actions = pad.default_actions()


## The generator: every idea with few and many waves, both ways round, and
## many mixes of three. The way through is all there, step by step.
func _mixes() -> void:
	print("SMOKE mixes")
	var map_gen: GDScript = load("res://data/map_gen.gd")
	var ideas: int = map_gen.IDEAS.size()
	for i in ideas:
		for n in [1, 2, 5, 9]:
			for dice in [3, 4, 8]:
				_check_map(map_gen.compose(21 + (i + n) % 5, [i + 1], dice * 7 + n, n), n, "%s, %d waves" % [map_gen.IDEAS[i], n])
	var known := {}
	for k in 60:
		var three: Array = map_gen.mix(k * 37 + 5)
		check(three.size() == 3 and three[0] != three[1] and three[1] != three[2] and three[0] != three[2], "three different ideas")
		known[three] = true
		var waves := 4 + k % 6
		_check_map(map_gen.compose(21 + k % 5, three, k * 37 + 5, waves), waves, "mix %s" % str(three))
	check(known.size() > 50, "the mixes differ")
	check(map_gen.build_random(3, 77, 6) == map_gen.build_random(3, 77, 6), "the same dice give the same map")


func _check_map(m: Dictionary, waves: int, what: String) -> void:
	var bad := []
	if m.arenas.size() != waves:
		bad.append("%d arenas" % m.arenas.size())
	for p: Vector2 in [m.start] + m.path:
		var held := false
		for g: Dictionary in m.ground:
			held = held or p.x >= g.x0 - 1.0 and p.x <= g.x1 + 1.0 and absf(float(g.get("lid", g.y)) - p.y) < 3.0
		var steps: Array = m.platforms + m.movers.map(func(o: Dictionary) -> Rect2: return (o.rect as Rect2).merge(Rect2(o.rect.position + o.travel, o.rect.size)).grow(30.0))
		for q: Dictionary in m.places:
			steps += q.get("steps", []) + q.get("decks", []) + q.get("bounce", []).map(func(v: Vector2) -> Rect2: return Rect2(v - Vector2(60, 3), Vector2(120, 6)))
		steps += m.solids.map(func(r: Rect2) -> Rect2: return Rect2(r.position, Vector2(r.size.x, 1.0)))
		held = held or steps.any(func(r: Rect2) -> bool: return r.grow(3.0).has_point(p))
		if not held:
			bad.append("nothing to stand on at %s" % p)
		for r: Rect2 in m.solids:
			if r.grow(-4.0).has_point(p + Vector2(0, -40)):
				bad.append("rock at %s" % p)
	for a: Dictionary in m.arenas:
		for side: float in [-1.0, 0.0, 1.0]:
			var x: float = a.x + side * (float(a.half) - 40.0)
			if not m.ground.any(func(g: Dictionary) -> bool: return x >= g.x0 and x <= g.x1 and absf(float(g.get("lid", g.y)) - float(a.y)) < 130.0) \
					and not m.platforms.any(func(r: Rect2) -> bool: return x >= r.position.x and x <= r.end.x and absf(r.position.y - float(a.y)) < 70.0):
				bad.append("arena at %d without ground" % int(a.x))
	check(bad.is_empty(), "%s: %s" % [what, bad.slice(0, 4)])


## Starts a match of the versus mode, everyone else is a bot. Returns it when
## the fight has begun.
func _versus(mode: String, map: String, bots: int, powers := {}) -> Node:
	var vs := root.get_node("Versus")
	var data: GDScript = load("res://data/versus_data.gd")
	vs.enter()
	vs.room = {"mode": mode, "map": map, "powers": data.full_powers(), "bots": bots, "bot_level": 1, "clones": data.CLONES_ROOM.duplicate()}
	vs.room.powers.merge(powers, true)
	vs.start()
	await _frames(5)
	var m: Node = vs.match_node
	check(m != null and m.fighters.size() == bots + 1, "versus %s on %s starts with everyone" % [mode, map])
	await _until(func() -> bool: return m.fighting(), 600)
	return m


## Blocking and parrying enemies in the story, and its buttons.
func _blocking() -> void:
	print("SMOKE blocking")
	_max_out()
	var main := await _load_stage(1)
	main.director.set_physics_process(false)
	var p: Node = main.player
	for key: String in ["dodge", "armor"]:
		p.stats[key] = 0.0
	await _until(func() -> bool: return p.is_on_floor(), 200)
	p.facing = 1.0
	var hit := func(from: float) -> float:
		p._iframes = 0.0
		p.shield = 0.0
		p.hp = p.stats.max_hp
		p.take_hit(int(p.stats.max_hp * 0.1), Vector2(-from * 200.0, -120.0))
		return p.stats.max_hp - p.hp
	var open: float = hit.call(1.0)
	await _until(func() -> bool: return p.state == p.State.NORMAL, 120)
	p.facing = 1.0
	Input.action_press("guard")
	await _frames(40)
	check(p.guard.active, "holding the key blocks")
	var front: float = hit.call(1.0)
	check(open > 0.0 and front < open * 0.45 and p.state == p.State.NORMAL, "a hit from the front mostly stops at the block")
	check(p.guard.posture < 100.0, "and wears down the Haltung")
	check(absf(hit.call(-1.0) - open) < open * 0.3 and p.state == p.State.HURT, "a hit from behind goes through")
	Input.action_release("guard")
	await _until(func() -> bool: return p.state == p.State.NORMAL, 120)
	await _frames(40)
	p.facing = 1.0
	var foe: Node = load("res://scripts/enemies/enemy.gd").new()
	foe.setup("grunt", 1.0)
	foe.position = p.global_position + Vector2(80, 0)
	main.director.add_child(foe)
	foe.set_physics_process(false)
	foe.ai = foe.AI.ATTACK
	await _tap("guard", 1)
	check(hit.call(1.0) == 0.0 and foe.stunned > 0.5, "pressed right before the hit: parry, and the attacker staggers")
	foe.free()   # the shot would hit it
	await _frames(60)
	var shot: Node = load("res://scripts/enemies/enemy_projectile.gd").new()
	shot.velocity = Vector2(-300, 0)
	shot.knockback = Vector2(-200, -100)
	shot.position = p.global_position + Vector2(34, -45)
	main.fx.add_child(shot)
	p._iframes = 0.0
	p.facing = 1.0
	await _tap("guard", 6)
	check(is_instance_valid(shot) and shot.reflected and shot.velocity.x > 0.0, "a parried shot flies back")
	# Controller: L2 blocks, L3 is Wille der Wacht, also for old settings.
	var pad: GDScript = load("res://scripts/core/gamepad.gd")
	check(pad.button_of("guard") == pad.TRIGGER_L and pad.button_of("skill_5") == JOY_BUTTON_LEFT_STICK, "L2 blocks, L3 is Wille der Wacht")
	check(pad.from_old_layout({JOY_BUTTON_A: "dash", JOY_BUTTON_B: "jump"})[pad.TRIGGER_L] == "guard", "old button settings get the new places")
	check(pad.from_old_layout({JOY_BUTTON_X: "skill_5", pad.TRIGGER_L: "attack"})[JOY_BUTTON_LEFT_STICK] == "guard", "own choices stay")
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _frames(3)
	check(Input.is_action_pressed("guard"), "left trigger blocks in the story")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(3)


## The same enemy hit takes a bigger share of a clone's life than of the
## player's.
func _clones_hurt() -> void:
	print("SMOKE clones get hurt")
	_max_out()
	var main := await _load_stage(1)
	main.director.set_physics_process(false)
	var p: Node = main.player
	p.skills._summon_clones()
	await _frames(5)
	check(not p.clones.is_empty(), "clones are there")
	var share := func(who: Node) -> float:
		for key: String in ["dodge", "armor"]:
			who.stats[key] = 0.0
		who._iframes = 0.0
		who.shield = 0.0
		who.invulnerable = false
		who.hp = who.stats.max_hp
		who.take_hit(int(who.stats.max_hp * 0.1), Vector2.ZERO)
		return 1.0 - who.hp / who.stats.max_hp
	var mine: float = share.call(p)
	var theirs: float = share.call(p.clones[0])
	check(mine > 0.0 and theirs > mine * 1.4, "enemies hit clones harder than the player")


## Clones live on their energy: nothing refills it, at zero they are gone,
## and the next call takes a while.
func _clones_burn_out() -> void:
	print("SMOKE clones run out of energy")
	_max_out()
	var main := await _load_stage(1)
	main.director.set_physics_process(false)
	var p: Node = main.player
	p.energy = p.stats.max_energy
	await _tap("skill_4", 5)
	check(p.clones.size() == p.skills.clone_limit(), "the whole squad is there")
	check(float(p.skills.cooldowns.get("clones", 0.0)) > _mastery_data.CLONE_COOLDOWN - 1.0, "the next call takes a while")
	var c: Node = p.clones[0]
	var before: float = c.energy
	c.add_energy(1000.0)
	await _frames(60)
	check(c.energy < before, "a clone's energy only goes down")
	var other: Node = p.clones[1]
	c.energy = 0.1
	await _frames(20)
	check(not is_instance_valid(c) and is_instance_valid(other), "out of energy, that clone is gone")
	check(not p.clones.is_empty() and p.is_alive(), "the others stay")


## Two clones that only know the bare hit, unless the host wants more.
func _versus_clones() -> void:
	print("SMOKE versus clones")
	_max_out()
	await _load_stage(1)
	var vs := root.get_node("Versus")
	check(load("res://data/versus_data.gd").clean_clones(null) == {"count": 2, "level": 0}, "a room starts with two beginners")
	for more: bool in [false, true]:
		var m := await _versus("duel", "square", 1)
		if more:
			load("res://data/versus_data.gd").running.clones = load("res://data/versus_data.gd").clean_clones({"count": 4, "level": 2})
		var foe: Node = m.figures[101]
		foe.get_node("Brain").process_mode = Node.PROCESS_MODE_DISABLED
		foe.inp = m._idle
		var p: Node = m.main.player
		foe.global_position = p.global_position + Vector2(160, 0)
		p.skills._summon_clones()
		await _frames(3)
		check(p.clones.size() == (4 if more else 2), "as many clones as the room says")
		var brain: Node = p.clones[0].get_node("Brain")
		check(brain._can("jump") == more and brain._can("combo") == more and brain._skills().is_empty() != more, "clones can do what the room says")
		check(p.clones[0].skills.bare_clone() != more and p.skills.skilled_squad().is_empty() != more, "beginners don't share the player's skills")
		if not more:
			var hp: float = foe.hp
			var combo := false
			for t in 400:
				await _frames(1)
				for c: Node in p.clones:
					combo = combo or is_instance_valid(c) and c.state == c.State.ATTACK and c._combo_index > 0
			check(foe.hp < hp and not combo, "beginners hit, one swing at a time")
		vs.end()
		await _frames(10)
	vs.leave()


## Sets one up, plays, and the story is as it was before.
func _versus_room() -> void:
	print("SMOKE versus room")
	_max_out()
	_gs.level = 37
	_gs.save_progress()
	var prof: Dictionary = _gs.prof.duplicate()
	_gs.show_title = true
	var main := await _load_stage(4, false)
	var vs := root.get_node("Versus")
	var kept: Array = [vs.room.duplicate(true), vs.mine.duplicate(true)]
	await _frames(30)
	await _key(KEY_C)
	await _frames(15)
	await _key(KEY_V)
	check(main.menu.screen == "versus" and vs.open, "the versus screen opens from the title")
	for page: String in ["powers", "me", "room"]:
		main.menu._versus._page = page
		await _frames(3)
	vs.set_room("mode", "duel")
	check(vs.room.map in load("res://data/versus_data.gd").maps_for("duel") and vs.bot_count() == 1, "a duel has a fitting map and an opponent")
	vs.set_power("rasengan", 0)
	vs.set_power("getsuga", 50)
	vs.pick_ward("calm")
	vs.start()
	await _frames(5)
	var m: Node = vs.match_node
	check(m != null and _gs.level != 37 and not _gs.has_skill("rasengan") and _gs.prof_level("getsuga") == 50, "the powers are as the host has set them")
	check("calm" in m.main.player.guard.wards, "the chosen Wacht is worn")
	_gs.add_xp(1000)
	m.autoplay()
	await _frames(400)
	m.main._set_paused(true)
	await _frames(5)
	check(paused and m.main.menu.screen == "pause", "with bots alone the match can be paused")
	m.main._set_paused(false)
	m.stop()
	await _frames(20)
	vs.end()
	await _frames(10)
	check(current_scene.menu.screen == "versus" and vs.match_node == null, "after the match one is back in the room")
	check(_gs.level == 37 and _gs.stage == 4 and _gs.prof.hash() == prof.hash(), "the story is as it was")
	vs.leave()
	vs.room = kept[0]
	vs.mine = kept[1]
	vs._save()


## Title > friends > co-op / versus / join, and the window for the room number.
func _friends() -> void:
	print("SMOKE friends")
	_max_out()
	_gs.show_title = true
	var main := await _load_stage(4, false)
	var net := root.get_node("Net")
	var vs := root.get_node("Versus")
	var menu: Node = main.menu
	await _frames(20)
	menu._press("friends")
	await _frames(15)
	check(menu._buttons.keys() == ["coop", "versus", "join", "fr_back"], "friends has co-op, versus and join")
	menu._press("versus")
	await _frames(3)
	check(vs.open and not net.joining and net.state != net.State.OFF, "versus opens a room at once")
	check(menu._buttons.has("vs_start"), "bots don't need the room")
	menu._press("vs_back")
	check(menu.screen == "friends" and not vs.open and net.state != net.State.CONNECTING, "back closes the room")
	menu._press("coop")
	check(menu.screen == "coop" and not net.joining and net.state != net.State.OFF, "co-op opens a room")
	menu._press("coop_back")
	check(menu.screen == "friends" and net.state == net.State.OFF, "back closes the co-op room")
	await _frames(15)
	await _key(KEY_J)
	check(menu.screen == "join", "J opens the window for the room number")
	await _frames(15)
	menu._press("join_go")
	check(not menu._friends._waiting, "nothing to join without a number")
	for key: int in [KEY_A, KEY_B, KEY_7, KEY_BACKSPACE, KEY_2]:
		await _key(key)
	menu._press("join_key_K")
	check(menu._friends._code == "AB2K", "the number can be typed and tapped, got %s" % menu._friends._code)
	await _key(KEY_ENTER)
	check(net.joining, "Enter joins")
	await _until(func() -> bool: return not menu._friends._waiting, 1200)
	check(menu.screen == "join" and menu._friends._note != "" and net.state == net.State.OFF, "a failed connection is told in the window")
	# Rooms of both kinds: what the host says decides.
	net.state = net.State.ROOM
	net.spieler = 2
	net.host_id = 1
	net.partner = true
	net._add_peer(1)
	net.message.emit({"t": "vlobby", "von": 1, "r": vs.room.duplicate(true)})
	main = await _reloaded()
	check(vs.open and main.menu.screen == "versus", "the number of a versus room leads into it")
	vs.open = false
	main.menu.open("join")
	net.message.emit({"t": "welcome", "von": 1, "stage": _gs.stage, "df": "normal"})
	await _frames(5)
	check(main.menu.screen == "" and main.mode == main.GameMode.PLAYING, "the number of a co-op room starts the game")
	net.leave()
	await _frames(5)
	root.get_node("Net").error_text = ""


## Block, parry, Wachten, breaking free.
func _versus_defence() -> void:
	print("SMOKE versus defence")
	_max_out()
	await _load_stage(1)
	var m := await _versus("duel", "square", 1)
	var p: Node = m.main.player
	var foe: Node = m.figures[101]
	foe.get_node("Brain").process_mode = Node.PROCESS_MODE_DISABLED
	foe.inp = m._idle
	p.guard.wards = ["blade", "mirror"]
	await _until(func() -> bool: return p.is_on_floor(), 200)
	p.facing = 1.0
	var hit := func(kind: String, side: float, share := 0.1) -> Dictionary:
		p.hp = p.stats.max_hp
		p._iframes = 0.0
		p.state = p.State.NORMAL
		return p.guard.receive({"g": "skill", "f": kind, "s": share, "kx": 0.0, "ky": 0.0, "x": p.global_position.x + side * 80.0, "st": 0.1})
	check(hit.call("", 1.0).r == "hit", "without a block a hit lands")
	await _frames(60)
	Input.action_press("guard")
	await _frames(4)
	check(hit.call("", 1.0).r == "parry", "a block at the last moment is a parry")
	await _frames(40)
	check(p.guard.active, "holding the key blocks")
	var r: Dictionary = hit.call("", 1.0)
	check(r.r == "block" and r.d < 50 and r.d > 0, "a block takes most of a hit")
	check(hit.call("", -1.0).r == "hit", "a block does not cover the back")
	await _frames(60)
	check(hit.call("getsuga", 1.0).r == "ward" and hit.call("rasengan", 1.0).r == "block", "a Wacht stops its skill and no other")
	var broke := false
	for i in 8:
		broke = broke or hit.call("", 1.0).r == "break"
	check(broke and not p.guard.active, "the Haltung breaks under many hits")
	Input.action_release("guard")
	await _until(func() -> bool: return not p.guard.helpless(), 200)
	p.guard.wards = ["calm", "root"]
	p.guard.effect("stun", 0.5, Vector2.ZERO, "haoshoku")
	check(p.state != p.State.HURT, "Ruhiger Geist can't be stunned by Wille der Wacht")
	p.guard._free = 0.0
	p.overdrive = 100.0
	hit.call("", -1.0)
	p.guard.effect("stun", 0.5, Vector2.ZERO, "")
	await _tap("guard", 1)
	check(p.state == p.State.NORMAL and p.overdrive < 90.0, "one can break free of a combo")
	# A fall, and the next round.
	await _frames(60)
	hit.call("", -1.0, 0.8)
	for i in 6:
		p._iframes = 0.0
		p.guard.receive({"g": "skill", "f": "", "s": 0.8, "kx": 0.0, "ky": 0.0, "x": p.global_position.x - 80.0, "st": 0.0})
	check(not p.is_alive(), "life can run out")
	await _frames(5)
	check(m.phase == "pause" and m.fighters[101].wins == 1, "the opponent wins the round")
	await _until(func() -> bool: return m.fighting(), 600)
	check(p.is_alive() and p.hp == p.stats.max_hp and m.round_no == 2, "the next round starts fresh")
	root.get_node("Versus").end()
	await _frames(10)
	root.get_node("Versus").leave()


## All four modes with bots alone, to their end.
func _versus_modes() -> void:
	print("SMOKE versus modes")
	_max_out()
	await _load_stage(1)
	for a: Array in [["duel", "storm", 1], ["all", "bells", 11], ["fires", "fleet", 7], ["last", "tree", 5]]:
		var m := await _versus(a[0], a[1], a[2])
		m.autoplay()
		await _frames(420)
		if is_instance_valid(m) and m.fighting():
			if a[0] == "fires":
				check(m.team_points[0] + m.team_points[1] > 0.0, "fires bring points")
			m.clock = 10000.0   # time is up
			if a[0] == "duel":
				m.fighters[1].wins = 2
				m.fighters[101].wins = 2
				m.figures[1].hp = 900.0
				m.figures[101].hp = 100.0
			await _until(func() -> bool: return m.phase == "end", 1200)
		check(m.phase == "end", "versus %s comes to an end" % a[0])
		await _frames(30)
		root.get_node("Versus").end()
		await _frames(10)
	root.get_node("Versus").leave()


## Every map: one starts on the ground, inside, and the bots get along.
func _versus_maps() -> void:
	print("SMOKE versus maps")
	_max_out()
	await _load_stage(1)
	for map: String in load("res://data/versus_maps.gd").MAPS:
		var m := await _versus("all", map, 3)
		var gen: GDScript = load("res://data/map_gen.gd")
		for at: Vector2 in m._lay.spawns:
			check(at.x > 0.0 and at.x < gen.current.length and absf(gen.floor_at(at.x, at.y - 40.0) - at.y) < 6.0, "%s: a start at %s stands on the ground" % [map, at])
		m.autoplay()
		var from: Vector2 = m.main.player.global_position
		var way := 0.0
		for i in 30:
			await _frames(10)
			way += m.main.player.global_position.distance_to(from)
			from = m.main.player.global_position
		check(way > 100.0, "%s: the fighters move" % map)
		root.get_node("Versus").end()
		await _frames(10)
	root.get_node("Versus").leave()


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Every character of the translations is in the game's own fonts (the web
## build has no others). What is missing: tools/fonts/make_chinese_font.py.
func _characters() -> void:
	var fonts: Array = [ThemeDB.fallback_font] + ThemeDB.fallback_font.fallbacks
	for locale: String in _lang.NAMES:
		var text: String = _lang.NAMES[locale]
		if locale != "de":
			var po: Translation = load("res://locale/%s.po" % locale)
			text += "".join(po.get_translated_message_list())
		var missing := {}
		for c in text:
			if c > " " and not fonts.any(func(f: Font) -> bool: return f.has_char(c.unicode_at(0))):
				missing[c] = true
		check(missing.is_empty(), "%s: characters without a font: %s" % [locale, "".join(missing.keys())])


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("SMOKE FAIL: ", what)


## Everything learned, every mastery at 100, all evolutions fused.
func _max_out() -> void:
	_gs.reset()
	_gs.show_title = false
	_gs.level = 150
	_gs.difficulty = "normal"
	_gs.skills = _skill_data.SKILLS.keys()
	for id: String in _weave_data.STRANDS:
		_gs.prof[id] = _mastery_data.prof_xp_total(100)
	var evos: Array = _gs.learned_evolutions()
	check(evos.size() == _skill_data.MODES.size(), "all evolutions are learned")
	check(_gs.set_evolution(_gs.evo_key(evos.slice(0, 2))), "two evolutions fuse")
	check(_gs.set_evolution(_gs.evo_key(evos)), "all evolutions fuse")


func _load_stage(stage: int, skip_title := true) -> Node:
	_release_all()
	Engine.time_scale = 1.0
	paused = false
	_gs.stage = stage
	_gs.best_stage = maxi(_gs.best_stage, stage)
	if skip_title:
		_gs.show_title = false
	change_scene_to_file(MAIN)
	await process_frame
	await process_frame
	await _frames(5)
	check(current_scene != null and current_scene.name == "Main", "stage %d loads" % stage)
	return current_scene


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		if _godmode and current_scene and is_instance_valid(current_scene.get("player")):
			var p: Node = current_scene.player
			p.hp = p.stats.max_hp
			p.energy = p.stats.max_energy


## Waits until `done` is true. false = it never was within `limit` frames.
func _until(done: Callable, limit: int) -> bool:
	for i in limit:
		if done.call():
			return true
		await _frames(1)
	return done.call()


func _tap(action: String, wait: int) -> void:
	Input.action_press(action)
	await _frames(3)
	Input.action_release(action)
	await _frames(wait)


## Taps again if the first tap came to nothing (e.g. in the middle of a hit).
func _tap_until(action: String, done: Callable) -> void:
	for i in 5:
		if done.call():
			return
		await _tap(action, 60)


## Plays like someone hammering the buttons: combo, jumps, dashes, skills,
## turning towards the nearest enemy.
func _mash(main: Node, frames: int) -> void:
	var actions := ["attack", "attack", "jump", "attack", "dash", "attack", "skill_1", "attack",
		"skill_3", "jump", "jump", "skill_5", "attack", "skill_4", "fly_down", "switch_style",
		"attack", "ultimate", "fly_up", "attack", "skill_2"]
	var i := 0
	var left := frames
	while left > 0:
		if not is_instance_valid(main) or not is_instance_valid(main.player):
			return
		var dir := "move_right"
		var target: Node = _nearest_enemy(main)
		if target and target.global_position.x < main.player.global_position.x:
			dir = "move_left"
		Input.action_press(dir)
		await _tap(actions[i % actions.size()], 7)
		Input.action_release(dir)
		i += 1
		left -= 10
	_release_all()


func _nearest_enemy(main: Node) -> Node:
	var best: Node = null
	for e: Node in get_nodes_in_group("enemies"):
		if e.ai == e.AI.DEAD:
			continue
		if best == null or absf(e.global_position.x - main.player.global_position.x) < absf(best.global_position.x - main.player.global_position.x):
			best = e
	return best


## Everybody who is close enough to be there, the boss excepted.
func _kill_all(_director: Node) -> void:
	for e: Node in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.type_key != "boss":
			e.stunned = 0.0
			for i in 3:
				if is_instance_valid(e) and e.ai != e.AI.DEAD:
					e.take_hit(999999, Vector2.ZERO, false)


## Takes all enemies off the map; nobody new comes.
func _alone(main: Node) -> void:
	main.director.groups.clear()
	for e: Node in main.director._alive.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	main.director._alive.clear()


## As if these groups were beaten.
func _beat(main: Node, which: Array) -> void:
	for i: int in which:
		for e: Node in main.director.groups._members[i]:
			e.queue_free()
		main.director.groups._members[i].clear()
		main.director.net_beaten(i)


## Puts the player where wave i is fought, with the waves before it won.
func _to_wave(main: Node, i: int) -> void:
	var map_gen: GDScript = load("res://data/map_gen.gd")
	var a: Dictionary = map_gen.current.arenas[i]
	await _frames(3)   # everybody is on the map
	_beat(main, range(i))
	# Some ground only arrives now (a ship that comes alongside).
	for t in 260:
		main.player.global_position = Vector2(float(a.x) + 10.0, float(a.y) - 4.0)
		main.player.velocity = Vector2.ZERO
		await _frames(1)
		if main.player.is_on_floor():
			break


func _release_all() -> void:
	for action: String in ["move_left", "move_right", "jump", "fly_up", "fly_down", "dash", "attack",
			"ultimate", "switch_style", "clones_dismiss"] + SKILL_ACTIONS:
		Input.action_release(action)
