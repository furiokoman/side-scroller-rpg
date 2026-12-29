extends Node
## The mind of a shadow clone (Schattenwacht).
##
## A clone is a full copy of the player (player.tscn with is_clone = true).
## Instead of the keyboard it reads a VirtualInput, and this brain decides
## which "buttons" it presses. So the clone can do exactly what the player
## can: combo, jump, dash, skills, fusions, Evolution.
##
## What it may use and how clever it is grows with the clone mastery
## (MasteryData.CLONE_ABILITIES, MasteryData.clone_smarts):
##   dumb (low level): slow reactions, runs at the nearest enemy, single hits,
##     sometimes stands around.
##   clever (high level): reacts fast, spreads over the enemies, helps where
##     the player is attacked, finishes weak enemies, dodges windups and
##     projectiles, keeps its distance with ranged skills, falls back when
##     hurt, aims skills up, down and diagonally.

## Same API as Godot's Input for the actions player.gd / skills.gd read.
class VirtualInput:
	extends RefCounted
	var held := {}
	var _prev := {}

	func set_held(now: Dictionary) -> void:
		_prev = held
		held = now

	func is_action_pressed(a, _exact := false) -> bool:
		return held.has(String(a))

	func is_action_just_pressed(a, _exact := false) -> bool:
		return held.has(String(a)) and not _prev.has(String(a))

	func is_action_just_released(a, _exact := false) -> bool:
		return _prev.has(String(a)) and not held.has(String(a))

	func get_axis(neg, pos) -> float:
		return (1.0 if held.has(String(pos)) else 0.0) - (1.0 if held.has(String(neg)) else 0.0)


var vin := VirtualInput.new()
var clone          # the clone (player.gd)
var target: Node   # enemy it goes after (other clones read this to spread out)

var lvl := 0
var smarts := 0.0

var _think := 0.0
var _move := 0.0             # -1 / 0 / 1 held move direction
var _fly := 0.0              # -1 up / 0 / 1 down
var _aim_v := 0.0            # -1 / 1: hold fly_up / fly_down to aim a skill
var _taps: Array = []        # actions pressed for one frame
var _holds := {}             # action -> seconds left to hold it
var _charge_left := -1.0     # charged skill: hold the key this much longer
var _charge_action := ""
var _stuck_t := 0.0
var _last_x := 0.0
var _dodged := {}            # enemy instance id -> time it was dodged
var _t := 0.0
var _refresh := 0.0


func _init() -> void:
	# Think before the clone moves, so its input is ready this frame.
	process_physics_priority = -5


func _ready() -> void:
	clone = get_parent()
	_refresh_level()
	_think = randf_range(0.0, 0.2)   # don't let a squad think in lockstep


func _refresh_level() -> void:
	lvl = GameState.clone_level()
	smarts = MasteryData.clone_smarts(lvl)


func _can(ability: String) -> bool:
	return MasteryData.clone_can(lvl, ability)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(clone) or clone.puppet:
		return
	_t += delta
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 1.0
		_refresh_level()
	var owner_p = clone.clone_owner
	if not is_instance_valid(owner_p):
		clone.vanish()
		return
	if clone.burns_out():
		clone.energy -= clone.stats.max_energy / MasteryData.clone_time(lvl) * delta
		if clone.energy <= 0.0:
			clone.vanish()
			return
	# Left far behind (no jumping yet, other part of the map): poof, back
	# next to the player.
	if clone.global_position.distance_to(owner_p.global_position) > 1300.0:
		GameFeel.hit_spark(clone.global_position + Vector2(0, -44), 0.0, Color(1, 1, 1, 0.7), 1.2)
		clone.global_position = owner_p.global_position + Vector2(-owner_p.facing * 60.0, -4.0)
		clone.velocity = Vector2.ZERO
	_think -= delta
	if _think <= 0.0:
		# Reaction time: 0.45 s (dumb) -> 0.06 s (exact copy).
		_think = lerpf(0.45, 0.06, smarts) * randf_range(0.8, 1.2)
		_decide(owner_p)
	_track_stuck(delta)
	_feed(delta)


## Builds this frame's buttons from the held plan and one-frame taps.
func _feed(delta: float) -> void:
	var now := {}
	if _move < 0.0:
		now["move_left"] = true
	elif _move > 0.0:
		now["move_right"] = true
	var v := _aim_v if _aim_v != 0.0 else _fly
	if v < 0.0:
		now["fly_up"] = true
	elif v > 0.0:
		now["fly_down"] = true
	for a: String in _holds.keys():
		_holds[a] = float(_holds[a]) - delta
		if float(_holds[a]) <= 0.0:
			_holds.erase(a)
		else:
			now[a] = true
	if _charge_left >= 0.0:
		_charge_left -= delta
		if _charge_left > 0.0:
			now[_charge_action] = true
		else:
			_charge_left = -1.0
			_aim_v = 0.0
	for a: String in _taps:
		# A tap needs the key up the frame before (just_pressed).
		if not vin.held.has(a):
			now[a] = true
	_taps.clear()
	vin.set_held(now)


func _tap(action: String) -> void:
	if not _taps.has(action):
		_taps.append(action)


func _hold(action: String, seconds: float) -> void:
	_holds[action] = seconds


# ---------------------------------------------------------------------------
# Decisions
# ---------------------------------------------------------------------------

func _decide(owner_p) -> void:
	if _charge_left < 0.0:
		_aim_v = 0.0
	if _charge_left >= 0.0:
		_face(target)
		return   # busy charging a skill
	if not clone.is_alive():
		_move = 0.0
		return
	# Dumb clones sometimes just stand there for a moment.
	if randf() < 0.22 * (1.0 - smarts):
		_move = 0.0
		return
	target = _pick_target(owner_p)
	if _dodge():
		return
	if target == null:
		_follow(owner_p)
		return
	_engage(target, owner_p)


func _enemies() -> Array:
	var out := []
	for e in clone.foes():
		if e.has_method("hurtbox_rect") and "ai" in e and e.ai != e.AI.DEAD and not e.is_queued_for_deletion():
			out.append(e)
	return out


## Dumb: the nearest enemy. Clever: spread out over the enemies, help where
## the player is attacked, finish weak ones, skip what it can't reach.
func _pick_target(owner_p) -> Node:
	var best: Node = null
	var best_s := INF
	var cp: Vector2 = clone.global_position
	for e in _enemies():
		var ep: Vector2 = e.global_position
		if absf(ep.x - owner_p.global_position.x) > 900.0:
			continue
		var dx := absf(ep.x - cp.x)
		var dy := absf(ep.y - cp.y)
		if dx > 750.0:
			continue
		var s := dx
		if smarts >= 0.15:
			s += dy * (0.4 if _can("jump") else 1.5)
		if smarts >= 0.3:
			s += 160.0 * smarts * _others_on(e)
			if "player" in e and e.player == owner_p and int(e.ai) in [e.AI.WINDUP, e.AI.ATTACK]:
				s -= 260.0 * smarts   # someone's going for the player
			if "max_hp" in e and float(e.max_hp) > 0.0:
				s -= 120.0 * smarts * (1.0 - float(e.hp) / float(e.max_hp))
		# Keep the current target a bit (no flickering between two).
		if e == target:
			s -= 60.0
		if s < best_s:
			best_s = s
			best = e
	return best


## How many of the player's other clones already go after `e`.
func _others_on(e: Node) -> int:
	var n := 0
	for c in clone.clone_owner.clones:
		if c != clone and is_instance_valid(c) and c.has_node("Brain") and c.get_node("Brain").target == e:
			n += 1
	return n


func _follow(owner_p) -> void:
	var idx: int = maxi(0, clone.clone_owner.clones.find(clone))
	var side := -1.0 if idx % 2 == 0 else 1.0
	var goal: float = owner_p.global_position.x + side * owner_p.facing * (55.0 + 30.0 * (idx / 2))
	var dx: float = goal - clone.global_position.x
	_move = signf(dx) if absf(dx) > 24.0 else 0.0
	var dy: float = owner_p.global_position.y - clone.global_position.y
	_vertical(dy, absf(dx), owner_p.flying)


func _engage(e: Node, owner_p) -> void:
	var cp: Vector2 = clone.global_position
	var ep: Vector2 = e.global_position
	var dx: float = ep.x - cp.x
	var dy: float = ep.y - cp.y
	var reach := _melee_reach()
	# Hurt and clever: fall back toward the player, still hitting what's close.
	var low: bool = clone.hp < clone.stats.max_hp * 0.3
	if low and smarts >= 0.5 and absf(dx) > reach:
		var back: float = owner_p.global_position.x - cp.x
		_move = signf(back) if absf(back) > 40.0 else 0.0
		_vertical(owner_p.global_position.y - cp.y, absf(back), owner_p.flying)
		return
	if _use_skill(e, dx, dy):
		return
	# Melee: walk into reach, face it, swing.
	if absf(dx) > reach * 0.8:
		_move = signf(dx)
	else:
		_move = 0.0
		_face(e)
	_vertical(dy, absf(dx), false)
	if absf(dx) <= reach and absf(dy) < 90.0 and _facing_ok(dx):
		if _can("combo"):
			_tap("attack")
		elif clone.state == clone.State.NORMAL and clone._since_attack > PlayerData.COMBAT.combo_reset:
			_tap("attack")   # single hits only, never the full combo


func _melee_reach() -> float:
	var move: Dictionary = clone._combo()[0]
	var style_reach: float = clone.fist_reach() if clone.is_fist() else (1.5 if GameState.linked("light_blade") else 1.0)
	return float(move.hitbox.x) * clone.stat("reach_mult") * style_reach + 6.0


func _facing_ok(dx: float) -> bool:
	return absf(dx) < 12.0 or signf(dx) == signf(clone.facing)


## Turn toward `e` (holding a direction turns the clone).
func _face(e) -> void:
	if not is_instance_valid(e):
		return
	var dx: float = e.global_position.x - clone.global_position.x
	if not _facing_ok(dx):
		_move = signf(dx)


## Up to a higher target / down to a lower one: jump, air jump, fly.
func _vertical(dy: float, adx: float, want_fly: bool) -> void:
	_fly = 0.0
	var can_fly: bool = _can("fusion") and GameState.prof_level("flight") >= MasteryData.FLIGHT_LEVEL
	if can_fly and (dy < -170.0 or (want_fly and dy < -40.0)) and adx < 320.0:
		_fly = -1.0
		return
	if clone.flying:
		_fly = 1.0 if dy > 30.0 else (-1.0 if dy < -30.0 else 0.0)
		return
	if not _can("jump") or dy > -70.0 or adx > 240.0:
		return
	if clone.is_on_floor():
		_hold("jump", 0.32)
	elif clone.velocity.y > -60.0 and not _holds.has("jump"):
		_hold("jump", 0.25)   # air jump at the top of the arc


## A moving clone that doesn't get anywhere jumps (walls, steps).
func _track_stuck(delta: float) -> void:
	var x: float = clone.global_position.x
	if _move != 0.0 and absf(x - _last_x) < 0.5 and clone.is_on_floor() and clone.state == clone.State.NORMAL:
		_stuck_t += delta
		if _stuck_t > 0.35 and _can("jump"):
			_hold("jump", 0.32)
			_stuck_t = 0.0
	else:
		_stuck_t = 0.0
	_last_x = x


## Dash away from an enemy winding up at it, jump or dash over projectiles.
## Chance grows with smarts.
func _dodge() -> bool:
	if not _can("dash") or clone.state != clone.State.NORMAL:
		return false
	var cp: Vector2 = clone.global_position
	for e in _enemies():
		if int(e.ai) != e.AI.WINDUP or ("player" in e and e.player != clone):
			continue
		var dx: float = cp.x - e.global_position.x
		if absf(dx) > 170.0 or absf(e.global_position.y - cp.y) > 100.0:
			continue
		var id: int = e.get_instance_id()
		if _t - float(_dodged.get(id, -9.0)) < 1.2:
			continue
		_dodged[id] = _t
		if randf() < smarts * 0.85:
			_move = signf(dx) if dx != 0.0 else -clone.facing
			_tap("dash")
			return true
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if ("reflected" in p and p.reflected) or not ("velocity" in p):
			continue
		var to: Vector2 = cp + Vector2(0, -44) - p.global_position
		if to.length() > 150.0 or p.velocity.dot(to) <= 0.0:
			continue
		var id: int = p.get_instance_id()
		if _t - float(_dodged.get(id, -9.0)) < 2.0:
			continue
		_dodged[id] = _t
		if randf() < smarts * 0.7:
			if clone.is_on_floor() and absf(p.velocity.y) < 120.0:
				_hold("jump", 0.3)
			else:
				_move = signf(p.velocity.x) if p.velocity.x != 0.0 else clone.facing
				_tap("dash")
			return true
	return false


# ---------------------------------------------------------------------------
# Skills
# ---------------------------------------------------------------------------

## The player's learned skills this clone may use (key order, no clones).
func _skills() -> Array:
	var out := []
	for b: Array in SkillData.SKILL_BUTTONS:
		if b[1] != "clones" and GameState.has_skill(b[1]) and not SealData.locked(b[1]):
			out.append(b)
	return out.slice(0, MasteryData.clone_skill_slots(lvl))


func _ready_to(key: String) -> bool:
	return float(clone.skills.cooldowns.get(key, 0.0)) <= 0.0


func _use_skill(e: Node, dx: float, dy: float) -> bool:
	if clone.state != clone.State.NORMAL:
		return false
	var sk = clone.skills
	var adx := absf(dx)
	# Dumb clones fire whenever something is ready; clever ones pick the
	# moment (in line, worth it).
	var picky := smarts >= 0.4
	# Evolution (U) once the bar is full.
	if _can("evolution") and clone.overdrive >= 100.0 and sk.mode == "" and sk.free_forms().any(func(m: String) -> bool: return not m in ["super_saiyan", "dusk"]) and adx < 320.0:
		_tap("ultimate")
		return true
	if _can("fusion"):
		for i in SkillData.FUSION_BUTTONS.size():
			if not clone.my_fusion(i).is_empty() and _ready_to("fusion_%d" % i) and adx < 520.0 and absf(dy) < 80.0 and clone.energy > 40.0:
				_face(e)
				if _facing_ok(dx):
					_tap(SkillData.FUSION_BUTTONS[i])
					return true
	for b: Array in _skills():
		var action: String = b[0]
		var id: String = b[1]
		if not _ready_to(id) or randf() > 0.35 + 0.65 * smarts:
			continue
		var cost := float(SkillData.SKILLS[id].get("cost", 20.0))
		if clone.energy < cost and not sk.has_mode("super_saiyan"):
			continue
		match id:
			"haoshoku":
				var near := 0
				for o in _enemies():
					if o.global_position.distance_to(clone.global_position) < 170.0:
						near += 1
				if near >= (2 if picky else 1):
					_tap(action)
					return true
			_:
				# Shots: in line, or aimed up / down / diagonally.
				if adx > 620.0 or (picky and adx < 60.0 and absf(dy) < 60.0):
					continue
				var off_line := absf(dy) > 70.0
				if off_line and not picky:
					continue
				_face(e)
				if not _facing_ok(dx):
					return true   # turn first, fire next think
				_move = 0.0
				if off_line:
					_aim_v = signf(dy)
					if absf(dx) > absf(dy) * 0.4:
						_move = signf(dx)   # with a direction = diagonal
				if id == "kamehameha" or id in SkillData.CHARGED_SHOTS:
					# Hold to charge; clever clones charge longer.
					_charge_action = action
					_charge_left = lerpf(0.15, 1.3, smarts) * randf_range(0.8, 1.2)
				else:
					_tap(action)
				return true
	return false
