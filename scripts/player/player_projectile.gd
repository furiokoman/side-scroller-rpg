extends Node2D
## Player projectile. Styles:
##   shot        : small energy bullet (default K)
##   ki          : Ki-Blast (tap Kamehameha)
##   getsuga     : big piercing crescent wave (any direction; grows with
##                 mastery, cross / final form by tier, black-red in Bankai)
##   bankai_wave : black-red wave launched by sword swings in Bankai
##   sword_wave  : pale wave of the Schwertkampf mastery
##   air_ball    : compressed air of the Faustkampf mastery

var player            # owner, provides deal_damage()
var style := "shot"
var velocity := Vector2.ZERO
var damage := 10.0
var pierce := false
var lifetime := 1.0
var explode_damage := 0.0
var tick_rate := 0.0     # > 0: multi-hit on everything it touches
## Getsuga only: size multiplier, form (MasteryData.getsuga_tier), Bankai look.
var size_scale := 1.0
var tier := 0
var bankai := false
## Mastery abilities (MasteryData): fly back once at the end, throw enemy
## projectiles back, break blocks, chase the nearest enemy.
var returns := false
var deflects := false
var breaks_guard := false
var homing := false

var _t := 0.0
var _hit: Array[Node] = []
var _tick := 0.0


func _ready() -> void:
	z_index = 30


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	if homing and player:
		_steer(delta)
	position += velocity * delta
	if tick_rate > 0.0:
		_tick -= delta
		if _tick <= 0.0:
			_tick = tick_rate
			_hit.clear()       # allows hitting the same enemy again
	_check_hits()
	if deflects and player:
		for p in get_tree().get_nodes_in_group("enemy_projectiles"):
			if _getsuga_touches(Rect2(p.global_position - Vector2(10, 10), Vector2(20, 20))):
				p.reflect()
	if _t >= lifetime:
		if returns:
			returns = false
			velocity = -velocity
			_t = 0.0
			_hit.clear()
		else:
			_finish()
	queue_redraw()


## Homing ki blasts bend toward the nearest enemy ahead of them.
func _steer(delta: float) -> void:
	var best := Vector2.ZERO
	var best_d := 420.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		var to: Vector2 = e.hurtbox_rect().get_center() - global_position
		if to.length() < best_d and to.dot(velocity) > 0.0:
			best_d = to.length()
			best = to
	if best != Vector2.ZERO:
		velocity = velocity.rotated(clampf(velocity.angle_to(best), -7.0 * delta, 7.0 * delta))


func _rect() -> Rect2:
	match style:
		"getsuga":
			return Rect2(global_position - Vector2(30, 60), Vector2(60, 120))
		"air_ball":
			return Rect2(global_position - Vector2(26, 26), Vector2(52, 52))
		"bankai_wave", "sword_wave":
			return Rect2(global_position - Vector2(24, 45), Vector2(48, 90))
	return Rect2(global_position - Vector2(12, 10), Vector2(24, 20))


func _check_hits() -> void:
	if player == null:
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if e in _hit or not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		var touches := _getsuga_touches(e.hurtbox_rect()) if style == "getsuga" else _rect().intersects(e.hurtbox_rect())
		if touches:
			_hit.append(e)
			var kb := Vector2(signf(velocity.x) * (60.0 if tick_rate > 0.0 else 260.0), -100.0 if tick_rate > 0.0 else -140.0)
			if style == "getsuga":
				# Pushed only in the direction of the shot.
				kb = velocity.normalized() * 300.0 * (1.0 + 0.25 * tier)
			if breaks_guard and "guard_broken" in e:
				e.guard_broken = maxf(e.guard_broken, 1.5)
			player.deal_damage(e, damage, kb, "skill", false, _damage_kind())
			if not pierce:
				_finish()
				return


## Getsuga hitbox: the crescent's chord, a thick line across the flight
## direction (works for any angle, scales with size_scale).
func _getsuga_touches(hb: Rect2) -> bool:
	var half := MasteryData.GETSUGA_BASE_HALF_HEIGHT * size_scale
	var r := 15.0 * size_scale
	var dir := velocity.normalized() if velocity != Vector2.ZERO else Vector2.RIGHT
	var across := dir.orthogonal()
	var n := int(ceil(half * 2.0 / r)) + 1
	for i in n:
		var pt := global_position + across * lerpf(-half, half, float(i) / float(n - 1))
		var closest := Vector2(clampf(pt.x, hb.position.x, hb.end.x), clampf(pt.y, hb.position.y, hb.end.y))
		if closest.distance_to(pt) <= r:
			return true
	return false


func _finish() -> void:
	if explode_damage > 0.0 and player:
		player.skills.explode(global_position, 95.0, explode_damage, Color(0.5, 0.8, 1.0))
		explode_damage = 0.0
	else:
		GameFeel.hit_spark(global_position, signf(velocity.x), _color(), 0.8)
	queue_free()


func _color() -> Color:
	match style:
		"getsuga":
			return MasteryData.getsuga_colors(tier, bankai)[0]
		"bankai_wave":
			return Color(0.8, 0.05, 0.1)
		"sword_wave":
			return Color(0.7, 0.88, 1.0)
		"air_ball":
			return Color(1.0, 0.85, 0.6)
		"ki":
			return Color(1.0, 0.85, 0.3)
	return Color(0.6, 0.85, 1.0)


func _draw() -> void:
	var d := signf(velocity.x) if velocity.x != 0.0 else 1.0
	var c := _color()
	var fade := clampf((lifetime - _t) / 0.15, 0.0, 1.0)
	match style:
		"getsuga":
			_draw_getsuga(fade)
		"air_ball":
			draw_circle(Vector2.ZERO, 26.0, Color(c, 0.25 * fade))
			for i in 3:
				draw_arc(Vector2.ZERO, 26.0 - i * 7.0, _t * 14.0 + i * 2.1, _t * 14.0 + i * 2.1 + 3.6, 14, Color(1, 1, 1, 0.8 * fade), 3.0)
		"bankai_wave", "sword_wave":
			var h := 45.0
			var inner := Color(0.05, 0.0, 0.05, 0.9 * fade) if style == "bankai_wave" else Color(1, 1, 1, 0.9 * fade)
			# Crescent made of two arcs
			var center := Vector2(-d * h * 0.6, 0)
			var a0 := -1.1 if d > 0 else PI - 1.1
			var a1 := 1.1 if d > 0 else PI + 1.1
			draw_arc(center, h, a0, a1, 20, Color(c, 0.35 * fade), 26.0)
			draw_arc(center, h, a0, a1, 20, Color(c, 0.9 * fade), 12.0)
			draw_arc(center, h, a0, a1, 20, inner, 4.0)
		_:
			draw_line(Vector2(-d * 30.0, 0), Vector2.ZERO, Color(c, 0.4), 10.0)
			draw_circle(Vector2.ZERO, 11.0, Color(c, 0.5))
			draw_circle(Vector2.ZERO, 6.0, Color(1, 1, 1, 0.95))


## Getsuga look: one crescent (tier 0), two crossed crescents (Jūjishō,
## tier 1), a huge crescent with an outer halo and trail (tier 2). Bankai
## uses black-red colors with a dark edge.
func _draw_getsuga(fade: float) -> void:
	var cols: Array = MasteryData.getsuga_colors(tier, bankai)
	var c: Color = cols[0]
	var edge: Color = cols[1]
	var h := MasteryData.GETSUGA_BASE_HALF_HEIGHT * size_scale
	var w := size_scale
	var ang := velocity.angle() if velocity != Vector2.ZERO else 0.0
	var tilts: Array = [0.0] if tier != 1 else [-0.5, 0.5]
	if tier >= 2:
		# Halo and a fading trail behind the crescent.
		var back := Vector2.from_angle(ang)
		for i in 3:
			var off := -back * (28.0 + i * 26.0) * w
			_crescent(off, h * (1.0 - 0.12 * i), ang, 1.1, Color(c, 0.18 * fade * (1.0 - 0.3 * i)), 20.0 * w)
		_crescent(Vector2.ZERO, h * 1.12, ang, 1.2, Color(c, 0.22 * fade), 40.0 * w)
	for t: float in tilts:
		var a := ang + t
		_crescent(Vector2.ZERO, h, a, 1.1, Color(c, 0.35 * fade), 26.0 * w)
		_crescent(Vector2.ZERO, h, a, 1.1, Color(c, 0.9 * fade), 12.0 * w)
		_crescent(Vector2.ZERO, h, a, 1.1, Color(edge, 0.9 * fade), 4.0 * w)
	if bankai:
		# Red glow line through the black core.
		_crescent(Vector2.ZERO, h, ang, 1.0, Color(1.0, 0.2, 0.2, 0.7 * fade), 1.5 * w)


## One crescent: an arc whose front edge sits at `tip`, facing angle `a`.
func _crescent(tip: Vector2, h: float, a: float, spread: float, col: Color, width: float) -> void:
	var center := tip - Vector2.from_angle(a) * h * 0.6
	draw_arc(center, h, a - spread, a + spread, 24, col, width)


## Damage type of this projectile: blades cut, ki is energy.
func _damage_kind() -> String:
	if style in ["getsuga", "bankai_wave", "sword_wave"]:
		return "cut"
	if style == "ki":
		return "energy"
	if style == "air_ball":
		return "blunt"
	return ""
