extends CharacterBody2D
## What every enemy is, whatever its type: stats from EnemyData.TYPES,
## taking hits, burning and bleeding, dying, the frame of the AI (states,
## gravity, arena), the movement smarts and attack helpers the types share,
## and the co-op mirroring.
##
## An enemy is built in layers, each file adding to the one before:
##     enemy_body.gd            this file
##     enemy_roaming.gd         groups of the stage: asleep, awake, following
##     enemy_basic_types.gd     how the types of stages 1-4 fight
##     enemy_special_types.gd   how the types of stage 5+ fight
##     enemy.gd                 class Enemy: picks the behaviour, draws
## The looks of all types are in enemy_art.gd.
##
## Every enemy shares the damage interface:
##     take_hit(damage: int, knockback: Vector2, crit: bool)

signal died(enemy: Enemy)
signal woke(enemy: Enemy)

enum AI { IDLE, CHASE, WINDUP, ATTACK, RECOVER, HURT, DEAD }

const GRAVITY := 2000.0
const FRICTION := 1600.0
const EnemyProjectile := preload("res://scripts/enemies/enemy_projectile.gd")
const RingFx := preload("res://scripts/fx/ring_fx.gd")
const EnemyArt := preload("res://scripts/enemies/enemy_art.gd")
const FotoLook := preload("res://foto/enemy_look.gd")

var type_key := "grunt"
var data: Dictionary
var level_mult := 1.0       # stage scaling for HP / damage

var hp := 0.0
var max_hp := 0.0
var facing := -1.0
var ai := AI.IDLE
var stunned := 0.0:        # extra stun from skills (Wille etc.)
	set(v):
		if net_puppet and not _net_applying and v > stunned + 0.05:
			_net_effect("stunned", v)
		stunned = v
## Arena bounds (x = left, y = right). Once inside, the enemy can't leave,
## so knockback never pushes it off-screen.
var arena := Vector2(-INF, INF)
## Shown name (the boss name changes per stage).
var display_name := ""
## Slowed by Wurzelwacht mode (seconds left): moves and attacks at ~55 % speed.
var slowed := 0.0:
	set(v):
		if net_puppet and not _net_applying and v > slowed + 0.05:
			_net_effect("slowed", v)
		slowed = v
## Held by roots (seconds left): can't walk, but still attacks.
var rooted := 0.0:
	set(v):
		if net_puppet and not _net_applying and v > rooted + 0.05:
			_net_effect("rooted", v)
		rooted = v
## Elite: bigger, tougher, one affix (EnemyData.ELITE_AFFIXES).
var elite := false
var affix := ""
## Color tint from the stage theme (each region dresses its enemies).
var theme_tint := Color(0, 0, 0, 0)
## > 0: shield block is broken (Eisenwille), seconds left.
var guard_broken := 0.0:
	set(v):
		if net_puppet and not _net_applying and v > guard_broken + 0.05:
			_net_effect("guard_broken", v)
		guard_broken = v
## Skills this enemy stops completely (DefenseData). > 0 `ward_open`: broken,
## seconds until they are back.
var wards: Array = []
var ward_open := 0.0
## How it answers a skill it wards (DefenseData.COUNTERS), and what it did with
## the last one ("" = only stopped it): attacks that fly look at this.
var counters: Array = []
var countered := ""
## Ignores gravity while true (flying bosses).
var hovering := false

var _t := 0.0               # time in current AI state
var _poise_left := 0.0
var _flash := 0.0
var _hp_bar := 0.0
var _anim := 0.0
var foto_step := 0.0   # ground covered, for the legs of the photo look
var _attack_hit := false
var _death_t := 0.0
var player  # the Player node (untyped: we call its custom methods)

var _ward_left := 0.0        # points until the wards break
var _ward_cd := 0.0
var _ward_hit := 0.0         # just stopped something (draw)
var _counter_cd := 0.0
var _lunge := 0.0            # > 0: leaps at the player to strike back

# --- groups of the stage (enemy_roaming.gd) ---
## Number of the group it belongs to, -1 = none (bosses and their helpers).
var grp := -1
## false: it hasn't noticed anybody yet.
var awake := true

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
var _log_t := 0.0            # ... and the shape of mist it left behind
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
	display_name = "%s (%s)" % [Lang.t(display_name), Lang.t(EnemyData.ELITE_AFFIXES[a])]
	if is_inside_tree():
		_choose_wards()   # made an elite later: better chances


## Movement speed with slow / elite affix.
func spd() -> float:
	if rooted > 0.0:
		return 0.0
	var v: float = data.speed * StageData.mod("enemy_speed")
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
	max_hp = data.hp * level_mult * EnemyData.hp_surge(GameState.stage) * DifficultyData.val("hp")
	if not type_key in ["boss", "decoy"]:
		max_hp *= StageData.mod("enemy_hp")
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
	if not net_puppet:
		_choose_wards()
	_set_ai(AI.CHASE if awake else AI.IDLE)


## Rectangle used by player attacks and skills.
func hurtbox_rect() -> Rect2:
	var sz: Vector2 = data.size
	if is_buried():
		return Rect2(global_position + Vector2(0, 100000), Vector2.ONE)
	return Rect2(global_position + Vector2(-sz.x * 0.5, -sz.y), sz)


## Level on the player's scale (shown at the HP bar, decides Wille der Wacht).
## Decoys show the boss's level so it doesn't give them away.
func level() -> int:
	return EnemyData.enemy_level(GameState.power_stage(), elite, type_key in ["boss", "decoy"])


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
	wake(true)
	# Echo-Schüler: the first hit only finds a shape of mist.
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


# ---------------------------------------------------------------------------
# Wards: defences against the player's skills (DefenseData)
# ---------------------------------------------------------------------------

func _choose_wards() -> void:
	var gap := level() - GameState.level
	wards = DefenseData.roll(type_key, gap, elite, GameState.power_stage())
	counters = [] if wards.is_empty() else DefenseData.roll_counter(type_key, gap, elite, GameState.power_stage())
	_ward_left = _ward_points()


func _ward_points() -> float:
	return DefenseData.POINTS_ELITE if elite else DefenseData.POINTS


func _ward_open_time() -> float:
	return DefenseData.OPEN_TIME


## Would a hit be stopped? used = the skills it is made of.
func wards_off(used: Array, by_clone := false) -> bool:
	if SealData.no_swings():
		return false   # no swing could break the ward against the one attack left
	return ward_open <= 0.0 and ai != AI.DEAD and not is_buried() and DefenseData.stops(wards, used, by_clone)


## A hit was stopped: show it, and answer it (`countered`).
func ward_hit(used: Array, by_clone := false) -> void:
	_ward_hit = 1.0
	countered = _pick_counter(used, by_clone)
	if countered != "":
		_counter_cd = DefenseData.COUNTER_EVERY_BOSS if type_key == "boss" else DefenseData.COUNTER_EVERY
		_type_popup = 0.0
	if _type_popup <= 0.0:
		_type_popup = 0.8
		var by: String = "clones" if by_clone and "clones" in wards else (String(used[0]) if used.size() == 1 else "")
		var c: Color = WardSign.color(by) if by != "" else Color(0.85, 0.9, 1.0)
		var text: String = DefenseData.COUNTERS[countered] if countered != "" else DefenseData.WARDS.get(by, DefenseData.DENIED)
		GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 46), text, c.lightened(0.3))
		Sfx.play("swing", 1.6 if countered == "" else 0.8)
	if countered == "":
		return
	if by_clone:
		_hurl_clones()
	var thrown := ""
	for skill: String in ["rasengan", "getsuga", "kamehameha", "clones"]:
		if thrown == "" and skill in used:
			thrown = skill
	if net_puppet:
		Net.send({"t": "counter", "id": net_id, "k": countered, "w": thrown})
	else:
		counter(countered, thrown)


func _pick_counter(used: Array, by_clone: bool) -> String:
	if _counter_cd > 0.0 or counters.is_empty() or stunned > 0.0:
		return ""
	var can := counters.filter(func(k: String) -> bool:
		if k == "strike":
			return _can_strike()
		return by_clone or used != ["haoshoku"])
	return String(can.pick_random()) if not can.is_empty() else ""


## Free to strike back: not in the middle of something else.
func _can_strike() -> bool:
	return ai in [AI.IDLE, AI.CHASE, AI.RECOVER] and rooted <= 0.0 and _lunge <= 0.0 and _grab == null


## Does what the answer needs beyond the attack itself (on the host).
## what = the skill that was stopped, "" = a swing of a clone.
func counter(how: String, what: String) -> void:
	if not is_instance_valid(player) or ai == AI.DEAD:
		return
	match how:
		"return":
			if DefenseData.THROWN.has(what):
				_throw_back(DefenseData.THROWN[what])
		"strike":
			if _can_strike():
				_strike_back()


func _throw_back(t: Dictionary) -> void:
	var from := global_position + Vector2(0, -data.size.y * 0.5)
	var dir: Vector2 = (player.global_position + Vector2(0, -44) - from).normalized()
	var p := EnemyProjectile.new()
	p.style = t.style
	p.velocity = dir * float(t.speed)
	p.damage = maxi(1, int(round(damage() * float(t.damage))))
	p.knockback = Vector2(signf(dir.x) * 220.0, -140.0)
	p.lifetime = 1.8
	p.position = from + dir * data.size.x * 0.5
	get_parent().add_child(p)


## A leap at the player, or a blade wave if that wouldn't reach. Bosses use
## one of their own moves.
func _strike_back() -> void:
	facing = signf(player.global_position.x - global_position.x) if player.global_position.x != global_position.x else facing
	_set_ai(AI.CHASE)
	if _is_flyer() or data.ai == "turret" or global_position.distance_to(player.global_position) > DefenseData.LUNGE_REACH:
		var from := global_position + Vector2(facing * 30.0, -data.size.y * 0.5)
		_shoot(player.global_position + Vector2(0, -44) - from, 600.0, -data.size.y * 0.5, "crescent")
	else:
		_lunge = DefenseData.LUNGE_WARN + DefenseData.LUNGE_TIME


func _tick_lunge(delta: float) -> void:
	_lunge = maxf(0.0, _lunge - delta)
	if _lunge > DefenseData.LUNGE_TIME:
		velocity.x = 0.0
		return
	velocity.x = facing * DefenseData.LUNGE_SPEED
	if is_instance_valid(player) and player.is_alive():
		_strike(data.size.x * 0.5 + 36.0)
	if _attack_hit or _lunge <= 0.0:
		_lunge = 0.0
		velocity.x = 0.0
		_set_ai(AI.RECOVER)


## Clones of this device's player that stand close fly off.
func _hurl_clones() -> void:
	var from := global_position + Vector2(0, -data.size.y * 0.5)
	for c in get_tree().get_nodes_in_group("clones"):
		if c.is_alive() and c.hurtbox().get_center().distance_to(from) < DefenseData.HURL_RANGE + data.size.x * 0.5:
			var away := signf(c.global_position.x - global_position.x)
			c.take_hit(maxi(1, int(round(damage() * DefenseData.HURL_DAMAGE))), Vector2((away if away != 0.0 else facing) * 560.0, -300.0))


## Something else hit: the wards wear down and break. steady = comes many
## times a second (beams, whirls, clones) and counts now and then only.
func wear_ward(points: float, steady := true) -> void:
	if wards.is_empty() or ward_open > 0.0 or ai == AI.DEAD:
		return
	if steady:
		if _ward_cd > 0.0:
			return
		_ward_cd = DefenseData.WEAR_REST
	if net_puppet:
		Net.send({"t": "wear", "id": net_id, "n": points})
		return
	_ward_left -= points
	if _ward_left <= 0.0:
		_ward_left = _ward_points()
		ward_open = _ward_open_time()
		_show_ward_break()


func _show_ward_break() -> void:
	GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 64), "ABWEHR GEBROCHEN", Color(1.0, 0.9, 0.55))
	GameFeel.hit_spark(global_position + Vector2(0, -data.size.y * 0.5), facing, Color(0.9, 0.95, 1.0), 2.0)
	Sfx.play("crit", 0.7)


## Damage a skill did, for those who learn from it (bosses).
func study(_used: Array, _amount: int, _by_clone: bool) -> void:
	pass


func _tick_wards(delta: float) -> void:
	_ward_cd = maxf(0.0, _ward_cd - delta)
	_ward_hit = maxf(0.0, _ward_hit - delta * 4.0)
	_counter_cd = maxf(0.0, _counter_cd - delta)
	ward_open = maxf(0.0, ward_open - delta)


## Only the moment something is stopped: what else it wards stays a secret.
func _draw_ward_flash() -> void:
	if _ward_hit <= 0.0 or is_buried():
		return
	var at := Vector2(0, -data.size.y * 0.5)
	var r: float = data.size.y * (0.68 - 0.06 * _ward_hit)
	draw_arc(at, r, 0.0, TAU, 28, Color(0.9, 0.95, 1.0, 0.7 * _ward_hit), 2.0 + 3.0 * _ward_hit)
	if not Settings.reduce_flashes:
		draw_circle(at, r, Color(0.9, 0.95, 1.0, 0.14 * _ward_hit))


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
# Mahlstrom: pushed along, and fire burns
# ---------------------------------------------------------------------------

var _push_v := Vector2.ZERO
var _push_t := 0.0
var _push_sent := 0

## Pushed by a Mahlstrom for a short moment (called every frame while it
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
	wake(true)
	_push_v = v
	_push_t = seconds
	if type_key != "boss" and ai != AI.HURT:
		_set_ai(AI.HURT)


## Push without damage (Wille der Wacht). Whoever is being held gets free.
func shove(v: Vector2) -> void:
	if ai == AI.DEAD:
		return
	if net_puppet:
		Net.send({"t": "shove", "id": net_id, "vx": roundf(v.x), "vy": roundf(v.y)})
		return
	wake(true)
	velocity = v / data.weight
	if _grab != null:
		_grab = null
		_set_ai(AI.RECOVER)


var _burn_t := 0.0
var _burn_dps := 0.0
var _burn_acc := 0.0

## Fire (Mahlstrom element): lose `dps` HP per second for `seconds`.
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


func _death_burst() -> void:
	var c: Color = _palette().body
	for i in 4:
		GameFeel.hit_spark(global_position + Vector2(randf_range(-20, 20), randf_range(-data.size.y, -10)),
			[-1.0, 1.0].pick_random(), c.lightened(0.4), 1.3)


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
	if delta <= 0.0 or _sleep(delta):
		return
	# Every floor question of this frame is about the floor it stands on.
	var eye := MapGen.eye_y
	if grp >= 0:
		MapGen.eye_y = _own_eye()
	_live(delta)
	MapGen.eye_y = eye


func _live(delta: float) -> void:
	# Co-op host: go after the nearest living player.
	_retarget -= delta
	if _retarget <= 0.0:
		_retarget = 0.3
		player = nearest_target(global_position)
	# A stunned enemy's attack timers stand still, so it can't strike the
	# moment the stun ends (it used to finish its windup during the stun).
	var td := delta * (0.55 if slowed > 0.0 else 1.0)
	slowed = maxf(0.0, slowed - delta)
	rooted = maxf(0.0, rooted - delta)
	guard_broken = maxf(0.0, guard_broken - delta)
	if stunned <= 0.0:
		_t += td
	_anim += delta
	foto_step += velocity.x * facing * delta
	_spawn_t += delta
	_jump_cd = maxf(0.0, _jump_cd - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_flash = maxf(0.0, _flash - delta)
	_hp_bar = maxf(0.0, _hp_bar - delta)
	_type_popup = maxf(0.0, _type_popup - delta)
	_buffed = maxf(0.0, _buffed - delta)
	_log_t = maxf(0.0, _log_t - delta)
	_tick_wards(delta)
	_tick_bleed(delta)
	_tick_burn(delta)

	if grp >= 0 and ai != AI.DEAD and _roam(delta):
		return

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
		# Mahlstrom push: moves with the ball (gravity still pulls unless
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
		_lunge = 0.0
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	elif ai == AI.HURT:
		_lunge = 0.0
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * 0.6 * delta)
		var flyer: bool = _is_flyer() or hovering
		if flyer:
			velocity.y = move_toward(velocity.y, 0.0, FRICTION * delta)
		if _t > 0.32 and (is_on_floor() or flyer):
			_set_ai(AI.CHASE)
	elif _lunge > 0.0:
		_tick_lunge(delta)
	else:
		_think(td)

	_separate_from_others(delta)
	var walk := velocity.x
	move_and_slide()
	_step_up(walk)
	_keep_in_arena()
	_check_fall()
	# Nothing may fly above the highest sky towers.
	var sky := SKY_LIMIT + (MapGen.floor_at(global_position.x) if MapGen.current.has("layered") else 0.0)
	if global_position.y < sky:
		global_position.y = sky
		velocity.y = maxf(velocity.y, 0.0)
	_repaint()


## Enemies can never leave the arena: hard clamp after every move
## (walking, knockback, separation, death flight).
func _keep_in_arena() -> void:
	var margin: float = data.size.x * 0.5
	var x := global_position.x
	if x < arena.x + margin or x > arena.y - margin:
		global_position.x = clampf(x, arena.x + margin, arena.y - margin)
		velocity.x = 0.0


## Fell into a pit: back on the last solid ground, for a bit of HP. Without
## this it would fall forever, and nobody could beat it.
const FALL_DAMAGE := 0.1
var _solid := Vector2.INF


func _check_fall() -> void:
	if net_puppet or ai == AI.DEAD or grp >= 0:   # (groups: enemy_roaming.gd)
		return
	if is_on_floor() and absf(MapGen.ground_at(global_position.x, global_position.y - 40.0) - global_position.y) < 6.0:
		_solid = global_position
	if not MapGen.fallen(global_position):
		return
	var back := _solid
	if not back.is_finite() or absf(MapGen.ground_at(back.x, back.y - 40.0) - back.y) > 6.0:
		# Dropped in right over a pit, or that ground is gone by now.
		back = global_position
		for i in 40:
			var x := clampf(global_position.x + (i / 2 + 1) * 40.0 * (1.0 if i % 2 == 0 else -1.0), arena.x + 40.0, arena.y - 40.0)
			var y := MapGen.ground_at(x, player.global_position.y - 40.0 if is_instance_valid(player) else NAN)
			if is_finite(y):
				back = Vector2(x, y)
				break
	if back == global_position:   # no ground at all: next to the player
		back = player.global_position if is_instance_valid(player) else Vector2(global_position.x, 0.0)
	global_position = back + Vector2(0, -4)
	velocity = Vector2.ZERO
	hp = maxf(1.0, hp - max_hp * FALL_DAMAGE)


# ---------------------------------------------------------------------------
# Filled in by the layers above (see the map at the top of this file)
# ---------------------------------------------------------------------------

## Behaviour per AI type: Enemy picks the _think_<ai> to run, Boss has its
## own.
func _think(_delta: float) -> void:
	pass


## What a type leaves behind when it dies (enemy_special_types.gd).
func _death_special() -> void:
	pass


## Echo-Schüler: a shape of mist takes the first hit (enemy_special_types.gd).
func _substitute() -> void:
	pass


## It notices the players. hit: because somebody attacked it.
func wake(_hit := false) -> void:
	pass


## Asleep: does what little there is to do. false = awake.
func _sleep(_delta: float) -> bool:
	return false


## Finds the way to a target it can't reach by walking. true = it is on its
## way and doesn't fight in this frame.
func _roam(_delta: float) -> bool:
	return false


func _own_eye() -> float:
	return global_position.y - 40.0


# ---------------------------------------------------------------------------
# Movement smarts shared by the walkers
# ---------------------------------------------------------------------------

## 0..1: how clever enemies play. Grows with the stage (and for elites).
func smart() -> float:
	return clampf(0.3 + 0.05 * GameState.power_stage(), 0.3, 0.9) * (1.2 if elite else 1.0)


func _smart_roll(base: float) -> bool:
	return randf() < base * smart() * 2.0


func _is_flyer() -> bool:
	return data.ai in ["flyer", "wisp", "orb", "warlock", "ghost"]


func _jump(height: float, vx: float) -> void:
	if not is_on_floor() or _jump_cd > 0.0 or stunned > 0.0 or rooted > 0.0:
		return
	velocity.y = -minf(sqrt(2.0 * GRAVITY * maxf(height, 60.0)), MAX_JUMP_V)
	velocity.x = vx
	_jump_cd = 1.1


## A step in the ground (terraces): whoever walks against it jumps up.
func _step_up(walk: float) -> void:
	if absf(walk) < 25.0 or not is_on_wall() or not is_on_floor() or ai in [AI.HURT, AI.DEAD] or type_key == "boss":
		return
	var up := global_position.y - MapGen.floor_at(global_position.x + signf(walk) * (float(data.size.x) * 0.5 + 16.0))
	if up > 8.0 and up < 160.0:
		_jump(up + 34.0, signf(walk) * maxf(absf(walk), 120.0))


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
	var limit := 2 + mini(GameState.power_stage() / 4, 2)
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


## Plain strike in front, as the walkers do it (shared by a few types).
func _strike(reach: float) -> void:
	if _attack_hit:
		return
	var box := Rect2(global_position + Vector2(-reach if facing < 0 else 0.0, -data.size.y), Vector2(reach, data.size.y))
	if box.intersects(player.hurtbox()):
		_attack_hit = true
		_hit_player(damage())


## Where everybody stands in this frame, asked once for all of them.
static var _crowd: Array = []
static var _crowd_x := PackedFloat32Array()
static var _crowd_y := PackedFloat32Array()
static var _crowd_frame := -1


static func _count_crowd(tree: SceneTree) -> void:
	_crowd_frame = Engine.get_physics_frames()
	_crowd.clear()
	_crowd_x.clear()
	_crowd_y.clear()
	for e in tree.get_nodes_in_group("enemies"):
		if e is Enemy and e.ai != AI.DEAD:
			_crowd.append(e.get_instance_id())
			_crowd_x.append(e.global_position.x)
			_crowd_y.append(e.global_position.y)


## Keeps enemies from stacking into one blob.
func _separate_from_others(delta: float) -> void:
	if _crowd_frame != Engine.get_physics_frames():
		_count_crowd(get_tree())
	var x := global_position.x
	var y := global_position.y
	var me := get_instance_id()
	var push := 0.0
	for i in _crowd_x.size():
		var d := x - _crowd_x[i]
		if d < 40.0 and d > -40.0 and absf(_crowd_y[i] - y) <= 200.0 and _crowd[i] != me:
			push += (40.0 - absf(d)) * (signf(d) if d != 0.0 else randf_range(-1, 1)) * 8.0
	global_position.x += push * delta


## Drawing is the dearest part of a crowd: nothing out of the picture, and
## with many of them there every enemy only draws itself in every other frame.
func _repaint() -> void:
	if grp >= 0:
		if not _in_picture():
			return
		if _crowd.size() > 24 and _flash <= 0.0 and (Engine.get_physics_frames() + get_instance_id() / 2) % 2 == 0:
			return
	queue_redraw()


func _in_picture() -> bool:
	var cam := get_viewport().get_camera_2d()
	return cam == null or absf(cam.get_screen_center_position().x - global_position.x) < 950.0


func _floor() -> bool:
	return _net_floor if net_puppet else is_on_floor() or not awake


# ---------------------------------------------------------------------------
# Colors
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
		"sl": snappedf(slowed, 0.1), "ro": snappedf(rooted, 0.1), "gb": snappedf(guard_broken, 0.1), "hv": hovering,
		"e": affix, "lm": snappedf(level_mult, 0.001), "og": _floor(), "aw": awake, "nw": _spawn_t < SPAWN_TIME,
		"an": snappedf(_aim_ang, 0.01), "bf": _buffed > 0.0, "cr": _carry > 0.0, "mv": _move,
		"wd": wards, "wo": snappedf(ward_open, 0.1), "ct": counters, "lu": snappedf(_lunge, 0.01),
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
	rooted = float(d.get("ro", 0.0))
	guard_broken = float(d.get("gb", 0.0))
	hovering = bool(d.get("hv", false))
	awake = bool(d.get("aw", true))
	_net_floor = bool(d.get("og", true))
	_aim_ang = float(d.get("an", 0.0))
	_buffed = 0.5 if bool(d.get("bf", false)) else 0.0
	_carry = 1.0 if bool(d.get("cr", false)) else 0.0
	_move = int(d.get("mv", 0))
	_log_t = float(d.get("lt", 0.0))
	_log_pos = Vector2(float(d.get("lx", 0)), float(d.get("ly", 0)))
	wards = d.get("wd", [])
	counters = d.get("ct", [])
	_lunge = float(d.get("lu", 0.0))
	var open := float(d.get("wo", 0.0))
	if open > 0.0 and ward_open <= 0.0 and _spawn_t > 0.5:
		_show_ward_break()
	ward_open = open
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
	foto_step += velocity.x * facing * delta
	_spawn_t += delta
	_type_popup = maxf(0.0, _type_popup - delta)
	_tick_wards(delta)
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
		var gy := MapGen.floor_at(position.x, position.y - 40.0)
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
