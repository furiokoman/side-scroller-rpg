class_name Enemy
extends CharacterBody2D
## Data-driven enemy. The type key ("grunt", "archer", "brute") picks stats
## from EnemyData.TYPES and the AI behaviour. Graphics are procedural.
##
## Every enemy shares the damage interface:
##     take_hit(damage: int, knockback: Vector2, crit: bool)

signal died(enemy: Enemy)

enum AI { IDLE, CHASE, WINDUP, ATTACK, RECOVER, HURT, DEAD }

const GRAVITY := 2000.0
const FRICTION := 1600.0
const EnemyProjectile := preload("res://scripts/enemies/enemy_projectile.gd")

var type_key := "grunt"
var data: Dictionary
var level_mult := 1.0       # stage scaling for HP / damage

var hp := 0.0
var max_hp := 0.0
var facing := -1.0
var ai := AI.IDLE
var stunned := 0.0          # extra stun from skills (Haki etc.)
## Arena bounds (x = left, y = right). Once inside, the enemy can't leave,
## so knockback never pushes it off-screen.
var arena := Vector2(-INF, INF)
## Shown name (the boss name changes per stage).
var display_name := ""

var _t := 0.0               # time in current AI state
var _poise_left := 0.0
var _flash := 0.0
var _hp_bar := 0.0
var _anim := 0.0
var _attack_hit := false
var _death_t := 0.0
var player  # the Player node (untyped: we call its custom methods)


## Call before adding to the tree.
func setup(key: String, mult: float) -> void:
	type_key = key
	data = EnemyData.TYPES[key]
	level_mult = mult
	if display_name == "":
		display_name = data.name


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
	_set_ai(AI.CHASE)


## Rectangle used by player attacks and skills.
func hurtbox_rect() -> Rect2:
	var sz: Vector2 = data.size
	return Rect2(global_position + Vector2(-sz.x * 0.5, -sz.y), sz)


func damage() -> int:
	return int(round(data.damage * level_mult))


# ---------------------------------------------------------------------------
# Taking damage
# ---------------------------------------------------------------------------

func take_hit(amount: int, knockback: Vector2, crit: bool) -> void:
	if ai == AI.DEAD:
		return
	hp -= amount
	_flash = 0.1
	_hp_bar = 2.5
	GameFeel.damage_number(global_position + Vector2(randf_range(-12, 12), -data.size.y - 20), amount, crit)
	if hp <= 0.0:
		_die(knockback)
		return
	# Poise: armored enemies only flinch after enough damage.
	_poise_left -= amount
	if _poise_left <= 0.0 or data.poise == 0:
		_poise_left = data.poise
		velocity = knockback / data.weight
		_set_ai(AI.HURT)
	else:
		velocity.x += knockback.x / (data.weight * 3.0)


func _die(knockback: Vector2) -> void:
	_set_ai(AI.DEAD)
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
	if delta <= 0.0:
		return
	# A stunned enemy's attack timers stand still, so it can't strike the
	# moment the stun ends (it used to finish its windup during the stun).
	if stunned <= 0.0:
		_t += delta
	_anim += delta
	_flash = maxf(0.0, _flash - delta)
	_hp_bar = maxf(0.0, _hp_bar - delta)

	if not is_on_floor():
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

	if stunned > 0.0:
		stunned -= delta
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	elif ai == AI.HURT:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * 0.6 * delta)
		if _t > 0.32 and is_on_floor():
			_set_ai(AI.CHASE)
	else:
		_think(delta)

	_separate_from_others(delta)
	move_and_slide()
	_keep_in_arena()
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


func _think_melee(delta: float, dx: float, dist: float) -> void:
	match ai:
		AI.CHASE:
			facing = signf(dx) if dx != 0.0 else facing
			if dist <= data.attack_range:
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
				_set_ai(AI.WINDUP)
			else:
				velocity.x = move_toward(velocity.x, facing * data.speed, 1200.0 * delta)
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
					var kb: Vector2 = data.knockback
					player.take_hit(damage(), Vector2(kb.x * facing, kb.y))
			if _t >= data.active:
				_set_ai(AI.RECOVER)
		AI.RECOVER:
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
			velocity.x = move_toward(velocity.x, want * data.speed, 1200.0 * delta)
			if dist <= data.attack_range and dist >= data.keep_distance * 0.6 and _t > 0.4:
				_set_ai(AI.WINDUP)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.windup:
				_shoot(Vector2(facing, 0.0), data.projectile_speed, -48.0)
				Sfx.play("shot", 0.7)
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t >= data.recover:
				_set_ai(AI.CHASE)
		_:
			_set_ai(AI.CHASE)


func _shoot(dir: Vector2, speed: float, height: float, style := "kunai") -> void:
	var p := EnemyProjectile.new()
	p.velocity = dir.normalized() * speed
	p.damage = damage()
	p.knockback = Vector2(data.knockback.x * signf(dir.x), data.knockback.y)
	p.style = style
	p.position = global_position + Vector2(facing * 30.0, height)
	get_parent().add_child(p)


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
	match type_key:
		"archer":
			return {"body": Color(0.22, 0.2, 0.3), "accent": Color(0.6, 0.3, 0.9), "mask": Color(0.85, 0.85, 0.9)}
		"brute":
			return {"body": Color(0.25, 0.32, 0.5), "accent": Color(0.9, 0.9, 0.95), "mask": Color(0.95, 0.8, 0.6)}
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

	match type_key:
		"archer":
			_draw_archer(f, bob, lean, body, accent, mask)
		"brute":
			_draw_brute(f, bob, lean, body, accent, mask)
		_:
			_draw_grunt(f, bob, lean, body, accent, mask)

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

	# HP bar shortly after a hit
	if _hp_bar > 0.0 and ai != AI.DEAD:
		var a := clampf(_hp_bar, 0.0, 1.0)
		var w := maxf(50.0, data.size.x + 10.0)
		var y: float = -data.size.y - 16.0
		draw_rect(Rect2(-w / 2 - 2, y - 2, w + 4, 8), Color(0, 0, 0, 0.7 * a))
		draw_rect(Rect2(-w / 2, y, w * clampf(hp / max_hp, 0.0, 1.0), 4), Color(0.95, 0.3, 0.3, a))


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
