extends "res://scripts/player/clone_brain.gd"
## Plays a fighter nobody else plays. It presses the same buttons as a player
## (clone_brain.gd), and on top of what a clone can it blocks, parries, breaks
## free, transforms and knows what the mode is about.

const V := preload("res://data/versus_data.gd")
## Smarts by the level the host has chosen (Versus.BOT_LEVELS).
const SMARTS := [0.3, 0.65, 0.95]

var match_node

var _mine: Array = []        # own buttons, looked up once
var _seen := {}              # attack -> already decided what to do about it
var _wander := 0.0
var _wander_x := 0.0
var _drop_wait_t := 0.0


func _refresh_level() -> void:
	lvl = 100
	smarts = SMARTS[clampi(int(V.running.get("bot_level", 1)), 0, SMARTS.size() - 1)]


func _can(_ability: String) -> bool:
	return true


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(clone):
		return
	_t += delta
	if not match_node.fighting() or not clone.is_alive():
		_move = 0.0
		_fly = 0.0
		_taps.clear()
		_holds.clear()
		_charge_left = -1.0
		vin.set_held({})
		return
	_think -= delta
	_wander -= delta
	_drop_wait_t -= delta
	_defend()
	if _think <= 0.0:
		_think = lerpf(0.4, 0.09, smarts) * randf_range(0.8, 1.25)
		_decide(null)
	_track_stuck(delta)
	_feed(delta)


func _decide(_owner: Variant) -> void:
	if _charge_left < 0.0:
		_aim_v = 0.0
	if _charge_left >= 0.0:
		if is_instance_valid(target):
			_face(target)
		return
	if _holds.has("guard"):
		_move = 0.0
		return
	if randf() < 0.15 * (1.0 - smarts):
		_move = 0.0
		return
	target = _pick_target(null)
	var goal := _goal()
	var here: Vector2 = clone.global_position
	if goal.is_finite():
		var close: bool = is_instance_valid(target) and target.global_position.distance_to(here) < 260.0
		if not close:
			_walk_to(goal)
			return
	if target == null:
		_walk_to(goal if goal.is_finite() else _somewhere())
		return
	if clone.overdrive < 100.0 and randf() < 0.04 and _enough("clones") and clone.skills.mode == "":
		_tap(_button("clones"))
	_engage(target, null)
	# Someone deeper than us on a platform we stand on: down through it.
	if target.global_position.y - here.y > 70.0 and absf(target.global_position.x - here.x) < 260.0 and _drop_wait_t <= 0.0 and clone.can_drop():
		_drop_wait_t = 0.5
		_tap("fly_down")


func _button(skill: String) -> String:
	for b: Array in SkillData.SKILL_BUTTONS:
		if b[1] == skill:
			return b[0]
	return ""


func _enough(skill: String) -> bool:
	return GameState.has_skill(skill) and _ready_to(skill) and clone.energy >= float(SkillData.SKILLS[skill].get("cost", 20.0)) and clone.skills._live_clones() < clone.skills.clone_limit()


func _pick_target(_owner: Variant) -> Node:
	var best: Node = null
	var best_s := INF
	for e in _enemies():
		var d: Vector2 = e.global_position - clone.global_position
		var s := absf(d.x) + absf(d.y) * 0.8
		if e.figure.is_clone:
			s += 420.0 if clone.guard.has_ward("clear") else 60.0
		s -= 160.0 * smarts * (1.0 - e.hp / maxf(1.0, e.max_hp))
		if e == target:
			s -= 90.0
		if s < best_s:
			best_s = s
			best = e
	return best


## Where the mode wants us, INF = just fight.
func _goal() -> Vector2:
	var here: Vector2 = clone.global_position
	if match_node.mode() == "last":
		var r: Vector2 = match_node.rift(match_node.clock + 7.0)
		if here.x < r.x + 80.0 or here.x > r.y - 80.0:
			var x := clampf(here.x, minf(r.x + 200.0, (r.x + r.y) * 0.5), maxf(r.y - 200.0, (r.x + r.y) * 0.5))
			return Vector2(x, MapGen.floor_at(x, here.y))
	if match_node.mode() != "fires":
		return Vector2.INF
	var team: int = match_node.fighters[clone.fighter].team
	var best := Vector2.INF
	var best_s := INF
	for i in match_node.fires.size():
		var f: Array = match_node.fires[i]
		if f[0] == team and absf(f[1]) >= 1.0:
			continue
		var at: Vector2 = match_node.arena.fire_at(i)
		if at.y > 100.0 and not MapGen.current.pools.is_empty():
			continue   # its ship is under water
		# Not everyone to the same one.
		var s := here.distance_to(at) + float((clone.fighter * 7 + i * 3) % 5) * 260.0
		if s < best_s:
			best_s = s
			best = at
	if best.is_finite() and best.distance_to(here) < 70.0:
		return here   # stay and hold it
	return best


func _somewhere() -> Vector2:
	if _wander <= 0.0:
		_wander = randf_range(2.0, 4.0)
		var s: Vector2 = MapGen.current.spawns.pick_random()
		_wander_x = s.x
	return Vector2(_wander_x, MapGen.floor_at(_wander_x, clone.global_position.y))


func _walk_to(at: Vector2) -> void:
	var d: Vector2 = at - clone.global_position
	_move = signf(d.x) if absf(d.x) > 34.0 else 0.0
	_vertical(d.y, absf(d.x), false)
	if not clone.flying and clone.is_on_floor() and _pit_ahead():
		_hold("jump", 0.32)
	if absf(d.x) > 700.0 and _move != 0.0 and randf() < 0.12:
		_tap("dash")


func _pit_ahead() -> bool:
	var x: float = clone.global_position.x + _move * 90.0
	return _move != 0.0 and not is_finite(MapGen.ground_at(x, clone.global_position.y - 40.0))


func _engage(e: Node, _owner: Variant) -> void:
	var d: Vector2 = e.global_position - clone.global_position
	var reach := _melee_reach()
	var low: bool = clone.hp < clone.stats.max_hp * 0.25
	if _use_skill(e, d.x, d.y):
		return
	if low and smarts >= 0.6 and absf(d.x) < 240.0 and randf() < 0.3:
		_move = -signf(d.x)
		_tap("dash")
		return
	if absf(d.x) > reach * 0.8:
		_move = signf(d.x)
		if absf(d.x) > 260.0 and absf(d.x) < 700.0 and randf() < 0.1 + 0.15 * smarts:
			_tap("dash")
	else:
		_move = 0.0
		_face(e)
	_vertical(d.y, absf(d.x), false)
	if not clone.flying and clone.is_on_floor() and _pit_ahead():
		_hold("jump", 0.32)
	if absf(d.x) <= reach and absf(d.y) < 90.0 and _facing_ok(d.x):
		_tap("attack")


# ---------------------------------------------------------------------------
# Defence
# ---------------------------------------------------------------------------

## Looks at every attack once and decides: parry, block, dodge or miss it.
func _defend() -> void:
	if clone.state == clone.State.HURT:
		if clone.overdrive >= V.BREAK_FREE_COST and clone.hp < clone.stats.max_hp * 0.6 and randf() < 0.02 * smarts:
			_tap("guard")
		return
	if clone.state != clone.State.NORMAL and clone.state != clone.State.ATTACK:
		return
	var here: Vector2 = clone.global_position
	for e in _enemies():
		var f = e.figure
		var d: Vector2 = here - f.global_position
		if f.state == f.State.ATTACK and absf(d.x) < 150.0 and absf(d.y) < 100.0 and signf(d.x) == signf(f.facing):
			_answer("%d:%d" % [e.get_instance_id(), f._combo_index], 0.42, d.x, 0.9)
		elif f.skills.charge_t > 0.25 and absf(d.y) < 160.0 and absf(d.x) < 900.0:
			_answer("%d:beam" % e.get_instance_id(), 0.9, d.x, 2.5)
	for n in match_node.main.fx.get_children():
		if not ("player" in n) or n.player == clone:
			continue
		var v: Vector2 = n.velocity if "velocity" in n else (n.dir * n.speed if "dir" in n else Vector2.ZERO)
		if v == Vector2.ZERO:
			continue
		if n.player != null and match_node.same_side(n.player.fighter, clone.fighter):
			continue
		var to: Vector2 = here + Vector2(0, -44) - n.global_position
		if to.length() < 230.0 and v.dot(to) > 0.0:
			_answer(str(n.get_instance_id()), 0.55, to.x, 3.0)


## from: which side it comes from (sign), again: seconds until the same attack
## may be answered once more.
func _answer(key: String, block_time: float, from: float, again: float) -> void:
	if _t - float(_seen.get(key, -99.0)) < again:
		return
	_seen[key] = _t
	if _seen.size() > 60:
		for k: String in _seen.keys():
			if _t - _seen[k] > 5.0:
				_seen.erase(k)
	var luck := randf()
	if luck > 0.15 + 0.6 * smarts:
		return
	if luck < 0.18 * smarts and clone._dash_cooldown <= 0.0:
		_move = signf(from) if from != 0.0 else -clone.facing
		_tap("dash")
		return
	# Turn to it and block; pressing just now is a parry with good timing.
	if signf(-from) != signf(clone.facing) and from != 0.0:
		_move = -signf(from)
	else:
		_move = 0.0
	if _charge_left < 0.0:
		_hold("guard", block_time * randf_range(0.7, 1.3))


## With the button held there is nothing else to press.
func _use_skill(e: Node, dx: float, dy: float) -> bool:
	if _holds.has("guard") or randf() > 0.3 + 0.35 * smarts:
		return false
	return super(e, dx, dy)
