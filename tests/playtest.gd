extends SceneTree
## Balance test: a bot plays the game from a fresh save, stage after stage,
## and prints one line of JSON per try ("PLAY {...}"). It never cheats in a
## fight: it uses the buttons a player has, reacts late, misses dodges, dies
## and tries again with the XP it kept. Only the way between two arenas is
## skipped (the travel time still counts and refills energy).
##
## Run many of them with tests/run_playtest.sh, which also sums them up
## (tests/playtest_report.py). Settings come from the environment:
##   BOT_BUILD   sword | fist | energy | mixed: which buttons it uses.
##               solo = sword and crescent only, no clones, beams or cores
##   BOT_SKILL   0..1    0 = beginner, 1 = very good (reaction, dodging)
##   BOT_SEED    number  same seed = same dice
##   BOT_FROM / BOT_TO   first and last stage
##   BOT_DIFFICULTY  easy | normal | hard | merciless
##   BOT_KEEP    1 = go on with the save that is there instead of a fresh one
##   BOT_TRIES   gives up on a stage after so many deaths
##
## Like in smoke.gd: no class_name of the game in the type hints, this
## script compiles before the autoloads exist.

const MAIN := "res://scenes/main.tscn"
const FPS := 60.0
## Longest try (game seconds) before it counts as stuck.
const TRY_LIMIT := 900.0
const SKILL_KEYS := {"getsuga": "skill_1", "kamehameha": "skill_2", "rasengan": "skill_3", "clones": "skill_4", "haoshoku": "skill_5"}
var _started := false
var _gs: Node
var _skill_data: GDScript
var _stage_data: GDScript
var _weave_data: GDScript
var _seal_data: GDScript
var _vin: Object

var _build := "mixed"
var _skill := 0.5

# --- the bot's mind ---
var _think := 0.0
var _move := 0.0
var _aim := 0.0
var _taps := {}
var _holds := {}
var _charge := -1.0
var _charge_key := "skill_2"
var _hold_beam := 0.0
var _seen := {}          # attack -> [time to react, react at all]
var _time := 0.0

# --- the current try ---
var _taken := 0.0
var _dealt := 0.0
var _kills_by := ""


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _env(key: String, fallback: String) -> String:
	var v := OS.get_environment(key)
	return v if v != "" else fallback


func _run() -> void:
	_gs = root.get_node("GameState")
	_skill_data = load("res://data/skill_data.gd")
	_stage_data = load("res://data/stage_data.gd")
	_weave_data = load("res://data/weave_data.gd")
	_seal_data = load("res://data/seal_data.gd")
	root.get_node("Sfx").muted = true
	_build = _env("BOT_BUILD", "mixed")
	_skill = float(_env("BOT_SKILL", "0.5"))
	seed(int(_env("BOT_SEED", "1")) * 7919 + hash(_build))
	var from := int(_env("BOT_FROM", "1"))
	var to := int(_env("BOT_TO", "25"))
	var tries := int(_env("BOT_TRIES", "15"))
	if _env("BOT_KEEP", "") == "":
		_gs.reset()
		_gs.set_difficulty(_env("BOT_DIFFICULTY", "normal"))
		_gs.style = "fist" if _build == "fist" else "sword"
	_gs.show_title = false
	_gs.stage = from
	_gs.best_stage = from
	# No freeze frames: they follow the real clock, not the game's.
	root.get_node("GameFeel").quiet = 1
	while _gs.stage <= to:
		var won := false
		for n in range(1, tries + 1):
			won = await _play_stage(n)
			if won:
				break
			_gs.new_run(_gs.stage)   # "Ab Stage N": level and tree stay
		if not won:
			print("PLAY ", JSON.stringify({"build": _build, "skill": _skill, "stage": _gs.stage, "end": "wall"}))
			break
		_gs.next_stage()
	quit(0)


# ---------------------------------------------------------------------------
# One try at a stage
# ---------------------------------------------------------------------------

func _play_stage(attempt: int) -> bool:
	Engine.time_scale = 1.0
	paused = false
	change_scene_to_file(MAIN)
	await process_frame
	await process_frame
	var main := current_scene
	_vin = load("res://scripts/player/clone_brain.gd").VirtualInput.new()
	var player: Node = main.player
	player.inp = _vin
	_reset_mind()
	_taken = 0.0
	_dealt = 0.0
	player.damaged.connect(func(n: int) -> void: _taken += n)
	player.hit_landed.connect(func(_t: Node, n: int, _c: bool) -> void: _dealt += n)
	_choose()
	player.hp = player.stats.max_hp
	player.energy = player.stats.max_energy
	var director: Node = main.director
	var waves: Array = director._layout.waves
	var level_in: int = _gs.level
	var t := 0.0
	var travel := 0.0
	var boss_t := 0.0
	var held_t := 0.0        # the boss can't act: stunned, pushed, flinching
	var wave_hp := []        # HP share after every fight
	var in_arena := false
	var end := "stuck"
	while t < TRY_LIMIT:
		await physics_frame
		if not is_instance_valid(main) or not is_instance_valid(player):
			break
		t += 1.0 / FPS
		_time = t
		if main.mode == main.GameMode.VICTORY:
			end = "win"
			break
		if not player.is_alive():
			end = "dead"
			break
		if is_instance_valid(main.hud.boss):
			boss_t += 1.0 / FPS
			var b: Node = main.hud.boss
			if b._stun_ok > 0.0 or b._push_t > 0.0 or b.ai == b.AI.HURT:
				held_t += 1.0 / FPS
		var fight: bool = director.fighting()
		if in_arena and not fight:
			wave_hp.append(snappedf(player.hp / player.stats.max_hp, 0.01))
			_choose()
		in_arena = fight
		if not in_arena:
			var goal := _next_goal(director)
			# Let the orbs arrive and the skills cool down, then go on.
			if fmod(t, 1.5) < 1.0 / FPS or t < 0.1:
				travel += _travel(player, goal)
			_vin.set_held({})
			continue
		_play(main, player, 1.0 / FPS)
	var boss: Node = main.hud.boss if is_instance_valid(main) else null
	print("PLAY ", JSON.stringify({
		"build": _build, "skill": _skill, "seed": int(_env("BOT_SEED", "1")), "stage": _gs.stage, "try": attempt, "end": end,
		"time": roundi(t + travel), "boss_time": roundi(boss_t), "held": snappedf(held_t / maxf(boss_t, 0.1), 0.01),
		"wave": director.groups.met.size(), "waves": waves.size(),
		"bar": boss.bar_i + 1 if is_instance_valid(boss) else 0, "bars": boss.bars.size() if is_instance_valid(boss) else 0,
		"level_in": level_in, "level": _gs.level, "max_hp": roundi(player.stats.max_hp), "taken": roundi(_taken), "dealt": roundi(_dealt),
		"wave_hp": wave_hp, "killer": _killer(director, player) if end == "dead" else "",
		"skills": _gs.learned_actives(), "evolution": _gs.evolution, "prof": _profs(),
	}))
	if end == "win":
		# The orbs of the boss still fly to the player.
		for i in 150:
			await physics_frame
		_choose()
	Engine.time_scale = 1.0
	return end == "win"


## It leaves nobody behind: the next group that still stands, then the boss.
func _next_goal(director: Node) -> Vector2:
	for i in director.groups._members.size():
		if director._layout.arenas[i].must and not director.open_groups().has(i):
			continue
		if director._layout.arenas[i].has("late"):
			if not load("res://data/map_gen.gd").won.has(i):
				return Vector2(director._layout.arenas[i].x, director._layout.arenas[i].y)
			continue
		for e: Node in director.groups._members[i]:
			return e.home if not e.awake else e.global_position
	return director.goal()


## Jumps to the next group; returns the seconds the way would have taken.
func _travel(player: Node, goal: Vector2) -> float:
	var way: float = minf(4000.0, absf(goal.x - player.global_position.x) + absf(goal.y - player.global_position.y))
	var secs: float = way / (340.0 * player.stat("move_speed_mult")) * 1.25
	player.add_energy(secs * player.stats.energy_regen * player.stat("energy_regen_mult"))
	player.global_position = goal + Vector2(10.0, -4.0)
	player.velocity = Vector2.ZERO
	return secs


func _killer(director: Node, player: Node) -> String:
	var best := "?"
	var best_d := INF
	for e: Node in get_nodes_in_group("enemies"):
		if e.awake:
			var d: float = e.global_position.distance_to(player.global_position)
			if e.type_key == "boss":
				return String(e.def.id)
			if d < best_d:
				best_d = d
				best = e.type_key + ("!" if e.elite else "")
	return best


func _profs() -> Dictionary:
	var out := {}
	for id: String in _gs.prof:
		out[id] = _gs.prof_level(id)
	return out


# ---------------------------------------------------------------------------
# Skilltree: the bot has nothing to buy, only to choose
# ---------------------------------------------------------------------------

func _choose() -> void:
	var skills: Array = _gs.learned_actives()
	if _build != "solo" and _gs.skill_fusion(0).is_empty():
		for i in _weave_data.CROSSINGS.size():
			var c: Array = _weave_data.CROSSINGS[i]
			var pair := [_weave_data.STRANDS[c[0]], _weave_data.STRANDS[c[1]]]
			if pair.all(skills.has) and _gs.set_skill_fusion(0, pair):
				break
	var want: String = {"sword": "bankai", "solo": "bankai", "fist": "gear", "energy": "super_saiyan"}.get(_build, "")
	if want in _gs.learned_evolutions():
		_gs.set_evolution(want)


# ---------------------------------------------------------------------------
# Fighting
# ---------------------------------------------------------------------------

func _reset_mind() -> void:
	_think = 0.0
	_move = 0.0
	_aim = 0.0
	_taps.clear()
	_holds.clear()
	_charge = -1.0
	_hold_beam = 0.0
	_seen.clear()


func _play(main: Node, player: Node, delta: float) -> void:
	_watch(main, player)
	_think -= delta
	if _think <= 0.0:
		_think = lerpf(0.22, 0.08, _skill) * randf_range(0.8, 1.3)
		_decide(main, player)
	# Buttons of this frame.
	var now := {}
	if _move != 0.0:
		now["move_right" if _move > 0.0 else "move_left"] = true
	if _aim != 0.0:
		now["fly_up" if _aim > 0.0 else "fly_down"] = true
	for a: String in _holds.keys():
		_holds[a] -= delta
		if _holds[a] <= 0.0:
			_holds.erase(a)
		else:
			now[a] = true
	if _charge >= 0.0:
		_charge -= delta
		if _charge > 0.0:
			now[_charge_key] = true
		else:
			# Let go for a moment, then hold the beam.
			_charge = -1.0
			if _hold_beam > 0.0:
				_holds["beam_gap"] = 0.08
	elif _hold_beam > 0.0 and not _holds.has("beam_gap"):
		_hold_beam -= delta
		if player.skills.beam_on:
			now["skill_2"] = true
		else:
			_hold_beam = 0.0
	for a: String in _taps:
		if not _vin.held.has(a):
			now[a] = true
	_taps.clear()
	_vin.set_held(now)


func _enemies(main: Node) -> Array:
	return get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return e.awake and e.ai != e.AI.DEAD and e.global_position.distance_to(main.player.global_position) < 1100.0)


## Sees attacks coming. Every attack is noticed once: after a reaction time
## the bot jumps or dashes, or it missed it (BOT_SKILL).
func _watch(main: Node, player: Node) -> void:
	var pos: Vector2 = player.global_position
	var react := lerpf(0.34, 0.18, _skill)
	var sharp := lerpf(0.3, 0.85, _skill)
	for e: Node in _enemies(main):
		var key: int = e.get_instance_id()
		if e.ai != e.AI.WINDUP and e.ai != e.AI.ATTACK:
			_seen.erase(key)
			continue
		var d: Vector2 = pos - e.global_position
		var close: float = 230.0 if e.type_key == "boss" else 60.0 + minf(float(e.data.attack_range), 110.0)
		if absf(d.x) > close or absf(d.y) > 190.0:
			continue
		if not _seen.has(key):
			_seen[key] = [_time + react * randf_range(0.8, 1.4), randf() < sharp]
		elif _seen[key][1] and _time >= _seen[key][0]:
			_seen[key][1] = false
			_evade(player, signf(d.x) if d.x != 0.0 else 1.0)
	for p: Node in get_nodes_in_group("enemy_projectiles"):
		if p.reflected:
			continue
		var to: Vector2 = pos + Vector2(0, -44) - p.global_position
		if to.length() > 230.0 or p.velocity.dot(to) <= 0.0:
			continue
		var key: int = p.get_instance_id()
		if _seen.has(key):
			continue
		_seen[key] = [0.0, false]
		if randf() < sharp:
			if player.is_on_floor() and absf(p.velocity.y) < 140.0:
				_holds["jump"] = 0.25
			else:
				_evade(player, -signf(p.velocity.x) if p.velocity.x != 0.0 else 1.0)


## Away from the attack: a dash if it is ready, else a jump.
func _evade(player: Node, away: float) -> void:
	_charge = -1.0
	if player._dash_cooldown <= 0.0:
		_move = away
		_taps["dash"] = true
		_think = 0.12
	elif player.is_on_floor():
		_holds["jump"] = 0.3


func _pick(main: Node, player: Node) -> Node:
	var best: Node = null
	var best_s := INF
	for e: Node in _enemies(main):
		if e.hurtbox_rect().position.y > 50000.0:
			continue   # under the sand
		var d: Vector2 = e.global_position - player.global_position
		var s := absf(d.x) + 0.8 * absf(d.y) + (250.0 if e.type_key == "boss" and _enemies(main).size() > 1 else 0.0)
		if s < best_s:
			best_s = s
			best = e
	return best


func _decide(main: Node, player: Node) -> void:
	if _charge < 0.0 and _hold_beam <= 0.0:
		_aim = 0.0
	var target := _pick(main, player)
	if target == null:
		_move = 0.0
		return
	var box: Rect2 = target.hurtbox_rect()
	var d: Vector2 = box.get_center() - (player.global_position + Vector2(0, -44))
	var adx := absf(d.x)
	var gap := maxf(0.0, adx - box.size.x * 0.5)
	var facing_ok: bool = adx < 14.0 or signf(d.x) == player.facing
	if _charge >= 0.0 or _hold_beam > 0.0:
		_move = 0.0 if facing_ok else signf(d.x)
		return
	if player.state == player.State.HURT:
		return
	var sk: Node = player.skills
	if player.overdrive >= 100.0 and sk.mode == "" and _gs.evolution != "" and not sk.free_forms().is_empty():
		_taps["ultimate"] = true
		return
	if _use_skill(main, player, d, gap, facing_ok):
		return
	# A sealed style (SealData): the other one, if that works.
	if _seal_data.locked(player.my_style()):
		if not _seal_data.no_swings():
			_taps["switch_style"] = true
			return
	# Mixed build: trains both styles, one per wave.
	elif _build == "mixed" and not _seal_data.locked("sword") and not _seal_data.locked("fist") and (main.director.groups.met.size() % 2 == 1) == player.is_fist():
		_taps["switch_style"] = true
		return
	var move: Dictionary = player._combo()[0]
	var style_reach: float = player.fist_reach() if player.is_fist() else (1.5 if _gs.linked("light_blade") else 1.0)
	var reach: float = float(move.hitbox.x) * player.stat("reach_mult") * style_reach
	_move = signf(d.x) if gap > reach * 0.75 or not facing_ok else 0.0
	if _seal_data.no_swings():   # only shots count: keep away
		_move = -signf(d.x) if gap < 190.0 else (signf(d.x) if gap > 420.0 or not facing_ok else 0.0)
		return
	var up := -d.y - box.size.y * 0.5
	if up > 45.0 and adx < 260.0:
		if player.is_on_floor():
			_holds["jump"] = 0.32
		elif player.velocity.y > -60.0 and not _holds.has("jump"):
			_holds["jump"] = 0.25
	elif d.y > 110.0 and adx < 260.0 and player.is_on_floor():
		_aim = -1.0   # down through the platform
	if gap <= reach and facing_ok and up < 60.0 and d.y - box.size.y * 0.5 < 60.0:
		_taps["attack"] = true


## Fires what the build likes. true = a button was used.
func _use_skill(main: Node, player: Node, d: Vector2, gap: float, facing_ok: bool) -> bool:
	if player.state != player.State.NORMAL and player.state != player.State.ATTACK:
		return false
	var near := 0
	for e: Node in _enemies(main):
		if e.global_position.distance_to(player.global_position) < 220.0:
			near += 1
	var order: Array = {
		"sword": ["clones", "getsuga", "haoshoku", "kamehameha", "rasengan"],
		"fist": ["clones", "haoshoku", "rasengan", "getsuga", "kamehameha"],
		"solo": ["getsuga", "haoshoku"],
		"energy": ["clones", "kamehameha", "haoshoku", "getsuga", "rasengan"],
		"mixed": ["clones", "kamehameha", "rasengan", "getsuga", "haoshoku"],
	}[_build]
	if not _gs.skill_fusion(0).is_empty() and not _gs.skill_fusion(0).any(_seal_data.locked) and _ready_to(player, "fusion_0") and gap < 450.0 and absf(d.y) < 80.0 and facing_ok \
			and player.energy > _skill_data.fusion_energy(_gs.skill_fusion(0)):
		_taps["skill_6"] = true
		return true
	for id: String in order:
		if not _gs.has_skill(id) or not _ready_to(player, id) or _seal_data.locked(id):
			continue
		var cost: float = float(_skill_data.SKILLS[id].cost) * _gs.energy_cost_mult()
		if player.energy < cost and not player.skills.has_mode("super_saiyan"):
			continue
		match id:
			"clones":
				if player.skills._live_clones() == 0:
					_taps["skill_4"] = true
					return true
			"haoshoku":
				if near >= 2:
					_taps["skill_5"] = true
					return true
			_:
				if gap > 480.0 or not facing_ok:
					continue
				var steep := absf(d.y) > 80.0
				if steep and absf(d.x) > absf(d.y) * 2.2:
					continue
				if steep:
					_aim = -signf(d.y)
					_move = signf(d.x) if absf(d.x) > absf(d.y) * 0.45 else 0.0
				_charge_key = SKILL_KEYS[id]
				if id != "kamehameha":
					# Weak when tapped: charge unless somebody stands close.
					_charge = lerpf(0.4, 1.2, _skill) * randf_range(0.8, 1.2) if gap > 90.0 else 0.05
					_move = 0.0 if not steep else _move
					return true
				# Charge only with some room; hold the beam while energy lasts.
				if player.skills._can_afford_beam() and gap > 90.0:
					_charge = lerpf(0.6, 1.2, _skill) * randf_range(0.8, 1.2)
					_hold_beam = 2.5
				elif player.skills._can_afford_beam() and not _seal_data.no_swings():
					continue
				else:
					_charge = 0.05
				_move = 0.0
				return true
	return false


func _ready_to(player: Node, key: String) -> bool:
	return float(player.skills.cooldowns.get(key, 0.0)) <= 0.0
