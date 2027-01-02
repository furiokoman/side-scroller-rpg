extends CharacterBody2D
## What the player does: movement, jump, flight, dash, the melee combo,
## taking damage, the shared damage formula used by every attack and skill,
## the co-op mirroring and what makes a shadow clone a clone.
## How the player looks is in player.gd, which builds on this file.
##
## Core tuning: res://data/player_data.gd
## Skills: res://data/skill_data.gd, masteries: mastery_data.gd (stats come
## from GameState)
## Specials and U: res://scripts/player/skills.gd

signal hit_landed(target: Node, damage: int, crit: bool)
signal damaged(amount: int)
signal died

enum State { NORMAL, DASH, ATTACK, HURT, DEAD }

const Afterimage := preload("res://scripts/fx/afterimage.gd")
const SkillRunner := preload("res://scripts/player/skills.gd")
const MapObject := preload("res://scripts/world/objects/map_object.gd")
const Block := preload("res://scripts/player/block.gd")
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
const PLAYER_HAIR := [Color(0.62, 0.36, 0.22), Color(0.35, 0.75, 1.0), Color(0.5, 0.95, 0.4),
	Color(0.95, 0.4, 0.8), Color(0.75, 0.55, 1.0), Color(0.95, 0.95, 0.95), Color(1.0, 0.35, 0.3), Color(0.3, 0.95, 0.9)]
var _net_target := Vector2.ZERO
var _net_vel := Vector2.ZERO
var invulnerable := false

# --- shadow clones (Schattenwacht) ---
## Where the controls come from: Input for the player, a VirtualInput fed by
## clone_brain.gd for a clone. Same API (is_action_pressed, get_axis, ...).
var inp: Object = Input
## The open door it stands at (world/places/portal.gd), null = none.
var door: Node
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
var shield := 0.0             # absorbs damage first (Flutform mode)
var skills: Node              # SkillRunner

# --- versus mode (scripts/versus) ---
## Number of this fighter in the match, 0 = story.
var fighter := 0
## Blocking: scripts/versus/guard.gd in a match, block.gd in the story and
## co-op. Clones have none in the story.
var guard: Node2D
## What this fighter chose; empty = whatever GameState says (bots differ).
var setup: Dictionary = {}

## Practice fights of the prologue: hits hurt, but nobody falls.
var undying := false

var _hurt_time := 0.0
var _iframes := 0.0

# --- movement timers ---
var _coyote := 0.0
var _jump_buffer := 0.0
var _air_jumps_left := 0
var _scenery_hit := false   # this swing already hit the things on the map
var _was_on_floor := true

# --- dash ---
var _dash_time := 0.0
var _dash_cooldown := 0.0
var _dash_dir := 1.0
var _dash_from := Vector2.ZERO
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
	elif not setup.is_empty() and not puppet:
		add_to_group("bots")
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
	if not is_clone and not VersusData.on():
		guard = Block.new()
		guard.name = "Guard"
		add_child(guard)


## Mastery XP for an action. Clones don't train the player's masteries;
## their hits train the clone mastery instead (see deal_damage).
func train(id: String, amount: int) -> void:
	if not is_clone:
		GameState.add_prof(id, amount)


## Re-reads the stats from GameState (a level or a mastery went up).
func refresh_stats() -> void:
	var old_max: float = stats.get("max_hp", 0.0)
	stats = GameState.compute_stats()
	if is_clone and VersusData.on():
		stats.max_hp = VersusData.LIFE * VersusData.CLONE_LIFE
	elif is_clone:
		stats.max_hp *= clone_power
		stats.damage_mult *= clone_power
		stats.max_energy *= MasteryData.CLONE_TANK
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


## Chain fists: fist reach grows with Faustkampf mastery (+3.5 % per
## level, up to x2.5).
func fist_reach() -> float:
	if puppet:
		return puppet_fist_reach
	return MasteryData.fist_reach(GameState.prof_level("fist"))


# What this fighter plays with (all bots of a match share one GameState).
func my_style() -> String:
	return setup.get("style", GameState.style)


func my_evolution() -> String:
	return setup.get("evo", GameState.evolution)


## Everyone this player can hit: the enemies, in a match the opponents.
func foes() -> Array:
	if VersusData.on() and is_instance_valid(Versus.match_node):
		return Versus.match_node.foes_of(self)
	return get_tree().get_nodes_in_group("enemies")


## Swing speed: build and mode, plus Schwertkampf mastery for the sword.
func attack_speed() -> float:
	if puppet:
		return puppet_attack_speed
	return attack_speed_of(is_fist())


func attack_speed_of(fist: bool) -> float:
	var bonus := 0.0 if fist else MasteryData.sword_speed_bonus(GameState.prof_level("sword"))
	if fist and GameState.has_perk("fist", "gatling"):
		bonus += 0.3
	if Economy.has_trait("fist" if fist else "sword", "speed"):
		bonus += EconomyData.SPEED
	return stat("attack_speed") + bonus


var puppet_attack_speed := 1.0
var puppet_fist_reach := 1.0
var puppet_aim := 0.0
var puppet_kame_tier := 0
var puppet_shot_size := 0.0   # of the Leerenschnitt / Mahlstrom it charges, 0 = as ours
var puppet_ssj_lvl := 0
var puppet_shadows := 1
var puppet_stages := {}      # active evolution -> stage


func is_fist() -> bool:
	return (puppet_style if puppet else my_style()) == "fist"


func _floor() -> bool:
	return puppet_floor if puppet else is_on_floor()


## Sword <-> fist (Q / touch "STIL").
func switch_style() -> void:
	if setup.is_empty():
		GameState.set_style("sword" if is_fist() else "fist")
	else:
		setup.style = "sword" if is_fist() else "fist"
	skills.on_style_switch()
	_combo_index = 0
	_since_attack = 99.0
	Sfx.play("pick", 1.4 if is_fist() else 0.9)
	GameFeel.text_popup(global_position + Vector2(0, -115), SkillData.STYLES[my_style()].name, SkillData.STYLES[my_style()].color)


## Hurtbox used by enemies and projectiles (feet at the origin).
func hurtbox() -> Rect2:
	return Rect2(global_position + Vector2(-16, -84), Vector2(32, 84))


func is_alive() -> bool:
	return state != State.DEAD


## Called by enemies / projectiles. Returns true if the hit connected.
func take_hit(damage: int, knockback: Vector2, _crit := false) -> bool:
	if state == State.DEAD or invulnerable or _iframes > 0.0 or VersusData.on():
		return false   # (in a match hits go through guard.gd)
	if puppet:
		# Host side: an enemy hit the partner. They apply it on their side
		# (with their own dodge / armor / shield).
		var msg := {"t": "hurt", "an": net_owner, "a": damage, "kx": knockback.x, "ky": knockback.y}
		if is_clone:
			msg["cl"] = clone_id
		Net.send(msg)
		_iframes = 0.25
		return true
	if guard and guard.parries(knockback):
		return false
	if randf() < stat("dodge"):
		_iframes = 0.3
		Sfx.play("dash")
		GameFeel.text_popup(global_position + Vector2(0, -100), "Ausgewichen!", Color(1.0, 0.7, 0.3))
		return false
	var dmg := float(damage) * (1.0 - clampf(stat("armor"), 0.0, 0.8)) * StageData.mod("hurt") * DifficultyData.val("damage")
	if GameState.has_perk("energy_mastery", "armor") and energy > stats.max_energy * 0.5:
		dmg *= 0.9
	dmg *= skills.form_armor()
	if is_clone:
		dmg *= MasteryData.clone_hurt(GameState.clone_level())
	var blocked: bool = guard != null and guard.blocks(dmg / stats.max_hp, knockback)
	if blocked:
		dmg *= VersusData.BLOCK_PART
	if shield > 0.0:
		var absorbed := minf(shield, dmg)
		shield -= absorbed
		dmg -= absorbed
	var final_dmg := int(round(dmg))
	hp -= final_dmg
	skills.on_hurt(final_dmg)
	if hp <= 0.0 and (undying or skills.last_spark()):
		hp = 1.0
	add_overdrive(final_dmg * stats.overdrive_per_damage_taken)
	damaged.emit(final_dmg)
	GameFeel.damage_number(global_position + Vector2(0, -100), final_dmg, false, Color(1.0, 0.35, 0.35))
	if blocked and hp > 0.0:
		Sfx.play("hit", 0.7)
		GameInput.vibrate(20)
		GameFeel.shake(2.0)
		velocity.x = knockback.x * 0.35
		_iframes = Block.REST
		return true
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
			if is_instance_valid(clone_owner) and GameState.has_perk("clones", "burst") and GameState.clone_level() >= MasteryData.perk_level("clones", "burst"):
				skills.explode(global_position + Vector2(0, -44), 150.0, 30.0 * GameState.prof_mult("clones"), Color(0.8, 0.86, 1.0), 450.0, false, ["clones"])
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


## Capped: big skill hits used to refill the whole bar (Marcel: OP).
func drain_life(amount: float) -> void:
	var gain := minf(amount, _lifesteal_pool)
	_lifesteal_pool -= gain
	heal(gain)


func heal(amount: float) -> void:
	if amount <= 0.0 or state == State.DEAD:
		return
	hp = minf(hp + amount, stats.max_hp)


func add_overdrive(amount: float) -> void:
	amount *= StageData.mod("overdrive")
	if amount > 0.0 and GameState.has_perk("energy_mastery", "overdrive"):
		amount *= 1.3
	overdrive = clampf(overdrive + amount, 0.0, 100.0)


## A clone in the story lives on the energy it came with.
func burns_out() -> bool:
	return is_clone and not VersusData.on()


func add_energy(amount: float) -> void:
	if burns_out():
		amount = minf(amount, 0.0)   # thieves still get theirs
	energy = clampf(energy + amount, 0.0, stats.max_energy)


# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if puppet:
		_puppet_tick(delta)
		return
	if delta <= 0.0:
		return  # hitstop
	if is_clone or not setup.is_empty():
		GameFeel.quiet += 1
		_tick_self(delta)
		GameFeel.quiet -= 1
		return
	_tick_self(delta)


func _redraw() -> void:
	if GameFeel.light and (is_clone or puppet or not setup.is_empty()) and (Engine.get_physics_frames() + get_instance_id()) % 2 == 0:
		return
	if GameFeel.on_screen(global_position, 320.0):
		queue_redraw()


func _tick_self(delta: float) -> void:
	if stats.has("max_hp"):
		_lifesteal_pool = minf(_lifesteal_pool + stats.max_hp * LIFESTEAL_PER_SEC * delta, stats.max_hp * LIFESTEAL_PER_SEC)

	_tick_timers(delta)
	_potion_cd = maxf(0.0, _potion_cd - delta)
	if inp == Input and not is_clone and inp.is_action_just_pressed("potion"):
		drink_potion()
	if guard:
		guard.tick(delta)
	if not MapGen.trial.is_empty():
		# Trial of calm: how long one has stood still.
		set_meta("still", float(get_meta("still", 0.0)) + delta if absf(velocity.x) < 20.0 and is_on_floor() and state != State.ATTACK else maxf(0.0, float(get_meta("still", 0.0)) - delta * 2.0))

	if state != State.NORMAL:
		_let_go()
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

	if guard:
		guard.shape_velocity()
	move_and_slide()
	_after_move()
	_redraw()


# ---------------------------------------------------------------------------
# States
# ---------------------------------------------------------------------------

func _state_normal(delta: float) -> void:
	if hang and _state_hang():
		return
	var dir: float = inp.get_axis("move_left", "move_right")
	if dir != 0.0:
		facing = signf(dir)   # also while charging: turn to aim
	if charging or (guard and guard.helpless()):
		dir = 0.0

	_apply_horizontal(dir, delta)
	_apply_gravity(delta, 0.3 if charging else 1.0)
	_handle_drop(delta)
	if guard and guard.helpless():
		return
	if not charging:
		_handle_jump()
		_handle_flight(delta)

	if guard and guard.active:
		# Behind the block: no swings, but a dash gets one out of it.
		if inp.is_action_just_pressed("dash"):
			_try_dash(inp.get_axis("move_left", "move_right"))
		return
	if inp.is_action_just_pressed("switch_style") and not charging:
		switch_style()
	if inp.is_action_just_pressed("dash") and not skills.powering_up():
		charging = false
		_try_dash(inp.get_axis("move_left", "move_right"))
	elif _attack_wanted() and not charging:
		# (A clone may have been in the fourth punch when the style changed.)
		_start_attack(0 if _since_attack > C.combo_reset or _combo_index >= _combo().size() else _combo_index)


## Rope the player holds on to (world/objects/vine.gd), or null.
var hang: Node2D


func can_hang() -> bool:
	return hang == null and state == State.NORMAL and not is_on_floor() and not flying and not charging and not is_clone


func grab_rope(rope: Node2D) -> void:
	hang = rope
	_air_dashes = 0
	_jump_buffer = 0.0
	Sfx.play("swing", 0.7)


func _let_go() -> void:
	if hang:
		hang.let_go()
		hang = null


## Swinging. false = let go, the normal state goes on this frame.
func _state_hang() -> bool:
	if not is_instance_valid(hang):
		hang = null
		return false
	var dir: float = inp.get_axis("move_left", "move_right")
	if dir != 0.0:
		facing = signf(dir)
	hang.pump(dir)
	var swing: Vector2 = hang.swing()
	velocity = Vector2.ZERO
	if _jump_buffer > 0.0:
		_let_go()
		_do_jump(1.0)
		skills.on_jump(false)
		velocity.x = clampf(swing.x * 1.15, -720.0, 720.0)
		_air_jumps_left = maxi(_air_jumps_left, 1)
		return false
	if inp.is_action_just_pressed(MapGen.down_key(inp)) or inp.is_action_just_pressed("dash") or _attack_wanted() or charging:
		_let_go()
		velocity = swing
		return false
	global_position = global_position.lerp(hang.grip() + Vector2(0, 84), 0.6)
	_apex_y = global_position.y
	return true


func _state_hurt(delta: float) -> void:
	_hurt_time -= delta
	velocity.x = move_toward(velocity.x, 0.0, M.ground_friction * 0.5 * delta)
	_apply_gravity(delta, 1.0)
	if _hurt_time <= 0.0:
		state = State.NORMAL


func _state_dash(delta: float) -> void:
	_dash_time -= delta
	var speed: float = D.speed * (1.3 if GameState.has_perk("getsuga", "shunpo") else 1.0)
	velocity = Vector2(_dash_dir * speed, 0.0)
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = D.afterimage_every
		_spawn_afterimage()
	if GameState.has_perk("getsuga", "shunpo") or skills.has_mode("bankai") \
			or (not is_on_floor() and GameState.has_perk("flight", "air_cut")):
		_dash_cut()
	if _dash_time <= 0.0:
		state = State.NORMAL
		invulnerable = false
		velocity.x = _dash_dir * M.run_speed
		skills.on_dash_end(_dash_from)


## Ghost image left behind by a dash.
func _spawn_afterimage() -> void:
	if not GameFeel.fx_root or GameFeel.light or not GameFeel.on_screen(global_position, 300.0):
		return
	if get("foto"):
		GameFeel.fx_root.add_child(get("foto").ghost(Color(0.5, 0.6, 0.95), 0.25, global_position, facing < 0.0))
		return
	var a := Afterimage.new()
	a.facing = facing
	a.position = global_position
	if GameState.has_perk("getsuga", "shunpo"):
		a.color = Color(0.1, 0.1, 0.15)
	GameFeel.fx_root.add_child(a)


## Rissschritt: the dash cuts every enemy it passes through.
func _dash_cut() -> void:
	if SealData.locked("getsuga"):
		return
	var r := Rect2(global_position + Vector2(-30, -84), Vector2(60, 84))
	skills.hit_tag = "dash"
	for e in foes():
		if e in _dash_hit or not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		if r.intersects(e.hurtbox_rect()):
			_dash_hit.append(e)
			deal_damage(e, 14.0, Vector2(_dash_dir * 120.0, -80.0), "skill")
	skills.hit_tag = ""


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

	if _attack_wanted():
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
## Under water (a flooded tower): one sinks slowly and every jump is a stroke.
var env_water_t := 0.0


func _tick_timers(delta: float) -> void:
	env_slow_t = maxf(0.0, env_slow_t - delta)
	env_push_t = maxf(0.0, env_push_t - delta)
	env_water_t = maxf(0.0, env_water_t - delta)
	_coyote -= delta
	_jump_buffer -= delta
	_dash_cooldown -= delta
	_since_attack += delta
	_iframes -= delta
	_anim += delta
	if not (skills and skills.beam_on):   # no regen while the Sonnenlanze burns
		var regen: float = stats.energy_regen * stat("energy_regen_mult") * StageData.mod("energy_regen")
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
			+ MasteryData.flight_air_jumps(GameState.prof_level("flight"))
		_air_dashes = 0


func _apply_horizontal(dir: float, delta: float) -> void:
	var target: float = dir * M.run_speed * stat("move_speed_mult")
	if env_slow_t > 0.0 and is_on_floor():
		target *= ENV_SLOW
	if guard:
		target *= guard.speed_mult()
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
	if velocity.y < 0.0 and global_position.y < _ceiling():
		velocity.y = 0.0
	if not is_on_floor() and not flying:
		var g: float = M.gravity * gravity_scale * StageData.mod("gravity")
		if state == State.ATTACK and velocity.y < 0.0:
			velocity.y *= 0.9  # damp upward motion during air attacks
		if env_water_t > 0.0:
			velocity.y = minf(velocity.y + g * 0.4 * delta, 190.0)
			return
		velocity.y = minf(velocity.y + g * delta, M.max_fall_speed)


func _handle_jump() -> void:
	if _jump_buffer > 0.0:
		if _coyote > 0.0:
			_do_jump(1.0)
			skills.on_jump(false)
			train("flight", MasteryData.FLIGHT_XP_JUMP)
		elif env_water_t > 0.0:
			_do_jump(0.62)
		elif _air_jumps_left > 0:
			_air_jumps_left -= 1
			_do_jump(0.9)
			skills.on_jump(true)
			train("flight", MasteryData.FLIGHT_XP_AIR_JUMP)
	# Releasing jump early = shorter jump.
	if inp.is_action_just_released("jump") and velocity.y < 0.0 and not _thrown:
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
	if inp.is_action_just_pressed(MapGen.down_key(inp)) and not charging and not _platforms_below().is_empty():
		_drop_wait = DROP_DELAY
	if _drop_wait < 0.0:
		return
	if charging or SkillData.AIMED_SKILLS.any(func(a: String) -> bool: return inp.is_action_just_pressed(a)):
		_drop_wait = -1.0
		return
	_drop_wait -= delta
	if _drop_wait <= 0.0 or not inp.is_action_pressed(MapGen.down_key(inp)):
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

## Counted from the floor below, maps have several.
func _ceiling() -> float:
	return float(MapGen.current.get("ceiling", FLIGHT_CEILING)) + (MapGen.floor_at(global_position.x, global_position.y - 40.0) if MapGen.current.has("layered") else 0.0)


var flying := false
var _flight_xp := 0.0


func _handle_flight(delta: float) -> void:
	var lvl := GameState.prof_level("flight")
	if lvl < MasteryData.FLIGHT_LEVEL:
		flying = false
		return
	var v_axis: float = inp.get_axis(MapGen.up_key(inp), MapGen.down_key(inp))
	# Up starts flying (also from the ground); landing ends it. While flying
	# without input you hover in place.
	if v_axis < 0.0:
		flying = true
	if is_on_floor() and v_axis >= 0.0:
		flying = false
	if not flying:
		return
	var speed := MasteryData.flight_speed(lvl) * (1.5 if GameState.has_perk("flight", "master") else 1.0)
	velocity.y = move_toward(velocity.y, v_axis * speed * (1.4 if v_axis > 0.0 else 1.0), 2600.0 * delta)
	var top := _ceiling()
	if global_position.y <= top and velocity.y < 0.0:
		global_position.y = maxf(global_position.y, top - 40.0)
		velocity.y = 0.0
	# Flying also trains the mastery a little.
	_flight_xp += delta
	if _flight_xp >= 1.5:
		_flight_xp = 0.0
		train("flight", 1)


## Thrown up by the map (mushrooms, the rift): letting go of the jump button
## doesn't shorten it.
var _thrown := false

func throw_up(v: Vector2) -> void:
	_let_go()
	flying = false
	velocity = v
	_thrown = true
	_jump_buffer = 0.0
	_air_dashes = 0
	_air_jumps_left = M.air_jumps
	_apex_y = global_position.y
	_squash = Vector2(0.7, 1.35)


func _do_jump(strength: float) -> void:
	flying = false
	_thrown = false
	velocity.y = M.jump_velocity * strength * MasteryData.flight_jump_mult(GameState.prof_level("flight"))
	_jump_buffer = 0.0
	_coyote = 0.0
	_squash = Vector2(0.75, 1.3)
	GameFeel.hit_spark(global_position, 0.0, Color(1, 1, 1, 0.5), 0.6)
	Sfx.play("jump")


func _try_dash(dir: float) -> void:
	if skills.swap_with_shadow():
		return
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
	var cd: float = D.cooldown * (0.6 if GameState.has_perk("getsuga", "shunpo") else 1.0)
	_dash_cooldown = cd * (1.0 - clampf(stat("cooldown_reduction"), 0.0, 0.6))
	if skills.has_mode("bankai"):
		_dash_cooldown = 0.12   # Schwarzglut: near-instant flash steps
	_afterimage_timer = 0.0
	invulnerable = D.invulnerable
	state = State.DASH
	Sfx.play("dash")
	_squash = Vector2(1.35, 0.75)
	_attack_queued = false
	_dash_hit.clear()
	_dash_from = global_position
	skills.on_dash(_dash_from)


## Fell into a pit: back to the last solid ground, for a bit of HP. Never
## deadly, a fall is a slip, not a defeat.
const FALL_DAMAGE := 0.08
var _safe_pos := Vector2.ZERO
var _has_safe := false


func _check_fall() -> void:
	if is_on_floor() and state != State.DEAD:
		# Only real ground counts (not a plank over the pit), a step back
		# from the edge.
		var gy := MapGen.ground_at(global_position.x, global_position.y - 40.0)
		if is_finite(gy) and absf(gy - global_position.y) < 6.0 \
				and absf(MapGen.ground_at(global_position.x - 50.0, gy - 40.0) - gy) < 130.0 and absf(MapGen.ground_at(global_position.x + 50.0, gy - 40.0) - gy) < 130.0:
			_safe_pos = global_position
			_has_safe = true
	if not MapGen.fallen(global_position) or (not is_clone and MapGen.shaft_at(global_position.x)):
		return
	var back := _safe_pos if _has_safe else Vector2(global_position.x, MapGen.floor_at(global_position.x))
	if MapGen.current.has("layered") and (not _has_safe or absf(MapGen.ground_at(back.x, back.y - 40.0) - back.y) > 6.0):
		back = MapGen.rescue(back)   # the ground one stood on is gone
	if VersusData.on():
		back = Versus.match_node.after_fall(back)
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
	if on_floor or velocity.y > 0.0:
		_thrown = false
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

## Attack pressed, or held down with the option "Kombo durch Halten".
func _attack_wanted() -> bool:
	if StageData.village:
		return false   # there it means "talk" (world/village.gd)
	return inp.is_action_just_pressed("attack") \
		or (Settings.hold_combo and inp == Input and inp.is_action_pressed("attack"))


func _start_attack(index: int) -> void:
	# The fists' combo is longer: after a style switch the index may not exist.
	index %= _combo().size()
	var move: Dictionary = _combo()[index]
	_combo_index = index
	_attack_time = 0.0
	_attack_queued = false
	_hit_this_swing.clear()
	_scenery_hit = false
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
	var style_reach := fist_reach() if is_fist() else (1.5 if GameState.linked("light_blade") else 1.0)
	var size := base_size * Vector2(stat("reach_mult") * style_reach, 1.0)
	if Economy.has_trait(my_style(), "reach"):
		size.x *= EconomyData.REACH
	var finisher := _combo_index == _combo().size() - 1
	var center := Vector2(facing * size.x * 0.5, -40.0)
	if finisher and (not is_fist() or GameState.linked("duel_master")) and GameState.has_perk("sword", "spin"):
		size.x *= 2.0   # Rundumschlag: behind the player too
		center.x = 0.0
	_hitbox_shape.size = size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _hitbox_shape
	query.transform = Transform2D(0.0, global_position + center)
	query.collision_mask = ENEMY_LAYER
	query.collide_with_areas = false
	query.collide_with_bodies = true

	if not _scenery_hit:
		_scenery_hit = true
		var push: float = facing if center.x != 0.0 else inp.get_axis("move_left", "move_right")
		MapObject.strike_rect(self, Rect2(global_position + center - size * 0.5, size), push if push != 0.0 else facing, finisher)
	var touched: Array = []
	if VersusData.on():
		var box := Rect2(global_position + center - size * 0.5, size)
		touched = foes().filter(func(e: Node) -> bool: return box.intersects(e.hurtbox_rect()))
	else:
		touched = get_world_2d().direct_space_state.intersect_shape(query, 16).map(func(r: Dictionary) -> Node: return r.collider)
	var sealed := SealData.locked(my_style())
	for target: Node in touched:
		if target in _hit_this_swing or not target.has_method("take_hit"):
			continue
		_hit_this_swing.append(target)
		var kb: Vector2 = move.knockback
		var push_dir := facing
		if center.x == 0.0:
			push_dir = signf(target.global_position.x - global_position.x)
		if sealed:
			# Swallowed: it only pushes.
			if _hit_this_swing.size() == 1:
				skills.fizzle(my_style())
			if "type_key" in target and target.type_key != "boss":
				target.shove(Vector2(kb.x * push_dir, kb.y) * 0.6)
			continue
		var base_dmg: float = float(move.damage) * GameState.prof_mult(my_style())
		if not is_fist() and GameState.has_perk("sword", "master"):
			base_dmg *= 1.5
		if is_fist() and "guard_broken" in target and GameState.has_perk("fist", "breaker"):
			target.guard_broken = maxf(target.guard_broken, 1.0)
			target.wear_ward(DefenseData.WEAR_BREAKER, false)
		base_dmg *= skills.melee_mult() * Economy.damage_mult(my_style())
		if Economy.has_trait(my_style(), "push"):
			kb.x *= EconomyData.PUSH
		var dmg: int = deal_damage(target, base_dmg, Vector2(kb.x * push_dir, kb.y), "melee", finisher, "blunt" if is_fist() else "cut")
		if dmg <= 0:
			continue
		train(my_style(), MasteryData.PROF_XP_HIT)
		_weapon_trait(target, dmg)
		skills.on_melee_hit(target, finisher, dmg, _hit_this_swing.size() == 1)
		# Game feel: freeze, shake, spark.
		GameFeel.hitstop(float(move.hitstop))
		GameFeel.shake(float(move.shake))
		add_energy(stats.energy_per_hit * (1.3 if is_fist() else 1.0) * (EconomyData.ENERGY if Economy.has_trait(my_style(), "energy") else 1.0))
		add_overdrive(stats.overdrive_per_hit)


## What the weapon of the village smith adds to a hit.
func _weapon_trait(target: Node, dmg: int) -> void:
	if Economy.has_trait(my_style(), "burn") and target.has_method("apply_burn"):
		target.apply_burn(dmg * EconomyData.BURN[0], EconomyData.BURN[1])
	if Economy.has_trait(my_style(), "stun") and "stunned" in target and randf() < EconomyData.STUN:
		target.stunned = maxf(target.stunned, 0.9)


var _potion_cd := 0.0


## A bottle from the belt. Works in every fight, also while being hit.
func drink_potion() -> void:
	if _potion_cd > 0.0 or not is_alive() or VersusData.on() or StageData.peaceful():
		return
	if hp >= stats.max_hp:
		return
	if not Economy.take_potion():
		GameFeel.text_popup(global_position + Vector2(0, -115), "Kein Trank mehr", Color(0.8, 0.8, 0.85))
		_potion_cd = 0.5
		return
	_potion_cd = EconomyData.POTION_COOLDOWN
	heal(stats.max_hp * EconomyData.POTION_HEAL)
	Sfx.play("levelup", 1.5)
	GameFeel.hit_spark(global_position + Vector2(0, -45), 0.0, Color(0.5, 1.0, 0.6), 2.0)
	GameFeel.text_popup(global_position + Vector2(0, -115), "+%d HP" % int(stats.max_hp * EconomyData.POTION_HEAL), Color(0.5, 1.0, 0.6))


## The one damage formula for every player attack (melee, skills, clones).
## Returns the damage dealt.
## kind: "cut" (blades), "blunt" (fists), "energy" (ki), the Mahlstrom
## elements "fire" / "lightning" / "water", or "" (untyped);
## enemies resist or are weak to each type (EnemyData.DAMAGE_TYPES).
## used: the base skills this hit is made of (SkillData.SKILLS ids). An enemy
## that wards all of them takes nothing, and the result is 0 (DefenseData).
func deal_damage(target: Node, base: float, knockback: Vector2, source := "melee", finisher := false, kind := "", used: Array = []) -> int:
	if not is_clone:
		return _deal_damage(target, base, knockback, source, finisher, kind, used)
	# Clones: quiet (no freeze / shake per hit), and every hit trains the
	# clone mastery.
	GameFeel.quiet += 1
	var n := _deal_damage(target, base, knockback, source, finisher, kind, used)
	GameFeel.quiet -= 1
	# The squad shares one hit's worth of XP, so eight clones don't train
	# eight times as fast as one.
	if n > 0 and is_instance_valid(clone_owner) and randf() < MasteryData.CLONE_XP_SHARE / maxf(1.0, clone_owner.clones.size()):
		GameState.add_prof("clones", MasteryData.CLONE_XP_HIT)
	return n


func _deal_damage(target: Node, base: float, knockback: Vector2, source := "melee", finisher := false, kind := "", used: Array = []) -> int:
	if not is_instance_valid(target) or not target.has_method("take_hit"):
		return 0
	if "ai" in target and target.ai == target.AI.DEAD:
		return 0
	if VersusData.on():
		return Versus.match_node.strike(self, target, base, knockback, source, finisher)
	if SealData.stops(used):
		return 0
	var can_ward := target.has_method("wards_off")
	if can_ward and target.wards_off(used, is_clone):
		target.ward_hit(used, is_clone)
		return 0
	var crit: bool = randf() < stat("crit_chance")
	var mult: float = stat("damage_mult")
	if source == "clone" and skills:
		# Clones are not powered up by the Sonnenform.
		mult -= skills.ssj_bonus("damage_mult")
	var dmg: float = base * mult * StageData.mod("damage")
	if not MapGen.trial.is_empty():
		dmg *= MapGen.trial.place.worth(self)
	if source == "skill" and energy >= stats.max_energy * 0.8 and GameState.has_perk("energy_mastery", "surplus"):
		dmg *= 1.2
	if skills and skills.ssj_stage > 0 and hp < stats.max_hp * 0.3 and GameState.has_perk("super_saiyan", "rage"):
		dmg *= 1.5
	if crit:
		dmg *= stat("crit_multiplier")
	# Eisenwille: the combo finisher hits twice as hard and breaks armor.
	var armor_break := false
	if finisher and GameState.has_perk("fist", "armament"):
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
			var label: String = Lang.t(SkillData.KIND_LABELS.get(kind, "TREFFER")) + (Lang.t(" WIRKT!") if weak else Lang.t(": RESISTENT"))
			GameFeel.text_popup(target.global_position + Vector2(0, -target.data.size.y - 46), label, Color(1.0, 0.6, 0.25) if weak else Color(0.65, 0.68, 0.75))
	if kind == "blunt":
		kb *= 1.25   # blunt hits send enemies further
	var amount := maxi(1, int(round(dmg)))
	if armor_break and "_poise_left" in target:
		target._poise_left = 0.0
	# Eisenwille breaks shields and blocks (the brief's "bricht Gegner-Block").
	if armor_break and "guard_broken" in target:
		if target.guard_broken <= 0.0 and target.data.get("block", false):
			GameFeel.text_popup(target.global_position + Vector2(0, -target.data.size.y - 30), "BLOCK GEBROCHEN", Color(0.4, 0.6, 1.0))
		target.guard_broken = 1.5
	# Blunt hits shatter poise (armored enemies flinch sooner).
	if kind == "blunt" and "_poise_left" in target:
		target._poise_left -= amount * 0.6 * type_mult
	target.take_hit(amount, kb, crit)
	if can_ward:
		if source == "melee" and not is_clone:
			target.wear_ward((DefenseData.WEAR_FINISHER if finisher else DefenseData.WEAR_SWING) + (DefenseData.WEAR_BREAKER if armor_break else 0.0), false)
		else:
			target.wear_ward((DefenseData.WEAR_SKILL if not used.is_empty() else DefenseData.WEAR_SWING) * (DefenseData.WEAR_CLONE if is_clone else 1.0))
		target.study(used, amount, is_clone)
	if skills:
		skills.on_damage(target, amount)
	# Cut hits make fleshy enemies bleed.
	if kind == "cut" and target.has_method("apply_bleed"):
		target.apply_bleed(amount * (0.24 if GameState.has_perk("sword", "deep_cut") else 0.12) * (EconomyData.BLEED if Economy.has_trait("sword", "bleed") else 1.0), 2.5)
	hit_landed.emit(target, amount, crit)
	Sfx.play("crit" if crit else "hit")

	# On-hit effects
	if randf() < stat("stun_chance") and "stunned" in target:
		target.stunned = maxf(target.stunned, 0.9)
	var lifesteal := stat("lifesteal")
	if lifesteal > 0.0:
		drain_life(amount * lifesteal)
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
# Online co-op
# ---------------------------------------------------------------------------

## Snapshot of this (local) player for the partner.
func net_state() -> Dictionary:
	var d := _net_state()
	if is_clone:
		d["t"] = "pc"
		d["cl"] = clone_id
		if burns_out():
			d["en"] = snappedf(energy / maxf(1.0, stats.max_energy), 0.01)
	return d


func _net_state() -> Dictionary:
	return {
		"t": "p", "x": roundf(global_position.x), "y": roundf(global_position.y),
		"vx": roundf(velocity.x), "vy": roundf(velocity.y), "f": facing, "s": int(state),
		"ci": _combo_index, "at": snappedf(_attack_time, 0.01), "st": my_style(),
		"pa": GameState.dominant_path(), "pl": GameState.path_level(GameState.dominant_path()),
		"m": skills.modes, "ct": snappedf(skills.charge_t, 0.01), "ca": snappedf(skills.charge_amount, 0.01), "cs": skills.charge_skill,
		"cz": snappedf(skills.shot_preview(), 0.01) if skills.charge_t >= 0.0 and skills.charge_skill in SkillData.CHARGED_SHOTS else 0.0,
		"fl": flying, "og": is_on_floor(), "hp": roundf(hp), "mhp": roundf(stats.max_hp),
		"sh": roundf(shield), "iv": invulnerable, "rm": snappedf(stat("reach_mult"), 0.01),
		"lv": GameState.level, "fr": snappedf(fist_reach(), 0.01), "ka": snappedf(skills.aim, 0.01), "kt": skills.kame_tier(),
		"ss": skills.ssj_stage, "pu": skills.powerup_target if skills.powering_up() else 0,
		"sj": GameState.prof_level("super_saiyan"), "sd": skills.shadow_count(), "fs": skills.form_stages(),
		"as": snappedf(attack_speed(), 0.01),
		"gb": guard.state_bits() if guard else 0, "gp": roundf(guard.posture) if guard else 0.0,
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
	puppet_shot_size = float(d.get("cz", 0.0))
	puppet_path = String(d.get("pa", ""))
	puppet_path_lvl = int(d.get("pl", 0))
	puppet_floor = bool(d.get("og", true))
	flying = bool(d.get("fl", false))
	if guard:
		guard.show_state(int(d.get("gb", 0)), float(d.get("gp", 100.0)))
	hp = float(d.get("hp", hp))
	stats["max_hp"] = float(d.get("mhp", 100.0))
	if d.has("en"):
		energy = float(d.en) * stats.max_energy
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
	puppet_shadows = int(d.get("sd", 1))
	puppet_stages = d.get("fs", {})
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
	_redraw()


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
			Net.send({"t": "pcx", "cl": clone_id, "fi": fighter})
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
