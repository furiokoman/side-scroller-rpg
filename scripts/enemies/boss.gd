extends Enemy
## Stage boss. Name, look (kind), title and move set come from the stage
## theme (EnemyData.THEMES). Four archetypes with their own body, size,
## speed and attacks:
##   arrancar : horned mask, giant blade   (dash, volley, slam, cero)
##   admiral  : huge marine, anchor        (anchor, cannon, slam, summon)
##   saiyan   : fast flyer, ki attacks     (barrage, rush, big_bang, skyfall)
##   ninja    : slender, tricks            (blink, shadow_clones, fireball, shuriken)
## Telegraphed attacks:
##   dash   : glows, then rushes across the arena (jump or dash through it)
##   volley : fires energy orbs at low/high height (dash through them)
##   slam   : leaps at the player and sends shockwaves along the ground (jump)
##   cero   : charges a big slow energy ball at ground level (jump over it)
##   blink  : vanishes, reappears behind the player and strikes (dash away)
##   anchor : throws an anchor on a chain that comes back (jump / dash)
##   cannon : marks spots on the ground, cannonballs rain down there
##   summon : calls two soldiers into the arena
##   barrage: rapid stream of ki blasts aimed at you
##   rush   : flash step in front of you, three-hit combo
##   big_bang: huge slow energy ball that explodes on impact
##   skyfall: flies up and rains ki blasts from above, then crashes down
##   shadow_clones: two fragile clones join the fight
##   fireball: giant fire ball along the ground, leaves burning ground
##   shuriken: giant boomerang shuriken (jump or dash through it)
##   pillars: void pillars erupt one after another toward you (keep moving)
##   beam   : charges a beam across the whole arena at knee height (jump);
##            in phase 3 a second, high beam follows (stay on the ground)
##   fan    : spread of kunai aimed at you (dash through or find a gap)
##   tide   : giant wave rolling along the ground (jump over it)
##   triple_dash: three dashes in a row, turning toward you each time
## Below 50 % HP it enters phase 2: faster, more shots, red aura, and the
## extra moves of its theme (attacks2). Below 25 % phase 3 ("Leerenform"):
## even faster, short recovery, black aura. Windups get shorter with the
## stage; echo bosses of later cycles know every move from the start.

signal phase_changed(phase: int)

const ATTACKS := ["dash", "volley", "slam"]

## Move set of this boss (set by the stage director from the theme).
var attacks: Array = ATTACKS
## Extra moves unlocked in phase 2.
var attacks2: Array = []
## Archetype (look, size, speed) and title shown in the intro.
var kind := "arrancar"
var title := ""

const KINDS := {
	"arrancar": {"size": Vector2(70, 150), "hp": 1.0, "speed": 210.0},
	"admiral":  {"size": Vector2(100, 175), "hp": 1.3, "speed": 160.0},
	"saiyan":   {"size": Vector2(62, 140), "hp": 0.95, "speed": 270.0},
	"ninja":    {"size": Vector2(48, 140), "hp": 0.85, "speed": 290.0},
	"nihil":    {"size": Vector2(80, 170), "hp": 1.6, "speed": 240.0},
}

var _markers: Array = []       # cannon targets: [x, time_left]
var _rush_hits := 0
var _sky_shots := 0

var phase := 1
## Story look on top of the archetype (StoryData.boss_form).
var form := ""
var _attack := ""
var _shots_left := 0
var _shot_timer := 0.0
var _last_attack := ""
var _airborne := false
var _dashes := 0
## Windup multiplier: bosses of later stages telegraph for less time.
var _windup_k := 1.0


func _ready() -> void:
	if data.is_empty():
		setup("boss", level_mult)
	var k: Dictionary = KINDS.get(kind, KINDS.arrancar)
	var d: Dictionary = data.duplicate(true)
	d.size = k.size
	d.hp = float(d.hp) * float(k.hp) * 1.25
	d.speed = k.speed
	data = d
	_windup_k = maxf(0.65, 1.0 - 0.035 * float(GameState.stage - 1))
	form = StoryData.boss_form(GameState.stage)
	super._ready()
	_set_ai(AI.IDLE)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if delta <= 0.0 or net_puppet:
		return
	# Cannon markers count down, then the balls fall.
	for m: Array in _markers:
		m[1] -= delta
		if m[1] <= 0.0 and not m[2]:
			m[2] = true
			var p := EnemyProjectile.new()
			p.style = "bomb"
			p.scale_k = 1.5
			p.position = Vector2(m[0], -620.0)
			p.velocity = Vector2(0, 300.0)
			p.gravity = 1700.0
			p.blast_radius = 85.0
			p.damage = damage()
			p.knockback = Vector2(300, -380)
			p.lifetime = 3.0
			get_parent().add_child(p)
	_markers = _markers.filter(func(m: Array) -> bool: return m[1] > -0.8)


func damage_profile() -> Array:
	return EnemyData.BOSS_DAMAGE_TYPES.get(kind, [1.0, 1.0, true, 1.0])


func _speed_mult() -> float:
	return [1.0, 1.0, 1.3, 1.5][clampi(phase, 0, 3)]


func _windup_time() -> float:
	return data.windup * _windup_k / _speed_mult()


func take_hit(amount: int, knockback: Vector2, crit: bool) -> void:
	super.take_hit(amount, knockback, crit)
	if net_puppet:
		return
	if phase == 1 and hp > 0.0 and hp < max_hp * 0.5:
		phase = 2
		_flash = 0.4
		GameFeel.shake(12.0)
		for a in attacks2:
			if not attacks.has(a):
				attacks = attacks + [a]
		phase_changed.emit(2)
		if kind == "ninja" and is_instance_valid(get_parent()) and get_parent().has_method("spawn_minion"):
			_shadow_clones(3)
	elif phase == 2 and hp > 0.0 and hp < max_hp * 0.25:
		phase = 3
		_flash = 0.6
		GameFeel.shake(16.0)
		Sfx.play("warning", 0.6)
		phase_changed.emit(3)


func _think(delta: float) -> void:
	if not is_instance_valid(player) or not player.is_alive():
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		return
	var dx: float = player.global_position.x - global_position.x
	var dist := absf(dx)

	match ai:
		AI.IDLE:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > 0.9 / _speed_mult():
				_set_ai(AI.CHASE)
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			# Boss arenas have roofs and decks now: never stay up there
			# while the target is below (one-way platforms let him drop).
			if is_on_floor() and global_position.y < MapGen.floor_at(global_position.x) - 10.0 \
					and player.global_position.y > global_position.y + 60.0:
				global_position.y += 6.0
			# Walk a bit toward the player, then pick an attack.
			if dist > 260.0:
				velocity.x = move_toward(velocity.x, facing * spd() * _speed_mult(), 1500.0 * delta)
			else:
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > 0.5 or dist < 260.0:
				_pick_attack(dist)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= _windup_time():
				_begin_attack(dx)
		AI.ATTACK:
			_run_attack(delta)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover / _speed_mult() * (0.5 if phase == 3 else 1.0):
				_set_ai(AI.IDLE)
		_:
			_set_ai(AI.IDLE)


func _pick_attack(dist: float) -> void:
	var options := attacks.duplicate()
	while options.size() > 1 and options.has(_last_attack):
		options.erase(_last_attack)   # never the same attack twice in a row
	if dist > 450.0 and options.size() > 1:
		for close_only in ["slam", "rush", "fan"]:
			while options.has(close_only) and options.size() > 1:
				options.erase(close_only)
	# Don't flood the arena with helpers.
	if _minions_alive() >= 3:
		for helper in ["summon", "shadow_clones"]:
			while options.has(helper) and options.size() > 1:
				options.erase(helper)
	_attack = options.pick_random()
	_last_attack = _attack
	_set_ai(AI.WINDUP)


func _begin_attack(dx: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	_set_ai(AI.ATTACK)
	match _attack:
		"dash":
			Sfx.play("dash", 0.6)
			velocity = Vector2(facing * 950.0 * _speed_mult(), 0.0)
		"volley":
			_shots_left = 5 if phase == 2 else 3
			_shot_timer = 0.0
		"slam":
			# Jump so that we land roughly on the player.
			var air_time := 0.9
			velocity = Vector2(clampf(dx / air_time, -700.0, 700.0), -900.0)
			_airborne = true
		"cero":
			Sfx.play("beam", 0.6)
			GameFeel.shake(6.0)
			var p := EnemyProjectile.new()
			p.style = "cero"
			p.velocity = Vector2(facing * 420.0 * _speed_mult(), 0.0)
			p.damage = int(round(damage() * 1.6))
			p.knockback = Vector2(facing * 420.0, -380.0)
			p.lifetime = 3.2
			p.position = global_position + Vector2(facing * 70.0, -44.0)
			get_parent().add_child(p)
		"blink":
			# Reappear behind the player (inside the arena) and lunge.
			GameFeel.hit_spark(global_position + Vector2(0, -80), facing, Color(0.6, 0.2, 0.8), 2.0)
			var behind: float = player.global_position.x - player.facing * 110.0
			var margin: float = data.size.x * 0.5 + 10.0
			if behind < arena.x + margin or behind > arena.y - margin:
				behind = player.global_position.x + player.facing * 110.0
			global_position.x = clampf(behind, arena.x + margin, arena.y - margin)
			facing = signf(player.global_position.x - global_position.x)
			velocity = Vector2.ZERO
			_flash = 0.15
			Sfx.play("dash", 0.5)
		"anchor":
			var p = _shoot(Vector2(facing, 0), 680.0 * _speed_mult(), -70.0, "anchor")
			p.boomerang = 0.65
			p.lifetime = 3.0
			p.scale_k = 1.3
			p.damage = int(round(damage() * 1.3))
			Sfx.play("swing", 0.5)
		"cannon":
			Sfx.play("warning", 1.4)
			var n := 8 if phase == 2 else 5
			for i in n:
				var x: float = player.global_position.x + randf_range(-260.0, 260.0)
				if i == 0:
					x = player.global_position.x
				x = clampf(x, arena.x + 40.0, arena.y - 40.0)
				_markers.append([x, 0.9 + i * 0.12, false])
		"summon":
			Sfx.play("warning", 0.8)
			var keys := ["grunt", "shield"] if phase == 1 else ["shield", "bomber"]
			for i in 2:
				var x: float = arena.x + 80.0 if i == 0 else arena.y - 80.0
				var e = get_parent().spawn_minion(keys[i], x, 0.8)
				if phase == 2:
					e.make_elite("gepanzert")
		"barrage":
			_shots_left = 14 if phase == 2 else 9
			_shot_timer = 0.0
		"rush":
			# Flash step right in front of the player
			GameFeel.hit_spark(global_position + Vector2(0, -70), facing, Color(1.0, 0.85, 0.3), 1.8)
			var front: float = player.global_position.x + signf(global_position.x - player.global_position.x) * 70.0
			var margin2: float = data.size.x * 0.5 + 10.0
			global_position.x = clampf(front, arena.x + margin2, arena.y - margin2)
			facing = signf(player.global_position.x - global_position.x)
			velocity = Vector2.ZERO
			_rush_hits = 0
			Sfx.play("dash", 0.7)
		"big_bang":
			Sfx.play("beam", 0.5)
			GameFeel.shake(8.0)
			var target: Vector2 = player.global_position + Vector2(0, -40)
			var p = _shoot((target - (global_position + Vector2(facing * 30.0, -90.0))).normalized(), 330.0 * _speed_mult(), -90.0, "big_bang")
			p.scale_k = 1.5
			p.blast_radius = 150.0
			p.lifetime = 3.0
			p.damage = int(round(damage() * 1.8))
			p.knockback = Vector2(500, -420)
		"skyfall":
			hovering = true
			velocity = Vector2(0, -900.0)
			_sky_shots = 8 if phase == 2 else 6
			_shot_timer = 0.45
		"shadow_clones":
			_shadow_clones(3 if phase == 2 else 2)
		"fireball":
			Sfx.play("explosion", 0.5)
			var p = _shoot(Vector2(facing, 0), 380.0 * _speed_mult(), -46.0, "fireball")
			p.lifetime = 1.9
			p.leaves_fire = true
			p.damage = int(round(damage() * 1.4))
			p.knockback = Vector2(400, -360)
		"shuriken":
			var p = _shoot(Vector2(facing, 0), 760.0 * _speed_mult(), -60.0, "shuriken")
			p.boomerang = 0.55
			p.lifetime = 3.0
			p.scale_k = 1.7
			Sfx.play("swing", 0.4)
		"pillars":
			Sfx.play("warning", 1.1)
			var n: int = [4, 4, 6, 8][phase]
			var step := 140.0
			for i in n:
				var x: float = global_position.x + facing * (110.0 + i * step)
				if x < arena.x + 30.0 or x > arena.y - 30.0:
					break
				_pillar(x, 0.6 / _speed_mult() + i * 0.11)
			if phase >= 2:
				# One more right where the target stands.
				_pillar(clampf(player.global_position.x, arena.x + 30.0, arena.y - 30.0), 0.75 / _speed_mult())
		"beam":
			Sfx.play("beam", 0.4)
			GameFeel.shake(5.0)
			_beam(-30.0, 0.75 / _speed_mult())
			if phase == 3:
				_beam(-150.0, 1.45 / _speed_mult())
		"fan":
			_shots_left = 1 if phase == 1 else 2
			_shot_timer = 0.0
		"tide":
			Sfx.play("explosion", 0.4)
			GameFeel.shake(6.0)
			_tide(global_position.x + facing * 50.0, facing)
			if phase >= 2:
				var far: float = arena.y - 20.0 if facing < 0.0 else arena.x + 20.0
				_tide(far, facing)   # second wave from behind: jump twice
		"triple_dash":
			_dashes = 0
			_attack_hit = false
			velocity = Vector2.ZERO


func _pillar(x: float, arm_time: float) -> void:
	var p := EnemyProjectile.new()
	p.style = "pillar"
	p.arm = arm_time
	p.lifetime = arm_time + 0.45
	p.persistent = true
	p.hit_every = 1.0
	p.damage = int(round(damage() * 1.3))
	p.knockback = Vector2(200, -650)
	p.position = Vector2(x, 0.0)
	get_parent().add_child(p)


func _beam(height: float, arm_time: float) -> void:
	var p := EnemyProjectile.new()
	p.style = "beam"
	p.arm = arm_time
	p.lifetime = arm_time + 0.4
	p.persistent = true
	p.hit_every = 1.0
	p.beam_dir = facing
	var edge: float = arena.y if facing > 0.0 else arena.x
	var reach := absf(edge - global_position.x)
	p.scale_k = clampf(reach / 1000.0, 0.3, 3.0) if is_finite(reach) else 1.6
	p.damage = int(round(damage() * 1.5))
	p.knockback = Vector2(facing * 450.0, -300.0)
	p.position = global_position + Vector2(facing * 40.0, height)
	get_parent().add_child(p)


func _tide(x: float, dir: float) -> void:
	var p := EnemyProjectile.new()
	p.style = "tide"
	p.scale_k = 2.0
	p.velocity = Vector2(dir * 420.0 * _speed_mult(), 0.0)
	var width: float = arena.y - arena.x if is_finite(arena.y - arena.x) else 1600.0
	p.lifetime = width / absf(p.velocity.x) + 0.3
	p.damage = int(round(damage() * 1.2))
	p.knockback = Vector2(dir * 420.0, -420.0)
	p.position = Vector2(x, 0.0)
	get_parent().add_child(p)


func _minions_alive() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Enemy and e.ai != AI.DEAD:
			n += 1
	return n


func _shadow_clones(n: int) -> void:
	if not get_parent().has_method("spawn_minion"):
		return
	Sfx.play("dash", 1.2)
	for i in n:
		var x: float = global_position.x + (i - (n - 1) * 0.5) * 140.0
		var e = get_parent().spawn_minion("assassin", x, 0.35)
		e.display_name = "Schattenklon"
		e.theme_tint = Color(0.6, 0.1, 0.15)
		GameFeel.hit_spark(Vector2(x, -60), 1.0, Color(0.2, 0.2, 0.25), 2.0)


func _run_attack(delta: float) -> void:
	match _attack:
		"anchor", "summon", "big_bang", "fireball", "shuriken", "shadow_clones", "pillars", "tide":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > (1.1 if _attack == "anchor" else 0.6):
				_set_ai(AI.RECOVER)
		"beam":
			velocity.x = 0.0
			if _t > (2.0 if phase == 3 else 1.3) / _speed_mult():
				_set_ai(AI.RECOVER)
		"fan":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var origin: Vector2 = global_position + Vector2(facing * 30.0, -80.0)
				var aim: Vector2 = (player.global_position + Vector2(0, -40) - origin).normalized()
				var n: int = [5, 5, 7, 9][phase]
				var spread := 0.9
				# Alternate salvos are offset so the gaps move.
				var off := 0.0 if _shots_left % 2 == 1 else spread / float(n - 1) * 0.5
				for i in n:
					var ang := -spread * 0.5 + spread * float(i) / float(n - 1) + off
					var p = _shoot(aim.rotated(ang), 560.0 * _speed_mult(), -80.0, "kunai")
					p.damage = maxi(1, int(round(damage() * 0.6)))
				Sfx.play("swing", 1.3)
				_shots_left -= 1
				_shot_timer = 0.45 / _speed_mult()
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"triple_dash":
			# 3 segments: short aim pause (telegraph), then a fast dash.
			var seg := 0.62 / _speed_mult()
			var i := int(_t / seg)
			var tt := fmod(_t, seg)
			if i >= 3:
				_set_ai(AI.RECOVER)
			elif tt < 0.2 / _speed_mult():
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * 3.0 * delta)
				facing = signf(player.global_position.x - global_position.x) if player.global_position.x != global_position.x else facing
			else:
				if _dashes <= i:
					_dashes = i + 1
					_attack_hit = false
					velocity.x = facing * 1050.0 * _speed_mult()
					Sfx.play("dash", 0.6 + 0.1 * i)
				_contact_damage()
		"cannon":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > 1.2:
				_set_ai(AI.RECOVER)
		"barrage":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var origin: Vector2 = global_position + Vector2(facing * 30.0, -90.0)
				var aim: Vector2 = (player.global_position + Vector2(0, -40) - origin).normalized().rotated(randf_range(-0.18, 0.18))
				var p = _shoot(aim, 620.0, -90.0, "ki")
				p.damage = maxi(1, int(round(damage() * 0.5)))
				Sfx.play("shot", 1.4)
				_shots_left -= 1
				_shot_timer = 0.09 / _speed_mult()
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"rush":
			var hit_at := [0.25, 0.42, 0.62]
			if _rush_hits < 3 and _t >= hit_at[_rush_hits] / _speed_mult():
				_rush_hits += 1
				velocity.x = facing * 260.0
				var box := Rect2(global_position + Vector2(-100.0 if facing < 0 else 0.0, -data.size.y), Vector2(100, data.size.y))
				if box.intersects(player.hurtbox()):
					player.take_hit(int(round(damage() * (1.5 if _rush_hits == 3 else 0.7))), Vector2(facing * (650.0 if _rush_hits == 3 else 150.0), -300.0 if _rush_hits == 3 else -60.0))
				Sfx.play("hit", 0.7)
				GameFeel.shake(3.0 * _rush_hits)
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > 0.9:
				_set_ai(AI.RECOVER)
		"skyfall":
			var top := -330.0
			if global_position.y <= top:
				velocity.y = 0.0
				global_position.y = top
			if hovering:
				facing = signf(player.global_position.x - global_position.x)
				velocity.x = move_toward(velocity.x, (player.global_position.x - global_position.x) * 1.5, 1200.0 * delta)
				_shot_timer -= delta
				if _sky_shots > 0 and _shot_timer <= 0.0 and global_position.y <= top + 20.0:
					var origin: Vector2 = global_position + Vector2(0, -60.0)
					var aim: Vector2 = (player.global_position + Vector2(0, -30) - origin).normalized()
					var p = _shoot(aim, 560.0, -60.0, "ki")
					p.damage = maxi(1, int(round(damage() * 0.6)))
					Sfx.play("shot", 1.2)
					_sky_shots -= 1
					_shot_timer = 0.28 / _speed_mult()
				if _sky_shots == 0 and _shot_timer <= 0.0:
					hovering = false   # crash down
					velocity = Vector2(0, 600.0)
					_airborne = true
			elif _airborne and is_on_floor():
				_airborne = false
				GameFeel.shake(9.0)
				Sfx.play("explosion", 0.8)
				for dir in [-1.0, 1.0]:
					var p := EnemyProjectile.new()
					p.style = "wave"
					p.velocity = Vector2(dir * 480.0, 0.0)
					p.damage = damage()
					p.knockback = Vector2(dir * 300.0, -350.0)
					p.lifetime = 1.4
					p.position = global_position + Vector2(dir * 40.0, 0.0)
					get_parent().add_child(p)
				_set_ai(AI.RECOVER)
			if _t > 6.0:
				hovering = false
				_set_ai(AI.RECOVER)
		"dash":
			_contact_damage()
			if _t > 0.45:
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * 2.0 * delta)
			if _t > 0.6:
				_set_ai(AI.RECOVER)
		"cero":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > 0.5:
				_set_ai(AI.RECOVER)
		"blink":
			# Short pause after appearing (time to react), then a lunge.
			if _t < 0.32 / _speed_mult():
				velocity.x = 0.0
			else:
				if absf(velocity.x) < 1.0 and _t < 0.4:
					velocity.x = facing * 700.0
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
				_contact_damage()
			if _t > 0.75:
				_set_ai(AI.RECOVER)
		"volley":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				# Alternate low and high shots.
				var high := _shots_left % 2 == 0
				_shoot(Vector2(facing, 0.0), data.projectile_speed, -130.0 if high else -40.0, "orb")
				Sfx.play("shot", 0.6)
				_shots_left -= 1
				_shot_timer = 0.22 / _speed_mult()
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"slam":
			if _airborne and _t > 0.1 and is_on_floor():
				_airborne = false
				velocity.x = 0.0
				GameFeel.shake(10.0)
				Sfx.play("explosion", 0.7)
				for dir in [-1.0, 1.0]:
					var p := EnemyProjectile.new()
					p.style = "wave"
					p.velocity = Vector2(dir * 520.0, 0.0)
					p.damage = damage()
					p.knockback = Vector2(dir * 300.0, -350.0)
					p.lifetime = 1.6
					p.position = global_position + Vector2(dir * 40.0, 0.0)
					get_parent().add_child(p)
				_contact_damage()
				_set_ai(AI.RECOVER)


func _contact_damage() -> void:
	if _attack_hit:
		return
	var sz: Vector2 = data.size
	var r := Rect2(global_position + Vector2(-sz.x * 0.5 - 10, -sz.y), sz + Vector2(20, 0))
	if r.intersects(player.hurtbox()):
		_attack_hit = true
		var kb: Vector2 = data.knockback
		player.take_hit(damage(), Vector2(kb.x * facing, kb.y))


func _draw() -> void:
	var white := _flash > 0.0
	var a := 1.0
	if ai == AI.DEAD:
		a = clampf(1.0 - _death_t / 0.6, 0.0, 1.0)
	var f := facing
	var breathe := sin(_anim * 3.0) * 3.0

	# Cannon target markers (drawn in world space relative to the boss)
	for m: Array in _markers:
		if m[2]:
			continue
		var mx: float = float(m[0]) - global_position.x
		var my: float = -global_position.y
		var k := clampf(1.0 - float(m[1]) / 1.2, 0.0, 1.0)
		draw_arc(Vector2(mx, my - 2), 30.0 + 20.0 * (1.0 - k), 0, TAU, 20, Color(1.0, 0.2, 0.2, 0.4 + 0.5 * k), 3.0)
		draw_line(Vector2(mx - 12, my - 14), Vector2(mx + 12, my + 10), Color(1, 0.3, 0.3, 0.8), 3.0)
		draw_line(Vector2(mx + 12, my - 14), Vector2(mx - 12, my + 10), Color(1, 0.3, 0.3, 0.8), 3.0)

	# Aura (stronger in phase 2 and while winding up)
	var aura_base := {"arrancar": Color(0.5, 0.2, 0.9), "admiral": Color(0.4, 0.7, 1.0),
		"saiyan": Color(0.5, 0.7, 1.0), "ninja": Color(0.8, 0.1, 0.15), "nihil": Color(0.35, 0.1, 0.7)}
	var aura_col: Color = aura_base.get(kind, Color(0.5, 0.2, 0.9))
	if phase == 2:
		aura_col = Color(1.0, 0.85, 0.2) if kind == "saiyan" else Color(0.9, 0.1, 0.3)
	elif phase >= 3:
		aura_col = Color(0.08, 0.0, 0.12)
	var aura_strength := 0.15 + (0.15 if phase >= 2 else 0.0) + (0.25 if phase >= 3 else 0.0) + (0.25 if ai == AI.WINDUP else 0.0)
	for i in 3:
		var r: float = data.size.y * 0.5 + i * 14.0 + sin(_anim * 8.0 + i) * 6.0
		draw_circle(Vector2(0, -data.size.y * 0.55), r, Color(aura_col, aura_strength * a / (i + 1)))

	if form == "lihin" and phase >= 2:
		# The Erste Wächterin fights back from inside: warm light breaks out.
		var core := Vector2(0, -data.size.y * 0.62)
		for i in 8:
			var ang := _anim * 0.7 + i * TAU / 8.0
			var ln: float = (90.0 if phase == 2 else 150.0) + sin(_anim * 5.0 + i * 2.0) * 20.0
			draw_line(core, core + Vector2(cos(ang), sin(ang)) * ln, Color(1.0, 0.92, 0.6, (0.16 if phase == 2 else 0.3) * a), 5.0)
	if form == "zerrbild":
		# A bad copy: the whole body twitches sideways now and then.
		var tw := 0.0
		if int(_anim * 9.0) % 7 == 0:
			tw = sin(_anim * 83.0) * 7.0
		draw_set_transform(Vector2(tw, 0), 0.0, Vector2(1.0, 1.0 + sin(_anim * 2.3) * 0.03))
	if phase >= 3:
		# Leerenform: void flames lick upward around the body.
		for i in 7:
			var x: float = (i - 3) * data.size.x * 0.22
			var h: float = data.size.y * (0.55 + 0.25 * sin(_anim * 9.0 + i * 1.3))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 12, 0), Vector2(x + 12, 0), Vector2(x + sin(_anim * 6.0 + i) * 10.0, -h)]),
				Color(0.45, 0.1, 0.8, 0.35 * a))
	match kind:
		"admiral":
			_draw_admiral(f, breathe, white, a)
		"saiyan":
			_draw_saiyan(f, breathe, white, a)
		"ninja":
			_draw_ninja(f, breathe, white, a)
		"nihil":
			if form == "namenlos":
				_draw_namenlos(f, breathe, white, a)
			else:
				_draw_nihil(f, breathe, white, a)
		_:
			_draw_arrancar(f, breathe, white, a)
	if form == "zerrbild":
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Telegraph
	if ai == AI.WINDUP:
		var k := clampf(_t / _windup_time(), 0.0, 1.0)
		var top := Vector2(0, -data.size.y - 50)
		draw_circle(top, 12.0 + 6.0 * k, Color(1.0, 0.3, 0.2, 0.3 + 0.5 * k))
		draw_string(ThemeDB.fallback_font, top + Vector2(-5, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)


func _c(col: Color, white: bool, a: float) -> Color:
	var c := Color.WHITE if white else col
	if form == "zerrbild" and not white:
		# The void only knows the outline: dark violet, light parts stay pale.
		var v := c.v
		c = Color(0.1 + 0.5 * v, 0.03 + 0.38 * v, 0.2 + 0.6 * v)
	c.a = a
	return c


func _draw_arrancar(f: float, breathe: float, white: bool, a: float) -> void:
	var body := _c(Color(0.12, 0.1, 0.14), white, a)
	var accent := _c(Color(0.9, 0.2, 0.35), white, a)
	var mask := _c(Color(0.95, 0.95, 0.9), white, a)
	draw_line(Vector2(-12, -50), Vector2(-18, 0), body, 14.0)
	draw_line(Vector2(12, -50), Vector2(18, 0), body, 14.0)
	var cape_flow := -f * (30.0 + absf(velocity.x) * 0.04)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-22, -128 + breathe), Vector2(22, -128 + breathe),
		Vector2(cape_flow + 20, -20), Vector2(cape_flow - 20, -10),
	]), Color(accent.darkened(0.5), a))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-28, -130 + breathe), Vector2(28, -130 + breathe), Vector2(20, -48), Vector2(-20, -48),
	]), body)
	draw_circle(Vector2(0, -100 + breathe), 9.0, Color(0, 0, 0, a))
	var head := Vector2(4 * f, -146 + breathe)
	draw_circle(head, 17.0, mask)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-10, -12), head + Vector2(-26, -40), head + Vector2(-4, -16)]), mask)
	draw_colored_polygon(PackedVector2Array([head + Vector2(10, -12), head + Vector2(26, -40), head + Vector2(4, -16)]), mask)
	draw_line(head + Vector2(2 * f, -3), head + Vector2(12 * f, -5), accent, 3.0)
	draw_line(head + Vector2(-8, 8), head + Vector2(8, 8), Color(0.2, 0.2, 0.2, a), 2.0)
	var ang := -1.9 if ai == AI.WINDUP else (0.2 if ai == AI.ATTACK else -0.9)
	var hand := Vector2(26 * f, -96 + breathe)
	var dir := Vector2(cos(ang) * f, sin(ang))
	draw_line(hand, hand + dir * 110.0, Color(0.75, 0.75, 0.8, a), 9.0)
	draw_line(hand, hand + dir * 110.0, Color(accent, 0.6 * a), 3.0)


## Nihil: hovering emperor of the void. Long robe without legs, crown of
## spikes, blank white mask with void eyes, two orbiting mask shards.
func _draw_nihil(f: float, breathe: float, white: bool, a: float) -> void:
	var robe := _c(Color(0.07, 0.04, 0.12), white, a)
	var trim := _c(Color(0.6, 0.4, 1.0), white, a)
	var mask := _c(Color(0.96, 0.95, 1.0), white, a)
	var hover := -14.0 + sin(_anim * 2.5) * 6.0
	var flow := -f * (24.0 + absf(velocity.x) * 0.05)
	# Robe trailing into wisps
	draw_colored_polygon(PackedVector2Array([
		Vector2(-30, -140 + breathe + hover), Vector2(30, -140 + breathe + hover),
		Vector2(44 + flow, hover), Vector2(flow, -18 + hover), Vector2(-44 + flow, hover),
	]), robe)
	draw_line(Vector2(-30, -140 + breathe + hover), Vector2(-44 + flow, hover), trim, 3.0)
	draw_line(Vector2(30, -140 + breathe + hover), Vector2(44 + flow, hover), trim, 3.0)
	# Void core in the chest
	var core := Vector2(0, -105 + breathe + hover)
	draw_circle(core, 13.0 + sin(_anim * 6.0) * 2.0, Color(0.25, 0.05, 0.5, a))
	draw_circle(core, 6.0, Color(0, 0, 0, a))
	# Head, mask, crown
	var head := Vector2(3 * f, -160 + breathe + hover)
	draw_circle(head, 18.0, mask)
	for i in 5:
		var x := -16.0 + i * 8.0
		var h := 18.0 + (10.0 if i == 2 else 0.0) + (5.0 if i in [1, 3] else 0.0)
		draw_colored_polygon(PackedVector2Array([head + Vector2(x - 4, -12), head + Vector2(x, -12 - h), head + Vector2(x + 4, -12)]), trim)
	draw_circle(head + Vector2(-6 + 3 * f, -2), 4.5, Color(0, 0, 0, a))
	draw_circle(head + Vector2(6 + 3 * f, -2), 4.5, Color(0, 0, 0, a))
	draw_line(head + Vector2(-6 + 3 * f, 2), head + Vector2(-7 + 3 * f, 14), Color(0.3, 0.1, 0.5, a), 2.0)
	if form in ["cracked", "lihin"] and phase >= 2 and not white:
		# The mask cracks from the brow down.
		var crack := Color(0.1, 0.02, 0.2, a)
		draw_polyline(PackedVector2Array([head + Vector2(2, -17), head + Vector2(-2, -8), head + Vector2(4, -1), head + Vector2(0, 9), head + Vector2(5, 17)]), crack, 2.0)
		if phase >= 3:
			draw_polyline(PackedVector2Array([head + Vector2(-2, -8), head + Vector2(-11, -11)]), crack, 2.0)
			draw_polyline(PackedVector2Array([head + Vector2(4, -1), head + Vector2(13, 4)]), crack, 2.0)
	if form == "lihin" and not white:
		# Warm light where the void core was.
		draw_circle(core, 9.0 + sin(_anim * 4.0) * 2.0, Color(1.0, 0.9, 0.55, (0.5 if phase == 1 else 0.95) * a))
		if phase >= 3:
			# Half of the mask is gone: a face, one open eye, loose hair.
			var skin := Color(0.93, 0.78, 0.66, a)
			var hair := Color(0.92, 0.9, 0.84, a)
			draw_colored_polygon(PackedVector2Array([head + Vector2(2, -18), head + Vector2(18, -6), head + Vector2(17, 8), head + Vector2(5, 18), head + Vector2(0, 9), head + Vector2(4, -1), head + Vector2(-2, -8)]), skin)
			draw_circle(head + Vector2(9, -2), 2.6, Color(0.25, 0.5, 0.6, a))
			draw_line(head + Vector2(5, -7), head + Vector2(14, -6), Color(0.5, 0.4, 0.35, a), 1.5)
			draw_line(head + Vector2(7, 8), head + Vector2(12, 7), Color(0.6, 0.35, 0.35, a), 1.5)
			for i in 3:
				var hx := 12.0 + i * 4.0
				draw_line(head + Vector2(hx, -12), head + Vector2(hx + 6.0 - f * 8.0 + sin(_anim * 3.0 + i) * 3.0, 26.0 + i * 6.0), hair, 3.0)
	# Hands of void reaching out while attacking
	var reach := 40.0 if ai in [AI.WINDUP, AI.ATTACK] else 26.0
	for side in [-1.0, 1.0]:
		var hand := Vector2(side * reach + 8 * f, -110 + breathe + hover)
		draw_line(Vector2(side * 22, -128 + breathe + hover), hand, robe, 9.0)
		draw_circle(hand, 7.0, Color(0.45, 0.2, 0.9, a))
	# Orbiting mask shards
	for i in 2:
		var ang := _anim * 1.6 + PI * i
		var c := Vector2(cos(ang) * 62.0, -110 + sin(ang) * 26.0 + hover)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -6), c + Vector2(8, -6), c + Vector2(5, 8), c + Vector2(-5, 8)]), Color(mask, 0.8 * a))


## Das Namenlose (stage 20): the void without a mask. A tall tear in the
## air with a bright rim, no face (an empty ring where a head would be),
## four arms, and what is left of the four masters' masks circling it. From
## phase 2 on the arms carry the masters' signs.
func _draw_namenlos(f: float, breathe: float, white: bool, a: float) -> void:
	var dark := _c(Color(0.01, 0.0, 0.03), white, a)
	var rim := _c(Color(0.85, 0.7, 1.0), white, a)
	var hover := -16.0 + sin(_anim * 2.0) * 7.0
	# Body: a ragged spindle whose edge never holds still.
	var pts := PackedVector2Array()
	var n := 14
	for i in n:
		var t := float(i) / float(n - 1)
		var w := sin(t * PI) * 44.0 + 6.0 + sin(_anim * 5.0 + i * 1.7) * 5.0
		pts.append(Vector2(-w, -190.0 * (1.0 - t) + hover + breathe * (1.0 - t)))
	for i in n:
		var t := float(n - 1 - i) / float(n - 1)
		var w := sin(t * PI) * 44.0 + 6.0 + sin(_anim * 5.0 + i * 2.3 + 1.0) * 5.0
		pts.append(Vector2(w, -190.0 * (1.0 - t) + hover + breathe * (1.0 - t)))
	for i in pts.size():
		var p0 := pts[i]
		var p1 := pts[(i + 1) % pts.size()]
		draw_colored_polygon(PackedVector2Array([Vector2(0, -95 + hover), p0, p1]), dark)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(rim, 0.85 * a), 3.0)
	# Where a face would be: an empty ring, and stars far behind it.
	var head := Vector2(3 * f, -150 + breathe + hover)
	draw_arc(head, 17.0, 0, TAU, 24, rim, 3.0)
	draw_circle(head, 15.0, Color(0, 0, 0, a))
	for i in 4:
		var sp := head + Vector2(cos(i * 2.4 + 1.0) * 8.0, sin(i * 1.9) * 8.0)
		draw_circle(sp, 1.2, Color(1, 1, 1, (0.5 + 0.5 * sin(_anim * 3.0 + i * 2.0)) * a))
	# Four arms of void.
	var reach := 70.0 if ai in [AI.WINDUP, AI.ATTACK] else 50.0
	var signs := [Color(0.9, 0.2, 0.35), Color(0.4, 0.7, 1.0), Color(1.0, 0.8, 0.3), Color(0.4, 0.9, 0.5)]
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var up := 0.0 if i < 2 else 1.0
		var sh := Vector2(side * 26.0, -128.0 + up * 36.0 + hover)
		var hand := sh + Vector2(side * reach, (-26.0 if up == 0.0 else 22.0) + sin(_anim * 3.0 + i * 1.6) * 10.0)
		draw_line(sh, hand, dark, 10.0)
		draw_line(sh, hand, Color(rim, 0.5 * a), 2.0)
		draw_circle(hand, 8.0, dark)
		draw_arc(hand, 8.0, 0, TAU, 12, Color(rim, 0.8 * a), 2.0)
		if phase >= 2 and not white:
			# It borrows a master's sign: blade, anchor ring, sun, shadow star.
			var sc := Color(signs[i], a)
			match i:
				0:
					draw_line(hand, hand + Vector2(side * 46.0, -40.0), sc, 5.0)
				1:
					draw_arc(hand + Vector2(0, 16), 12.0, 0.2, PI - 0.2, 10, sc, 4.0)
					draw_line(hand, hand + Vector2(0, 28), sc, 4.0)
				2:
					draw_circle(hand, 11.0 + sin(_anim * 8.0) * 2.0, Color(sc, 0.8 * a))
				3:
					for k in 4:
						var ang := _anim * 6.0 + k * PI * 0.5
						draw_line(hand, hand + Vector2(cos(ang), sin(ang)) * 16.0, sc, 3.0)
	# Broken pieces of the four masks circle it.
	for i in 4:
		var ang := _anim * 1.1 + i * TAU / 4.0
		var c := Vector2(cos(ang) * 78.0, -100 + sin(ang) * 34.0 + hover)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -7), c + Vector2(8, -5), c + Vector2(3, 9)]), Color(0.96, 0.95, 1.0, 0.85 * a))
		draw_circle(c + Vector2(0, -1), 2.0, Color(0, 0, 0, a))


func _draw_admiral(f: float, breathe: float, white: bool, a: float) -> void:
	var suit := _c(Color(0.15, 0.2, 0.35), white, a)
	var coat := _c(Color(0.95, 0.95, 0.98), white, a)
	var skin := _c(Color(0.95, 0.75, 0.6), white, a)
	var gold := _c(Color(0.95, 0.8, 0.3), white, a)
	# Legs
	draw_line(Vector2(-20, -56), Vector2(-24, 0), suit, 20.0)
	draw_line(Vector2(20, -56), Vector2(24, 0), suit, 20.0)
	# Justice coat (cape on the shoulders, flowing behind)
	var flow := -f * (40.0 + absf(velocity.x) * 0.05)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-50, -150 + breathe), Vector2(50, -150 + breathe), Vector2(flow + 46, -10), Vector2(flow - 46, -4),
	]), coat)
	# Huge torso
	draw_colored_polygon(PackedVector2Array([
		Vector2(-46, -152 + breathe), Vector2(46, -152 + breathe), Vector2(34, -54), Vector2(-34, -54),
	]), suit)
	draw_line(Vector2(0, -150 + breathe), Vector2(0, -56), gold, 3.0)
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(Vector2(side * 48 - 12, -158 + breathe), Vector2(24, 10)), gold)   # epaulettes
	# Head: cap with anchor badge, big mustache
	var head := Vector2(6 * f, -170 + breathe)
	draw_circle(head, 19.0, skin)
	draw_rect(Rect2(head + Vector2(-22, -22), Vector2(44, 12)), coat)
	draw_rect(Rect2(head + Vector2(-24, -12), Vector2(48, 5)), suit)
	draw_circle(head + Vector2(0, -16), 4.0, gold)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-16, 6), head + Vector2(0, 2), head + Vector2(16, 6), head + Vector2(0, 10)]), _c(Color(0.25, 0.2, 0.18), white, a))
	draw_circle(head + Vector2(8 * f, -3), 2.5, Color(0.05, 0.05, 0.05, a))
	# Giant fist / anchor in the throwing hand
	var hand := Vector2(56 * f, -110 + breathe)
	if ai == AI.WINDUP:
		hand = Vector2(-20 * f, -190)
	elif ai == AI.ATTACK and _attack == "slam":
		hand = Vector2(70 * f, -40)
	draw_line(Vector2(40 * f, -140 + breathe), hand, suit, 18.0)
	draw_circle(hand, 18.0, skin)
	if _attack != "anchor" or ai != AI.ATTACK:
		var down := Vector2(0, 1)
		draw_line(hand, hand + down * 70.0, Color(0.35, 0.35, 0.4, a), 8.0)
		draw_arc(hand + down * 50.0, 26.0, 0.2, PI - 0.2, 10, Color(0.35, 0.35, 0.4, a), 7.0)


func _draw_saiyan(f: float, breathe: float, white: bool, a: float) -> void:
	var suit := _c(Color(0.12, 0.15, 0.4), white, a)
	var armor := _c(Color(0.92, 0.92, 0.95), white, a)
	var pads := _c(Color(0.9, 0.75, 0.3), white, a)
	var skin := _c(Color(0.95, 0.78, 0.6), white, a)
	var hair := _c(Color(1.0, 0.85, 0.2) if phase == 2 else Color(0.08, 0.06, 0.1), white, a)
	var float_y := sin(_anim * 4.0) * 4.0 if hovering else 0.0
	draw_line(Vector2(-10, -54 + float_y), Vector2(-14, 0 + float_y), suit, 13.0)
	draw_line(Vector2(10, -54 + float_y), Vector2(14, 0 + float_y), suit, 13.0)
	draw_line(Vector2(-12, -8 + float_y), Vector2(-14, 0 + float_y), armor, 13.0)   # boots
	draw_line(Vector2(12, -8 + float_y), Vector2(14, 0 + float_y), armor, 13.0)
	# Muscular torso with chest armor and shoulder pads
	draw_colored_polygon(PackedVector2Array([
		Vector2(-30, -120 + breathe + float_y), Vector2(30, -120 + breathe + float_y), Vector2(18, -52 + float_y), Vector2(-18, -52 + float_y),
	]), armor)
	for side in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(side * 22, -122 + breathe + float_y), Vector2(side * 46, -128 + breathe + float_y), Vector2(side * 44, -104 + breathe + float_y), Vector2(side * 24, -104 + breathe + float_y),
		]), pads)
	# Arms (one stretched out while firing)
	var hand := Vector2(34 * f, -86 + breathe + float_y)
	if ai == AI.ATTACK and _attack in ["barrage", "big_bang", "skyfall"]:
		hand = Vector2(58 * f, -96 + float_y)
		draw_circle(hand + Vector2(10 * f, 0), 12.0 + sin(_anim * 40.0) * 3.0, Color(0.6, 0.85, 1.0, 0.6 * a))
	draw_line(Vector2(26 * f, -112 + breathe + float_y), hand, suit, 10.0)
	draw_circle(hand, 8.0, armor)
	draw_line(Vector2(-26 * f, -112 + breathe + float_y), Vector2(-34 * f, -76 + float_y), suit, 10.0)
	# Head with tall spiky hair (flame-shaped)
	var head := Vector2(4 * f, -134 + breathe + float_y)
	draw_circle(head, 14.0, skin)
	var spikes := PackedVector2Array([head + Vector2(-14, 2), head + Vector2(-22, -20), head + Vector2(-10, -16),
		head + Vector2(-8, -42), head + Vector2(0, -20), head + Vector2(8, -46), head + Vector2(10, -18),
		head + Vector2(22, -24), head + Vector2(14, 0), head + Vector2(0, -8)])
	draw_colored_polygon(spikes, hair)
	draw_line(head + Vector2(2 * f, -2), head + Vector2(10 * f, -4), Color(0.1, 0.1, 0.1, a), 2.5)
	# Scouter
	draw_rect(Rect2(head + Vector2(-f * 12 - 4, -8), Vector2(8, 10)), Color(0.3, 1.0, 0.4, 0.7 * a))
	if phase == 2 and int(_anim * 12.0) % 4 == 0:
		var p := Vector2(randf_range(-30, 30), randf_range(-140, -40))
		draw_polyline(PackedVector2Array([p, p + Vector2(8, 12), p + Vector2(-4, 18), p + Vector2(6, 30)]), Color(0.7, 0.9, 1.0, a), 2.0)


func _draw_ninja(f: float, breathe: float, white: bool, a: float) -> void:
	var cloak := _c(Color(0.06, 0.06, 0.08), white, a)
	var cloud := _c(Color(0.85, 0.1, 0.12), white, a)
	var skin := _c(Color(0.95, 0.85, 0.75), white, a)
	var hair := _c(Color(0.08, 0.08, 0.12), white, a)
	# Flicker while blinking
	if ai == AI.WINDUP and _attack == "blink" and int(_anim * 30.0) % 2 == 0:
		return
	var flow := -f * (20.0 + absf(velocity.x) * 0.04)
	# Long cloak with high collar
	draw_colored_polygon(PackedVector2Array([
		Vector2(-22, -118 + breathe), Vector2(22, -118 + breathe), Vector2(30 + flow * 0.4, -4), Vector2(-30 + flow, -2),
	]), cloak)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-18, -128 + breathe), Vector2(18, -128 + breathe), Vector2(14, -110 + breathe), Vector2(-14, -110 + breathe),
	]), cloak)
	# Red clouds with white outline
	for p: Vector2 in [Vector2(-8, -90), Vector2(10, -56), Vector2(-14, -30)]:
		draw_circle(p + Vector2(0, breathe * 0.5), 8.0, Color(1, 1, 1, a))
		draw_circle(p + Vector2(6, -2 + breathe * 0.5), 6.0, Color(1, 1, 1, a))
		draw_circle(p + Vector2(0, breathe * 0.5), 6.0, cloud)
		draw_circle(p + Vector2(6, -2 + breathe * 0.5), 4.5, cloud)
	# Head, long hair, headband with a scratch, red eyes
	var head := Vector2(3 * f, -138 + breathe)
	# Long hair as two triangles (never self-intersecting when mirrored)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-13, -4), head + Vector2(13, -4), head + Vector2(-f * 4, 30)]), hair)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-f * 13, -4), head + Vector2(-f * 4, 30), head + Vector2(-f * 22, 36)]), hair)
	draw_circle(head, 12.0, skin)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-13, -2), head + Vector2(-8, -16), head + Vector2(8, -16), head + Vector2(13, -2), head + Vector2(0, -8)]), hair)
	draw_line(head + Vector2(-12, -8), head + Vector2(12, -8), Color(0.4, 0.45, 0.55, a), 4.0)
	draw_line(head + Vector2(-3, -10), head + Vector2(3, -6), Color(0.1, 0.1, 0.1, a), 1.5)
	draw_circle(head + Vector2(5 * f, -1), 2.5, Color(0.95, 0.1, 0.1, a))
	# Hand sign while casting, kunai otherwise
	var hand := Vector2(16 * f, -92 + breathe)
	if ai == AI.WINDUP:
		hand = Vector2(6 * f, -106 + breathe)
		draw_circle(hand, 12.0, Color(1.0, 0.4, 0.1, 0.35 * a))
	draw_circle(hand, 5.0, skin)
	if ai != AI.WINDUP:
		draw_line(hand, hand + Vector2(f * 18, 10), Color(0.75, 0.78, 0.85, a), 3.0)


# --- online co-op ---
func net_state() -> Dictionary:
	var d := super.net_state()
	d["bk"] = kind
	d["ba"] = _attack
	d["ph"] = phase
	d["air"] = _airborne
	return d


func net_apply(d: Dictionary) -> void:
	super.net_apply(d)
	_attack = String(d.get("ba", ""))
	_airborne = bool(d.get("air", false))
	var ph := int(d.get("ph", 1))
	if ph != phase:
		phase = ph
		_flash = 0.4
		phase_changed.emit(ph)
