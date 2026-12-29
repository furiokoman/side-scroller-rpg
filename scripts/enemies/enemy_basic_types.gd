extends "res://scripts/enemies/enemy_roaming.gd"
## How the basic enemy types fight (stages 1-4): one _think_<ai> per
## behaviour in EnemyData.TYPES. Enemy._think picks the one to run.
##   melee (grunt, brute, shield, lancer), ranged (archer), flyer, bomber,
##   assassin, shaman, charger, leaper, golem, wisp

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
