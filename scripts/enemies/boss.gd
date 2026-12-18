extends Enemy
## Stage boss. Name, tint and move set come from the stage theme
## (EnemyData.THEMES). Telegraphed attacks:
##   dash   : glows, then rushes across the arena (jump or dash through it)
##   volley : fires energy orbs at low/high height (dash through them)
##   slam   : leaps at the player and sends shockwaves along the ground (jump)
##   cero   : charges a big slow energy ball at ground level (jump over it)
##   blink  : vanishes, reappears behind the player and strikes (dash away)
## Below 50 % HP it enters phase 2: faster, more orbs, red aura.

signal phase_changed(phase: int)

const ATTACKS := ["dash", "volley", "slam"]

## Move set of this boss (set by the stage director from the theme).
var attacks: Array = ATTACKS

var phase := 1
var _attack := ""
var _shots_left := 0
var _shot_timer := 0.0
var _last_attack := ""
var _airborne := false


func _ready() -> void:
	if data.is_empty():
		setup("boss", level_mult)
	super._ready()
	_set_ai(AI.IDLE)


func _speed_mult() -> float:
	return 1.3 if phase == 2 else 1.0


func take_hit(amount: int, knockback: Vector2, crit: bool) -> void:
	super.take_hit(amount, knockback, crit)
	if phase == 1 and hp > 0.0 and hp < max_hp * 0.5:
		phase = 2
		_flash = 0.4
		GameFeel.shake(12.0)
		phase_changed.emit(2)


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
			# Walk a bit toward the player, then pick an attack.
			if dist > 260.0:
				velocity.x = move_toward(velocity.x, facing * data.speed * _speed_mult(), 1500.0 * delta)
			else:
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > 0.5 or dist < 260.0:
				_pick_attack(dist)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup / _speed_mult():
				_begin_attack(dx)
		AI.ATTACK:
			_run_attack(delta)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover / _speed_mult():
				_set_ai(AI.IDLE)
		_:
			_set_ai(AI.IDLE)


func _pick_attack(dist: float) -> void:
	var options := attacks.duplicate()
	while options.size() > 1 and options.has(_last_attack):
		options.erase(_last_attack)   # never the same attack twice in a row
	if dist > 450.0 and options.size() > 1:
		while options.has("slam") and options.size() > 1:
			options.erase("slam")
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


func _run_attack(delta: float) -> void:
	match _attack:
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
	var pal := _palette()
	var white := _flash > 0.0
	var body: Color = Color.WHITE if white else pal.body
	var accent: Color = Color.WHITE if white else pal.accent
	var mask: Color = Color.WHITE if white else pal.mask
	var a := 1.0
	if ai == AI.DEAD:
		a = clampf(1.0 - _death_t / 0.6, 0.0, 1.0)
		body.a = a
		accent.a = a
		mask.a = a
	var f := facing
	var breathe := sin(_anim * 3.0) * 3.0

	# Aura (stronger in phase 2 and while winding up)
	var aura_strength := 0.15 + (0.15 if phase == 2 else 0.0) + (0.25 if ai == AI.WINDUP else 0.0)
	var aura_col := Color(0.9, 0.1, 0.3, aura_strength * a) if phase == 2 else Color(0.5, 0.2, 0.9, aura_strength * a)
	for i in 3:
		var r := 70.0 + i * 14.0 + sin(_anim * 8.0 + i) * 6.0
		draw_circle(Vector2(0, -80), r, Color(aura_col, aura_col.a / (i + 1)))

	# Legs
	draw_line(Vector2(-12, -50), Vector2(-18, 0), body, 14.0)
	draw_line(Vector2(12, -50), Vector2(18, 0), body, 14.0)
	# Cape
	var cape_flow := -f * (30.0 + absf(velocity.x) * 0.04)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-22, -128 + breathe), Vector2(22, -128 + breathe),
		Vector2(cape_flow + 20, -20), Vector2(cape_flow - 20, -10),
	]), Color(accent.darkened(0.5), a))
	# Torso
	draw_colored_polygon(PackedVector2Array([
		Vector2(-28, -130 + breathe), Vector2(28, -130 + breathe), Vector2(20, -48), Vector2(-20, -48),
	]), body)
	# Hole in the chest
	draw_circle(Vector2(0, -100 + breathe), 9.0, Color(0, 0, 0, a))
	# Horned mask
	var head := Vector2(4 * f, -146 + breathe)
	draw_circle(head, 17.0, mask)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-10, -12), head + Vector2(-26, -40), head + Vector2(-4, -16),
	]), mask)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(10, -12), head + Vector2(26, -40), head + Vector2(4, -16),
	]), mask)
	draw_line(head + Vector2(2 * f, -3), head + Vector2(12 * f, -5), accent, 3.0)
	draw_line(head + Vector2(-8, 8), head + Vector2(8, 8), Color(0.2, 0.2, 0.2, a), 2.0)
	# Giant blade
	var ang := -1.9 if ai == AI.WINDUP else (0.2 if ai == AI.ATTACK else -0.9)
	var hand := Vector2(26 * f, -96 + breathe)
	var dir := Vector2(cos(ang) * f, sin(ang))
	draw_line(hand, hand + dir * 110.0, Color(0.75, 0.75, 0.8, a), 9.0)
	draw_line(hand, hand + dir * 110.0, Color(accent, 0.6 * a), 3.0)

	# Telegraph
	if ai == AI.WINDUP:
		var k := clampf(_t / (data.windup / _speed_mult()), 0.0, 1.0)
		var top := Vector2(0, -data.size.y - 50)
		draw_circle(top, 12.0 + 6.0 * k, Color(1.0, 0.3, 0.2, 0.3 + 0.5 * k))
		draw_string(ThemeDB.fallback_font, top + Vector2(-5, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
