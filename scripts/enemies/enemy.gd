class_name Enemy
extends CharacterBody2D
## Data-driven enemy. The type key picks stats from EnemyData.TYPES and the
## AI behaviour: melee (grunt, brute, shield), ranged (archer), flyer (dives
## from the air), bomber (lobs bombs), assassin (teleports behind you),
## shaman (heals allies), charger (rams across the arena). Elites get a
## golden aura and an affix. Graphics are procedural.
##
## Every enemy shares the damage interface:
##     take_hit(damage: int, knockback: Vector2, crit: bool)

signal died(enemy: Enemy)

enum AI { IDLE, CHASE, WINDUP, ATTACK, RECOVER, HURT, DEAD }

const GRAVITY := 2000.0
const FRICTION := 1600.0
const EnemyProjectile := preload("res://scripts/enemies/enemy_projectile.gd")
const RingFx := preload("res://scripts/fx/ring_fx.gd")
const EnemyArt := preload("res://scripts/enemies/enemy_art.gd")

var type_key := "grunt"
var data: Dictionary
var level_mult := 1.0       # stage scaling for HP / damage

var hp := 0.0
var max_hp := 0.0
var facing := -1.0
var ai := AI.IDLE
var stunned := 0.0:        # extra stun from skills (Haki etc.)
	set(v):
		if net_puppet and not _net_applying and v > stunned + 0.05:
			_net_effect("stunned", v)
		stunned = v
## Arena bounds (x = left, y = right). Once inside, the enemy can't leave,
## so knockback never pushes it off-screen.
var arena := Vector2(-INF, INF)
## Shown name (the boss name changes per stage).
var display_name := ""
## Slowed by Sage mode (seconds left): moves and attacks at ~55 % speed.
var slowed := 0.0:
	set(v):
		if net_puppet and not _net_applying and v > slowed + 0.05:
			_net_effect("slowed", v)
		slowed = v
## Elite: bigger, tougher, one affix (EnemyData.ELITE_AFFIXES).
var elite := false
var affix := ""
## Color tint from the stage theme (each region dresses its enemies).
var theme_tint := Color(0, 0, 0, 0)
## > 0: shield block is broken (Rüstungshaki), seconds left.
var guard_broken := 0.0:
	set(v):
		if net_puppet and not _net_applying and v > guard_broken + 0.05:
			_net_effect("guard_broken", v)
		guard_broken = v
## Ignores gravity while true (flying bosses).
var hovering := false

var _t := 0.0               # time in current AI state
var _poise_left := 0.0
var _flash := 0.0
var _hp_bar := 0.0
var _anim := 0.0
var _attack_hit := false
var _death_t := 0.0
var player  # the Player node (untyped: we call its custom methods)

# --- online co-op ---
## Same id on host and guest (the host hands them out).
var net_id := 0
## Guest side: a mirror of the host's enemy. No AI; hits are sent to the host.
var net_puppet := false
var _net_target := Vector2.ZERO
var _net_vel := Vector2.ZERO
var _net_applying := false
var _net_seen := 0.0          # time since the last snapshot mentioned us
var _retarget := 0.0

# --- movement smarts ---
var _jump_cd := 0.0
var _dodge_cd := 0.0
var _above_t := 0.0          # how long the target has been above us
var _side := 0.0             # flank side we hold next to the target (-1 / 1)
var _side_t := 0.0
var _spawn_t := 0.0          # rises out of a rift for the first moments
var _net_floor := true
# --- state of the special types (stage 5+) ---
var _buffed := 0.0           # inside a Standartenträger's aura
var _sub_used := false       # Echo-Schüler: the swap trick is spent
var _log_t := 0.0            # ... and the log it left behind
var _log_pos := Vector2.ZERO
var _aim_ang := 0.0          # Sonnenspiegel: where the mirror points
var _carry := 0.0            # Erinnerungsdieb: stolen share of the energy
var _robbed: Node = null     # ... and whose it was
var _grab: Node = null       # Flutschlinger: who it holds
var _tick := 0.0             # repeating timer of the current move
var _pull_t := 0.0           # ... and when it tugs again
var _move := 0               # Leerenritter: which move
## Highest point anything may reach (sky towers go up to ~-1000).
const SKY_LIMIT := -1200.0       # puppet: on the ground on the host
const SPAWN_TIME := 0.55
const MAX_JUMP_V := 1250.0


## Call before adding to the tree.
func setup(key: String, mult: float) -> void:
	type_key = key
	data = EnemyData.TYPES[key]
	level_mult = mult
	if display_name == "":
		display_name = data.name


## Turns this enemy into an elite (call after setup, before adding).
func make_elite(a: String) -> void:
	elite = true
	affix = a
	var d: Dictionary = data.duplicate(true)
	d.hp = float(d.hp) * 2.6
	d.damage = float(d.damage) * 1.35
	d.xp = int(d.xp) * 3
	d.size = Vector2(d.size) * 1.15
	if a == "gepanzert":
		d.poise = float(d.poise) + 60.0
	data = d
	display_name = "%s (%s)" % [display_name, EnemyData.ELITE_AFFIXES[a]]


## Movement speed with slow / elite affix.
func spd() -> float:
	var v: float = data.speed
	if slowed > 0.0:
		v *= 0.55
	if affix == "schnell":
		v *= 1.35
	if _buffed > 0.0:
		v *= 1.25
	if enraged():
		v *= 1.7
	return v


## Ankerträger: below half HP it stops holding back.
func enraged() -> bool:
	return data.get("enrage", false) and hp < max_hp * 0.5 and ai != AI.DEAD


## Sandläufer: under the sand nothing can reach it. A stun digs it out.
func is_buried() -> bool:
	return data.ai == "burrower" and ai in [AI.CHASE, AI.WINDUP] and stunned <= 0.0 and _spawn_t > SPAWN_TIME


func _ready() -> void:
	if data.is_empty():
		setup(type_key, level_mult)
	add_to_group("enemies")
	collision_layer = 1 << 2
	collision_mask = 1
	max_hp = data.hp * level_mult
	hp = max_hp
	_poise_left = data.poise
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = data.size
	shape.shape = rect
	shape.position = Vector2(0, -data.size.y * 0.5)
	add_child(shape)
	player = get_tree().get_first_node_in_group("player")
	if net_puppet:
		collision_mask = 0
		_net_target = position
	elif net_id == 0:
		net_id = Net.new_id()
	_set_ai(AI.CHASE)


## Rectangle used by player attacks and skills.
func hurtbox_rect() -> Rect2:
	var sz: Vector2 = data.size
	if is_buried():
		return Rect2(global_position + Vector2(0, 100000), Vector2.ONE)
	return Rect2(global_position + Vector2(-sz.x * 0.5, -sz.y), sz)


## Level on the player's scale (shown at the HP bar, decides Haki-Aura).
## Decoys show the boss's level so it doesn't give them away.
func level() -> int:
	return EnemyData.enemy_level(GameState.stage, elite, type_key in ["boss", "decoy"])


func damage() -> int:
	return int(round(data.damage * level_mult))


# ---------------------------------------------------------------------------
# Taking damage
# ---------------------------------------------------------------------------

func take_hit(amount: int, knockback: Vector2, crit: bool) -> void:
	if ai == AI.DEAD or is_buried():
		return
	if net_puppet:
		# Guest: the host owns this enemy. Send the hit, show it right away.
		Net.send({"t": "hit", "id": net_id, "a": amount, "kx": knockback.x, "ky": knockback.y, "c": crit})
		hp = maxf(1.0, hp - amount)
		_flash = 0.1
		_hp_bar = 2.5
		GameFeel.damage_number(global_position + Vector2(randf_range(-12, 12), -data.size.y - 20), amount, crit)
		return
	# Echo-Schüler: the first hit only finds a log.
	if data.get("substitute", false) and not _sub_used and stunned <= 0.0 and is_instance_valid(player):
		_sub_used = true
		_substitute()
		return
	# Erinnerung: faded, a hit passes almost through.
	if data.ai == "ghost" and ai == AI.CHASE and stunned <= 0.0:
		amount = maxi(1, int(round(amount * 0.25)))
		if randf() < 0.4:
			GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 24), "VERBLASST", Color(0.7, 0.8, 1.0))
	if _buffed > 0.0:
		amount = maxi(1, int(round(amount * 0.65)))
	# Shield: blocks hits from the front (finishers / heavy hits break it).
	# "block_idle" types only guard while they are not attacking themselves.
	if data.get("block", false) and ai != AI.HURT and stunned <= 0.0 and guard_broken <= 0.0 and is_instance_valid(player) \
			and (ai == AI.CHASE or not data.get("block_idle", false)):
		var from_front: bool = signf(player.global_position.x - global_position.x) == facing
		# Heavy hits (sword finisher, uppercut launcher) go through the guard.
		var heavy: bool = absf(knockback.x) >= 450.0 or knockback.y <= -500.0
		if from_front and not heavy:
			amount = maxi(1, int(round(amount * 0.2)))
			if randf() < 0.5:
				GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 24), "BLOCK", Color(0.7, 0.8, 1.0))
			knockback *= 0.2
			# Thronwächter: a blocked hit is answered at once.
			if data.get("riposte", false) and ai == AI.CHASE and absf(player.global_position.x - global_position.x) < 170.0:
				_set_ai(AI.WINDUP)
				_t = float(data.windup) * 0.5
	if affix == "gepanzert":
		amount = maxi(1, int(round(amount * 0.7)))
	hp -= amount
	_flash = 0.1
	_hp_bar = 2.5
	GameFeel.damage_number(global_position + Vector2(randf_range(-12, 12), -data.size.y - 20), amount, crit)
	if hp <= 0.0:
		_die(knockback)
		return
	# Flutschlinger: any hit makes it let go.
	if _grab != null:
		_grab = null
		_set_ai(AI.RECOVER)
	# Poise: armored enemies only flinch after enough damage.
	_poise_left -= amount
	if _poise_left <= 0.0 or data.poise == 0:
		_poise_left = data.poise
		velocity = knockback / data.weight
		_set_ai(AI.HURT)
	else:
		velocity.x += knockback.x / (data.weight * 3.0)


## Damage profile [cut mult, blunt mult, bleeds] (EnemyData.DAMAGE_TYPES).
func damage_profile() -> Array:
	return EnemyData.DAMAGE_TYPES.get(type_key, [1.0, 1.0, true, 1.0])


## Multiplier for a "cut" / "blunt" / "energy" hit ("" = untyped, always 1).
func damage_type_mult(kind: String) -> float:
	var prof := damage_profile()
	if kind == "cut":
		return float(prof[0])
	if kind == "blunt":
		return float(prof[1])
	if kind == "energy":
		return float(prof[3]) if prof.size() > 3 else 1.0
	if kind in ["fire", "lightning", "water"]:
		var key: String = String(get("kind")) if type_key == "boss" and "kind" in self else type_key
		return float(EnemyData.ELEMENT_TYPES.get(key, {}).get(kind, 1.0))
	return 1.0


# ---------------------------------------------------------------------------
# Rasengan: pushed along, and fire burns
# ---------------------------------------------------------------------------

var _push_v := Vector2.ZERO
var _push_t := 0.0
var _push_sent := 0

## Pushed by a Rasengan for a short moment (called every frame while it
## lasts). Interrupts attacks; bosses keep their AI state.
func rasengan_push(v: Vector2, seconds := 0.12) -> void:
	if ai == AI.DEAD:
		return
	if net_puppet:
		# Guest: tell the host (throttled), it moves the real enemy.
		var now := Time.get_ticks_msec()
		if now - _push_sent >= 90:
			_push_sent = now
			Net.send({"t": "push", "id": net_id, "vx": roundf(v.x), "vy": roundf(v.y), "s": 0.2})
		return
	_push_v = v
	_push_t = seconds
	if type_key != "boss" and ai != AI.HURT:
		_set_ai(AI.HURT)


## Push without damage (Haki-Aura). Whoever is being held gets free.
func shove(v: Vector2) -> void:
	if ai == AI.DEAD:
		return
	if net_puppet:
		Net.send({"t": "shove", "id": net_id, "vx": roundf(v.x), "vy": roundf(v.y)})
		return
	velocity = v / data.weight
	if _grab != null:
		_grab = null
		_set_ai(AI.RECOVER)


var _burn_t := 0.0
var _burn_dps := 0.0
var _burn_acc := 0.0

## Fire (Rasengan element): lose `dps` HP per second for `seconds`.
## Unlike bleeding every enemy burns.
func apply_burn(dps: float, seconds: float) -> void:
	if ai == AI.DEAD:
		return
	if net_puppet:
		Net.send({"t": "burn", "id": net_id, "d": dps, "s": seconds})
		_burn_t = seconds   # just for the drawn flames
		return
	_burn_dps = maxf(_burn_dps if _burn_t > 0.0 else 0.0, dps)
	_burn_t = seconds


func _tick_burn(delta: float) -> void:
	if _burn_t <= 0.0:
		return
	_burn_t -= delta
	if net_puppet:
		return
	_burn_acc += _burn_dps * delta
	if _burn_acc >= 1.0 and ai != AI.DEAD:
		var n := int(_burn_acc)
		_burn_acc -= n
		hp -= n
		_hp_bar = 2.5
		if hp <= 0.0:
			_die(Vector2.ZERO)


## Cut wounds: lose `dps` HP per second for `seconds` (refreshes, keeps the
## stronger bleed). Doesn't interrupt the enemy.
func apply_bleed(dps: float, seconds: float) -> void:
	if ai == AI.DEAD or not bool(damage_profile()[2]):
		return
	if net_puppet:
		Net.send({"t": "bleed", "id": net_id, "d": dps, "s": seconds})
		_bleed_t = seconds   # just for the drawn drops
		return
	_bleed_dps = maxf(_bleed_dps if _bleed_t > 0.0 else 0.0, dps)
	_bleed_t = seconds


var _bleed_t := 0.0
var _bleed_dps := 0.0
var _bleed_acc := 0.0
var _type_popup := 0.0


func _tick_bleed(delta: float) -> void:
	if _bleed_t <= 0.0:
		return
	_bleed_t -= delta
	if net_puppet:
		return
	_bleed_acc += _bleed_dps * delta
	if _bleed_acc >= 1.0 and ai != AI.DEAD:
		var n := int(_bleed_acc)
		_bleed_acc -= n
		hp -= n
		_hp_bar = 2.5
		if hp <= 0.0:
			_die(Vector2.ZERO)


func _die(knockback: Vector2) -> void:
	_set_ai(AI.DEAD)
	_grab = null
	if affix == "explosiv":
		_explode_later()
	if not net_puppet:
		_death_special()
	velocity = knockback * 1.3 / data.weight + Vector2(0, -200)
	collision_layer = 0
	GameFeel.shake(3.0)
	died.emit(self)


# ---------------------------------------------------------------------------
# AI
# ---------------------------------------------------------------------------

func _set_ai(next: AI) -> void:
	ai = next
	_t = 0.0
	_attack_hit = false


func _physics_process(delta: float) -> void:
	if net_puppet:
		_puppet_tick(delta)
		return
	if delta <= 0.0:
		return
	# Co-op host: go after the nearest living player.
	_retarget -= delta
	if _retarget <= 0.0:
		_retarget = 0.3
		player = nearest_target(global_position)
	# A stunned enemy's attack timers stand still, so it can't strike the
	# moment the stun ends (it used to finish its windup during the stun).
	var td := delta * (0.55 if slowed > 0.0 else 1.0)
	slowed = maxf(0.0, slowed - delta)
	guard_broken = maxf(0.0, guard_broken - delta)
	if stunned <= 0.0:
		_t += td
	_anim += delta
	_spawn_t += delta
	_jump_cd = maxf(0.0, _jump_cd - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_flash = maxf(0.0, _flash - delta)
	_hp_bar = maxf(0.0, _hp_bar - delta)
	_type_popup = maxf(0.0, _type_popup - delta)
	_buffed = maxf(0.0, _buffed - delta)
	_log_t = maxf(0.0, _log_t - delta)
	_tick_bleed(delta)
	_tick_burn(delta)

	var flies: bool = (_is_flyer() or hovering) and ai != AI.DEAD and stunned <= 0.0
	if not is_on_floor() and not flies:
		velocity.y = minf(velocity.y + GRAVITY * delta, 1200.0)

	if ai == AI.DEAD:
		_death_t += delta
		if is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		move_and_slide()
		_keep_in_arena()
		if _death_t > 0.6:
			_death_burst()
			queue_free()
		queue_redraw()
		return

	if _push_t > 0.0:
		# Rasengan push: moves with the ball (gravity still pulls unless
		# the ball goes up).
		_push_t -= delta
		velocity.x = _push_v.x
		if _push_v.y < 0.0 or flies:
			velocity.y = _push_v.y
		if stunned > 0.0:
			stunned -= delta
		if ai == AI.HURT:
			_t = 0.0
	elif stunned > 0.0:
		stunned -= delta
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	elif ai == AI.HURT:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * 0.6 * delta)
		var flyer: bool = _is_flyer() or hovering
		if flyer:
			velocity.y = move_toward(velocity.y, 0.0, FRICTION * delta)
		if _t > 0.32 and (is_on_floor() or flyer):
			_set_ai(AI.CHASE)
	else:
		_think(td)

	_separate_from_others(delta)
	move_and_slide()
	_keep_in_arena()
	# Nothing may fly above the highest sky towers.
	if global_position.y < SKY_LIMIT:
		global_position.y = SKY_LIMIT
		velocity.y = maxf(velocity.y, 0.0)
	queue_redraw()


## Enemies can never leave the arena: hard clamp after every move
## (walking, knockback, separation, death flight).
func _keep_in_arena() -> void:
	var margin: float = data.size.x * 0.5
	var x := global_position.x
	if x < arena.x + margin or x > arena.y - margin:
		global_position.x = clampf(x, arena.x + margin, arena.y - margin)
		velocity.x = 0.0


## Behaviour per AI type. Boss overrides this.
func _think(delta: float) -> void:
	if not is_instance_valid(player) or not player.is_alive():
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		return
	var dx: float = player.global_position.x - global_position.x
	var dist := absf(dx)
	match data.ai:
		"melee":
			_think_melee(delta, dx, dist)
		"ranged":
			_think_ranged(delta, dx, dist)
		"flyer":
			_think_flyer(delta, dx, dist)
		"bomber":
			_think_bomber(delta, dx, dist)
		"assassin":
			_think_assassin(delta, dx, dist)
		"shaman":
			_think_shaman(delta, dx, dist)
		"charger":
			_think_charger(delta, dx, dist)
		"leaper":
			_think_leaper(delta, dx, dist)
		"golem":
			_think_golem(delta, dx, dist)
		"wisp":
			_think_wisp(delta, dx, dist)
		"banner":
			_think_banner(delta, dx, dist)
		"burrower":
			_think_burrower(delta, dx, dist)
		"warlock":
			_think_warlock(delta, dx, dist)
		"spinner":
			_think_spinner(delta, dx, dist)
		"turret":
			_think_turret(delta, dx, dist)
		"ghost":
			_think_ghost(delta, dx, dist)
		"glitch":
			_think_glitch(delta, dx, dist)
		"grabber":
			_think_grabber(delta, dx, dist)
		"thief":
			_think_thief(delta, dx, dist)
		"knight":
			_think_knight(delta, dx, dist)
		"orb":
			# Boss helper that just hangs in the air (Sonnenkugel).
			velocity = velocity.move_toward(Vector2(0, sin(_anim * 2.0) * 12.0), 600.0 * delta)


func _think_melee(delta: float, dx: float, dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			if _try_dodge(dx, dist):
				return
			_follow_vertically(dx)
			var reach: float = data.attack_range
			var on_level := absf(player.global_position.y - global_position.y) < 90.0
			if dist <= reach and on_level and _attack_slot_free():
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
				_set_ai(AI.WINDUP)
			else:
				# Hold a flank spot next to the target; wait a bit further out
				# when enough others are already attacking.
				var hold: float = reach * 0.8 if _attack_slot_free() else reach + 70.0
				var goal_x: float = player.global_position.x + _flank_side() * hold
				var to_goal := goal_x - global_position.x
				var want := signf(to_goal) if absf(to_goal) > 12.0 else 0.0
				velocity.x = move_toward(velocity.x, want * spd(), 1200.0 * delta)
				# On the wrong side with the target in the way: vault over it.
				if want != 0.0 and signf(to_goal) == signf(dx) and dist < 140.0 and _smart_roll(0.02):
					_jump(150.0, want * spd() * 1.6)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				velocity.x = facing * data.lunge
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * 0.8 * delta)
			if not _attack_hit:
				var reach: float = data.attack_range + 20.0
				var box := Rect2(global_position + Vector2(-reach if facing < 0 else 0.0, -data.size.y), Vector2(reach, data.size.y))
				if box.intersects(player.hurtbox()):
					_attack_hit = true
					_hit_player(damage())
			if _t >= data.active:
				_set_ai(AI.RECOVER)
				if data.get("backstep", false) and is_on_floor():
					velocity = Vector2(-facing * 330.0, -380.0)   # spear: hop back out of reach
		AI.RECOVER:
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# ---------------------------------------------------------------------------
# Movement smarts shared by the walkers
# ---------------------------------------------------------------------------

## 0..1: how clever enemies play. Grows with the stage (and for elites).
func smart() -> float:
	return clampf(0.3 + 0.05 * GameState.stage, 0.3, 0.9) * (1.2 if elite else 1.0)


func _smart_roll(base: float) -> bool:
	return randf() < base * smart() * 2.0


func _is_flyer() -> bool:
	return data.ai in ["flyer", "wisp", "orb", "warlock", "ghost"]


func _jump(height: float, vx: float) -> void:
	if not is_on_floor() or _jump_cd > 0.0 or stunned > 0.0:
		return
	velocity.y = -minf(sqrt(2.0 * GRAVITY * maxf(height, 60.0)), MAX_JUMP_V)
	velocity.x = vx
	_jump_cd = 1.1


## Up onto platforms after the target, down through them (one-way) too.
func _follow_vertically(dx: float) -> void:
	var py: float = player.global_position.y
	var my := global_position.y
	_above_t = _above_t + get_physics_process_delta_time() if py < my - 70.0 else 0.0
	if _above_t > 0.35 and absf(dx) < 340.0:
		_jump(my - py + 50.0, clampf(dx * 1.6, -spd() * 1.4, spd() * 1.4))
	elif py > my + 80.0 and is_on_floor() and my < MapGen.floor_at(global_position.x) - 10.0 and absf(dx) < 260.0:
		global_position.y += 6.0   # drop through the platform


## Heavy and rooted types don't jump after anyone, but they don't stay
## stuck on a platform above the target either. `always`: down to the real
## ground no matter where the target is (diggers).
func _drop_down(always := false) -> void:
	if not is_on_floor() or global_position.y > MapGen.floor_at(global_position.x) - 10.0:
		return
	if always or player.global_position.y > global_position.y + 80.0:
		global_position.y += 6.0


## Which side of the target this enemy holds. Spreads the group out:
## re-picks the side with fewer allies every so often.
func _flank_side() -> float:
	_side_t -= get_physics_process_delta_time()
	if _side == 0.0 or _side_t <= 0.0:
		_side_t = randf_range(1.2, 2.2)
		var left := 0
		var right := 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e == self or not e is Enemy or e.ai == AI.DEAD or e.net_puppet:
				continue
			if e.global_position.distance_to(player.global_position) < 260.0:
				if e.global_position.x < player.global_position.x:
					left += 1
				else:
					right += 1
		var mine := signf(global_position.x - player.global_position.x)
		if mine == 0.0:
			mine = 1.0
		_side = mine
		# Smarter groups surround the target instead of stacking on one side.
		if (mine < 0.0 and left > right + 1) or (mine > 0.0 and right > left + 1):
			if randf() < smart():
				_side = -mine
	return _side


## Only a few walkers swing at the same target at once; the rest wait.
func _attack_slot_free() -> bool:
	var limit := 2 + mini(GameState.stage / 4, 2)
	var busy := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not e is Enemy or e.net_puppet:
			continue
		if e.player == player and e.ai in [AI.WINDUP, AI.ATTACK] and e.data.ai in ["melee", "golem"]:
			busy += 1
	return busy < limit


## Reads the player's swing and hops back out of it (more often later on).
func _try_dodge(dx: float, dist: float) -> bool:
	if _dodge_cd > 0.0 or dist > 140.0 or not is_on_floor() or float(data.poise) >= 40.0:
		return false
	if not ("state" in player) or player.state != player.State.ATTACK:
		return false
	if signf(player.facing) != signf(-dx):
		return false   # not swinging at us
	_dodge_cd = 1.8
	if not _smart_roll(0.35):
		return false
	velocity = Vector2(-signf(dx) * 340.0, -420.0)
	_set_ai(AI.RECOVER)
	return true


func _think_ranged(delta: float, dx: float, dist: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	match ai:
		AI.CHASE:
			var want := 0.0
			if dist > data.attack_range:
				want = facing           # walk closer
			elif dist < data.keep_distance:
				want = -facing          # back off
			velocity.x = move_toward(velocity.x, want * spd(), 1200.0 * delta)
			# Cornered: jump back over the gap.
			if dist < data.keep_distance * 0.45 and _smart_roll(0.05):
				_jump(160.0, -facing * spd() * 2.0)
			if dist <= data.attack_range and dist >= data.keep_distance * 0.6 and _t > 0.4:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				var style := String(data.get("shot", "kunai"))
				var aim := _aim_at_player(float(data.projectile_speed), -48.0)
				var p = _shoot(aim, data.projectile_speed, -48.0, style)
				if style == "hook":
					# Flies as far as the chain reaches; a hit drags the target in.
					p.lifetime = float(data.attack_range) / float(data.projectile_speed) + 0.1
				# Echo-Schüler: a fan of three.
				for i in int(data.get("fan", 1)) - 1:
					_shoot(aim.rotated(0.2 if i == 0 else -0.2), data.projectile_speed, -48.0, style)
				Sfx.play("shot", 0.7)
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


## Hits the player with this enemy's knockback (vampire elites heal).
func _hit_player(amount: int, kb_scale := 1.0) -> bool:
	var kb: Vector2 = data.knockback
	var hit: bool = player.take_hit(amount, Vector2(kb.x * facing, kb.y) * kb_scale)
	if hit and data.has("drain") and _carry <= 0.0 and player.is_alive():
		_carry = float(data.drain)
		_robbed = player
		_tick = 3.5
		_affect(player, "drain", _carry)
	if hit and affix == "vampir":
		hp = minf(max_hp, hp + amount * 1.5)
		GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 20), "+%d" % int(amount * 1.5), Color(0.9, 0.2, 0.3))
	return hit


func _shoot(dir: Vector2, speed: float, height: float, style := "kunai") -> Node2D:
	var p := EnemyProjectile.new()
	p.velocity = dir.normalized() * speed
	p.damage = damage()
	p.knockback = Vector2(data.knockback.x * signf(dir.x), data.knockback.y)
	p.style = style
	p.position = global_position + Vector2(facing * 30.0, height)
	get_parent().add_child(p)
	return p


## Direction to where the target will be when the shot arrives (aims
## higher at jumping targets; leads more on later stages).
func _aim_at_player(speed: float, height: float) -> Vector2:
	var from := global_position + Vector2(facing * 30.0, height)
	var to: Vector2 = player.global_position + Vector2(0, -50)
	var t := from.distance_to(to) / maxf(speed, 1.0)
	to += Vector2(player.velocity.x, player.velocity.y * 0.5) * t * smart()
	var d := to - from
	if signf(d.x) != signf(facing):
		d.x = facing * absf(d.x)
	# Never steeper than ~35 degrees.
	d.y = clampf(d.y, -absf(d.x) * 0.7, absf(d.x) * 0.7)
	return d.normalized()


# --- Flyer: hovers above the ground, dives at the player, climbs back ---
func _think_flyer(delta: float, dx: float, dist: float) -> void:
	# Follow targets that climbed a sky tower: stay above them.
	var base_h: float = minf(MapGen.floor_at(global_position.x) - float(data.hover), player.global_position.y - float(data.hover) * 0.6)
	var hover_y: float = base_h + sin(_anim * 2.5) * 18.0
	match ai:
		AI.CHASE, AI.IDLE:
			facing = signf(dx) if dx != 0.0 else facing
			var goal_x: float = player.global_position.x - facing * 170.0
			velocity.x = move_toward(velocity.x, signf(goal_x - global_position.x) * spd() if absf(goal_x - global_position.x) > 20.0 else 0.0, 900.0 * delta)
			velocity.y = move_toward(velocity.y, (hover_y - global_position.y) * 3.0, 900.0 * delta)
			if dist < data.attack_range and _t > 1.1:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity = velocity.move_toward(Vector2(0, -60), 1500.0 * delta)
			if _t >= data.windup:
				var target: Vector2 = player.global_position + Vector2(0, -40)
				velocity = (target - global_position).normalized() * float(data.dive_speed) * (0.55 if slowed > 0.0 else 1.0)
				facing = signf(velocity.x) if velocity.x != 0.0 else facing
				Sfx.play("dash", 1.3)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			if not _attack_hit and hurtbox_rect().grow(8).intersects(player.hurtbox()):
				_attack_hit = true
				_hit_player(damage())
			if _t >= data.active or is_on_floor():
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
			velocity.y = move_toward(velocity.y, (hover_y - global_position.y) * 2.5, 1400.0 * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Bomber: keeps distance, lobs bombs that explode on the ground ---
func _think_bomber(delta: float, dx: float, dist: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	match ai:
		AI.CHASE:
			var want := 0.0
			if dist > data.attack_range:
				want = facing
			elif dist < data.keep_distance:
				want = -facing
			velocity.x = move_toward(velocity.x, want * spd(), 1200.0 * delta)
			if dist <= data.attack_range and _t > 0.6:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				var flight := 0.95
				var g := 1500.0
				var p = _shoot(Vector2(facing, 0), 1.0, -70.0, "bomb")
				var tx: float = player.global_position.x + player.velocity.x * 0.3
				p.velocity = Vector2((tx - p.position.x) / flight, -0.5 * g * flight + 70.0 / flight)
				p.gravity = g
				p.blast_radius = data.blast_radius
				p.lifetime = 3.0
				Sfx.play("swing", 0.6)
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Assassin: closes in, vanishes, reappears behind you with a double cut ---
var _cuts := 0
func _think_assassin(delta: float, dx: float, dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = move_toward(velocity.x, facing * spd() * (0.6 if dist < 200.0 else 1.0), 1400.0 * delta)
			if dist < data.attack_range and _t > 0.9:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				GameFeel.hit_spark(global_position + Vector2(0, -40), facing, Color(0.3, 0.3, 0.4), 1.4)
				var behind: float = player.global_position.x - player.facing * 70.0
				var margin: float = data.size.x * 0.5 + 6.0
				if behind < arena.x + margin or behind > arena.y - margin:
					behind = player.global_position.x + player.facing * 70.0
				global_position.x = clampf(behind, arena.x + margin, arena.y - margin)
				facing = signf(player.global_position.x - global_position.x)
				velocity = Vector2.ZERO
				_cuts = 0
				Sfx.play("dash", 1.6)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			# Two quick cuts after a short reaction window.
			var cut_at := [0.22, 0.34]
			if _cuts < 2 and _t >= cut_at[_cuts]:
				_cuts += 1
				_attack_hit = false
				var box := Rect2(global_position + Vector2(-70.0 if facing < 0 else 0.0, -data.size.y), Vector2(70, data.size.y))
				if box.intersects(player.hurtbox()):
					_hit_player(damage())
				Sfx.play("swing", 1.5)
			if _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, -facing * 120.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Shaman: stays back, heals wounded allies, else throws a homing spirit ---
func _think_shaman(delta: float, dx: float, dist: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	match ai:
		AI.CHASE:
			var want := 0.0
			if dist > data.attack_range:
				want = facing
			elif dist < data.keep_distance:
				want = -facing
			velocity.x = move_toward(velocity.x, want * spd(), 1000.0 * delta)
			if _t > 1.2:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				if not _heal_allies():
					var p = _shoot(Vector2(facing, -0.2), data.projectile_speed, -60.0, "spirit")
					p.homing = 2.2
					p.lifetime = 3.5
					Sfx.play("shot", 0.5)
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


func _heal_allies() -> bool:
	var healed := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not e is Enemy or e.ai == AI.DEAD:
			continue
		if e.hp < e.max_hp * 0.85 and e.global_position.distance_to(global_position) < 420.0:
			e.hp = minf(e.max_hp, e.hp + e.max_hp * float(data.heal))
			e._hp_bar = 2.0
			GameFeel.text_popup(e.global_position + Vector2(0, -e.data.size.y - 20), "+HP", Color(0.4, 1.0, 0.5))
			healed = true
	if healed:
		var ring := RingFx.new()
		ring.position = global_position + Vector2(0, -40)
		ring.radius = 420.0
		ring.color = Color(0.4, 1.0, 0.5)
		get_parent().add_child(ring)
		Sfx.play("aura", 1.3)
	return healed


# --- Charger: long telegraph, then rams straight across the arena ---
func _think_charger(delta: float, dx: float, dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = move_toward(velocity.x, facing * spd(), 800.0 * delta)
			if _t > 1.2 and dist > 120.0:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = move_toward(velocity.x, -facing * 40.0, FRICTION * delta)
			if _t >= data.windup:
				Sfx.play("dash", 0.5)
				GameFeel.shake(4.0)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			velocity.x = facing * float(data.charge_speed) * (0.55 if slowed > 0.0 else 1.0)
			# Glasbulle: splinters stay lying where it ran.
			if data.get("trail", false):
				_tick -= delta
				if _tick <= 0.0 and is_on_floor():
					_tick = 0.14
					_ground_patch("glass", 2.6)
			if not _attack_hit and hurtbox_rect().grow(6).intersects(player.hurtbox()):
				_attack_hit = true
				_hit_player(damage())
			var margin: float = data.size.x * 0.5 + 4.0
			var at_wall: bool = global_position.x <= arena.x + margin or global_position.x >= arena.y - margin
			if at_wall and _t > 0.15:
				# Rams the arena wall: dazed for a moment.
				GameFeel.shake(8.0)
				Sfx.play("explosion", 0.6)
				stunned = 1.4
				_set_ai(AI.RECOVER)
			elif _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Leaper: hops around at a distance, then pounces in a long arc ---
func _think_leaper(delta: float, dx: float, dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			var want := 0.0
			if dist > 230.0:
				want = facing
			elif dist < 150.0:
				want = -facing
			if is_on_floor():
				velocity.x = move_toward(velocity.x, want * spd(), 1400.0 * delta)
				# Restless little hops (and up onto platforms after the target).
				if _jump_cd <= 0.0 and randf() < 0.02:
					_jump(70.0, want * spd())
				_follow_vertically(dx)
			if dist < data.attack_range and _t > 0.9 and is_on_floor():
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				# Arc onto where the target will be in ~0.55 s.
				var flight := 0.55
				var target: Vector2 = player.global_position + player.velocity * flight * smart()
				var ddx := target.x - global_position.x
				var ddy := target.y - global_position.y
				velocity = Vector2(clampf(ddx / flight, -900.0, 900.0), clampf(ddy / flight - 0.5 * GRAVITY * flight, -MAX_JUMP_V, -350.0))
				Sfx.play("dash", 1.5)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			if not _attack_hit and hurtbox_rect().grow(10).intersects(player.hurtbox()):
				_attack_hit = true
				_hit_player(damage())
				velocity.x *= -0.4   # bounce off
			if (_t > 0.15 and is_on_floor()) or _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Golem: slow giant. Smashes close up, sends shockwaves from afar ---
var _golem_slam := false
func _think_golem(delta: float, dx: float, dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = move_toward(velocity.x, facing * spd(), 600.0 * delta)
			_drop_down()
			if dist < 130.0 and _attack_slot_free():
				_golem_slam = false
				_set_ai(AI.WINDUP)
			elif dist < data.attack_range and _t > 2.2:
				_golem_slam = true
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup * (1.0 if _golem_slam else 0.75) * (0.65 if enraged() else 1.0):
				_set_ai(AI.ATTACK)
				GameFeel.shake(6.0 if _golem_slam else 3.0)
				Sfx.play("explosion", 0.5)
				if _golem_slam:
					for dir in [-1.0, 1.0]:
						var p := EnemyProjectile.new()
						p.style = "wave"
						p.velocity = Vector2(dir * 430.0, 0.0)
						p.damage = damage()
						p.knockback = Vector2(dir * 300.0, -350.0)
						p.lifetime = 1.5
						p.position = global_position + Vector2(dir * 50.0, 0.0)
						get_parent().add_child(p)
				else:
					var box := Rect2(global_position + Vector2(-150.0 if facing < 0 else 0.0, -data.size.y), Vector2(150, data.size.y))
					if box.intersects(player.hurtbox()):
						_hit_player(damage())
		AI.ATTACK:
			if _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Wisp: small swarm light. Circles the target, then dives and bursts ---
var _orbit := randf() * TAU
func _think_wisp(delta: float, dx: float, dist: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	match ai:
		AI.CHASE, AI.IDLE:
			_orbit += delta * 1.6
			var goal: Vector2 = player.global_position + Vector2(cos(_orbit) * 170.0, -float(data.hover) + sin(_orbit * 2.0) * 40.0)
			velocity = velocity.move_toward((goal - global_position).limit_length(spd()), 900.0 * delta)
			if dist < data.attack_range and _t > 1.6 + fmod(float(net_id) * 0.37, 1.2):
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity = velocity.move_toward(Vector2.ZERO, 1200.0 * delta)
			if _t >= data.windup:
				var target: Vector2 = player.global_position + Vector2(0, -40)
				velocity = (target - global_position).normalized() * float(data.dive_speed) * (0.55 if slowed > 0.0 else 1.0)
				Sfx.play("dash", 1.8)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			if hurtbox_rect().grow(16).intersects(player.hurtbox()) or is_on_floor() or _t >= data.active:
				_wisp_burst()
		_:
			_set_ai(AI.CHASE)


## Wisp dive ends in a small burst that hurts every player close by.
func _wisp_burst() -> void:
	var ring := RingFx.new()
	ring.position = global_position + Vector2(0, -14)
	ring.radius = float(data.blast_radius)
	ring.color = _palette().accent
	get_parent().add_child(ring)
	Sfx.play("explosion", 1.4)
	for pl in get_tree().get_nodes_in_group("targets"):
		if pl.global_position.distance_to(global_position) < float(data.blast_radius) + 30.0 and pl.has_method("take_hit"):
			pl.take_hit(damage(), Vector2(signf(pl.global_position.x - global_position.x) * 260.0, -260.0))
	_die(Vector2.ZERO)


## Explosive elites blow up shortly after dying.
func _explode_later() -> void:
	var pos := global_position + Vector2(0, -30)
	var parent := get_parent()
	await get_tree().create_timer(0.55).timeout
	if not is_instance_valid(parent):
		return
	var ring := RingFx.new()
	ring.position = pos
	ring.radius = 120.0
	ring.color = Color(1.0, 0.5, 0.2)
	parent.add_child(ring)
	Sfx.play("explosion", 0.9)
	GameFeel.shake(6.0)
	var tree := get_tree() if is_inside_tree() else (parent.get_tree() if is_instance_valid(parent) else null)
	if tree == null or Net.is_guest():
		return   # the host decides the damage in co-op
	for pl in tree.get_nodes_in_group("targets"):
		if pl.global_position.distance_to(pos) < 130.0:
			pl.take_hit(int(round(float(data.damage) * level_mult)), Vector2(signf(pl.global_position.x - pos.x) * 400.0, -300.0))


# ---------------------------------------------------------------------------
# The special types: one new one per stage from stage 5 on
# ---------------------------------------------------------------------------

## Side effect of an attack on a player: "slow" (seconds), "pull" (speed),
## "drain" / "refund" (share of max energy). The partner's own game applies
## it when the target is only their puppet here.
func _affect(target: Node, what: String, v: float) -> void:
	if target.get("puppet"):
		if not target.is_clone:
			Net.send({"t": "est", "an": target.net_owner, "w": what, "v": v})
	else:
		apply_effect(target, what, v)


static func apply_effect(p: Node, what: String, v: float) -> void:
	if not is_instance_valid(p) or not p.is_alive():
		return
	match what:
		"slow":
			p.env_slow_t = maxf(p.env_slow_t, v)
		"pull":
			p.env_push = v
			p.env_push_t = 0.25
			p.env_slow_t = maxf(p.env_slow_t, 0.25)
		"drain":
			p.add_energy(-float(p.stats.max_energy) * v)
			GameFeel.text_popup(p.global_position + Vector2(0, -120), "ENERGIE GESTOHLEN", Color(1.0, 0.85, 0.3))
		"refund":
			p.add_energy(float(p.stats.max_energy) * v)
			GameFeel.text_popup(p.global_position + Vector2(0, -120), "ENERGIE ZURÜCK", Color(1.0, 0.85, 0.3))


## A hazard lying on the ground for a while (glass splinters).
func _ground_patch(style: String, seconds: float) -> void:
	var p := EnemyProjectile.new()
	p.style = style
	p.persistent = true
	p.hit_every = 0.5
	p.damage = maxi(1, damage() / 3)
	p.knockback = Vector2(0, -220)
	p.lifetime = seconds
	p.position = Vector2(global_position.x, MapGen.floor_at(global_position.x))
	get_parent().add_child(p)


## What a type leaves behind when it dies (host / solo only).
func _death_special() -> void:
	var parent := get_parent()
	# Leerenbrut bursts into two Brutlinge.
	if data.has("split") and parent and parent.has_method("spawn_minion"):
		for dir in [-1.0, 1.0]:
			var m: Enemy = parent.spawn_minion(String(data.split), global_position.x + dir * 24.0)
			m.level_mult = level_mult
			m.global_position.y = global_position.y - 20.0
			m.velocity = Vector2(dir * 260.0, -420.0)
			m.stunned = 0.3
			m._spawn_t = SPAWN_TIME
	# Glasbulle shatters into flying splinters.
	for i in int(data.get("shatter", 0)):
		var p := EnemyProjectile.new()
		var ang := -PI * (0.12 + 0.76 * float(i) / maxf(float(data.shatter) - 1.0, 1.0))
		p.style = "splinter"
		p.velocity = Vector2(cos(ang), sin(ang)) * 460.0
		p.gravity = 900.0
		p.damage = maxi(1, damage() / 2)
		p.knockback = Vector2(signf(cos(ang)) * 200.0, -160.0)
		p.lifetime = 1.3
		p.position = global_position + Vector2(0, -data.size.y * 0.5)
		parent.add_child(p)
	# Erinnerungsdieb drops what it stole.
	if _carry > 0.0:
		if is_instance_valid(_robbed):
			_affect(_robbed, "refund", _carry)
		_carry = 0.0


## Echo-Schüler: gone in a puff, a log takes the hit, it reappears behind
## the attacker.
func _substitute() -> void:
	_log_pos = global_position
	_log_t = 0.8
	GameFeel.hit_spark(global_position + Vector2(0, -40), facing, Color(0.85, 0.85, 0.9), 1.6)
	GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 24), "TAUSCH!", Color(0.8, 0.85, 1.0))
	var margin: float = data.size.x * 0.5 + 6.0
	var x: float = player.global_position.x - player.facing * 230.0
	if x < arena.x + margin or x > arena.y - margin:
		x = player.global_position.x + player.facing * 230.0
	global_position.x = clampf(x, arena.x + margin, arena.y - margin)
	facing = signf(player.global_position.x - global_position.x)
	velocity = Vector2.ZERO
	Sfx.play("dash", 1.7)
	_set_ai(AI.RECOVER)
	_t = float(data.recover) * 0.5


## Plain strike in front, as the walkers do it (shared by a few types).
func _strike(reach: float) -> void:
	if _attack_hit:
		return
	var box := Rect2(global_position + Vector2(-reach if facing < 0 else 0.0, -data.size.y), Vector2(reach, data.size.y))
	if box.intersects(player.hurtbox()):
		_attack_hit = true
		_hit_player(damage())


# --- Standartenträger: keeps back, everyone near the banner is faster and
#     tougher. Alone, it fights with the pole. ---
func _think_banner(delta: float, dx: float, dist: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	var allies := 0
	_tick -= delta
	var pulse := _tick <= 0.0
	if pulse:
		_tick = 0.3
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not e is Enemy or e.ai == AI.DEAD or e.type_key == "banner":
			continue
		allies += 1
		if pulse and absf(e.global_position.x - global_position.x) < float(data.aura):
			e._buffed = 0.6
	match ai:
		AI.CHASE:
			var want := 0.0
			if allies > 0:
				if dist < data.keep_distance:
					want = -facing
				elif dist > data.attack_range:
					want = facing
			else:
				want = facing
				if dist < 95.0 and _t > 0.5:
					_set_ai(AI.WINDUP)
			velocity.x = move_toward(velocity.x, want * spd(), 1000.0 * delta)
			if allies == 0:
				_follow_vertically(dx)
			if allies > 0 and dist < 130.0 and _smart_roll(0.04):
				_jump(150.0, -facing * spd() * 1.8)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				velocity.x = facing * 220.0
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			_strike(120.0)
			if _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Sandläufer: travels under the ground (untouchable), bursts out under
#     the target, then lies in the open for a moment. ---
func _think_burrower(delta: float, dx: float, _dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			var lead: float = player.velocity.x * 0.35 * smart()
			var to: float = player.global_position.x + lead - global_position.x
			velocity.x = move_toward(velocity.x, signf(to) * spd() if absf(to) > 14.0 else 0.0, 1600.0 * delta)
			_drop_down(true)
			if absf(to) < 30.0 and _t > 1.0:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				Sfx.play("explosion", 1.3)
				GameFeel.shake(3.0)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			velocity.x = 0.0
			if not _attack_hit:
				var box := Rect2(global_position + Vector2(-46, -150), Vector2(92, 150))
				if box.intersects(player.hurtbox()):
					_attack_hit = true
					_hit_player(damage())
			if _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Leerenmagier: floats out of reach. In turn: a void pillar under the
#     target, then a slow ball that follows it. ---
func _think_warlock(delta: float, dx: float, dist: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	var hover_y: float = MapGen.floor_at(global_position.x) - float(data.hover) + sin(_anim * 2.0) * 10.0
	match ai:
		AI.CHASE, AI.IDLE:
			var want := 0.0
			if dist > data.attack_range:
				want = facing
			elif dist < data.keep_distance:
				want = -facing
			velocity.x = move_toward(velocity.x, want * spd(), 800.0 * delta)
			velocity.y = move_toward(velocity.y, (hover_y - global_position.y) * 3.0, 900.0 * delta)
			if _t > 1.3 and dist <= data.attack_range:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity = velocity.move_toward(Vector2.ZERO, 1200.0 * delta)
			if _t >= data.windup:
				_cuts += 1
				if _cuts % 2 == 1:
					var p := EnemyProjectile.new()
					var x: float = player.global_position.x + player.velocity.x * 0.4 * smart()
					p.style = "pillar"
					p.arm = 0.75
					p.lifetime = 1.15
					p.persistent = true
					p.hit_every = 1.0
					p.scale_k = 0.8
					p.damage = damage()
					p.knockback = Vector2(160, -560)
					p.position = Vector2(clampf(x, arena.x + 30.0, arena.y - 30.0), MapGen.floor_at(x))
					get_parent().add_child(p)
					Sfx.play("aura", 0.7)
				else:
					var p = _shoot(Vector2(facing, -0.1), data.projectile_speed, -50.0, "orb")
					p.homing = 1.8
					p.lifetime = 4.0
					Sfx.play("shot", 0.5)
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
			velocity.y = move_toward(velocity.y, (hover_y - global_position.y) * 3.0, 900.0 * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Klingenpuppe: winds itself up, then whirls after the target and cuts
#     again and again. Dizzy afterwards. ---
func _think_spinner(delta: float, dx: float, dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = move_toward(velocity.x, facing * spd(), 900.0 * delta)
			_follow_vertically(dx)
			if dist < data.attack_range and _t > 0.8 and absf(player.global_position.y - global_position.y) < 90.0:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				_tick = 0.0
				Sfx.play("swing", 0.8)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = move_toward(velocity.x, facing * spd() * 2.3, 700.0 * delta)
			_tick -= delta
			if _tick <= 0.0 and hurtbox_rect().grow(30).intersects(player.hurtbox()):
				_tick = 0.45
				_hit_player(damage())
				Sfx.play("swing", 1.3)
			if _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * 0.5 * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Sonnenspiegel: stands still, turns after the target, locks its aim
#     and then burns a ray along that line. ---
const RAY_LENGTH := 900.0
func _ray_from() -> Vector2:
	return global_position + Vector2(0, -data.size.y * 0.78)


func _think_turret(delta: float, dx: float, dist: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	facing = signf(dx) if dx != 0.0 else facing
	var want: float = (player.hurtbox().get_center() - _ray_from()).angle()
	match ai:
		AI.CHASE:
			_aim_ang = lerp_angle(_aim_ang, want, clampf(5.0 * delta, 0.0, 1.0))
			if _t > 1.0 and dist < data.attack_range:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			# The last third of the charge the mirror no longer follows.
			if _t < float(data.windup) * 0.65:
				_aim_ang = lerp_angle(_aim_ang, want, clampf(9.0 * delta, 0.0, 1.0))
			if _t >= data.windup:
				var a := _ray_from()
				var b := a + Vector2.from_angle(_aim_ang) * RAY_LENGTH
				for pl in get_tree().get_nodes_in_group("targets"):
					if not pl.is_alive():
						continue
					var c: Vector2 = pl.hurtbox().get_center()
					if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < 38.0:
						pl.take_hit(damage(), Vector2(signf(cos(_aim_ang)) * float(data.knockback.x), data.knockback.y))
				Sfx.play("shot", 0.4)
				GameFeel.shake(2.0)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			if _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Erinnerung: faded, it drifts behind the target and is hard to hurt.
#     To strike it has to become solid, and stays so for a while. ---
func _think_ghost(delta: float, dx: float, _dist: float) -> void:
	match ai:
		AI.CHASE, AI.IDLE:
			facing = signf(dx) if dx != 0.0 else facing
			if is_on_floor() and player.global_position.y > global_position.y + 20.0:
				global_position.y += 3.0   # sinks through platforms
			var goal: Vector2 = player.global_position + Vector2(-player.facing * 80.0, 0.0)
			goal.x = clampf(goal.x, arena.x + 30.0, arena.y - 30.0)
			velocity = velocity.move_toward((goal - global_position).limit_length(spd() * 2.4), 1400.0 * delta)
			if (_t > 1.5 and global_position.distance_to(goal) < 70.0) or _t > 3.5:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			facing = signf(dx) if dx != 0.0 else facing
			velocity = velocity.move_toward(Vector2.ZERO, 1600.0 * delta)
			if _t >= data.windup:
				Sfx.play("swing", 0.6)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			if not _attack_hit:
				var box := Rect2(global_position + Vector2(-100.0 if facing < 0 else 0.0, -data.size.y), Vector2(100, data.size.y))
				if box.intersects(player.hurtbox()):
					_attack_hit = true
					if _hit_player(damage()):
						_affect(player, "slow", 1.2)   # the cold of it
			if _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			facing = signf(dx) if dx != 0.0 else facing
			velocity = velocity.move_toward(Vector2(facing * spd() * 0.5, (player.global_position.y - global_position.y) * 2.0), 600.0 * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Zerrling: walks, then is suddenly somewhere else, right next to the
#     target, and strikes. ---
func _think_glitch(delta: float, dx: float, dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = move_toward(velocity.x, facing * spd() if dist > 60.0 else 0.0, 1400.0 * delta)
			if _t > 0.9 + fmod(float(net_id) * 0.31, 0.6) and dist < 620.0:
				GameFeel.hit_spark(global_position + Vector2(0, -40), facing, Color(0.3, 1.0, 0.9), 1.3)
				var margin: float = data.size.x * 0.5 + 6.0
				var side: float = [-1.0, 1.0].pick_random()
				var x: float = player.global_position.x + side * randf_range(75.0, 110.0)
				if x < arena.x + margin or x > arena.y - margin:
					x = player.global_position.x - side * 90.0
				global_position.x = clampf(x, arena.x + margin, arena.y - margin)
				if player.is_on_floor():
					global_position.y = player.global_position.y
				facing = signf(player.global_position.x - global_position.x)
				velocity = Vector2.ZERO
				Sfx.play("dash", 2.0)
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				velocity.x = facing * float(data.lunge)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * 0.8 * delta)
			_strike(float(data.attack_range) + 20.0)
			if _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Flutschlinger: barely moves. Its arm catches the target, holds it and
#     drags it in until someone hits the Schlinger. ---
func _think_grabber(delta: float, dx: float, dist: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	var dy: float = absf(player.global_position.y - global_position.y)
	match ai:
		AI.CHASE:
			velocity.x = move_toward(velocity.x, facing * spd() if dist > 120.0 else 0.0, 400.0 * delta)
			_drop_down()
			if dist < data.attack_range and dy < 150.0 and _t > 1.2:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				_grab = null
				if dist < float(data.attack_range) + 30.0 and dy < 170.0 and _hit_player(maxi(1, damage() / 2), 0.0):
					_grab = player
					_tick = 0.6
				Sfx.play("swing", 0.5)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			var held: bool = is_instance_valid(_grab) and _grab.is_alive() and _t < float(data.active) \
				and _grab.global_position.distance_to(global_position) < float(data.attack_range) + 140.0
			if held:
				var gd: float = global_position.x - _grab.global_position.x
				_pull_t -= delta
				if _pull_t <= 0.0:
					_pull_t = 0.12
					_affect(_grab, "pull", signf(gd) * 420.0 if absf(gd) > 70.0 else 0.0)
				_tick -= delta
				if _tick <= 0.0:
					_tick = 0.6
					_grab.take_hit(maxi(1, int(damage() * 0.4)), Vector2.ZERO)
			elif _grab != null or _t >= 0.35:
				_grab = null
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


# --- Erinnerungsdieb: a quick stab steals energy, then it runs with it.
#     Caught in time, it drops the loot. ---
func _think_thief(delta: float, dx: float, dist: float) -> void:
	if _carry <= 0.0:
		_think_melee(delta, dx, dist)
		return
	if ai != AI.CHASE:
		_set_ai(AI.CHASE)
	facing = -signf(dx) if dx != 0.0 else facing
	velocity.x = move_toward(velocity.x, facing * spd(), 1800.0 * delta)
	# Cornered at the wall: over the pursuer and away the other way.
	var margin: float = data.size.x * 0.5 + 30.0
	var cornered: bool = global_position.x < arena.x + margin or global_position.x > arena.y - margin
	if cornered and dist < 220.0 and is_on_floor() and _jump_cd <= 0.0:
		_jump(190.0, signf(dx) * spd() * 1.6)
	_tick -= delta
	if _tick <= 0.0:
		# Got away with it: the memory feeds it.
		_carry = 0.0
		hp = minf(max_hp, hp + max_hp * 0.3)
		_hp_bar = 2.0
		GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 20), "+HP", Color(0.4, 1.0, 0.5))


# --- Leerenritter: guards while it walks. Close: heavy cut. Mid range:
#     shield rush. Far: a blade wave. Open after each of them. ---
func _think_knight(delta: float, dx: float, dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = move_toward(velocity.x, facing * spd() if dist > 110.0 else 0.0, 700.0 * delta)
			_follow_vertically(dx)
			var same_height: bool = absf(player.global_position.y - global_position.y) < 100.0
			if _t > 0.7 and (same_height or _t > 3.0):
				if dist < 150.0 and same_height:
					_move = 0
					_set_ai(AI.WINDUP)
				elif dist < 430.0 and _t > 1.4 and same_height:
					_move = 1
					_set_ai(AI.WINDUP)
				elif _t > 2.2:
					_move = 2
					_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0 if _move != 1 else -facing * 50.0, FRICTION * delta)
			if _t >= data.windup:
				match _move:
					0:
						velocity.x = facing * float(data.lunge)
						Sfx.play("swing", 0.5)
					1:
						Sfx.play("dash", 0.6)
					2:
						var p = _shoot(_aim_at_player(float(data.projectile_speed), -60.0), data.projectile_speed, -60.0, "crescent")
						p.lifetime = 1.6
						Sfx.play("swing", 0.7)
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			match _move:
				0:
					velocity.x = move_toward(velocity.x, 0.0, FRICTION * 0.8 * delta)
					_strike(float(data.attack_range) + 20.0)
				1:
					velocity.x = facing * 760.0 * (0.55 if slowed > 0.0 else 1.0)
					if not _attack_hit and hurtbox_rect().grow(8).intersects(player.hurtbox()):
						_attack_hit = true
						_hit_player(damage())
			if _t >= [0.2, 0.42, 0.15][_move]:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


## Keeps enemies from stacking into one blob.
func _separate_from_others(delta: float) -> void:
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not other is Enemy or other.ai == AI.DEAD:
			continue
		var d: float = global_position.x - other.global_position.x
		if absf(d) < 40.0:
			var push := (40.0 - absf(d)) * (signf(d) if d != 0.0 else randf_range(-1, 1)) * 8.0
			global_position.x += push * delta


func _death_burst() -> void:
	var c: Color = _palette().body
	for i in 4:
		GameFeel.hit_spark(global_position + Vector2(randf_range(-20, 20), randf_range(-data.size.y, -10)),
			[-1.0, 1.0].pick_random(), c.lightened(0.4), 1.3)


# ---------------------------------------------------------------------------
# Visuals
# ---------------------------------------------------------------------------

func _palette() -> Dictionary:
	var p := _base_palette()
	if theme_tint.a > 0.0 and type_key != "boss":
		p.body = Color(p.body).lerp(theme_tint.darkened(0.5), 0.35)
	return p


func _base_palette() -> Dictionary:
	match type_key:
		"flyer":
			return {"body": Color(0.16, 0.12, 0.2), "accent": Color(0.95, 0.25, 0.3), "mask": Color(0.95, 0.94, 0.88)}
		"shield":
			return {"body": Color(0.3, 0.3, 0.36), "accent": Color(0.85, 0.7, 0.3), "mask": Color(0.9, 0.85, 0.75)}
		"bomber":
			return {"body": Color(0.3, 0.18, 0.12), "accent": Color(1.0, 0.55, 0.15), "mask": Color(0.95, 0.8, 0.65)}
		"assassin":
			return {"body": Color(0.1, 0.1, 0.12), "accent": Color(0.75, 0.75, 0.85), "mask": Color(0.92, 0.92, 0.95)}
		"shaman":
			return {"body": Color(0.18, 0.28, 0.2), "accent": Color(0.4, 1.0, 0.55), "mask": Color(0.9, 0.9, 0.8)}
		"charger":
			return {"body": Color(0.35, 0.22, 0.16), "accent": Color(0.95, 0.9, 0.8), "mask": Color(0.2, 0.15, 0.12)}
		"archer":
			return {"body": Color(0.22, 0.2, 0.3), "accent": Color(0.6, 0.3, 0.9), "mask": Color(0.85, 0.85, 0.9)}
		"brute":
			return {"body": Color(0.25, 0.32, 0.5), "accent": Color(0.9, 0.9, 0.95), "mask": Color(0.95, 0.8, 0.6)}
		"lancer":
			return {"body": Color(0.2, 0.24, 0.32), "accent": Color(0.75, 0.8, 0.95), "mask": Color(0.92, 0.9, 0.85)}
		"leaper":
			return {"body": Color(0.14, 0.1, 0.2), "accent": Color(0.75, 0.35, 1.0), "mask": Color(0.95, 0.93, 0.98)}
		"golem":
			return {"body": Color(0.45, 0.36, 0.25), "accent": Color(1.0, 0.6, 0.2), "mask": Color(0.9, 0.85, 0.7)}
		"wisp":
			return {"body": Color(0.35, 0.2, 0.6), "accent": Color(0.7, 0.5, 1.0), "mask": Color(0.97, 0.95, 1.0)}
		"duelist":
			return {"body": Color(0.42, 0.12, 0.16), "accent": Color(0.95, 0.75, 0.35), "mask": Color(0.96, 0.92, 0.82)}
		"banner":
			return {"body": Color(0.16, 0.26, 0.42), "accent": Color(1.0, 0.8, 0.3), "mask": Color(0.94, 0.92, 0.86)}
		"hooker":
			return {"body": Color(0.18, 0.32, 0.36), "accent": Color(0.72, 0.76, 0.82), "mask": Color(0.86, 0.82, 0.7)}
		"burrower":
			return {"body": Color(0.62, 0.44, 0.22), "accent": Color(1.0, 0.75, 0.35), "mask": Color(0.92, 0.84, 0.66)}
		"student":
			return {"body": Color(0.18, 0.4, 0.3), "accent": Color(0.75, 1.0, 0.85), "mask": Color(0.95, 0.88, 0.76)}
		"warlock":
			return {"body": Color(0.2, 0.1, 0.36), "accent": Color(0.8, 0.45, 1.0), "mask": Color(0.92, 0.88, 1.0)}
		"spinner":
			return {"body": Color(0.5, 0.34, 0.22), "accent": Color(0.85, 0.9, 0.95), "mask": Color(0.96, 0.9, 0.8)}
		"juggernaut":
			return {"body": Color(0.2, 0.27, 0.36), "accent": Color(0.6, 0.66, 0.72), "mask": Color(0.85, 0.7, 0.55)}
		"turret":
			return {"body": Color(0.6, 0.44, 0.18), "accent": Color(1.0, 0.85, 0.35), "mask": Color(0.85, 0.95, 1.0)}
		"ghost":
			return {"body": Color(0.5, 0.62, 0.82), "accent": Color(0.75, 0.95, 1.0), "mask": Color(0.96, 0.98, 1.0)}
		"brood", "broodling":
			return {"body": Color(0.24, 0.08, 0.3), "accent": Color(1.0, 0.35, 0.75), "mask": Color(0.9, 0.8, 0.95)}
		"glitch":
			return {"body": Color(0.12, 0.14, 0.2), "accent": Color(0.3, 1.0, 0.9), "mask": Color(0.95, 0.95, 1.0)}
		"grabber":
			return {"body": Color(0.08, 0.2, 0.28), "accent": Color(0.35, 0.9, 0.95), "mask": Color(0.8, 0.95, 0.95)}
		"glassbull":
			return {"body": Color(0.55, 0.75, 0.85), "accent": Color(1.0, 0.7, 0.35), "mask": Color(0.92, 0.98, 1.0)}
		"thief":
			return {"body": Color(0.22, 0.24, 0.2), "accent": Color(1.0, 0.85, 0.35), "mask": Color(0.93, 0.93, 0.88)}
		"knight":
			return {"body": Color(0.1, 0.08, 0.16), "accent": Color(0.7, 0.3, 1.0), "mask": Color(0.75, 0.75, 0.85)}
		"sunorb":
			return {"body": Color(1.0, 0.75, 0.25), "accent": Color(1.0, 0.9, 0.5), "mask": Color(1.0, 1.0, 0.9)}
		"shard":
			return {"body": Color(0.9, 0.9, 0.86), "accent": Color(0.9, 0.15, 0.3), "mask": Color(0.95, 0.94, 0.9)}
		"boss":
			return {"body": Color(0.12, 0.1, 0.14), "accent": Color(0.9, 0.2, 0.35), "mask": Color(0.95, 0.95, 0.9)}
	return {"body": Color(0.18, 0.16, 0.2), "accent": Color(0.9, 0.3, 0.25), "mask": Color(0.95, 0.94, 0.88)}


func _draw() -> void:
	var pal := _palette()
	var white := _flash > 0.0
	var body: Color = Color.WHITE if white else pal.body
	var accent: Color = Color.WHITE if white else pal.accent
	var mask: Color = Color.WHITE if white else pal.mask
	var alpha := 1.0
	if ai == AI.DEAD:
		alpha = clampf(1.0 - _death_t / 0.6, 0.0, 1.0)
		body.a = alpha
		accent.a = alpha
		mask.a = alpha

	var f := facing
	var bob := sin(_anim * 10.0) * 2.0 if ai == AI.CHASE else 0.0
	var lean := 0.0
	if ai == AI.WINDUP:
		lean = -6.0 * f     # pull back
	elif ai == AI.ATTACK:
		lean = 10.0 * f     # lunge
	elif ai == AI.HURT:
		lean = -8.0 * f

	# Elites: golden aura and bigger body
	if elite and ai != AI.DEAD:
		for i in 3:
			draw_circle(Vector2(0, -data.size.y * 0.5), data.size.y * (0.55 + i * 0.12) + sin(_anim * 6.0 + i) * 4.0, Color(1.0, 0.8, 0.2, 0.1 / (i + 1)))
	if slowed > 0.0 and ai != AI.DEAD:
		draw_arc(Vector2(0, -data.size.y * 0.5), data.size.y * 0.6, _anim * 3.0, _anim * 3.0 + 4.0, 16, Color(1.0, 0.55, 0.15, 0.6), 3.0)
	# Ground shadow (shrinks while airborne)
	if ai != AI.DEAD and not _is_flyer() and not is_buried():
		var sk := 1.0 if _floor() else 0.6
		draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.25))
		draw_circle(Vector2.ZERO, data.size.x * 0.6 * sk, Color(0, 0, 0, 0.28 * alpha))
		draw_set_transform(Vector2.ZERO)
	# Just spawned: it steps out of a small rift of void.
	if _spawn_t < SPAWN_TIME and type_key != "boss":
		var k := _spawn_t / SPAWN_TIME
		var ra := sin(k * PI)
		draw_set_transform(Vector2(0, -data.size.y * 0.5), 0.0, Vector2(0.35 + 0.3 * ra, 1.0))
		draw_circle(Vector2.ZERO, data.size.y * 0.7, Color(0.45, 0.2, 0.85, 0.35 * ra))
		draw_circle(Vector2.ZERO, data.size.y * 0.45, Color(0.05, 0.0, 0.1, 0.6 * ra))
		draw_set_transform(Vector2.ZERO)
	if elite:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * 1.15)
	match type_key:
		"archer":
			_draw_archer(f, bob, lean, body, accent, mask)
		"brute":
			_draw_brute(f, bob, lean, body, accent, mask)
		"flyer":
			_draw_flyer(f, lean, body, accent, mask)
		"shield":
			_draw_shield(f, bob, lean, body, accent, mask)
		"bomber":
			_draw_bomber(f, bob, lean, body, accent, mask)
		"assassin":
			_draw_assassin(f, bob, lean, body, accent, mask)
		"shaman":
			_draw_shaman(f, bob, lean, body, accent, mask)
		"charger":
			_draw_charger(f, bob, lean, body, accent, mask)
		"lancer":
			_draw_lancer(f, bob, lean, body, accent, mask)
		"leaper":
			_draw_leaper(f, body, accent, mask)
		"golem":
			_draw_golem(f, bob, lean, body, accent, mask)
		"wisp":
			_draw_wisp(f, body, accent, mask)
		"sunorb":
			var c := Vector2(0, -data.size.y * 0.5)
			for i in 8:
				var ang := _anim * 1.4 + i * TAU / 8.0
				draw_line(c + Vector2(cos(ang), sin(ang)) * 20.0, c + Vector2(cos(ang), sin(ang)) * (32.0 + sin(_anim * 6.0 + i) * 5.0), Color(accent, 0.8 * alpha), 3.0)
			draw_circle(c, 22.0, Color(accent, 0.35 * alpha))
			draw_circle(c, 16.0, body)
			draw_circle(c, 8.0, mask)
		"shard":
			var c := Vector2(0, -data.size.y * 0.5 + sin(_anim * 5.0) * 3.0)
			var rot := _anim * 2.0 if ai != AI.ATTACK else _anim * 14.0
			var d0 := Vector2(cos(rot), sin(rot)) * 22.0
			draw_colored_polygon(PackedVector2Array([c + d0, c + d0.orthogonal() * 0.5, c - d0 * 0.7]), mask)
			draw_colored_polygon(PackedVector2Array([c + d0, c - d0.orthogonal() * 0.45, c - d0 * 0.7]), mask.darkened(0.15))
			_eye(c, accent, 3.0)
		_:
			if not EnemyArt.draw(self, bob, lean, body, accent, mask):
				_draw_grunt(f, bob, lean, body, accent, mask)
	draw_set_transform(Vector2.ZERO)
	if elite and ai != AI.DEAD:
		var label := "%s · LV %d" % [EnemyData.ELITE_AFFIXES.get(affix, "Elite"), level()]
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string_outline(font, Vector2(-w * 0.5, -data.size.y - 30), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(-w * 0.5, -data.size.y - 30), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.85, 0.3))

	# Inside a Standartenträger's aura: small golden arrows rising.
	if _buffed > 0.0 and ai != AI.DEAD:
		for i in 3:
			var ph := fmod(_anim * 1.1 + i * 0.33, 1.0)
			var ap := Vector2((i - 1) * data.size.x * 0.45, -data.size.y * (0.1 + 0.9 * ph))
			draw_polyline(PackedVector2Array([ap + Vector2(-5, 5), ap, ap + Vector2(5, 5)]), Color(1.0, 0.8, 0.3, 0.9 * (1.0 - ph)), 2.5)
	# Stunned: little stars circling the head
	if stunned > 0.0 and ai != AI.DEAD:
		for i in 3:
			var ang := _anim * 6.0 + i * TAU / 3.0
			draw_circle(Vector2(cos(ang) * 18.0, -data.size.y - 10 + sin(ang) * 5.0), 4.0, Color(1.0, 0.9, 0.3))

	# Attack telegraph: "!" and a glow while winding up.
	if ai == AI.WINDUP:
		var k := clampf(_t / maxf(data.windup, 0.01), 0.0, 1.0)
		var top := Vector2(0, -data.size.y - 26)
		draw_circle(top, 10.0 + 4.0 * k, Color(1.0, 0.85, 0.2, 0.25 + 0.5 * k))
		draw_string(ThemeDB.fallback_font, top + Vector2(-4, 7), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.9))

	# Bleeding (cut wounds): drops falling off the body.
	if _bleed_t > 0.0 and ai != AI.DEAD:
		for i in 3:
			var ph := fmod(_anim * 1.6 + i * 0.33, 1.0)
			draw_rect(Rect2(Vector2((i - 1) * data.size.x * 0.25, -data.size.y * (0.6 - 0.5 * ph)), Vector2(3, 5)), Color(0.8, 0.05, 0.1, 0.9 * (1.0 - ph)))
	# Burning (Rasengan fire): small flames licking up.
	if _burn_t > 0.0 and ai != AI.DEAD:
		for i in 4:
			var ph := fmod(_anim * 2.2 + i * 0.27, 1.0)
			var x: float = (i - 1.5) * data.size.x * 0.22 + sin(_anim * 9.0 + i) * 3.0
			draw_circle(Vector2(x, -data.size.y * (0.25 + 0.6 * ph)), 5.0 * (1.0 - ph) + 1.5, Color(1.0, 0.5 + 0.3 * ph, 0.1, 0.85 * (1.0 - ph)))
	# HP bar shortly after a hit
	if _hp_bar > 0.0 and ai != AI.DEAD:
		var a := clampf(_hp_bar, 0.0, 1.0)
		var w := maxf(50.0, data.size.x + 10.0)
		var y: float = -data.size.y - 16.0
		draw_rect(Rect2(-w / 2 - 2, y - 2, w + 4, 8), Color(0, 0, 0, 0.7 * a))
		draw_rect(Rect2(-w / 2, y, w * clampf(hp / max_hp, 0.0, 1.0), 4), Color(0.95, 0.3, 0.3, a))
		if not elite:   # elites carry it in their name tag
			var lv := "LV %d" % level()
			var lw := ThemeDB.fallback_font.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string_outline(ThemeDB.fallback_font, Vector2(-lw * 0.5, y - 5), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.7 * a))
			draw_string(ThemeDB.fallback_font, Vector2(-lw * 0.5, y - 5), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, a))


func _floor() -> bool:
	return _net_floor if net_puppet else is_on_floor()


## Glowing eye: a soft halo plus a bright core (reads well when small).
func _eye(p: Vector2, c: Color, r := 3.0) -> void:
	draw_circle(p, r * 2.2, Color(c, 0.25 * c.a))
	draw_circle(p, r, c)


func _draw_lancer(f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(_anim * 11.0) * 7.0 if ai == AI.CHASE else 0.0
	draw_line(Vector2(-6, -36), Vector2(-9 + step, 0), body, 8.0)
	draw_line(Vector2(6, -36), Vector2(9 - step, 0), body, 8.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14 + lean, -74 + bob), Vector2(14 + lean, -74 + bob), Vector2(12, -34), Vector2(-12, -34),
	]), body)
	# Shoulder plate
	draw_colored_polygon(PackedVector2Array([Vector2(-18 + lean, -74 + bob), Vector2(2 + lean, -78 + bob), Vector2(-4 + lean, -62 + bob)]), accent.darkened(0.3))
	# Spear: pulled back in the windup, thrust out in the attack
	var reach := -30.0 if ai == AI.WINDUP else (60.0 if ai == AI.ATTACK else 10.0)
	var grip := Vector2(lean + 10 * f, -56 + bob)
	var tail := grip + Vector2(-f * 60.0 + f * reach, 4)
	var tip := grip + Vector2(f * (80.0 + reach), -6)
	draw_line(tail, tip, Color(0.45, 0.32, 0.2, body.a), 4.0)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -6), tip + Vector2(f * 22, 0), tip + Vector2(0, 6)]), accent)
	# Helmet with crest and visor slit
	var head := Vector2(lean + 2 * f, -86 + bob)
	draw_circle(head, 12.0, mask)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-12, -6), head + Vector2(12, -6), head + Vector2(8, -16), head + Vector2(-8, -16)]), accent.darkened(0.2))
	draw_line(head + Vector2(-f * 4, -16), head + Vector2(-f * 18, -26), Color(0.85, 0.25, 0.25, body.a), 4.0)
	_eye(head + Vector2(5 * f, -1), Color(1.0, 0.35, 0.3, mask.a), 2.2)


func _draw_leaper(f: float, body: Color, accent: Color, mask: Color) -> void:
	var air := not _floor()
	var crouch := 8.0 if ai == AI.WINDUP else 0.0
	var stretch := 10.0 if air else 0.0
	var run := sin(_anim * 16.0) * 6.0 if ai == AI.CHASE and not air else 0.0
	var c := Vector2(0, -30 + crouch)
	# Legs (four, splayed in the air)
	for i in 2:
		var x := -12.0 + i * 24.0
		var leg_end := Vector2(x + (run if i == 0 else -run) + (f * 8.0 if air else 0.0), 0)
		draw_line(c + Vector2(x * 0.6, 6), leg_end + Vector2(-f * stretch, 0), body, 6.0)
	# Body
	draw_set_transform(c, 0.0, Vector2(1.0 + stretch * 0.03, 0.75))
	draw_circle(Vector2.ZERO, 22.0, body)
	draw_set_transform(Vector2.ZERO)
	# Tail
	draw_line(c + Vector2(-f * 18, -2), c + Vector2(-f * 40, -18 + sin(_anim * 8.0) * 6.0), body, 4.0)
	# Mask head with long horns
	var head := c + Vector2(f * 22, -10 - crouch * 0.5)
	draw_circle(head, 11.0, mask)
	draw_line(head + Vector2(-f * 2, -8), head + Vector2(-f * 16, -26), mask, 3.0)
	draw_line(head + Vector2(f * 3, -8), head + Vector2(-f * 4, -28), mask, 3.0)
	_eye(head + Vector2(f * 4, -1), Color(accent, mask.a), 2.5)
	# Rift glow on the back
	draw_circle(c + Vector2(0, -10), 5.0 + sin(_anim * 9.0), Color(accent, 0.6 * body.a))


func _draw_golem(f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(_anim * 5.0) * 6.0 if ai == AI.CHASE else 0.0
	var raise := -40.0 if ai == AI.WINDUP else (20.0 if ai == AI.ATTACK else 0.0)
	var dark := body.darkened(0.25)
	# Legs: stone pillars
	draw_rect(Rect2(-34 + step * 0.5, -40, 24, 40), dark)
	draw_rect(Rect2(10 - step * 0.5, -40, 24, 40), dark)
	# Torso: stacked boulders
	draw_colored_polygon(PackedVector2Array([
		Vector2(-44 + lean, -112 + bob), Vector2(40 + lean, -118 + bob), Vector2(46, -40), Vector2(-46, -36),
	]), body)
	draw_colored_polygon(PackedVector2Array([Vector2(-30 + lean, -112 + bob), Vector2(0 + lean, -126 + bob), Vector2(26 + lean, -114 + bob)]), dark)
	# Glowing cracks
	var glow := Color(accent, (0.6 + 0.3 * sin(_anim * 4.0)) * body.a)
	draw_polyline(PackedVector2Array([Vector2(-20 + lean, -100 + bob), Vector2(-6 + lean, -80 + bob), Vector2(-14, -60), Vector2(4, -44)]), glow, 3.0)
	draw_polyline(PackedVector2Array([Vector2(22 + lean, -104 + bob), Vector2(12 + lean, -84 + bob), Vector2(24, -64)]), glow, 3.0)
	# Arms: huge fists, raised in the windup, slammed down in the attack
	for side in [-1.0, 1.0]:
		var sh := Vector2(side * 44 + lean, -100 + bob)
		var fist := sh + Vector2(side * 14 + f * 10, 50 + raise)
		draw_line(sh, fist, dark, 18.0)
		draw_circle(fist, 16.0, body)
	# Small mask head sunk between the shoulders
	var head := Vector2(lean + f * 8, -124 + bob)
	draw_circle(head, 12.0, mask)
	_eye(head + Vector2(f * 4, -1), glow, 3.0)


func _draw_wisp(f: float, body: Color, accent: Color, mask: Color) -> void:
	var c := Vector2(0, -14)
	var pulse := 1.0 + 0.15 * sin(_anim * 10.0) + (0.4 * clampf(_t / data.windup, 0.0, 1.0) if ai == AI.WINDUP else 0.0)
	# Flame tail opposite to the movement
	var back := -velocity.normalized() if velocity.length() > 20.0 else Vector2(0, 1)
	for i in 4:
		draw_circle(c + back * (8.0 + i * 7.0), (11.0 - i * 2.2) * pulse, Color(accent, (0.45 - i * 0.1) * body.a))
	draw_circle(c, 16.0 * pulse, Color(accent, 0.25 * body.a))
	draw_circle(c, 11.0 * pulse, Color(body.lightened(0.3), body.a))
	# Tiny mask face
	draw_circle(c + Vector2(f * 2, 0), 7.0, mask)
	draw_circle(c + Vector2(f * 2 - 2.5, -1), 1.6, Color(0, 0, 0, mask.a))
	draw_circle(c + Vector2(f * 2 + 2.5, -1), 1.6, Color(0, 0, 0, mask.a))


func _draw_grunt(f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(_anim * 12.0) * 8.0 if ai == AI.CHASE else 0.0
	draw_line(Vector2(-6, -34), Vector2(-8 + step, 0), body, 9.0)
	draw_line(Vector2(6, -34), Vector2(8 - step, 0), body, 9.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-16 + lean, -70 + bob), Vector2(16 + lean, -70 + bob), Vector2(14, -30), Vector2(-14, -30),
	]), body)
	# Claw arm
	var arm_end := Vector2(lean + f * (34.0 if ai == AI.ATTACK else 18.0), -52 + bob)
	draw_line(Vector2(lean + 6 * f, -62 + bob), arm_end, body, 7.0)
	for i in 3:
		draw_line(arm_end, arm_end + Vector2(f * 10, -6 + i * 6), accent, 2.5)
	# Bone mask with red eye slits
	var head := Vector2(lean + 2 * f, -80 + bob)
	draw_circle(head, 13.0, mask)
	draw_line(head + Vector2(2 * f, -3), head + Vector2(9 * f, -4), accent, 3.0)
	_eye(head + Vector2(6 * f, -3.5), Color(accent, 0.8 * mask.a), 2.0)
	draw_line(head + Vector2(-3 * f, 5), head + Vector2(9 * f, 5), Color(0.2, 0.2, 0.2, mask.a), 2.0)


func _draw_archer(f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(_anim * 12.0) * 7.0 if ai == AI.CHASE else 0.0
	draw_line(Vector2(-5, -32), Vector2(-7 + step, 0), body, 7.0)
	draw_line(Vector2(5, -32), Vector2(7 - step, 0), body, 7.0)
	# Hooded cloak
	draw_colored_polygon(PackedVector2Array([
		Vector2(lean, -90 + bob), Vector2(15 + lean, -70 + bob), Vector2(17, -28), Vector2(-17, -28), Vector2(-15 + lean, -70 + bob),
	]), body)
	# Scarf
	draw_line(Vector2(lean - 10 * f, -68 + bob), Vector2(lean - 30 * f, -62 + bob + sin(_anim * 8.0) * 4.0), accent, 4.0)
	# Face slit
	draw_line(Vector2(lean - 2 * f, -74 + bob), Vector2(lean + 10 * f, -74 + bob), mask, 4.0)
	draw_circle(Vector2(lean + 7 * f, -74 + bob), 1.5, accent)
	# Throwing arm (raised while winding up)
	var raise := -20.0 if ai == AI.WINDUP else 0.0
	draw_line(Vector2(lean + 6 * f, -60 + bob), Vector2(lean + 22 * f, -54 + bob + raise), body, 5.0)
	if ai == AI.WINDUP:
		draw_circle(Vector2(lean + 24 * f, -56 + bob + raise), 6.0, Color(accent, 0.8))


func _draw_brute(f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(_anim * 6.0) * 6.0 if ai == AI.CHASE else 0.0
	draw_line(Vector2(-14, -40), Vector2(-16 + step, 0), body.darkened(0.3), 16.0)
	draw_line(Vector2(14, -40), Vector2(16 - step, 0), body.darkened(0.3), 16.0)
	# Big coat with white trim
	draw_colored_polygon(PackedVector2Array([
		Vector2(-34 + lean, -96 + bob), Vector2(34 + lean, -96 + bob), Vector2(30, -36), Vector2(-30, -36),
	]), body)
	draw_line(Vector2(-30, -38), Vector2(30, -38), accent, 4.0)
	draw_line(Vector2(lean, -96 + bob), Vector2(0, -38), accent, 3.0)
	# Head + cap
	var head := Vector2(lean + 4 * f, -106 + bob)
	draw_circle(head, 14.0, mask)
	draw_rect(Rect2(head + Vector2(-16, -16), Vector2(32, 8)), accent)
	draw_circle(head + Vector2(6 * f, -2), 2.0, Color(0.1, 0.1, 0.1, mask.a))
	# Giant fist (raised high during windup, slammed down on attack)
	var fist := Vector2(lean + 40 * f, -70 + bob)
	if ai == AI.WINDUP:
		fist = Vector2(lean + 20 * f, -130)
	elif ai == AI.ATTACK:
		fist = Vector2(lean + 70 * f, -30)
	draw_line(Vector2(lean + 24 * f, -88 + bob), fist, body, 12.0)
	draw_circle(fist, 13.0, mask)



func _draw_flyer(f: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	# Bat-like hollow: round body, flapping wings, bone mask, tail
	var flap := sin(_anim * (22.0 if ai == AI.ATTACK else 12.0))
	var c := Vector2(lean, -22)
	for side in [-1.0, 1.0]:
		var tip := c + Vector2(side * 46.0, -16.0 - flap * 18.0)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(side * 8, -6), tip, c + Vector2(side * 34, 4 - flap * 6), c + Vector2(side * 20, 10), c + Vector2(side * 6, 6),
		]), body.lightened(0.1))
		draw_line(c + Vector2(side * 8, -6), tip, accent, 2.0)
	draw_circle(c, 15.0, body)
	draw_line(c + Vector2(-f * 12, 6), c + Vector2(-f * 28, 18 + sin(_anim * 6.0) * 4.0), body, 3.0)
	draw_circle(c + Vector2(8 * f, -4), 9.0, mask)
	draw_line(c + Vector2(8 * f, -6), c + Vector2(15 * f, -7), accent, 2.5)
	if ai == AI.ATTACK:
		draw_line(c, c - velocity.normalized() * 40.0, Color(accent, 0.4), 8.0)


func _draw_shield(f: float, bob: float, lean: float, body: Color, accent: Color, _mask: Color) -> void:
	var step := sin(_anim * 8.0) * 6.0 if ai == AI.CHASE else 0.0
	draw_line(Vector2(-8, -36), Vector2(-10 + step, 0), body.darkened(0.3), 11.0)
	draw_line(Vector2(8, -36), Vector2(10 - step, 0), body.darkened(0.3), 11.0)
	# Armored torso + helmet with crest
	draw_rect(Rect2(Vector2(-18 + lean, -78 + bob), Vector2(36, 44)), body)
	draw_line(Vector2(-18 + lean, -60 + bob), Vector2(18 + lean, -60 + bob), accent, 3.0)
	var head := Vector2(lean + 2 * f, -88 + bob)
	draw_circle(head, 12.0, body.lightened(0.25))
	draw_rect(Rect2(head + Vector2(-2 + 5 * f, -4), Vector2(9, 3)), Color(0.05, 0.05, 0.05, body.a))
	draw_colored_polygon(PackedVector2Array([head + Vector2(-4, -10), head + Vector2(4, -10), head + Vector2(-f * 14, -24)]), accent)
	# Big tower shield in front (pushed forward on attack)
	var push := 18.0 if ai == AI.ATTACK else (-6.0 if ai == AI.WINDUP else 0.0)
	var sx := lean + f * (22.0 + push)
	var sh := Rect2(Vector2(sx - 8, -92 + bob), Vector2(16, 84))
	draw_rect(sh, accent.darkened(0.2))
	draw_rect(sh.grow(-3), body.lightened(0.15))
	draw_circle(sh.get_center(), 6.0, accent)


func _draw_bomber(f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(_anim * 10.0) * 7.0 if ai == AI.CHASE else 0.0
	draw_line(Vector2(-6, -32), Vector2(-8 + step, 0), Color(0.2, 0.2, 0.3, body.a), 8.0)
	draw_line(Vector2(6, -32), Vector2(8 - step, 0), Color(0.2, 0.2, 0.3, body.a), 8.0)
	# Round belly in a striped shirt
	draw_circle(Vector2(lean, -50 + bob), 22.0, Color(0.9, 0.9, 0.95, body.a))
	for i in 3:
		draw_line(Vector2(lean - 20, -60 + i * 10 + bob), Vector2(lean + 20, -60 + i * 10 + bob), Color(0.2, 0.3, 0.6, body.a), 3.0)
	var head := Vector2(lean + 3 * f, -80 + bob)
	draw_circle(head, 12.0, mask)
	# Bandana + eye patch
	draw_rect(Rect2(head + Vector2(-13, -12), Vector2(26, 7)), accent)
	draw_circle(head + Vector2(5 * f, -1), 3.5, Color(0.05, 0.05, 0.05, body.a))
	# Bomb in hand with a burning fuse while winding up
	var hand := Vector2(lean + 22 * f, -58 + bob + (-28.0 if ai == AI.WINDUP else 0.0))
	draw_line(Vector2(lean + 10 * f, -60 + bob), hand, body, 6.0)
	if ai != AI.RECOVER:
		draw_circle(hand + Vector2(0, -6), 9.0, Color(0.12, 0.12, 0.14, body.a))
		var spark := 0.6 + 0.4 * sin(_anim * 30.0)
		draw_circle(hand + Vector2(4 * f, -17), 3.0 * spark + 1.0, Color(1.0, 0.7, 0.2, body.a))


func _draw_assassin(f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	# Flicker while vanishing
	if ai == AI.WINDUP and int(_anim * 30.0) % 2 == 0:
		return
	var step := sin(_anim * 16.0) * 9.0 if ai == AI.CHASE else 0.0
	draw_line(Vector2(-4, -30), Vector2(-8 + step, 0), body, 6.0)
	draw_line(Vector2(4, -30), Vector2(8 - step, 0), body, 6.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-11 + lean, -64 + bob), Vector2(11 + lean, -64 + bob), Vector2(9, -28), Vector2(-9, -28),
	]), body)
	# Grey vest + animal mask
	draw_line(Vector2(-10 + lean, -50 + bob), Vector2(10 + lean, -50 + bob), accent, 5.0)
	var head := Vector2(lean + 2 * f, -73 + bob)
	draw_circle(head, 10.0, mask)
	draw_line(head + Vector2(-2 * f, -6), head + Vector2(6 * f, -2), Color(0.8, 0.1, 0.15, body.a), 2.0)
	draw_line(head + Vector2(-2 * f, 2), head + Vector2(6 * f, -1), Color(0.8, 0.1, 0.15, body.a), 2.0)
	# Short blade (reverse grip), slash arc while cutting
	var hand := Vector2(lean + 14 * f, -50 + bob)
	draw_line(hand, hand + Vector2(f * 6, 22), Color(0.85, 0.88, 0.95, body.a), 3.0)
	if ai == AI.ATTACK and _t > 0.2:
		draw_arc(hand, 46.0, -1.2 if f > 0 else PI - 1.2, 0.8 if f > 0 else PI - 0.8, 12, Color(0.85, 0.9, 1.0, 0.7), 6.0)


func _draw_shaman(f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	# Long robe, tall hat, staff with a glowing spirit orb
	draw_colored_polygon(PackedVector2Array([
		Vector2(-10 + lean, -72 + bob), Vector2(10 + lean, -72 + bob), Vector2(20, 0), Vector2(-20, 0),
	]), body)
	draw_line(Vector2(lean, -72 + bob), Vector2(0, 0), accent.darkened(0.3), 2.0)
	var head := Vector2(lean + 2 * f, -80 + bob)
	draw_circle(head, 10.0, mask)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-12, -6), head + Vector2(12, -6), head + Vector2(-f * 4, -34)]), body.darkened(0.2))
	draw_circle(head + Vector2(4 * f, 0), 2.0, accent)
	var staff_top := Vector2(lean + 18 * f, -104 + bob)
	draw_line(Vector2(lean + 18 * f, 0), staff_top, Color(0.45, 0.3, 0.18, body.a), 4.0)
	var glow := 0.5 + 0.5 * sin(_anim * 5.0)
	if ai == AI.WINDUP:
		glow = 1.0
		draw_circle(staff_top, 18.0 + 10.0 * clampf(_t / data.windup, 0.0, 1.0), Color(accent, 0.25))
	draw_circle(staff_top, 7.0 + glow * 2.0, Color(accent, 0.9))


func _draw_charger(f: float, bob: float, lean: float, body: Color, accent: Color, _mask: Color) -> void:
	# Bull-man: huge shoulders, horns, head lowered when charging
	var step := sin(_anim * (18.0 if ai == AI.ATTACK else 7.0)) * 8.0 if ai in [AI.CHASE, AI.ATTACK] else 0.0
	draw_line(Vector2(-16, -38), Vector2(-18 + step, 0), body.darkened(0.3), 15.0)
	draw_line(Vector2(16, -38), Vector2(18 - step, 0), body.darkened(0.3), 15.0)
	var low := 18.0 if ai in [AI.WINDUP, AI.ATTACK] else 0.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(-38 + lean, -88 + bob + low * 0.4), Vector2(36 + lean, -92 + bob + low * 0.4), Vector2(28, -34), Vector2(-28, -34),
	]), body)
	draw_line(Vector2(-26, -36), Vector2(26, -36), Color(0.15, 0.1, 0.08, body.a), 6.0)
	var head := Vector2(lean + 36 * f, -82 + bob + low)
	draw_circle(head, 17.0, body.lightened(0.1))
	draw_circle(head + Vector2(8 * f, 6), 7.0, body.lightened(0.3))     # snout
	draw_circle(head + Vector2(4 * f, -5), 2.5, Color(1.0, 0.2, 0.1, body.a))
	for side in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([head + Vector2(side * 10, -10), head + Vector2(side * 24, -18), head + Vector2(side * 26 + f * 6, -34)]), accent, 5.0)
	if ai == AI.WINDUP:
		# Stamping dust
		for i in 3:
			draw_circle(Vector2(-f * (20 + i * 14), -4 - fmod(_anim * 40.0 + i * 9, 16.0)), 6.0 - i, Color(0.8, 0.7, 0.5, 0.4))


# ---------------------------------------------------------------------------
# Online co-op
# ---------------------------------------------------------------------------

## Nearest living player (the local one, or the partner's puppet).
func nearest_target(from: Vector2) -> Node:
	var best: Node = null
	var best_d := INF
	for t in get_tree().get_nodes_in_group("targets"):
		if not t.is_alive():
			continue
		var d: float = t.global_position.distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = t
	return best if best else get_tree().get_first_node_in_group("player")


## Host -> guest snapshot entry.
func net_state() -> Dictionary:
	return {
		"id": net_id, "k": type_key, "x": roundf(global_position.x), "y": roundf(global_position.y),
		"vx": roundf(velocity.x), "vy": roundf(velocity.y), "f": facing, "ai": int(ai),
		"tt": snappedf(_t, 0.01), "hp": roundf(hp), "mhp": roundf(max_hp), "su": snappedf(stunned, 0.1),
		"sl": snappedf(slowed, 0.1), "gb": snappedf(guard_broken, 0.1), "hv": hovering,
		"e": affix, "lm": snappedf(level_mult, 0.001), "og": is_on_floor(),
		"an": snappedf(_aim_ang, 0.01), "bf": _buffed > 0.0, "cr": _carry > 0.0, "mv": _move,
		"lt": snappedf(_log_t, 0.1), "lx": roundf(_log_pos.x), "ly": roundf(_log_pos.y),
	}


func net_apply(d: Dictionary) -> void:
	_net_applying = true
	_net_seen = 0.0
	_net_target = Vector2(float(d.x), float(d.y))
	_net_vel = Vector2(float(d.get("vx", 0)), float(d.get("vy", 0)))
	facing = float(d.get("f", facing))
	var na := int(d.get("ai", 1))
	if ai != AI.DEAD and na != int(AI.DEAD):
		if na != int(ai):
			_attack_hit = false
		ai = AI.values()[clampi(na, 0, AI.size() - 1)]
		_t = float(d.get("tt", _t))
	var nh := float(d.get("hp", hp))
	if nh < hp - 0.5:
		_flash = 0.1
		_hp_bar = 2.5
	hp = maxf(1.0, nh)
	max_hp = float(d.get("mhp", max_hp))
	stunned = float(d.get("su", 0.0))
	slowed = float(d.get("sl", 0.0))
	guard_broken = float(d.get("gb", 0.0))
	hovering = bool(d.get("hv", false))
	_net_floor = bool(d.get("og", true))
	_aim_ang = float(d.get("an", 0.0))
	_buffed = 0.5 if bool(d.get("bf", false)) else 0.0
	_carry = 1.0 if bool(d.get("cr", false)) else 0.0
	_move = int(d.get("mv", 0))
	_log_t = float(d.get("lt", 0.0))
	_log_pos = Vector2(float(d.get("lx", 0)), float(d.get("ly", 0)))
	_net_applying = false


## Host killed it: play the death on the guest (counts as a kill there too,
## so the guest gets its XP).
func net_kill(kb: Vector2) -> void:
	if ai == AI.DEAD:
		return
	hp = 0.0
	_die(kb)


func _net_effect(key: String, v: float) -> void:
	Net.send({"t": "eff", "id": net_id, "k": key, "v": v})


func _puppet_tick(delta: float) -> void:
	if delta <= 0.0:
		return
	_anim += delta
	_spawn_t += delta
	_type_popup = maxf(0.0, _type_popup - delta)
	_tick_bleed(delta)
	_tick_burn(delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_flash = maxf(0.0, _flash - delta)
	_hp_bar = maxf(0.0, _hp_bar - delta)
	if ai == AI.DEAD:
		# Same death flight as on the host.
		_death_t += delta
		velocity.y = minf(velocity.y + GRAVITY * delta, 1200.0)
		position += velocity * delta
		var gy := MapGen.floor_at(position.x)
		if position.y > gy:
			position.y = gy
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		if _death_t > 0.6:
			_death_burst()
			queue_free()
		queue_redraw()
		return
	if stunned <= 0.0:
		_t += delta
	_net_seen += delta
	_net_target += _net_vel * delta
	position = position.lerp(_net_target, 1.0 - exp(-12.0 * delta))
	queue_redraw()
