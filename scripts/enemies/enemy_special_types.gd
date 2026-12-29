extends "res://scripts/enemies/enemy_basic_types.gd"
## How the special enemy types fight: one new one per stage from stage 5 on
## (EnemyData.STAGE_OWN). One _think_<ai> per behaviour, plus what some of
## them do when they are hit or die.

## What a type leaves behind when it dies (host / solo only).
func _death_special() -> void:
	var parent := get_parent()
	# Leerenbrut bursts into two Brutlinge.
	if data.has("split") and parent and parent.has_method("spawn_minion"):
		for dir in [-1.0, 1.0]:
			var m: Enemy = parent.spawn_minion(String(data.split), global_position.x + dir * 24.0, 1.0, self)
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


## Echo-Schüler: gone in a puff, a shape of mist takes the hit, it reappears behind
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
		if e == self or not e is Enemy or e.ai == AI.DEAD or e.type_key == "banner" or not e.awake or e.global_position.distance_to(global_position) > 1100.0:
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
