extends CharacterBody2D
## The player: movement, jump, dash and the 3-hit melee combo.
##
## All tuning numbers live in res://data/player_data.gd.
## Graphics are procedural (see _draw), no image files needed.

signal hit_landed(target: Node, damage: int, crit: bool)
signal damaged(amount: int)
signal died

enum State { NORMAL, DASH, ATTACK, HURT, DEAD }

const Afterimage := preload("res://scripts/fx/afterimage.gd")
const ENEMY_LAYER := 1 << 2  # physics layer 3 "enemies"

const M := PlayerData.MOVEMENT
const D := PlayerData.DASH
const C := PlayerData.COMBAT

## +1 = facing right, -1 = facing left (read by the camera for look-ahead)
var facing := 1.0
var state := State.NORMAL
var invulnerable := false

# --- resources (HUD reads these) ---
## Runtime copy of PlayerData.STATS; upgrades modify this, not the constants.
var stats: Dictionary = PlayerData.STATS.duplicate()
var hp := 0.0
var energy := 0.0
var overdrive := 0.0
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
var _air_dash_used := false
var _afterimage_timer := 0.0

# --- combo ---
var _combo_index := 0          # which hit of PlayerData.COMBO is playing
var _attack_time := 0.0        # time since current swing started
var _attack_queued := false    # buffered input for the next hit
var _since_attack := 99.0      # time since last swing ended (combo reset)
var _hit_this_swing: Array[Node] = []

# --- visuals ---
var _squash := Vector2.ONE
var _run_cycle := 0.0
var _hitbox_shape := RectangleShape2D.new()


func _ready() -> void:
	add_to_group("player")
	hp = stats.max_hp
	energy = stats.max_energy


## Hurtbox used by enemies and projectiles (feet at the origin).
func hurtbox() -> Rect2:
	return Rect2(global_position + Vector2(-16, -84), Vector2(32, 84))


func is_alive() -> bool:
	return state != State.DEAD


## Called by enemies / projectiles. Returns true if the hit connected.
func take_hit(damage: int, knockback: Vector2, _crit := false) -> bool:
	if state == State.DEAD or invulnerable or _iframes > 0.0:
		return false
	var dmg := int(round(damage * (1.0 - clampf(stats.armor, 0.0, 0.8))))
	hp -= dmg
	add_overdrive(dmg * stats.overdrive_per_damage_taken)
	damaged.emit(dmg)
	GameFeel.damage_number(global_position + Vector2(0, -100), dmg, false, Color(1.0, 0.35, 0.35))
	GameFeel.shake(6.0)
	GameFeel.hitstop(0.05)
	velocity = knockback
	_attack_queued = false
	if hp <= 0.0:
		hp = 0.0
		state = State.DEAD
		died.emit()
		return true
	state = State.HURT
	_hurt_time = stats.hurt_stun
	_iframes = stats.hurt_iframes
	return true


func heal(amount: float) -> void:
	hp = minf(hp + amount, stats.max_hp)


func add_overdrive(amount: float) -> void:
	overdrive = clampf(overdrive + amount, 0.0, 100.0)


func add_energy(amount: float) -> void:
	energy = clampf(energy + amount, 0.0, stats.max_energy)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return  # hitstop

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
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0:
		facing = signf(dir)

	_apply_horizontal(dir, delta)
	_apply_gravity(delta, 1.0)
	_handle_jump()

	if Input.is_action_just_pressed("dash"):
		_try_dash(dir)
	elif Input.is_action_just_pressed("attack"):
		_start_attack(0 if _since_attack > C.combo_reset else _combo_index)


func _state_hurt(delta: float) -> void:
	_hurt_time -= delta
	velocity.x = move_toward(velocity.x, 0.0, M.ground_friction * 0.5 * delta)
	_apply_gravity(delta, 1.0)
	if _hurt_time <= 0.0:
		state = State.NORMAL


func _state_dash(delta: float) -> void:
	_dash_time -= delta
	velocity = Vector2(_dash_dir * D.speed, 0.0)
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = D.afterimage_every
		_spawn_afterimage()
	if _dash_time <= 0.0:
		state = State.NORMAL
		invulnerable = false
		velocity.x = _dash_dir * M.run_speed


func _state_attack(delta: float) -> void:
	var move: Dictionary = PlayerData.COMBO[_combo_index]
	_attack_time += delta
	var t := _attack_time
	var active_start: float = move.startup
	var active_end: float = move.startup + move.active
	var total: float = active_end + move.recovery

	# Slide out the lunge, keep a bit of hang time in the air.
	velocity.x = move_toward(velocity.x, 0.0, M.ground_friction * 1.4 * delta)
	_apply_gravity(delta, C.air_gravity_scale)

	if Input.is_action_just_pressed("attack"):
		_attack_queued = true

	if t >= active_start and t <= active_end:
		_check_hits(move)

	# Dash can cancel the recovery of any swing.
	if t > active_end and Input.is_action_just_pressed("dash"):
		_try_dash(Input.get_axis("move_left", "move_right"))
		return

	# Chain into the next hit as soon as the active part is over.
	if t > active_end and _attack_queued and _combo_index < PlayerData.COMBO.size() - 1:
		var dir := Input.get_axis("move_left", "move_right")
		if dir != 0.0:
			facing = signf(dir)
		_start_attack(_combo_index + 1)
		return

	if t >= total:
		state = State.NORMAL
		_since_attack = 0.0
		# Next press continues the combo, unless we just did the finisher.
		_combo_index = (_combo_index + 1) % PlayerData.COMBO.size()


# ---------------------------------------------------------------------------
# Movement helpers
# ---------------------------------------------------------------------------

func _tick_timers(delta: float) -> void:
	_coyote -= delta
	_jump_buffer -= delta
	_dash_cooldown -= delta
	_since_attack += delta
	_iframes -= delta
	add_energy(stats.energy_regen * delta)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = M.jump_buffer
	if is_on_floor():
		_coyote = M.coyote_time
		_air_jumps_left = M.air_jumps
		_air_dash_used = false


func _apply_horizontal(dir: float, delta: float) -> void:
	var target: float = dir * M.run_speed
	var rate: float
	if is_on_floor():
		rate = M.ground_accel if dir != 0.0 else M.ground_friction
	else:
		rate = M.air_accel
	velocity.x = move_toward(velocity.x, target, rate * delta)
	if is_on_floor() and dir != 0.0:
		_run_cycle += delta * 14.0


func _apply_gravity(delta: float, gravity_scale: float) -> void:
	if not is_on_floor():
		var g: float = M.gravity * gravity_scale
		if state == State.ATTACK and velocity.y < 0.0:
			velocity.y *= 0.9  # damp upward motion during air attacks
		velocity.y = minf(velocity.y + g * delta, M.max_fall_speed)


func _handle_jump() -> void:
	if _jump_buffer > 0.0:
		if _coyote > 0.0:
			_do_jump(1.0)
		elif _air_jumps_left > 0:
			_air_jumps_left -= 1
			_do_jump(0.9)
	# Releasing jump early = shorter jump.
	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= M.jump_cut


func _do_jump(strength: float) -> void:
	velocity.y = M.jump_velocity * strength
	_jump_buffer = 0.0
	_coyote = 0.0
	_squash = Vector2(0.75, 1.3)
	GameFeel.hit_spark(global_position, 0.0, Color(1, 1, 1, 0.5), 0.6)


func _try_dash(dir: float) -> void:
	if _dash_cooldown > 0.0:
		return
	if not is_on_floor():
		if _air_dash_used:
			return
		_air_dash_used = true
	_dash_dir = signf(dir) if dir != 0.0 else facing
	facing = _dash_dir
	_dash_time = D.duration
	_dash_cooldown = D.cooldown
	_afterimage_timer = 0.0
	invulnerable = D.invulnerable
	state = State.DASH
	_squash = Vector2(1.35, 0.75)
	_attack_queued = false


func _after_move() -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_squash = Vector2(1.3, 0.75)  # landing squash
	_was_on_floor = on_floor
	_squash = _squash.lerp(Vector2.ONE, 0.2)


# ---------------------------------------------------------------------------
# Combat
# ---------------------------------------------------------------------------

func _start_attack(index: int) -> void:
	var move: Dictionary = PlayerData.COMBO[index]
	_combo_index = index
	_attack_time = 0.0
	_attack_queued = false
	_hit_this_swing.clear()
	state = State.ATTACK
	velocity.x = facing * float(move.lunge)
	if not is_on_floor() and velocity.y > 0.0:
		velocity.y = 0.0  # small float when attacking in the air
	_squash = Vector2(1.15, 0.9)


## Finds enemies inside the hit rectangle in front of the player.
func _check_hits(move: Dictionary) -> void:
	var size: Vector2 = move.hitbox
	_hitbox_shape.size = size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _hitbox_shape
	query.transform = Transform2D(0.0, global_position + Vector2(facing * size.x * 0.5, -40.0))
	query.collision_mask = ENEMY_LAYER
	query.collide_with_areas = false
	query.collide_with_bodies = true

	for result in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var target: Node = result.collider
		if target in _hit_this_swing or not target.has_method("take_hit"):
			continue
		_hit_this_swing.append(target)
		_deal_damage(target, move)


func _deal_damage(target: Node, move: Dictionary) -> void:
	var crit: bool = randf() < C.crit_chance
	var mult: float = C.crit_multiplier if crit else 1.0
	var damage := int(round(float(move.damage) * mult))
	var kb: Vector2 = move.knockback
	kb.x *= facing
	if crit:
		kb *= 1.3

	target.take_hit(damage, kb, crit)
	hit_landed.emit(target, damage, crit)
	add_energy(stats.energy_per_hit)
	add_overdrive(stats.overdrive_per_hit)

	# Game feel: freeze, shake, spark.
	GameFeel.hitstop(float(move.hitstop) + (0.015 if crit else 0.0))
	GameFeel.shake(float(move.shake) * (2.0 if crit else 1.0))
	var spark_pos: Vector2 = target.global_position + Vector2(-facing * 10.0, -45.0)
	var color := Color(1.0, 0.85, 0.3) if crit else Color(0.75, 0.9, 1.0)
	GameFeel.hit_spark(spark_pos, facing, color, 1.4 if crit else 1.0)


# ---------------------------------------------------------------------------
# Visuals (procedural)
# ---------------------------------------------------------------------------

func _spawn_afterimage() -> void:
	if not GameFeel.fx_root:
		return
	var a := Afterimage.new()
	a.facing = facing
	a.position = global_position
	GameFeel.fx_root.add_child(a)


## Current sword angle in radians (0 = pointing forward).
func _sword_angle() -> float:
	if state != State.ATTACK:
		return deg_to_rad(-120.0) if is_on_floor() else deg_to_rad(-60.0)
	var move: Dictionary = PlayerData.COMBO[_combo_index]
	var arc: Vector2 = move.arc
	var t := _attack_time
	var k: float
	if t < move.startup:
		k = 0.0
	else:
		k = clampf((t - move.startup) / float(move.active), 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)  # ease out = snappy
	return deg_to_rad(lerpf(arc.x, arc.y, k))


func _draw() -> void:
	var f := facing
	# Blink while invulnerable after a hit.
	if _iframes > 0.0 and state != State.HURT and int(_iframes * 20.0) % 2 == 0:
		return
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
	var hair := Color(1.0, 0.55, 0.15)
	var scarf := Color(0.9, 0.2, 0.25)

	# Legs (simple run cycle)
	var moving := absf(velocity.x) > 30.0 and is_on_floor() and state == State.NORMAL
	var swing := sin(_run_cycle) * 10.0 if moving else 0.0
	var air := not is_on_floor()
	var leg_l := Vector2(-6 + swing, 0) if not air else Vector2(-10, -8)
	var leg_r := Vector2(6 - swing, 0) if not air else Vector2(8, -14)
	draw_line(Vector2(-5, -30), leg_l, coat, 8.0)
	draw_line(Vector2(5, -30), leg_r, coat, 8.0)

	# Torso / coat
	var lean := 4.0 * f if (moving or state != State.NORMAL) else 0.0
	var torso := PackedVector2Array([
		Vector2(-13 + lean, -64), Vector2(13 + lean, -64),
		Vector2(16, -26), Vector2(-16, -26),
	])
	draw_colored_polygon(torso, coat)
	# Belt
	draw_line(Vector2(-15, -36), Vector2(15, -36), trim, 3.0)
	# Scarf flowing behind
	var flow := -f * (14.0 + absf(velocity.x) * 0.03)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8 + lean, -66), Vector2(8 + lean, -66),
		Vector2(flow + lean, -58 + sin(_run_cycle * 0.7) * 3.0),
	]), scarf)

	# Head + spiky hair
	var head := Vector2(lean, -76)
	draw_circle(head, 11.0, skin)
	var hair_pts := PackedVector2Array()
	for p: Vector2 in [Vector2(-13, 2), Vector2(-16, -12), Vector2(-6, -12), Vector2(-2, -22),
			Vector2(4, -13), Vector2(13, -16), Vector2(12, -4), Vector2(0, -7)]:
		hair_pts.append(head + Vector2(p.x * f, p.y))  # mirror with facing
	draw_colored_polygon(hair_pts, hair)
	# Eye
	draw_circle(head + Vector2(5 * f, -1), 2.0, Color(0.1, 0.1, 0.15))

	# Sword: hand at shoulder, blade rotates with the swing
	var hand := Vector2(8 * f + lean, -50)
	var ang := _sword_angle()
	var dir := Vector2(cos(ang) * f, sin(ang))
	var blade_len := 62.0
	draw_line(hand - dir * 10.0, hand, Color(0.3, 0.2, 0.15), 5.0)          # grip
	draw_line(hand + dir.orthogonal() * 6.0, hand - dir.orthogonal() * 6.0, Color(0.85, 0.7, 0.2), 4.0)  # guard
	draw_line(hand, hand + dir * blade_len, Color(0.85, 0.9, 1.0), 4.0)     # blade
	draw_line(hand, hand + dir * blade_len, Color(1, 1, 1, 0.6), 1.5)

	# Slash trail during active frames
	if state == State.ATTACK:
		var move: Dictionary = PlayerData.COMBO[_combo_index]
		var t := _attack_time
		if t >= move.startup and t <= move.startup + move.active + 0.06:
			var arc: Vector2 = move.arc
			var a0 := deg_to_rad(arc.x)
			var a1 := ang
			var fade := 1.0 - clampf((t - move.startup - move.active) / 0.06, 0.0, 1.0)
			var trail_col := Color(0.7, 0.9, 1.0, 0.55 * fade)
			if _combo_index == PlayerData.COMBO.size() - 1:
				trail_col = Color(1.0, 0.8, 0.4, 0.65 * fade)
			# Mirror angles when facing left.
			if f < 0.0:
				a0 = PI - a0
				a1 = PI - a1
			draw_arc(hand, blade_len * 0.8, a0, a1, 16, trail_col, 18.0)
			draw_arc(hand, blade_len * 0.98, a0, a1, 16, Color(1, 1, 1, 0.8 * fade), 3.0)

	draw_set_transform(Vector2.ZERO)
