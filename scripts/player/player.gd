extends CharacterBody2D
## The player: movement, jump, dash, the 3-hit melee combo, taking damage and
## the shared damage formula used by every attack and skill.
##
## Core tuning: res://data/player_data.gd
## Build / upgrades: res://data/skill_data.gd (stats come from GameState)
## Specials and U: res://scripts/player/skills.gd
## Graphics are procedural (see _draw), no image files needed.

signal hit_landed(target: Node, damage: int, crit: bool)
signal damaged(amount: int)
signal died

enum State { NORMAL, DASH, ATTACK, HURT, DEAD }

const Afterimage := preload("res://scripts/fx/afterimage.gd")
const SkillRunner := preload("res://scripts/player/skills.gd")
const ENEMY_LAYER := 1 << 2  # physics layer 3 "enemies"

const M := PlayerData.MOVEMENT
const D := PlayerData.DASH
const C := PlayerData.COMBAT

## +1 = facing right, -1 = facing left (read by the camera for look-ahead)
var facing := 1.0
var state := State.NORMAL

# --- online co-op: the partner's character is a puppet copy of this script ---
## true: mirrors the partner (no input, no physics), driven by net_apply().
var puppet := false
var puppet_style := "sword"
var puppet_path := ""
var puppet_path_lvl := 0
var puppet_floor := true
var puppet_name := ""
var net_owner := 0   # puppet: player number it mirrors
## Hair per player number (1 = host) so up to 8 players are told apart.
const PLAYER_HAIR := [Color(1.0, 0.55, 0.15), Color(0.35, 0.75, 1.0), Color(0.5, 0.95, 0.4),
	Color(0.95, 0.4, 0.8), Color(0.75, 0.55, 1.0), Color(0.95, 0.95, 0.95), Color(1.0, 0.35, 0.3), Color(0.3, 0.95, 0.9)]
var _net_target := Vector2.ZERO
var _net_vel := Vector2.ZERO
var invulnerable := false

# --- shadow clones (Schattendoppelgänger) ---
## Where the controls come from: Input for the player, a VirtualInput fed by
## clone_brain.gd for a clone. Same API (is_action_pressed, get_axis, ...).
var inp: Object = Input
## true: this is a shadow clone, a full copy of the player driven by AI.
var is_clone := false
var clone_id := 0             # per owner, for co-op sync
var clone_power := 1.0        # share of the player's max HP and damage
var clone_owner: Node         # the player who summoned it
## Clones of this player (managed by skills.gd).
var clones: Array = []
## Set by skills while charging a beam: no walking / attacking.
var charging := false

# --- resources (HUD reads these) ---
## Full stat sheet (PlayerData.STATS + build). Use stat() to read it, which
## also includes temporary bonuses from evolution modes.
var stats: Dictionary = {}
var hp := 0.0
var energy := 0.0
var overdrive := 0.0
var shield := 0.0             # absorbs damage first (Gear mode)
var skills: Node              # SkillRunner

var _hurt_time := 0.0
var _iframes := 0.0

# --- movement timers ---
var _coyote := 0.0
var _jump_buffer := 0.0
var _air_jumps_left := 0
var _was_on_floor := true

# --- dash ---
var _dash_time := 0.0
var _dash_cooldown := 0.0
var _dash_dir := 1.0
var _air_dashes := 0           # dashes used since the last landing
var _afterimage_timer := 0.0
var _dash_hit: Array[Node] = []

# --- combo ---
var _combo_index := 0          # which hit of _combo() is playing
var _attack_time := 0.0        # time since current swing started
var _attack_queued := false    # buffered input for the next hit
var _since_attack := 99.0      # time since last swing ended (combo reset)
var _hit_this_swing: Array[Node] = []

# --- visuals ---
var _squash := Vector2.ONE
var _run_cycle := 0.0
var _anim := 0.0
var _hitbox_shape := RectangleShape2D.new()


func _ready() -> void:
	if is_clone:
		add_to_group("clone_puppets" if puppet else "clones")
	else:
		add_to_group("remote_player" if puppet else "player")
	add_to_group("targets")   # what enemies attack (players, partners, clones)
	z_index = 8 if is_clone else (9 if puppet else 10)   # in front of enemies and bosses
	if is_clone:
		modulate = Color(0.8, 0.86, 1.0, 0.68)   # ghostly, told apart from the original
	skills = SkillRunner.new()
	skills.name = "Skills"
	add_child(skills)
	if puppet:
		skills.set_physics_process(false)
		collision_layer = 0
		collision_mask = 0
	refresh_stats()
	hp = stats.max_hp
	energy = stats.max_energy


## Mastery XP for an action. Clones don't train the player's masteries;
## their hits train the clone mastery instead (see deal_damage).
func train(id: String, amount: int) -> void:
	if not is_clone:
		GameState.add_prof(id, amount)


## Re-reads the build from GameState (after a level-up card).
func refresh_stats() -> void:
	var old_max: float = stats.get("max_hp", 0.0)
	stats = GameState.compute_stats()
	if is_clone:
		stats.max_hp *= clone_power
		stats.damage_mult *= clone_power
	if old_max > 0.0 and stats.max_hp > old_max:
		hp += stats.max_hp - old_max
	hp = minf(hp, stats.max_hp)
	energy = minf(energy, stats.max_energy)


## Stat including temporary bonuses (evolution mode).
func stat(key: String) -> float:
	var v: float = stats.get(key, 0.0)
	if skills:
		v += skills.mode_bonus(key)
	return v


## Current basic combo: sword or fist (GameState.style).
func _combo() -> Array:
	return PlayerData.FIST_COMBO if is_fist() else PlayerData.COMBO


## The swing that is playing. Clamped, because the style can change under a
## running combo: the player switches to the sword while a clone (or a co-op
## partner's copy) is in the fourth punch, and the sword has only three hits.
func _move() -> Dictionary:
	var combo := _combo()
	return combo[mini(_combo_index, combo.size() - 1)]


## Rubber arms: fist reach grows with Faustkampf mastery (+3.5 % per
## level, up to x2.5).
func fist_reach() -> float:
	if puppet:
		return puppet_fist_reach
	return SkillData.fist_reach(GameState.prof_level("fist"))


## Swing speed: build and mode, plus Schwertkampf mastery for the sword.
func attack_speed() -> float:
	if puppet:
		return puppet_attack_speed
	var bonus := 0.0 if is_fist() else SkillData.sword_speed_bonus(GameState.prof_level("sword"))
	if is_fist() and GameState.has_perk("fist", "gatling"):
		bonus += 0.3
	return stat("attack_speed") + bonus


var puppet_attack_speed := 1.0
var puppet_fist_reach := 1.0
var puppet_aim := 0.0
var puppet_kame_tier := 0
var puppet_ssj_lvl := 0


func is_fist() -> bool:
	return (puppet_style if puppet else GameState.style) == "fist"


func _floor() -> bool:
	return puppet_floor if puppet else is_on_floor()


## Sword <-> fist (Q / touch "STIL").
func switch_style() -> void:
	GameState.set_style("sword" if is_fist() else "fist")
	_combo_index = 0
	_since_attack = 99.0
	Sfx.play("pick", 1.4 if is_fist() else 0.9)
	GameFeel.text_popup(global_position + Vector2(0, -115), SkillData.STYLES[GameState.style].name, SkillData.STYLES[GameState.style].color)


## Hurtbox used by enemies and projectiles (feet at the origin).
func hurtbox() -> Rect2:
	return Rect2(global_position + Vector2(-16, -84), Vector2(32, 84))


func is_alive() -> bool:
	return state != State.DEAD


## Called by enemies / projectiles. Returns true if the hit connected.
func take_hit(damage: int, knockback: Vector2, _crit := false) -> bool:
	if state == State.DEAD or invulnerable or _iframes > 0.0:
		return false
	if puppet:
		# Host side: an enemy hit the partner. They apply it on their side
		# (with their own dodge / armor / shield).
		var msg := {"t": "hurt", "an": net_owner, "a": damage, "kx": knockback.x, "ky": knockback.y}
		if is_clone:
			msg["cl"] = clone_id
		Net.send(msg)
		_iframes = 0.25
		return true
	if randf() < stat("dodge"):
		_iframes = 0.3
		Sfx.play("dash")
		GameFeel.text_popup(global_position + Vector2(0, -100), "Ausgewichen!", Color(1.0, 0.7, 0.3))
		return false
	var dmg := float(damage) * (1.0 - clampf(stat("armor"), 0.0, 0.8))
	if GameState.has_perk("energy_mastery", "armor") and energy > stats.max_energy * 0.5:
		dmg *= 0.9
	if skills.ssj_stage > 0 and GameState.has_perk("super_saiyan", "armor"):
		dmg *= 0.85
	if shield > 0.0:
		var absorbed := minf(shield, dmg)
		shield -= absorbed
		dmg -= absorbed
	var final_dmg := int(round(dmg))
	hp -= final_dmg
	add_overdrive(final_dmg * stats.overdrive_per_damage_taken)
	damaged.emit(final_dmg)
	GameFeel.damage_number(global_position + Vector2(0, -100), final_dmg, false, Color(1.0, 0.35, 0.35))
	if not is_clone:
		Sfx.play("hurt")
		GameInput.vibrate(45)
		GameFeel.shake(6.0)
		GameFeel.hitstop(0.05)
	velocity = knockback
	_attack_queued = false
	charging = false
	if hp <= 0.0:
		hp = 0.0
		state = State.DEAD
		died.emit()
		if is_clone:
			if is_instance_valid(clone_owner) and GameState.has_perk("clones", "burst"):
				skills.explode(global_position + Vector2(0, -44), 150.0, 30.0 * GameState.prof_mult("clones"), Color(0.8, 0.86, 1.0))
			vanish()
		return true
	state = State.HURT
	_hurt_time = stats.hurt_stun
	_iframes = stats.hurt_iframes
	return true


## Co-op: back on your feet (next to the partner) with a share of max HP.
func revive(pos: Vector2, hp_share: float) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	hp = stats.max_hp * hp_share
	state = State.NORMAL
	_iframes = 2.0
	charging = false


## Lifesteal budget: refills at LIFESTEAL_PER_SEC of max HP per second, so
## Lebenshunger heals at most that much, however hard the hits are.
const LIFESTEAL_PER_SEC := 0.04
var _lifesteal_pool := 0.0


func heal(amount: float) -> void:
	if amount <= 0.0 or state == State.DEAD:
		return
	hp = minf(hp + amount, stats.max_hp)


func add_overdrive(amount: float) -> void:
	if amount > 0.0 and GameState.has_perk("energy_mastery", "overdrive"):
		amount *= 1.3
	overdrive = clampf(overdrive + amount, 0.0, 100.0)


func add_energy(amount: float) -> void:
	energy = clampf(energy + amount, 0.0, stats.max_energy)


func is_dashing() -> bool:
	return state == State.DASH


# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if puppet:
		_puppet_tick(delta)
		return
	if delta <= 0.0:
		return  # hitstop
	if is_clone:
		GameFeel.quiet += 1
		_tick_self(delta)
		GameFeel.quiet -= 1
		return
	_tick_self(delta)


func _tick_self(delta: float) -> void:
	if stats.has("max_hp"):
		_lifesteal_pool = minf(_lifesteal_pool + stats.max_hp * LIFESTEAL_PER_SEC * delta, stats.max_hp * LIFESTEAL_PER_SEC)

	_tick_timers(delta)

	match state:
		State.NORMAL:
			_state_normal(delta)
		State.DASH:
			_state_dash(delta)
		State.ATTACK:
			_state_attack(delta)
		State.HURT:
			_state_hurt(delta)
		State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, M.ground_friction * delta)
			_apply_gravity(delta, 1.0)

	move_and_slide()
	_after_move()
	queue_redraw()


# ---------------------------------------------------------------------------
# States
# ---------------------------------------------------------------------------

func _state_normal(delta: float) -> void:
	var dir: float = inp.get_axis("move_left", "move_right")
	if dir != 0.0:
		facing = signf(dir)   # also while charging: turn to aim
	if charging:
		dir = 0.0

	_apply_horizontal(dir, delta)
	_apply_gravity(delta, 0.3 if charging else 1.0)
	_handle_drop(delta)
	if not charging:
		_handle_jump()
		_handle_flight(delta)

	if inp.is_action_just_pressed("switch_style") and not charging:
		switch_style()
	if inp.is_action_just_pressed("dash") and not skills.powering_up():
		charging = false
		_try_dash(inp.get_axis("move_left", "move_right"))
	elif inp.is_action_just_pressed("attack") and not charging:
		_start_attack(0 if _since_attack > C.combo_reset else _combo_index)


func _state_hurt(delta: float) -> void:
	_hurt_time -= delta
	velocity.x = move_toward(velocity.x, 0.0, M.ground_friction * 0.5 * delta)
	_apply_gravity(delta, 1.0)
	if _hurt_time <= 0.0:
		state = State.NORMAL


func _state_dash(delta: float) -> void:
	_dash_time -= delta
	var speed: float = D.speed * (1.3 if GameState.has_flag("shunpo") else 1.0)
	velocity = Vector2(_dash_dir * speed, 0.0)
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = D.afterimage_every
		_spawn_afterimage()
	if GameState.has_flag("shunpo") or skills.has_mode("bankai") \
			or (not is_on_floor() and GameState.has_perk("flight", "air_cut")):
		_dash_cut()
	if _dash_time <= 0.0:
		state = State.NORMAL
		invulnerable = false
		velocity.x = _dash_dir * M.run_speed
		if GameState.has_flag("shunpo_rasengan"):
			skills.explode(global_position + Vector2(_dash_dir * 40.0, -45.0), 130.0, 30.0, Color(0.5, 0.8, 1.0))


## Shunpo: the dash cuts every enemy it passes through.
func _dash_cut() -> void:
	var r := Rect2(global_position + Vector2(-30, -84), Vector2(60, 84))
	for e in get_tree().get_nodes_in_group("enemies"):
		if e in _dash_hit or not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		if r.intersects(e.hurtbox_rect()):
			_dash_hit.append(e)
			deal_damage(e, 14.0, Vector2(_dash_dir * 120.0, -80.0), "skill")


func _state_attack(delta: float) -> void:
	var move: Dictionary = _move()
	var spd := attack_speed()
	_attack_time += delta * spd
	var t := _attack_time
	var active_start: float = move.startup
	var active_end: float = move.startup + move.active
	var total: float = active_end + move.recovery

	# Slide out the lunge, keep a bit of hang time in the air.
	velocity.x = move_toward(velocity.x, 0.0, M.ground_friction * 1.4 * delta)
	_apply_gravity(delta, C.air_gravity_scale)

	if inp.is_action_just_pressed("attack"):
		_attack_queued = true

	if t >= active_start and t <= active_end:
		_check_hits(move)

	# Dash can cancel the recovery of any swing.
	if t > active_end and inp.is_action_just_pressed("dash"):
		_try_dash(inp.get_axis("move_left", "move_right"))
		return

	# Chain into the next hit as soon as the active part is over.
	if t > active_end and _attack_queued and _combo_index < _combo().size() - 1:
		var dir: float = inp.get_axis("move_left", "move_right")
		if dir != 0.0:
			facing = signf(dir)
		_start_attack(_combo_index + 1)
		return

	if t >= total:
		state = State.NORMAL
		_since_attack = 0.0
		# Next press continues the combo, unless we just did the finisher.
		_combo_index = (_combo_index + 1) % _combo().size()


# ---------------------------------------------------------------------------
# Movement helpers
# ---------------------------------------------------------------------------

## Set by the map (tide water, quicksand): slowed while it runs.
const ENV_SLOW := 0.55
var env_slow_t := 0.0
## Wind of the map: added to the running speed while env_push_t runs.
var env_push := 0.0
var env_push_t := 0.0


func _tick_timers(delta: float) -> void:
	env_slow_t = maxf(0.0, env_slow_t - delta)
	env_push_t = maxf(0.0, env_push_t - delta)
	_coyote -= delta
	_jump_buffer -= delta
	_dash_cooldown -= delta
	_since_attack += delta
	_iframes -= delta
	_anim += delta
	if not (skills and skills.beam_on):   # no regen while the Kamehameha burns
		var regen: float = stats.energy_regen * stat("energy_regen_mult")
		if energy < stats.max_energy * 0.25 and GameState.has_perk("energy_mastery", "second_wind"):
			regen *= 2.0
		add_energy(regen * delta)
	if inp.is_action_just_pressed("jump"):
		_jump_buffer = M.jump_buffer
	if not _dropping.is_empty():
		_drop_t -= delta
		if _drop_t <= 0.0:
			_end_drop()
	if is_on_floor():
		_coyote = M.coyote_time
		_air_jumps_left = M.air_jumps + (1 if skills and skills.has_mode("gear") else 0) \
			+ SkillData.flight_air_jumps(GameState.prof_level("flight"))
		_air_dashes = 0


func _apply_horizontal(dir: float, delta: float) -> void:
	var target: float = dir * M.run_speed * stat("move_speed_mult")
	if GameState.has_perk("flight", "speed"):
		target *= 1.15
	if env_slow_t > 0.0 and is_on_floor():
		target *= ENV_SLOW
	if env_push_t > 0.0:
		target += env_push
	var rate: float
	if is_on_floor():
		rate = M.ground_accel if dir != 0.0 else M.ground_friction
	else:
		rate = M.air_accel
	velocity.x = move_toward(velocity.x, target, rate * delta)
	if is_on_floor() and dir != 0.0:
		_run_cycle += delta * 14.0


func _apply_gravity(delta: float, gravity_scale: float) -> void:
	if global_position.y < FLIGHT_CEILING and velocity.y < 0.0:
		velocity.y = 0.0
	if not is_on_floor() and not flying:
		var g: float = M.gravity * gravity_scale
		if state == State.ATTACK and velocity.y < 0.0:
			velocity.y *= 0.9  # damp upward motion during air attacks
		velocity.y = minf(velocity.y + g * delta, M.max_fall_speed)


func _handle_jump() -> void:
	if _jump_buffer > 0.0:
		if _coyote > 0.0:
			_do_jump(1.0)
			train("flight", SkillData.FLIGHT_XP_JUMP)
		elif _air_jumps_left > 0:
			_air_jumps_left -= 1
			_do_jump(0.9)
			train("flight", SkillData.FLIGHT_XP_AIR_JUMP)
	# Releasing jump early = shorter jump.
	if inp.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= M.jump_cut


## One-way platforms the player stands on; empty on solid ground.
func _platforms_below() -> Array[Node]:
	var found: Array[Node] = []
	if not is_on_floor():
		return found
	for i in 4:   # may stand on the seam of several
		var hit := move_and_collide(Vector2(0, 4), true)
		if hit == null:
			break
		var shape := hit.get_collider_shape() as CollisionShape2D
		var body := hit.get_collider() as PhysicsBody2D
		if shape == null or body == null or not shape.one_way_collision:
			for b in found:
				remove_collision_exception_with(b)
			return []
		add_collision_exception_with(body)   # look past it for the next one
		found.append(body)
	for b in found:
		remove_collision_exception_with(b)
	return found


## For the touch ↓ button, which shows up on platforms.
func can_drop() -> bool:
	return state == State.NORMAL and not _platforms_below().is_empty()


## S / ↓ on a one-way platform: fall through it.
const DROP_TIME := 0.25
## S also aims skills down, so a held S waits this long: a skill pressed in
## that time is aimed down and the player stays on the platform. Letting go
## drops at once.
const DROP_DELAY := 0.15
var _drop_wait := -1.0
var _dropping: Array[Node] = []
var _drop_t := 0.0


func _handle_drop(delta: float) -> void:
	if is_clone:
		return
	if inp.is_action_just_pressed("fly_down") and not charging and not _platforms_below().is_empty():
		_drop_wait = DROP_DELAY
	if _drop_wait < 0.0:
		return
	if charging or SkillData.AIMED_SKILLS.any(func(a: String) -> bool: return inp.is_action_just_pressed(a)):
		_drop_wait = -1.0
		return
	_drop_wait -= delta
	if _drop_wait <= 0.0 or not inp.is_action_pressed("fly_down"):
		_drop_wait = -1.0
		_drop_through()


func _drop_through() -> void:
	var below := _platforms_below()
	if below.is_empty():
		return
	_end_drop()
	_dropping = below
	_drop_t = DROP_TIME
	for b in _dropping:
		add_collision_exception_with(b)
	_coyote = 0.0
	velocity.y = maxf(velocity.y, 120.0)


func _end_drop() -> void:
	for b in _dropping:
		if is_instance_valid(b):
			remove_collision_exception_with(b)
	_dropping.clear()


## Flight (Sprung & Flug mastery >= FLIGHT_LEVEL): up / down (fly_up,
## fly_down) fly freely at flight speed, up to FLIGHT_CEILING; without
## input you hover until you land.
const FLIGHT_CEILING := -1150.0
var flying := false
var _flight_xp := 0.0


func _handle_flight(delta: float) -> void:
	var lvl := GameState.prof_level("flight")
	if lvl < SkillData.FLIGHT_LEVEL:
		flying = false
		return
	var v_axis: float = inp.get_axis("fly_up", "fly_down")
	# Up starts flying (also from the ground); landing ends it. While flying
	# without input you hover in place.
	if v_axis < 0.0:
		flying = true
	if is_on_floor() and v_axis >= 0.0:
		flying = false
	if not flying:
		return
	var speed := SkillData.flight_speed(lvl) * (1.5 if GameState.has_perk("flight", "master") else 1.0)
	velocity.y = move_toward(velocity.y, v_axis * speed * (1.4 if v_axis > 0.0 else 1.0), 2600.0 * delta)
	if global_position.y <= FLIGHT_CEILING and velocity.y < 0.0:
		global_position.y = FLIGHT_CEILING
		velocity.y = 0.0
	# Flying also trains the mastery a little.
	_flight_xp += delta
	if _flight_xp >= 1.5:
		_flight_xp = 0.0
		train("flight", 1)


func _do_jump(strength: float) -> void:
	flying = false
	velocity.y = M.jump_velocity * strength * SkillData.flight_jump_mult(GameState.prof_level("flight"))
	_jump_buffer = 0.0
	_coyote = 0.0
	_squash = Vector2(0.75, 1.3)
	GameFeel.hit_spark(global_position, 0.0, Color(1, 1, 1, 0.5), 0.6)
	Sfx.play("jump")


func _try_dash(dir: float) -> void:
	if _dash_cooldown > 0.0:
		return
	if not is_on_floor():
		var limit := 2 if GameState.has_perk("flight", "air_dash") else 1
		if _air_dashes >= limit and not GameState.has_perk("flight", "master"):
			return
		_air_dashes += 1
	_dash_dir = signf(dir) if dir != 0.0 else facing
	facing = _dash_dir
	_dash_time = D.duration
	var cd: float = D.cooldown * (0.6 if GameState.has_flag("shunpo") else 1.0)
	_dash_cooldown = cd * (1.0 - clampf(stat("cooldown_reduction"), 0.0, 0.6))
	if skills.has_mode("bankai"):
		_dash_cooldown = 0.12   # Bankai: near-instant flash steps
	_afterimage_timer = 0.0
	invulnerable = D.invulnerable
	state = State.DASH
	Sfx.play("dash")
	_squash = Vector2(1.35, 0.75)
	_attack_queued = false
	_dash_hit.clear()


## Fell into a pit: back to the last solid ground, for a bit of HP. Never
## deadly, a fall is a slip, not a defeat.
const FALL_DAMAGE := 0.08
var _safe_pos := Vector2.ZERO
var _has_safe := false


func _check_fall() -> void:
	if is_on_floor() and state != State.DEAD:
		# Only real ground counts (not a plank over the pit), a step back
		# from the edge.
		var gy := MapGen.ground_at(global_position.x)
		if is_finite(gy) and absf(gy - global_position.y) < 6.0 \
				and is_finite(MapGen.ground_at(global_position.x - 50.0)) and is_finite(MapGen.ground_at(global_position.x + 50.0)):
			_safe_pos = global_position
			_has_safe = true
	if global_position.y < MapGen.fall_limit():
		return
	var back := _safe_pos if _has_safe else Vector2(global_position.x, MapGen.floor_at(global_position.x))
	global_position = back + Vector2(0, -4)
	velocity = Vector2.ZERO
	if state != State.DEAD:
		hp = maxf(1.0, hp - stats.max_hp * FALL_DAMAGE)
		_iframes = 1.2
		GameFeel.text_popup(global_position + Vector2(0, -110), "Abgestürzt", Color(1.0, 0.6, 0.5))
		Sfx.play("hurt")


## Meteorlandung (Sprung & Flug mastery): a landing after falling this far
## (px, a bit more than an ordinary double jump) sends out a shockwave.
const IMPACT_FALL := 420.0
var _apex_y := 0.0            # highest point since the last landing


func _after_move() -> void:
	_check_fall()
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_squash = Vector2(1.3, 0.75)  # landing squash
		if global_position.y - _apex_y > IMPACT_FALL and GameState.has_perk("flight", "impact"):
			skills.explode(global_position + Vector2(0, -20), 150.0, 25.0 * GameState.prof_mult("flight"), Color(1.0, 0.7, 0.35), 500.0, true)
	_apex_y = global_position.y if on_floor else minf(_apex_y, global_position.y)
	_was_on_floor = on_floor
	_squash = _squash.lerp(Vector2.ONE, 0.2)


# ---------------------------------------------------------------------------
# Combat
# ---------------------------------------------------------------------------

func _start_attack(index: int) -> void:
	var move: Dictionary = _combo()[index]
	_combo_index = index
	_attack_time = 0.0
	_attack_queued = false
	_hit_this_swing.clear()
	state = State.ATTACK
	velocity.x = facing * float(move.lunge)
	if not is_on_floor() and velocity.y > 0.0:
		velocity.y = 0.0  # small float when attacking in the air
	_squash = Vector2(1.15, 0.9)
	Sfx.play("swing", 0.9 + index * 0.1)
	skills.on_swing(index)


## Finds enemies inside the hit rectangle in front of the player.
func _check_hits(move: Dictionary) -> void:
	var base_size: Vector2 = move.hitbox
	var style_reach := fist_reach() if is_fist() else (1.5 if GameState.has_flag("ki_blade") else 1.0)
	var size := base_size * Vector2(stat("reach_mult") * style_reach, 1.0)
	var finisher := _combo_index == _combo().size() - 1
	var center := Vector2(facing * size.x * 0.5, -40.0)
	if finisher and not is_fist() and GameState.has_perk("sword", "spin"):
		size.x *= 2.0   # Rundumschlag: behind the player too
		center.x = 0.0
	_hitbox_shape.size = size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _hitbox_shape
	query.transform = Transform2D(0.0, global_position + center)
	query.collision_mask = ENEMY_LAYER
	query.collide_with_areas = false
	query.collide_with_bodies = true

	for result in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var target: Node = result.collider
		if target in _hit_this_swing or not target.has_method("take_hit"):
			continue
		_hit_this_swing.append(target)
		var kb: Vector2 = move.knockback
		var push_dir := facing
		if center.x == 0.0:
			push_dir = signf(target.global_position.x - global_position.x)
		var base_dmg: float = float(move.damage) * GameState.prof_mult(GameState.style)
		if not is_fist() and GameState.has_perk("sword", "master"):
			base_dmg *= 1.5
		if is_fist() and "guard_broken" in target and GameState.has_perk("fist", "breaker"):
			target.guard_broken = maxf(target.guard_broken, 1.0)
		var dmg: int = deal_damage(target, base_dmg, Vector2(kb.x * push_dir, kb.y), "melee", finisher, "blunt" if is_fist() else "cut")
		if dmg <= 0:
			continue
		train(GameState.style, SkillData.PROF_XP_HIT)
		skills.on_melee_hit(target, finisher, dmg, _hit_this_swing.size() == 1)
		# Game feel: freeze, shake, spark.
		GameFeel.hitstop(float(move.hitstop))
		GameFeel.shake(float(move.shake))
		add_energy(stats.energy_per_hit * (1.3 if is_fist() else 1.0))
		add_overdrive(stats.overdrive_per_hit)


## The one damage formula for every player attack (melee, skills, clones).
## Returns the damage dealt.
## kind: "cut" (blades), "blunt" (fists), "energy" (ki), the Rasengan
## elements "fire" / "lightning" / "water", or "" (untyped);
## enemies resist or are weak to each type (EnemyData.DAMAGE_TYPES).
func deal_damage(target: Node, base: float, knockback: Vector2, source := "melee", finisher := false, kind := "") -> int:
	if not is_clone:
		return _deal_damage(target, base, knockback, source, finisher, kind)
	# Clones: quiet (no freeze / shake per hit), and every hit trains the
	# clone mastery.
	GameFeel.quiet += 1
	var n := _deal_damage(target, base, knockback, source, finisher, kind)
	GameFeel.quiet -= 1
	# The squad shares one hit's worth of XP, so eight clones don't train
	# eight times as fast as one.
	if n > 0 and is_instance_valid(clone_owner) and randf() < 1.0 / maxf(1.0, clone_owner.clones.size()):
		GameState.add_prof("clones", SkillData.CLONE_XP_HIT)
	return n


func _deal_damage(target: Node, base: float, knockback: Vector2, source := "melee", finisher := false, kind := "") -> int:
	if not is_instance_valid(target) or not target.has_method("take_hit"):
		return 0
	if "ai" in target and target.ai == target.AI.DEAD:
		return 0
	var crit: bool = randf() < stat("crit_chance")
	var mult: float = stat("damage_mult")
	if source == "clone" and skills:
		# Clones are not powered up by the Super-Saiyajin.
		mult -= skills.ssj_bonus("damage_mult")
	var dmg: float = base * mult
	if source == "skill" and energy >= stats.max_energy * 0.8 and GameState.has_perk("energy_mastery", "surplus"):
		dmg *= 1.2
	if skills and skills.ssj_stage > 0 and hp < stats.max_hp * 0.3 and GameState.has_perk("super_saiyan", "rage"):
		dmg *= 1.5
	if crit:
		dmg *= stat("crit_multiplier")
	# Rüstungshaki: the combo finisher hits twice as hard and breaks armor.
	var armor_break := false
	if finisher and GameState.has_flag("armament"):
		dmg *= 2.0
		armor_break = true
	var kb := knockback * stat("knockback_mult") * (1.3 if crit else 1.0)
	var type_mult := 1.0
	if kind != "" and target.has_method("damage_type_mult"):
		type_mult = target.damage_type_mult(kind)
		dmg *= type_mult
		if target._type_popup <= 0.0 and absf(type_mult - 1.0) >= 0.15:
			target._type_popup = 2.0
			var weak := type_mult > 1.0
			var label: String = SkillData.KIND_LABELS.get(kind, "TREFFER") + (" WIRKT!" if weak else ": RESISTENT")
			GameFeel.text_popup(target.global_position + Vector2(0, -target.data.size.y - 46), label, Color(1.0, 0.6, 0.25) if weak else Color(0.65, 0.68, 0.75))
	if kind == "blunt":
		kb *= 1.25   # blunt hits send enemies further
	var amount := maxi(1, int(round(dmg)))
	if armor_break and "_poise_left" in target:
		target._poise_left = 0.0
	# Rüstungshaki breaks shields and blocks (the brief's "bricht Gegner-Block").
	if armor_break and "guard_broken" in target:
		if target.guard_broken <= 0.0 and target.data.get("block", false):
			GameFeel.text_popup(target.global_position + Vector2(0, -target.data.size.y - 30), "BLOCK GEBROCHEN", Color(0.4, 0.6, 1.0))
		target.guard_broken = 1.5
	# Blunt hits shatter poise (armored enemies flinch sooner).
	if kind == "blunt" and "_poise_left" in target:
		target._poise_left -= amount * 0.6 * type_mult
	target.take_hit(amount, kb, crit)
	# Cut hits make fleshy enemies bleed.
	if kind == "cut" and target.has_method("apply_bleed"):
		target.apply_bleed(amount * (0.24 if GameState.has_perk("sword", "deep_cut") else 0.12), 2.5)
	hit_landed.emit(target, amount, crit)
	Sfx.play("crit" if crit else "hit")

	# On-hit effects
	if randf() < stat("stun_chance") and "stunned" in target:
		target.stunned = maxf(target.stunned, 0.9)
	var lifesteal := stat("lifesteal")
	if lifesteal > 0.0:
		# Capped: big skill hits used to refill the whole bar (Marcel: OP).
		var gain := minf(amount * lifesteal, _lifesteal_pool)
		_lifesteal_pool -= gain
		heal(gain)
	if source == "melee" and randf() < stat("multi_hit"):
		# Shadow strike: an extra half-damage hit a moment later.
		_delayed_extra_hit(target, amount * 0.5, kb * 0.3)

	var spark_pos: Vector2 = target.global_position + Vector2(-facing * 10.0, -45.0)
	var color := Color(1.0, 0.85, 0.3) if crit else Color(0.75, 0.9, 1.0)
	if armor_break:
		color = Color(0.3, 0.3, 0.4)
	GameFeel.hit_spark(spark_pos, signf(knockback.x) if knockback.x != 0.0 else facing, color, 1.4 if crit else 1.0)
	if crit:
		GameFeel.hitstop(0.02)
		GameFeel.shake(3.0)
	return amount


func _delayed_extra_hit(target: Node, amount: float, kb: Vector2) -> void:
	await get_tree().create_timer(0.08).timeout
	if is_instance_valid(target) and "ai" in target and target.ai != target.AI.DEAD:
		var n := maxi(1, int(round(amount)))
		target.take_hit(n, kb, false)
		hit_landed.emit(target, n, false)
		GameFeel.hit_spark(target.global_position + Vector2(0, -50), facing, Color(1.0, 0.6, 0.2), 0.7)


# ---------------------------------------------------------------------------
# Visuals (procedural)
# ---------------------------------------------------------------------------

func _spawn_afterimage() -> void:
	if not GameFeel.fx_root:
		return
	var a := Afterimage.new()
	a.facing = facing
	a.position = global_position
	if GameState.has_flag("shunpo"):
		a.color = Color(0.1, 0.1, 0.15)
	GameFeel.fx_root.add_child(a)


## Current sword angle in radians (0 = pointing forward).
func _sword_angle() -> float:
	if state != State.ATTACK:
		return deg_to_rad(-120.0) if _floor() else deg_to_rad(-60.0)
	var move: Dictionary = _move()
	var arc: Vector2 = move.arc
	var t := _attack_time
	var k: float
	if t < move.startup:
		k = 0.0
	else:
		k = clampf((t - move.startup) / float(move.active), 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)  # ease out = snappy
	return deg_to_rad(lerpf(arc.x, arc.y, k))


## Aura color: evolution mode first, then the most-used path.
func _aura() -> Color:
	if skills and skills.mode != "":
		return SkillData.MODES[skills.mode].color
	var p := puppet_path if puppet else GameState.dominant_path()
	if p == "":
		return Color(0, 0, 0, 0)
	return SkillData.PATHS[p].color


func _player_hair(id: int) -> Color:
	return PLAYER_HAIR[clampi(id - 1, 0, PLAYER_HAIR.size() - 1)]


func _draw() -> void:
	if is_clone:
		# Small HP bar over every clone (yours and the partner's).
		var cw := 32.0 * clampf(hp / maxf(1.0, float(stats.get("max_hp", 100.0))), 0.0, 1.0)
		draw_rect(Rect2(-16, -104, 32, 3), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(-16, -104, cw, 3), Color(0.85, 0.9, 1.0))
	elif puppet:
		# Name tag over the partner.
		var font := ThemeDB.fallback_font
		var tag := "Spieler %d  %s" % [net_owner, puppet_name]
		var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string_outline(font, Vector2(-w * 0.5, -112), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(-w * 0.5, -112), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _player_hair(net_owner).lightened(0.3))
		var hpw := 40.0 * clampf(hp / maxf(1.0, float(stats.get("max_hp", 100.0))), 0.0, 1.0)
		draw_rect(Rect2(-20, -106, 40, 4), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-20, -106, hpw, 4), Color(0.4, 1.0, 0.5))
	var f := facing
	# Blink while invulnerable after a hit.
	if _iframes > 0.0 and state != State.HURT and int(_iframes * 20.0) % 2 == 0:
		return

	var path := puppet_path if puppet else GameState.dominant_path()
	var mode: String = skills.mode if skills else ""

	# --- Super-Saiyajin: stage shown (flickers while transforming) ---
	var modes: Array = skills.modes if skills else []
	var powering: bool = skills != null and skills.powering_up()
	var ssj: int = skills.ssj_stage if (skills and "super_saiyan" in modes) else 0
	if powering and int(_anim * 14.0) % 2 == 0:
		ssj = skills.powerup_target
	var ssj_lvl := puppet_ssj_lvl if puppet else GameState.prof_level("super_saiyan")

	# --- Aura (behind the body) ---
	var aura := _aura()
	if ssj > 0 or powering:
		_draw_ssj_aura(ssj, ssj_lvl, powering)
	elif aura.a > 0.0:
		var strength := 0.25 if mode != "" else clampf((puppet_path_lvl if puppet else GameState.path_level(path)) * 0.04, 0.0, 0.18)
		for i in 3:
			var r := 46.0 + i * 12.0 + sin(_anim * 9.0 + i * 1.7) * 5.0
			draw_circle(Vector2(0, -44), r, Color(aura, strength / (i + 1)))
		if mode != "":
			# Flame tongues rising from the aura
			for i in 5:
				var x := sin(_anim * 5.0 + i * 2.3) * 26.0
				var h := 60.0 + fmod(_anim * 160.0 + i * 37.0, 50.0)
				draw_line(Vector2(x, -10), Vector2(x * 0.6, -h - 30.0), Color(aura, 0.35), 5.0)
	if ssj > 0:
		_draw_ssj_sparks(ssj, ssj_lvl)
	if "gear" in modes:
		for i in 4:
			var y := -fmod(_anim * 90.0 + i * 25.0, 100.0)
			draw_circle(Vector2(sin(_anim * 3.0 + i) * 20.0, y - 10.0), 8.0 + i * 2.0, Color(1, 1, 1, 0.12))
	if shield > 0.0:
		draw_arc(Vector2(0, -44), 52.0, 0, TAU, 32, Color(0.5, 0.8, 1.0, 0.6), 3.0)
	if flying:
		# Ki trail under the feet while flying.
		for i in 3:
			var y := 6.0 + i * 14.0 + fmod(_anim * 120.0, 14.0)
			draw_circle(Vector2(sin(_anim * 20.0 + i) * 4.0, y), 10.0 - i * 3.0, Color(0.7, 0.95, 1.0, 0.35 - i * 0.1))

	if state == State.DEAD:
		draw_set_transform(Vector2(0, -10), PI * 0.5 * -f, Vector2.ONE)
	else:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_squash.x, _squash.y))

	var flash := invulnerable and state == State.DASH
	var coat := Color(0.10, 0.10, 0.16) if not flash else Color(0.6, 0.9, 1.0)
	if state == State.HURT:
		coat = Color(0.9, 0.3, 0.3)
	var trim := Color(0.95, 0.95, 1.0)
	var skin := Color(1.0, 0.82, 0.66)
	var hair := _player_hair(net_owner if puppet else (Net.spieler if Net.in_room() else 1))
	var scarf := Color(0.9, 0.2, 0.25)
	if path == "technique":
		scarf = Color(1.0, 0.5, 0.1)
	elif path == "power":
		scarf = Color(0.3, 0.5, 0.95)
	if ssj > 0:
		hair = Color(1.0, 0.9, 0.3) if ssj < 2 else Color(1.0, 0.93, 0.45)
		if ssj >= 4:
			hair = Color(0.3, 0.75, 1.0)   # SSJ Blue
	if "bankai" in modes:
		coat = Color(0.05, 0.03, 0.05)
		scarf = Color(0.6, 0.05, 0.08)
	if "sage" in modes:
		scarf = Color(1.0, 0.5, 0.1)
	if is_fist() and modes.is_empty():
		# Brawler look: open vest, red sash
		coat = coat.lerp(Color(0.35, 0.2, 0.12), 0.6) if state != State.HURT else coat

	# Legs (simple run cycle)
	var moving := absf(velocity.x) > 30.0 and _floor() and state == State.NORMAL
	var swing := sin(_run_cycle) * 10.0 if moving else 0.0
	var air := not _floor()
	var leg_l := Vector2(-6 + swing, 0) if not air else Vector2(-10, -8)
	var leg_r := Vector2(6 - swing, 0) if not air else Vector2(8, -14)
	if ssj == 3:
		# SSJ3: long mane down the back (behind the body).
		var back := -f
		var sway := sin(_anim * 6.0) * 3.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-10 * back, -88), Vector2(14 * back, -84),
			Vector2(22 * back + sway, -50), Vector2(18 * back + sway, -24),
			Vector2(8 * back + sway, -30), Vector2(2 * back, -60),
		]), hair)
	draw_line(Vector2(-5, -30), leg_l, coat, 8.0)
	draw_line(Vector2(5, -30), leg_r, coat, 8.0)

	# Torso / coat
	var lean := 4.0 * f if (moving or state != State.NORMAL) else 0.0
	var torso := PackedVector2Array([
		Vector2(-13 + lean, -64), Vector2(13 + lean, -64),
		Vector2(16, -26), Vector2(-16, -26),
	])
	draw_colored_polygon(torso, coat)
	draw_line(Vector2(-15, -36), Vector2(15, -36), trim, 3.0)  # belt
	# Scarf flowing behind
	var flow := -f * (14.0 + absf(velocity.x) * 0.03)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8 + lean, -66), Vector2(8 + lean, -66),
		Vector2(flow + lean, -58 + sin(_run_cycle * 0.7) * 3.0),
	]), scarf)

	# Head + spiky hair
	var head := Vector2(lean, -76)
	draw_circle(head, 11.0, skin)
	var spike: float = SkillData.SSJ_STAGES[ssj - 1].spike if ssj > 0 else 1.0
	var hair_pts := PackedVector2Array()
	for p: Vector2 in [Vector2(-13, 2), Vector2(-16, -12), Vector2(-6, -12), Vector2(-2, -22),
			Vector2(4, -13), Vector2(13, -16), Vector2(12, -4), Vector2(0, -7)]:
		hair_pts.append(head + Vector2(p.x * f, p.y * spike))  # mirror with facing
	draw_colored_polygon(hair_pts, hair)
	if path == "technique" or "sage" in modes:
		# Forehead protector
		draw_line(head + Vector2(-11, -5), head + Vector2(11, -5), Color(0.2, 0.25, 0.5), 4.0)
		draw_rect(Rect2(head + Vector2(-4 + 3 * f, -7), Vector2(8, 4)), Color(0.8, 0.85, 0.9))
	if "sage" in modes:
		draw_line(head + Vector2(3 * f, -1), head + Vector2(9 * f, -1), Color(1.0, 0.4, 0.1), 3.0)
	draw_circle(head + Vector2(5 * f, -1), 2.0, Color(0.1, 0.1, 0.15) if not "bankai" in modes else Color(0.9, 0.1, 0.1))
	if powering:
		# Scream: open mouth and shout lines.
		var mouth := head + Vector2(6 * f, 5)
		draw_circle(mouth, 3.0 + sin(_anim * 40.0) * 0.8, Color(0.25, 0.05, 0.05))
		for i in 3:
			var ang := deg_to_rad(-35.0 + i * 30.0)
			var d := Vector2(cos(ang) * f, sin(ang))
			var r0 := 16.0 + fmod(_anim * 120.0 + i * 7.0, 14.0)
			draw_line(mouth + d * r0, mouth + d * (r0 + 9.0), Color(1, 1, 1, 0.8), 2.0)
	if is_fist():
		_draw_fists(f, lean, modes)
		draw_set_transform(Vector2.ZERO)
		_draw_charge(f)
		return

	# Sword: hand at shoulder, blade rotates with the swing
	var hand := Vector2(8 * f + lean, -50)
	var ang := _sword_angle()
	var dir := Vector2(cos(ang) * f, sin(ang))
	var blade_len := 62.0 * stat("reach_mult")
	var blade_col := Color(0.85, 0.9, 1.0)
	var blade_w := 4.0
	if path == "sword" or "bankai" in modes:
		blade_col = Color(0.12, 0.1, 0.12) if "bankai" in modes else Color(0.75, 0.78, 0.85)
		blade_w = 6.0
	if path == "power" and mode == "":
		# Haki-hardened fist
		draw_circle(hand + dir * 4.0, 7.0, Color(0.15, 0.12, 0.2))
	draw_line(hand - dir * 10.0, hand, Color(0.3, 0.2, 0.15), 5.0)          # grip
	draw_line(hand + dir.orthogonal() * 6.0, hand - dir.orthogonal() * 6.0, Color(0.85, 0.7, 0.2), 4.0)  # guard
	draw_line(hand, hand + dir * blade_len, blade_col, blade_w)              # blade
	draw_line(hand, hand + dir * blade_len, Color(1, 1, 1, 0.6) if not "bankai" in modes else Color(0.9, 0.1, 0.1, 0.8), 1.5)

	# Slash trail during active frames
	if state == State.ATTACK:
		var move: Dictionary = _move()
		var t := _attack_time
		if t >= move.startup and t <= move.startup + move.active + 0.06:
			var arc: Vector2 = move.arc
			var a0 := deg_to_rad(arc.x)
			var a1 := ang
			var fade := 1.0 - clampf((t - move.startup - move.active) / 0.06, 0.0, 1.0)
			var trail_col := Color(0.7, 0.9, 1.0, 0.55 * fade)
			if _combo_index == _combo().size() - 1:
				trail_col = Color(1.0, 0.8, 0.4, 0.65 * fade)
			if "bankai" in modes:
				trail_col = Color(0.8, 0.05, 0.1, 0.7 * fade)
			elif aura.a > 0.0:
				trail_col = Color(aura.lerp(trail_col, 0.5), trail_col.a)
			# Mirror angles when facing left.
			if f < 0.0:
				a0 = PI - a0
				a1 = PI - a1
			draw_arc(hand, blade_len * 0.8, a0, a1, 16, trail_col, 18.0)
			draw_arc(hand, blade_len * 0.98, a0, a1, 16, Color(1, 1, 1, 0.8 * fade), 3.0)

	draw_set_transform(Vector2.ZERO)
	_draw_charge(f)


## Super-Saiyajin aura: grows with the stage and the SSJ mastery; while
## transforming it flares into a pillar of light.
func _draw_ssj_aura(stage: int, lvl: int, powering: bool) -> void:
	var gold := Color(1.0, 0.85, 0.2) if stage < 4 else Color(0.25, 0.65, 1.0)
	var scale := SkillData.ssj_aura_scale(lvl) * float(SkillData.SSJ_STAGES[maxi(stage, 1) - 1].aura)
	if powering:
		scale *= 1.25 + 0.15 * sin(_anim * 30.0)
		# Light pillar
		var w := 34.0 * scale
		draw_rect(Rect2(-w * 0.5, -260, w, 266), Color(1.0, 0.95, 0.6, 0.18))
		draw_rect(Rect2(-w * 0.2, -260, w * 0.4, 266), Color(1, 1, 1, 0.22))
		# Ground ring
		var rr := fmod(_anim * 220.0, 90.0) * scale
		draw_arc(Vector2(0, 0), 20.0 + rr, PI, TAU, 20, Color(gold, 0.5 * (1.0 - rr / (90.0 * scale))), 3.0)
	# Bigger aura = thinner, so the fight stays readable.
	var strength := (0.28 if stage < 3 else 0.32) / sqrt(scale)
	for i in 3:
		var r := (46.0 + i * 12.0 + sin(_anim * 9.0 + i * 1.7) * 5.0) * scale
		draw_circle(Vector2(0, -44), r, Color(gold, strength / (i + 1)))
	# Flame tongues rising from the aura: more and taller with stage / mastery.
	var tongues := 5 + 2 * maxi(stage, 1)
	for i in tongues:
		var x := sin(_anim * 5.0 + i * 2.3) * 26.0 * scale
		var h := (60.0 + fmod(_anim * 160.0 + i * 37.0, 50.0)) * scale
		draw_line(Vector2(x, -10), Vector2(x * 0.6, -h - 30.0), Color(gold.lightened(0.2), 0.3), 4.0 + scale)


## Blue-white lightning around the body: from SSJ2 on always, and more
## and bigger sparks with mastery.
func _draw_ssj_sparks(stage: int, lvl: int) -> void:
	var rate := SkillData.ssj_spark_rate(lvl) * (1.0 + 0.8 * (stage - 1))
	var size := SkillData.ssj_spark_size(lvl) * (1.0 + 0.2 * (stage - 1))
	# Expected sparks this frame (redrawn every physics frame, ~60/s).
	var n := int(rate / 20.0) + (1 if randf() < fmod(rate / 20.0, 1.0) else 0)
	var spread := 30.0 * SkillData.ssj_aura_scale(lvl)
	for i in n:
		var a := Vector2(randf_range(-spread, spread), randf_range(-100, -10))
		var pts := PackedVector2Array([a])
		for k in 3:
			a += Vector2(randf_range(-7, 7), randf_range(6, 12)) * size
			pts.append(a)
		draw_polyline(pts, Color(0.7, 0.9, 1.0), 2.0 * size)
		draw_polyline(pts, Color(1, 1, 1, 0.7), 0.8 * size)


## Energy ball in front of the hands while charging a beam; grows with the
## charge (no limit on power, the drawing stops growing at some point).
func _draw_charge(f: float) -> void:
	if skills == null or skills.charge_t < 0.0:
		return
	var pw: float = skills.charge_power()
	var r := SkillData.kame_ball_radius(pw)
	var elev: float = puppet_aim if puppet else skills.aim
	var dirv: Vector2 = skills.aim_dir(f, elev)
	# The ball touches the hands and grows away from the player.
	var pos := Vector2(0, -48.0) + dirv * (14.0 + r)
	# Aim guide: where the beam will go.
	if skills.charge_t >= 0.15:
		for i in 6:
			var p0 := pos + dirv * (r + 30.0 + i * 46.0)
			draw_line(p0, p0 + dirv * 22.0, Color(0.6, 0.9, 1.0, 0.5 - i * 0.07), 3.0)
	# Super / 10× Kamehameha: own colors and a bigger halo.
	var tier: int = puppet_kame_tier if puppet else skills.kame_tier()
	var cols: Array = SkillData.kame_colors(tier)
	var col: Color = cols[0]
	var flick := 1.0 + 0.08 * sin(_anim * 40.0)
	draw_circle(pos, r * (1.6 + 0.5 * tier) * flick, Color(col, 0.18))
	draw_circle(pos, r * flick, Color(col, 0.75))
	draw_circle(pos, r * 0.45, Color(cols[1], 0.95))
	if tier >= 2:
		for i in 3:
			var la := _anim * 17.0 + i * 2.1
			var p1 := pos + Vector2.from_angle(la) * r * 1.1
			draw_line(p1, p1 + Vector2.from_angle(la + 1.2) * r * 0.7, Color(0.85, 0.8, 1.0, 0.9), 2.0)
	# Sparks being pulled in
	for i in 4:
		var a := _anim * 6.0 + i * TAU / 4.0
		var d := r * 2.2 - fmod(_anim * 120.0 + i * 13.0, r * 1.4)
		draw_line(pos + Vector2.from_angle(a) * d, pos + Vector2.from_angle(a) * (d - 8.0), Color(col.lightened(0.4), 0.8), 2.0)


## Fist style: sword on the back, two fists that punch with the combo.
func _draw_fists(f: float, lean: float, modes: Array) -> void:
	# Sheathed sword across the back
	draw_line(Vector2(-14 * f + lean, -70), Vector2(10 * f + lean, -30), Color(0.25, 0.2, 0.2), 5.0)
	var skin := Color(1.0, 0.82, 0.66)
	var fist_col := skin
	if (GameState.has_flag("armament") and not puppet) or "gear" in modes:
		fist_col = Color(0.12, 0.1, 0.16)   # Haki-hardened
	var size := 7.0 * (1.6 if "gear" in modes else 1.0)
	var shoulder := Vector2(6 * f + lean, -56)
	var back_shoulder := Vector2(-4 * f + lean, -56)
	# Guard pose
	var front := shoulder + Vector2(16 * f, 4)
	var back := back_shoulder + Vector2(12 * f, -2)
	if state == State.ATTACK:
		var move: Dictionary = _move()
		var t := _attack_time
		var k := 0.0
		if t >= move.startup:
			k = clampf((t - move.startup) / float(move.active), 0.0, 1.0)
			k = 1.0 - pow(1.0 - k, 3.0)
		var reach := 40.0 * stat("reach_mult") * fist_reach()
		var hgt: float = -float(move.get("punch", 0.0)) * 30.0
		var punch_end := shoulder + Vector2(reach * f, hgt)
		if _combo_index % 2 == 1:
			back = back_shoulder.lerp(back_shoulder + Vector2(reach * 1.1 * f, hgt), k)
		else:
			front = front.lerp(punch_end, k)
		# Impact streaks
		if k > 0.2 and k < 1.0:
			var tip := back if _combo_index % 2 == 1 else front
			var c := _aura() if _aura().a > 0.0 else Color(1.0, 0.85, 0.5)
			for i in 3:
				draw_line(tip - Vector2(f * (12 + i * 8), -6 + i * 6), tip - Vector2(f * (26 + i * 10), -6 + i * 6), Color(c, 0.6 * (1.0 - k)), 3.0)
			if _combo_index == _combo().size() - 1:
				draw_circle(tip, 20.0 * k, Color(c, 0.25 * (1.0 - k)))
	# Sleeve up to the elbow, then (stretched) rubber arm in skin color.
	for arm: Array in [[back_shoulder, back], [shoulder, front]]:
		var a0: Vector2 = arm[0]
		var a1: Vector2 = arm[1]
		var elbow := a0 + (a1 - a0).limit_length(20.0)
		draw_line(a0, elbow, Color(0.15, 0.12, 0.18), 6.0)
		if a0.distance_to(a1) > 20.0:
			draw_line(elbow, a1, skin.darkened(0.1), 4.0 if a0.distance_to(a1) > 60.0 else 5.0)
	draw_circle(back, size, fist_col.darkened(0.2))
	draw_circle(front, size, fist_col)
	# Wraps on the fists
	draw_line(front + Vector2(-size * 0.6, 0), front + Vector2(size * 0.6, 0), Color(0.9, 0.9, 0.95, 0.8), 2.0)


# ---------------------------------------------------------------------------
# Online co-op
# ---------------------------------------------------------------------------

## Snapshot of this (local) player for the partner.
func net_state() -> Dictionary:
	var d := _net_state()
	if is_clone:
		d["t"] = "pc"
		d["cl"] = clone_id
	return d


func _net_state() -> Dictionary:
	return {
		"t": "p", "x": roundf(global_position.x), "y": roundf(global_position.y),
		"vx": roundf(velocity.x), "vy": roundf(velocity.y), "f": facing, "s": int(state),
		"ci": _combo_index, "at": snappedf(_attack_time, 0.01), "st": GameState.style,
		"pa": GameState.dominant_path(), "pl": GameState.path_level(GameState.dominant_path()),
		"m": skills.modes, "ct": snappedf(skills.charge_t, 0.01), "ca": snappedf(skills.charge_amount, 0.01), "cs": skills.charge_skill,
		"fl": flying, "og": is_on_floor(), "hp": roundf(hp), "mhp": roundf(stats.max_hp),
		"sh": roundf(shield), "iv": invulnerable, "rm": snappedf(stat("reach_mult"), 0.01),
		"lv": GameState.level, "fr": snappedf(fist_reach(), 0.01), "ka": snappedf(skills.aim, 0.01), "kt": skills.kame_tier(),
		"ss": skills.ssj_stage, "pu": skills.powerup_target if skills.powering_up() else 0,
		"sj": GameState.prof_level("super_saiyan"),
		"as": snappedf(attack_speed(), 0.01),
	}


## Partner snapshot -> puppet.
func net_apply(d: Dictionary) -> void:
	var first := _net_target == Vector2.ZERO
	_net_target = Vector2(float(d.get("x", 0)), float(d.get("y", 0)))
	_net_vel = Vector2(float(d.get("vx", 0)), float(d.get("vy", 0)))
	if first:
		global_position = _net_target
	velocity = _net_vel
	facing = float(d.get("f", 1.0))
	var ns := int(d.get("s", 0))
	if ns == State.ATTACK and (state != State.ATTACK or int(d.get("ci", 0)) != _combo_index):
		_attack_time = float(d.get("at", 0.0))
	state = State.values()[clampi(ns, 0, State.size() - 1)]
	_combo_index = int(d.get("ci", 0))
	if state != State.ATTACK:
		_attack_time = 0.0
	puppet_style = String(d.get("st", "sword"))
	puppet_attack_speed = float(d.get("as", 1.0))
	puppet_fist_reach = float(d.get("fr", 1.0))
	puppet_aim = float(d.get("ka", 0.0))
	puppet_kame_tier = int(d.get("kt", 0))
	puppet_path = String(d.get("pa", ""))
	puppet_path_lvl = int(d.get("pl", 0))
	puppet_floor = bool(d.get("og", true))
	flying = bool(d.get("fl", false))
	hp = float(d.get("hp", hp))
	stats["max_hp"] = float(d.get("mhp", 100.0))
	stats["reach_mult"] = float(d.get("rm", 1.0))
	shield = float(d.get("sh", 0.0))
	invulnerable = bool(d.get("iv", false))
	var modes: Array = d.get("m", [])
	skills.modes = modes
	skills.mode = String(modes[0]) if not modes.is_empty() else ""
	skills.charge_t = float(d.get("ct", -1.0))
	skills.charge_amount = float(d.get("ca", maxf(skills.charge_t, 0.0)))
	skills.ssj_stage = int(d.get("ss", 0))
	var pu := int(d.get("pu", 0))
	if pu > 0 and not skills.powering_up():
		skills.powerup_t = 0.0
	elif pu == 0:
		skills.powerup_t = -1.0
	skills.powerup_target = pu
	puppet_ssj_lvl = int(d.get("sj", 0))
	skills.charge_skill = String(d.get("cs", ""))
	puppet_name = "Lv %d" % int(d.get("lv", 1))


func _puppet_tick(delta: float) -> void:
	if delta <= 0.0:
		return
	_anim += delta
	_iframes = maxf(0.0, _iframes - delta)
	if state == State.ATTACK:
		_attack_time += delta * attack_speed()
	if skills.charge_t >= 0.0:
		skills.charge_t += delta
		skills.charge_amount += delta
	# Dead reckoning: move with the last known velocity, then ease toward
	# where the partner should be by now (their data is ~150 ms old).
	_net_target += _net_vel * delta
	global_position = global_position.lerp(_net_target, 1.0 - exp(-12.0 * delta))
	if puppet_floor and absf(velocity.x) > 30.0:
		_run_cycle += delta * 14.0
	_squash = _squash.lerp(Vector2.ONE, 0.2)
	if state == State.DASH and fmod(_anim, D.afterimage_every * 2.0) < delta:
		_spawn_afterimage()
	queue_redraw()


# ---------------------------------------------------------------------------
# Shadow clones
# ---------------------------------------------------------------------------

## A clone goes up in smoke (killed, dismissed, or its player fell).
func vanish() -> void:
	if is_queued_for_deletion():
		return
	GameFeel.hit_spark(global_position + Vector2(0, -44), 0.0, Color(1, 1, 1, 0.8), 1.6)
	if not puppet:
		Sfx.play("dash", 1.6)
		if Net.is_coop():
			Net.send({"t": "pcx", "cl": clone_id})
		if is_instance_valid(clone_owner):
			clone_owner.clones.erase(self)
	_remove_shots()
	queue_free()


## Everything this clone fired goes with it: beams, balls, waves, cores.
## (skills.gd and coop.gd mark each shot with its shooter.)
func _remove_shots() -> void:
	if not is_instance_valid(GameFeel.fx_root):
		return
	for n in GameFeel.fx_root.get_children():
		if int(n.get_meta("shooter", 0)) == get_instance_id():
			n.queue_free()
