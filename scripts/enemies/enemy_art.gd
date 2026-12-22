extends RefCounted
## How every enemy type looks. Static functions that draw on the enemy
## itself (called from Enemy._draw). Everything is drawn around the feet
## (0, 0), facing e.facing. First the special types (stage 5+), then the
## basic types of stages 1-4 and the boss helpers.


## Draws the body of enemy `e` (called from Enemy._draw).
static func draw(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color, alpha: float) -> void:
	var f := e.facing
	match e.type_key:
		# The basic types (stages 1-4)
		"archer": _archer(e, f, bob, lean, body, accent, mask)
		"brute": _brute(e, f, bob, lean, body, accent, mask)
		"flyer": _flyer(e, f, lean, body, accent, mask)
		"shield": _shield(e, f, bob, lean, body, accent, mask)
		"bomber": _bomber(e, f, bob, lean, body, accent, mask)
		"assassin": _assassin(e, f, bob, lean, body, accent, mask)
		"shaman": _shaman(e, f, bob, lean, body, accent, mask)
		"charger": _charger(e, f, bob, lean, body, accent, mask)
		"lancer": _lancer(e, f, bob, lean, body, accent, mask)
		"leaper": _leaper(e, f, body, accent, mask)
		"golem": _golem(e, f, bob, lean, body, accent, mask)
		"wisp": _wisp(e, f, body, accent, mask)
		# Boss helpers
		"sunorb": _sunorb(e, body, accent, mask, alpha)
		"shard": _shard(e, accent, mask)
		# The special types (stage 5+)
		"duelist": _duelist(e, bob, lean, body, accent, mask)
		"banner": _banner(e, bob, lean, body, accent, mask)
		"hooker": _hooker(e, bob, lean, body, accent, mask)
		"burrower": _burrower(e, body, accent, mask)
		"student": _student(e, bob, lean, body, accent, mask)
		"warlock": _warlock(e, lean, body, accent, mask)
		"spinner": _spinner(e, bob, body, accent, mask)
		"juggernaut": _juggernaut(e, bob, lean, body, accent, mask)
		"turret": _turret(e, body, accent, mask)
		"ghost": _ghost(e, lean, body, accent, mask)
		"brood": _brood(e, 1.0, body, accent, mask)
		"broodling": _brood(e, 0.52, body, accent, mask)
		"glitch": _glitch(e, bob, lean, body, accent, mask)
		"grabber": _grabber(e, body, accent, mask)
		"glassbull": _glassbull(e, bob, lean, body, accent, mask)
		"thief": _thief(e, bob, lean, body, accent, mask)
		"knight": _knight(e, bob, lean, body, accent, mask)
		# Maskenkrieger, and anything without a body of its own
		_: _grunt(e, f, bob, lean, body, accent, mask)


static func _k(e: Enemy) -> float:
	return clampf(e._t / maxf(float(e.data.get("windup", 0.5)), 0.01), 0.0, 1.0)


static func _legs(e: Enemy, hip: float, w: float, thick: float, c: Color) -> void:
	var step = 0.0
	if e.ai == e.AI.CHASE and absf(e.velocity.x) > 10.0:
		step = sin(e._anim * 12.0) * w * 0.9
	e.draw_line(Vector2(-w * 0.6, hip), Vector2(-w * 0.8 + step, 0), c, thick)
	e.draw_line(Vector2(w * 0.6, hip), Vector2(w * 0.8 - step, 0), c, thick)


static func _tri(e: Enemy, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	if absf((b - a).cross(c - a)) > 0.5:
		e.draw_colored_polygon(PackedVector2Array([a, b, c]), col)


static func _quad(e: Enemy, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	_tri(e, a, b, c, col)
	_tri(e, a, c, d, col)


# Thronwächter: tall guard in crimson, plume, thin sword held upright.
static func _duelist(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	_legs(e, -40.0, 9.0, 8.0, body.darkened(0.3))
	# Half cape behind
	_quad(e, Vector2(-f * 6 + lean, -76 + bob), Vector2(-f * 18 + lean, -72 + bob), Vector2(-f * (26 + sin(e._anim * 5.0) * 4.0), -14), Vector2(-f * 8, -18), accent.darkened(0.45))
	_quad(e, Vector2(-14 + lean, -78 + bob), Vector2(14 + lean, -78 + bob), Vector2(12, -36), Vector2(-12, -36), body)
	e.draw_line(Vector2(lean, -76 + bob), Vector2(0, -38), accent, 3.0)
	e.draw_line(Vector2(-13, -42), Vector2(13, -42), accent, 3.0)
	for sx in [-1.0, 1.0]:
		e.draw_circle(Vector2(sx * 14 + lean, -76 + bob), 6.0, accent)
	var head = Vector2(lean + 2 * f, -90 + bob)
	e.draw_circle(head, 11.0, mask)
	e.draw_line(head + Vector2(-4 * f, -1), head + Vector2(10 * f, -3), body.darkened(0.4), 4.0)
	_eye(e, head + Vector2(6 * f, -2.5), accent, 2.0)
	# Plume
	for i in 3:
		e.draw_line(head + Vector2(-2 * f, -9), head + Vector2(-f * (10 + i * 6), -20 + i * 5 + sin(e._anim * 6.0 + i) * 2.0), Color(0.85, 0.15, 0.2, mask.a), 4.0)
	var hand = Vector2(f * 18 + lean, -58 + bob)
	var tip = hand + Vector2(f * 6, -52)           # guard: blade up
	if e.ai == e.AI.WINDUP:
		tip = hand + Vector2(-f * 40, -26)
	elif e.ai == e.AI.ATTACK:
		hand = Vector2(f * 34 + lean, -56)
		tip = hand + Vector2(f * 62, 4)
	elif e.ai == e.AI.RECOVER:
		tip = hand + Vector2(f * 44, 40)
	e.draw_line(Vector2(lean + f * 8, -70 + bob), hand, body, 7.0)
	e.draw_line(hand, tip, Color(0.92, 0.95, 1.0, mask.a), 3.5)
	e.draw_arc(hand, 7.0, 0, TAU, 10, accent, 2.5)


# Standartenträger: carries the Order's banner high above everyone.
static func _banner(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	if e.ai != e.AI.DEAD:
		# The reach of the banner on the ground.
		var r: float = float(e.data.aura)
		e.draw_line(Vector2(-r, -1), Vector2(r, -1), Color(accent, 0.22 + 0.1 * sin(e._anim * 4.0)), 4.0)
		for sx in [-1.0, 1.0]:
			e.draw_line(Vector2(sx * r, -1), Vector2(sx * r, -26), Color(accent, 0.4), 3.0)
	_legs(e, -38.0, 9.0, 9.0, body.darkened(0.25))
	_quad(e, Vector2(-15 + lean, -74 + bob), Vector2(15 + lean, -74 + bob), Vector2(18, -26), Vector2(-18, -26), body)
	e.draw_line(Vector2(-16, -44), Vector2(16, -44), accent, 4.0)
	var head = Vector2(lean + 2 * f, -86 + bob)
	e.draw_circle(head, 11.5, mask)
	_quad(e, head + Vector2(-13, -3), head + Vector2(13, -3), head + Vector2(8, -13), head + Vector2(-8, -13), body.lightened(0.1))
	_eye(e, head + Vector2(6 * f, 0), accent, 2.0)
	# Pole and cloth
	var base = Vector2(f * 20 + lean, -10)
	var top = Vector2(f * 14 + lean, -156 + bob)
	if e.ai == e.AI.WINDUP:
		top = Vector2(-f * 50, -138)
	elif e.ai == e.AI.ATTACK:
		base = Vector2(f * 6, -52)
		top = Vector2(f * 128, -60)
	e.draw_line(base, top, Color(0.5, 0.36, 0.22, mask.a), 5.0)
	e.draw_circle(top, 5.0, accent)
	var along = (base - top).normalized()
	var a0 = top + along * 8.0
	var prev0 = a0
	var prev1 = a0 + along * 52.0
	for i in 4:
		var w = sin(e._anim * 6.0 - i * 0.9) * 5.0
		var off = Vector2(-f * 13.0 * (i + 1), w)
		var n0 = a0 + off
		var n1 = a0 + along * (52.0 - i * 4.0) + off
		_quad(e, prev0, n0, n1, prev1, body.lightened(0.12 if i % 2 == 0 else 0.2))
		prev0 = n0
		prev1 = n1
	e.draw_arc(a0 + along * 26.0 + Vector2(-f * 26.0, 0), 10.0, 0, TAU, 14, accent, 3.0)


# Hakenwerfer: stooped docker in oilskin, chain and hook swinging.
static func _hooker(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	_legs(e, -30.0, 11.0, 10.0, body.darkened(0.35))
	_quad(e, Vector2(-14 + lean - f * 4, -66 + bob), Vector2(16 + lean - f * 4, -66 + bob), Vector2(20, -20), Vector2(-20, -20), body)
	# Chain wound around the chest
	for i in 6:
		e.draw_circle(Vector2(-14 + i * 5.5 + lean, -62 + i * 5 + bob), 3.0, accent.darkened(0.15))
	var head = Vector2(lean + 8 * f, -72 + bob)
	e.draw_circle(head, 11.0, mask)
	# Sou'wester
	_quad(e, head + Vector2(-18 * f, 0), head + Vector2(14 * f, -5), head + Vector2(7 * f, -15), head + Vector2(-9 * f, -14), body.lightened(0.2))
	_eye(e, head + Vector2(6 * f, 0), Color(1.0, 0.6, 0.3, mask.a), 2.0)
	var hand = Vector2(f * 20 + lean, -52 + bob)
	e.draw_line(Vector2(lean, -60 + bob), hand, body, 8.0)
	if e.ai == e.AI.WINDUP or e.ai == e.AI.CHASE:
		var fast = 16.0 if e.ai == e.AI.WINDUP else 5.0
		var length = 34.0 if e.ai == e.AI.WINDUP else 18.0
		var ang: float = e._anim * fast * f
		var hook = hand + Vector2(cos(ang), sin(ang)) * length + (Vector2(0, -18) if e.ai == e.AI.WINDUP else Vector2.ZERO)
		e.draw_line(hand, hook, accent, 2.5)
		e.draw_arc(hook, 8.0, ang, ang + 4.0, 8, accent, 4.0)
	else:
		e.draw_line(hand, hand + Vector2(f * 24, 4), accent, 3.0)


# Sandläufer: a ridge of sand while it digs, then a plated digger.
static func _burrower(e: Enemy, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	if e.is_buried():
		var shake = 0.0
		var h = 14.0
		if e.ai == e.AI.WINDUP:
			shake = sin(e._anim * 50.0) * 3.0
			h = 14.0 + 16.0 * _k(e)
			# Where it will come up
			e.draw_line(Vector2(-46, -2), Vector2(46, -2), Color(1.0, 0.4, 0.2, 0.4 + 0.5 * _k(e)), 5.0)
		_tri(e, Vector2(-38 + shake, 0), Vector2(38 + shake, 0), Vector2(f * 8 + shake, -h), body)
		_tri(e, Vector2(-20 + shake, 0), Vector2(24 + shake, 0), Vector2(f * 8 + shake, -h * 0.7), body.lightened(0.2))
		for i in 5:
			var ph = fmod(e._anim * 2.2 + i * 0.2, 1.0)
			e.draw_circle(Vector2(-f * (10 + 40 * ph), -h * 0.6 - sin(ph * PI) * 16.0), 3.5 * (1.0 - ph) + 1.0, Color(body.lightened(0.25), 0.8 * (1.0 - ph)))
		return
	var up = 0.0
	if e.ai == e.AI.ATTACK:
		# Bursting out: fountain of sand
		up = -46.0 * sin(clampf(e._t / 0.3, 0.0, 1.0) * PI)
		for i in 9:
			var a = -PI * (0.2 + 0.6 * i / 8.0)
			var d = 40.0 + 220.0 * e._t
			e.draw_circle(Vector2(cos(a) * d * 0.5, sin(a) * d), 7.0 - e._t * 10.0, Color(body.lightened(0.3), 0.8))
	var pant = sin(e._anim * 9.0) * 2.0 if e.ai == e.AI.RECOVER else 0.0
	# Plates, back to front
	for i in 4:
		var c = Vector2(-f * (18 - i * 12), -26 - i * 5 + up + pant)
		e.draw_circle(c, 17.0 - absf(i - 1.5) * 2.0, body.darkened(0.12 * (i % 2)))
		e.draw_arc(c, 16.0, PI * 1.15, PI * 1.85, 8, accent.darkened(0.2), 2.5)
	for i in 3:
		var lx = -f * (18 - i * 14)
		e.draw_line(Vector2(lx, -20 + up), Vector2(lx - f * 8, 0 + up * 0.6), body.darkened(0.3), 5.0)
	var head = Vector2(f * 26, -44 + up + pant)
	e.draw_circle(head, 12.0, mask)
	_eye(e, head + Vector2(f * 5, -3), Color(1.0, 0.35, 0.15, mask.a), 2.5)
	# Digging claws
	for s in [0.0, 1.0]:
		var hand = Vector2(f * (34 + s * 6), -28 - s * 14 + up)
		e.draw_line(Vector2(f * 14, -34 + up), hand, body, 7.0)
		for i in 3:
			e.draw_line(hand, hand + Vector2(f * 13, -8 + i * 7), accent, 3.5)


# Echo-Schüler: young ninja with a headband, half see-through like an echo.
static func _student(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	if e._log_t > 0.0:
		# The log that took the hit
		var lp: Vector2 = e._log_pos - e.global_position
		var fall = clampf((0.8 - e._log_t) * 3.0, 0.0, 1.0)
		var a = clampf(e._log_t * 3.0, 0.0, 1.0)
		var dirv = Vector2.from_angle(-PI * 0.5 + fall * PI * 0.45)
		e.draw_line(lp + Vector2(0, -4), lp + Vector2(0, -4) + dirv * 56.0, Color(0.45, 0.3, 0.18, a), 18.0)
		e.draw_circle(lp + Vector2(0, -4) + dirv * 56.0, 9.0, Color(0.75, 0.58, 0.38, a))
		e.draw_circle(lp + Vector2(0, -30), 30.0 * fall, Color(0.9, 0.9, 0.95, 0.3 * a))
	# Echo trail
	for i in 2:
		e.draw_circle(Vector2(-f * (8 + i * 9), -46), 15.0, Color(accent, 0.12 - i * 0.04))
	_legs(e, -34.0, 7.0, 7.0, body.darkened(0.2))
	_quad(e, Vector2(-11 + lean, -62 + bob), Vector2(11 + lean, -62 + bob), Vector2(9, -30), Vector2(-9, -30), body)
	e.draw_line(Vector2(-9 + lean, -58 + bob), Vector2(8, -34), accent.darkened(0.3), 3.0)
	var head = Vector2(lean + f, -71 + bob)
	e.draw_circle(head, 10.5, mask)
	for i in 4:   # spiky hair
		_tri(e, head + Vector2(-9 + i * 5, -5), head + Vector2(-3 + i * 5, -6), head + Vector2(-10 + i * 6 - f * 3, -19), body.darkened(0.55))
	e.draw_line(head + Vector2(-10, -4), head + Vector2(10, -4), accent, 4.0)
	e.draw_line(head + Vector2(-f * 9, -4), head + Vector2(-f * 24, 2 + sin(e._anim * 8.0) * 4.0), accent, 3.0)
	_eye(e, head + Vector2(5 * f, 1), body.darkened(0.5), 1.8)
	var hand = Vector2(f * 14 + lean, -50 + bob)
	if e.ai == e.AI.WINDUP:
		hand = Vector2(-f * 14, -66)
	elif e.ai == e.AI.RECOVER and e._t < 0.25:
		hand = Vector2(f * 26, -52)
	e.draw_line(Vector2(lean + f * 4, -56 + bob), hand, body, 6.0)
	if e.ai == e.AI.WINDUP:
		for i in 3:
			e.draw_line(hand, hand + Vector2.from_angle(-PI * 0.5 + (i - 1) * 0.5) * 15.0, Color(0.85, 0.9, 0.95), 2.5)


# Leerenmagier: floating robe without legs, orbiting void stones.
static func _warlock(e: Enemy, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	var charge = _k(e) if e.ai == e.AI.WINDUP else 0.0
	# Tattered hem
	for i in 5:
		var x = -20.0 + i * 10.0
		var sway = sin(e._anim * 3.0 + i) * 5.0
		_tri(e, Vector2(x - 6, -30), Vector2(x + 6, -30), Vector2(x * 0.7 + sway, 2 - (i % 2) * 9), body.darkened(0.2))
	_quad(e, Vector2(-12 + lean, -68), Vector2(12 + lean, -68), Vector2(26, -26), Vector2(-26, -26), body)
	e.draw_line(Vector2(lean, -66), Vector2(0, -28), accent.darkened(0.3), 3.0)
	# Sleeves raised while casting
	for s in [-1.0, 1.0]:
		var hand = Vector2(s * (24 + 8 * charge) + lean, -48 - 34 * charge)
		_tri(e, Vector2(s * 8 + lean, -66), Vector2(s * 12 + lean, -48), hand, body.lightened(0.08))
		e.draw_circle(hand, 4.0, mask)
		if charge > 0.0:
			e.draw_circle(hand, 5.0 + 8.0 * charge, Color(accent, 0.45))
	# Deep hood, only two eyes
	var head = Vector2(lean + f * 2, -76)
	_tri(e, head + Vector2(-15, 10), head + Vector2(15, 10), head + Vector2(-f * 6, -22), body.darkened(0.1))
	e.draw_circle(head, 11.0, Color(0.03, 0.0, 0.06, mask.a))
	_eye(e, head + Vector2(5 * f - 3, 0), accent, 2.2)
	_eye(e, head + Vector2(5 * f + 4, 0), accent, 2.2)
	for i in 3:
		var a: float = e._anim * (1.8 + 5.0 * charge) + i * TAU / 3.0
		var p = Vector2(cos(a) * 40.0, -52 + sin(a) * 12.0)
		_quad(e, p + Vector2(0, -7), p + Vector2(4, 0), p + Vector2(0, 7), p + Vector2(-4, 0), accent)


# Klingenpuppe: wooden training doll with blades for arms.
static func _spinner(e: Enemy, bob: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	var spin = 0.0
	if e.ai == e.AI.ATTACK:
		spin = e._anim * 26.0
	elif e.ai == e.AI.WINDUP:
		spin = -_k(e) * 1.4
	var wob = sin(e._anim * 7.0) * 6.0 if e.ai == e.AI.RECOVER else 0.0
	# One peg leg on a disc
	e.draw_line(Vector2(0, -36), Vector2(0, -4), body.darkened(0.25), 10.0)
	e.draw_line(Vector2(-17, -3), Vector2(17, -3), body.darkened(0.4), 6.0)
	_quad(e, Vector2(-13 + wob, -70 + bob), Vector2(13 + wob, -70 + bob), Vector2(17, -34), Vector2(-17, -34), body)
	for y in [-62.0, -48.0]:
		e.draw_line(Vector2(-14 + wob, y), Vector2(14 + wob, y), body.darkened(0.35), 3.0)
	var head = Vector2(wob * 1.3, -82 + bob)
	e.draw_circle(head, 11.0, mask)
	e.draw_line(head + Vector2(-9, -6), head + Vector2(9, -6), body.darkened(0.3), 3.0)
	e.draw_line(head + Vector2(3 * f - 4, 0), head + Vector2(3 * f + 6, 0), Color(0.8, 0.1, 0.1, mask.a), 3.0)
	# Two arms on each side, foreshortened while it whirls
	for i in 4:
		var a = spin + i * PI * 0.5
		var x = cos(a) if e.ai == e.AI.ATTACK else ([1.0, 1.0, -1.0, -1.0][i] * cos(spin))
		var y = -62.0 if i % 2 == 0 else -46.0
		var tip = Vector2(x * 56.0 + wob, y + (sin(a) * 6.0 if e.ai == e.AI.ATTACK else 12.0))
		var mid = Vector2(x * 26.0 + wob, y)
		e.draw_line(Vector2(wob, y), mid, body.darkened(0.2), 6.0)
		if absf(x) > 0.15:
			_tri(e, mid + Vector2(0, -5), mid + Vector2(0, 5), tip, accent)
	if e.ai == e.AI.ATTACK:
		for i in 2:
			e.draw_set_transform(Vector2(0, -46 - i * 16), 0.0, Vector2(1.0, 0.25))
			e.draw_arc(Vector2.ZERO, 62.0, spin + i * PI, spin + i * PI + 4.2, 20, Color(accent, 0.6), 5.0)
		e.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * (1.15 if e.elite else 1.0))


# Ankerträger: huge sailor with an anchor over the shoulder.
static func _juggernaut(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	var rage: bool = e.enraged()
	if rage:
		for i in 4:
			var ph = fmod(e._anim * 1.6 + i * 0.25, 1.0)
			e.draw_circle(Vector2((i - 1.5) * 24.0, -110 - ph * 34.0), 7.0 * (1.0 - ph) + 2.0, Color(1.0, 0.35, 0.2, 0.5 * (1.0 - ph)))
	_legs(e, -44.0, 20.0, 20.0, body.darkened(0.35))
	_quad(e, Vector2(-42 + lean, -102 + bob), Vector2(42 + lean, -102 + bob), Vector2(28, -38), Vector2(-28, -38), body)
	# Bare chest stripe and ropes
	_quad(e, Vector2(-14 + lean, -100 + bob), Vector2(14 + lean, -100 + bob), Vector2(9, -44), Vector2(-9, -44), mask.darkened(0.12))
	e.draw_line(Vector2(-36 + lean, -94 + bob), Vector2(26, -46), Color(0.7, 0.6, 0.4, mask.a), 6.0)
	e.draw_line(Vector2(-28, -44), Vector2(28, -44), Color(0.7, 0.6, 0.4, mask.a), 6.0)
	var head = Vector2(lean + 6 * f, -112 + bob)
	e.draw_circle(head, 14.0, mask)
	_quad(e, head + Vector2(-14, 2), head + Vector2(14, 2), head + Vector2(9, 18), head + Vector2(-9, 18), Color(0.35, 0.3, 0.28, mask.a))
	e.draw_line(head + Vector2(-14, -7), head + Vector2(14, -7), body.lightened(0.25), 6.0)
	_eye(e, head + Vector2(6 * f, -1), Color(1.0, 0.2, 0.1) if rage else accent, 3.0 if rage else 2.2)
	# Anchor
	var hand = Vector2(f * 38 + lean, -76 + bob)
	var dirv = Vector2(-f * 0.75, -0.66)
	if e.ai == e.AI.WINDUP:
		dirv = Vector2(-f * 0.3, -1.0).normalized()
	elif e.ai == e.AI.ATTACK:
		hand = Vector2(f * 46, -40)
		dirv = Vector2(f * 0.92, 0.35)
	e.draw_line(Vector2(f * 26 + lean, -94 + bob), hand, mask.darkened(0.1), 15.0)
	var tip = hand + dirv * 78.0
	var side = dirv.orthogonal()
	e.draw_line(hand - dirv * 14.0, tip, accent, 9.0)
	e.draw_arc(hand - dirv * 20.0, 8.0, 0, TAU, 12, accent, 4.0)
	e.draw_line(hand + dirv * 4.0 + side * 16.0, hand + dirv * 4.0 - side * 16.0, accent, 6.0)
	for s in [-1.0, 1.0]:
		var fl: Vector2 = tip + side * s * 34.0 - dirv * 20.0
		e.draw_line(tip, fl, accent, 9.0)
		_tri(e, fl + side * s * 9.0, fl - side * s * 7.0 - dirv * 3.0, fl - dirv * 17.0, accent)


# Sonnenspiegel: round mirror on a stand, throws a ray.
static func _turret(e: Enemy, body: Color, accent: Color, mask: Color) -> void:
	var c: Vector2 = Vector2(0, -e.data.size.y * (0.78 if not e.elite else 0.68))
	var dirv = Vector2.from_angle(e._aim_ang)
	# Tripod
	for s in [-1.0, 0.0, 1.0]:
		e.draw_line(Vector2(0, -50), Vector2(s * 24.0, 0), body.darkened(0.3), 7.0)
	e.draw_line(Vector2(0, -50), c, body.darkened(0.15), 8.0)
	# The ray: thin line while it aims, bright bar when it fires
	if e.ai == e.AI.WINDUP:
		var k = _k(e)
		var locked: bool = e._t >= float(e.data.windup) * 0.65
		var col = Color(1.0, 0.3, 0.15, 0.75) if locked else Color(accent, 0.2 + 0.4 * k)
		e.draw_line(c, c + dirv * e.RAY_LENGTH, col, 4.0 if locked else 2.0)
		e.draw_circle(c, 24.0 + 12.0 * k, Color(accent, 0.3 * k))
	elif e.ai == e.AI.ATTACK:
		var fade = clampf(1.0 - e._t / maxf(float(e.data.active), 0.01), 0.0, 1.0)
		e.draw_line(c, c + dirv * e.RAY_LENGTH, Color(1.0, 0.75, 0.25, 0.4 * fade), 52.0 * fade)
		e.draw_line(c, c + dirv * e.RAY_LENGTH, Color(1.0, 0.98, 0.85, fade), 20.0 * fade)
	# Frame with sun teeth, glass inside
	for i in 10:
		var a: float = i * TAU / 10.0 + e._anim * 0.3
		var v = Vector2(cos(a), sin(a))
		_tri(e, c + v.rotated(0.18) * 24.0, c + v.rotated(-0.18) * 24.0, c + v * 35.0, accent)
	e.draw_circle(c, 26.0, body)
	e.draw_circle(c, 20.0, mask)
	e.draw_circle(c + dirv * 7.0, 8.0, Color(accent, 0.9 * mask.a))
	e.draw_circle(c + dirv * 9.0, 3.5, Color(0.15, 0.05, 0.0, mask.a))
	e.draw_line(c + Vector2(-12, -8), c + Vector2(-4, -15), Color(1, 1, 1, 0.8 * mask.a), 3.0)


# Erinnerung: a guard of old, see-through; solid only when it strikes.
static func _ghost(e: Enemy, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	var solid = 0.28 + 0.06 * sin(e._anim * 3.0)
	if e.ai == e.AI.WINDUP:
		solid = lerpf(0.28, 1.0, _k(e))
	elif e.ai in [e.AI.ATTACK, e.AI.RECOVER, e.AI.HURT] or e.stunned > 0.0:
		solid = 1.0
	elif e.ai == e.AI.DEAD:
		solid = 1.0
	var b = Color(body, body.a * solid)
	var a = Color(accent, accent.a * solid)
	var m = Color(mask, mask.a * minf(solid + 0.15, mask.a))
	# Fading robe instead of legs
	for i in 4:
		var y = -34.0 + i * 9.0
		var w = 15.0 - i * 3.0
		e.draw_line(Vector2(-w + sin(e._anim * 4.0 + i) * 3.0, y), Vector2(w + sin(e._anim * 4.0 + i) * 3.0, y), Color(b, b.a * (0.9 - i * 0.22)), 9.0)
	_quad(e, Vector2(-14 + lean, -72), Vector2(14 + lean, -72), Vector2(16, -36), Vector2(-16, -36), b)
	e.draw_line(Vector2(-12 + lean, -66), Vector2(12, -42), a, 3.0)
	var head = Vector2(lean + f * 2, -82)
	e.draw_circle(head, 11.5, m)
	# The mask has a crack and one light behind it
	e.draw_polyline(PackedVector2Array([head + Vector2(-2, -11), head + Vector2(1, -4), head + Vector2(-3, 2), head + Vector2(0, 10)]), Color(0.2, 0.25, 0.4, m.a), 2.0)
	_eye(e, head + Vector2(6 * f, -2), a, 2.4)
	var hand = Vector2(f * 22 + lean, -56)
	var tip = hand + Vector2(-f * 6, -34)
	if e.ai == e.AI.ATTACK:
		hand = Vector2(f * 36, -50)
		tip = hand + Vector2(f * 54, 10)
		e.draw_arc(Vector2(0, -44), 84.0, -1.0 if f > 0.0 else PI - 0.6, 0.6 if f > 0.0 else PI + 1.0, 14, Color(a, 0.6), 5.0)
	e.draw_line(Vector2(lean + f * 8, -66), hand, b, 6.0)
	e.draw_line(hand, tip, a, 4.0)


# Leerenbrut: lump full of eyes; its young are the same, only small.
static func _brood(e: Enemy, s: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	var sq = 1.0 + sin(e._anim * (7.0 if s > 0.8 else 13.0)) * 0.07
	if e.ai == e.AI.WINDUP:
		sq = 1.0 - 0.25 * _k(e)
	elif e.ai == e.AI.ATTACK:
		sq = 1.2
	var c = Vector2(0, -28 * sq) * s
	for i in 3:   # stubby legs
		var lx = (-16.0 + i * 16.0) * s
		e.draw_line(Vector2(lx, -12 * s), Vector2(lx + sin(e._anim * 14.0 + i * 2.0) * 5.0 * s, 0), body.darkened(0.3), 8.0 * s)
	e.draw_circle(c, 28.0 * s, body)
	e.draw_circle(c + Vector2(-f * 14, 6) * s, 20.0 * s, body.darkened(0.15))
	e.draw_circle(c + Vector2(f * 8, -14 * sq) * s, 18.0 * s, body.lightened(0.05))
	if s > 0.8:
		# The young show through its skin
		for i in 2:
			var p = c + Vector2(-10 + i * 18, 6 + sin(e._anim * 4.0 + i * 2.0) * 4.0)
			e.draw_circle(p, 10.0, Color(accent, 0.3 * body.a))
			e.draw_circle(p, 3.0, accent)
	# Mouth and eyes
	var open = 9.0 if e.ai in [e.AI.WINDUP, e.AI.ATTACK] else 4.0
	var mouth = c + Vector2(f * 17, 1) * s
	e.draw_circle(mouth, open * s, Color(0.05, 0.0, 0.05, body.a))
	for i in 3:
		_tri(e, mouth + Vector2(-6 + i * 5, -open) * s, mouth + Vector2(-2 + i * 5, -open) * s, mouth + Vector2(-4 + i * 5, -open + 6) * s, mask)
	_eye(e, c + Vector2(f * 14, -19 * sq) * s, accent, 4.0 * s)
	_eye(e, c + Vector2(f * 3, -23 * sq) * s, accent, 2.8 * s)
	_eye(e, c + Vector2(f * 22, -12 * sq) * s, accent, 2.2 * s)


# Zerrling: a figure in slices that never quite line up.
static func _glitch(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	var amp = 3.0
	if e.ai == e.AI.WINDUP:
		amp = 12.0 * (1.0 - _k(e)) + 2.0
	elif e.ai == e.AI.HURT:
		amp = 14.0
	var tick = int(e._anim * 14.0)
	var h = 82.0
	for i in 9:
		var y = -h + i * h / 9.0
		var w = 10.0
		if i >= 2:
			w = 15.0 - absf(i - 3.0) * 1.2
		var off = sin(float(tick * 7 + i * 13)) * amp + lean * (1.0 - i / 9.0)
		var col = body if i >= 2 else mask
		# Colour fringes left and right
		e.draw_rect(Rect2(off - w - 3, y + bob, 4, 8.0), Color(accent, 0.7 * body.a))
		e.draw_rect(Rect2(off + w - 1, y + bob, 4, 8.0), Color(1.0, 0.2, 0.5, 0.7 * body.a))
		if i >= 6:
			# Legs: two blocks
			e.draw_rect(Rect2(off - w, y + bob * 0.3, w * 0.8, 8.5), col)
			e.draw_rect(Rect2(off + w * 0.2, y + bob * 0.3, w * 0.8, 8.5), col)
		else:
			e.draw_rect(Rect2(off - w, y + bob, w * 2.0, 8.5), col)
	_eye(e, Vector2(f * 4 + lean, -h + 9 + bob), accent, 2.6)
	# Arm: broken into blocks
	var reach = 58.0 if e.ai == e.AI.ATTACK else 22.0
	for i in 5:
		var k = (i + 1) / 5.0
		var p = Vector2(f * (10 + reach * k) + lean, -52 + bob + sin(float(tick * 3 + i * 5)) * amp * 0.5)
		e.draw_rect(Rect2(p - Vector2(6, 4), Vector2(11, 7)), accent if i == 4 else body.lightened(0.1))


# Flutschlinger: anemone of black water with one long catching arm.
static func _grabber(e: Enemy, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	# Puddle and body
	e.draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.2) * (1.15 if e.elite else 1.0))
	e.draw_circle(Vector2.ZERO, 54.0, Color(body, 0.7 * body.a))
	e.draw_arc(Vector2.ZERO, 50.0 + sin(e._anim * 3.0) * 4.0, 0, TAU, 24, Color(accent, 0.4 * body.a), 4.0)
	e.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * (1.15 if e.elite else 1.0))
	_quad(e, Vector2(-24, -34), Vector2(24, -34), Vector2(36, 0), Vector2(-36, 0), body)
	e.draw_circle(Vector2(0, -34), 24.0, body)
	# Crown of short arms
	for i in 7:
		var x = -24.0 + i * 8.0
		var sway = sin(e._anim * 3.0 + i * 0.8) * 7.0
		e.draw_polyline(PackedVector2Array([Vector2(x, -46), Vector2(x * 1.2 + sway * 0.5, -60), Vector2(x * 1.4 + sway, -74 + absf(i - 3.0) * 4.0)]), body.lightened(0.12), 5.0)
		e.draw_circle(Vector2(x * 1.4 + sway, -74 + absf(i - 3.0) * 4.0), 3.5, accent)
	# One eye, ring of teeth
	e.draw_circle(Vector2(f * 6, -34), 11.0, mask)
	e.draw_circle(Vector2(f * 9, -34), 5.0, Color(0.0, 0.1, 0.15, mask.a))
	# The catching arm
	var reach = 0.0
	var target = Vector2(f * float(e.data.attack_range), -44)
	if e.ai == e.AI.WINDUP:
		reach = 0.12 + 0.05 * sin(e._anim * 30.0)
		e.draw_line(Vector2(f * 30, -44), target, Color(1.0, 0.3, 0.3, 0.15 + 0.4 * _k(e)), 3.0)
	elif e.ai == e.AI.ATTACK:
		reach = 1.0
		var holds: bool = e._grab != null or (e.net_puppet and e._t > 0.35)
		if holds and is_instance_valid(e.player):
			target = e.player.global_position + Vector2(0, -46) - e.global_position
		else:
			reach = sin(clampf(e._t / 0.35, 0.0, 1.0) * PI)
	if reach > 0.0:
		var from = Vector2(f * 20, -40)
		var pts = PackedVector2Array()
		for i in 11:
			var k = i / 10.0
			pts.append(from.lerp(from.lerp(target, reach), k) + Vector2(0, sin(k * 9.0 + e._anim * 12.0) * 7.0 * sin(k * PI)))
		e.draw_polyline(pts, body.lightened(0.15), 11.0)
		e.draw_polyline(pts, Color(accent, 0.7 * body.a), 3.0)
		e.draw_arc(pts[10], 13.0, e._anim * 6.0, e._anim * 6.0 + 4.5, 12, accent, 5.0)


# Glasbulle: bull of molten desert glass, see-through edges.
static func _glassbull(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	var b = Color(body, 0.75 * body.a)
	var gait = sin(e._anim * (24.0 if e.ai == e.AI.ATTACK else 9.0)) * 9.0
	if e.ai == e.AI.WINDUP:
		gait = 0.0
		lean = -f * (8.0 + sin(e._anim * 40.0) * 2.0)
	for i in 4:
		var x = -f * (28 - i * 18)
		var g = gait * (1.0 if i % 2 == 0 else -1.0)
		_tri(e, Vector2(x - 7, -36), Vector2(x + 7, -36), Vector2(x + g, 0), body.darkened(0.2))
	# Faceted hull
	var p = [Vector2(-f * 42, -50), Vector2(-f * 24, -74 + bob), Vector2(f * 8, -88 + bob), Vector2(f * 34, -76 + bob), Vector2(f * 36, -42), Vector2(-f * 4, -28), Vector2(-f * 34, -30)]
	var mid = Vector2(-f * 2 + lean, -56)
	for i in p.size():
		var q: Vector2 = p[(i + 1) % p.size()]
		_tri(e, mid, p[i] + Vector2(lean, 0), q + Vector2(lean, 0), b.lightened(0.1 * (i % 3)))
		e.draw_line(p[i] + Vector2(lean, 0), q + Vector2(lean, 0), Color(mask, 0.8 * mask.a), 2.0)
		e.draw_line(mid, p[i] + Vector2(lean, 0), Color(mask, 0.35 * mask.a), 1.5)
	# Glow of the heat inside
	var heat = 0.35
	if e.ai == e.AI.WINDUP:
		heat = 0.35 + 0.5 * _k(e)
	e.draw_circle(mid, 15.0, Color(accent, heat * body.a))
	e.draw_circle(mid, 7.0, Color(1.0, 0.95, 0.7, heat * body.a))
	# Head low, two horns
	var head = Vector2(f * 44 + lean, -60 + (8 if e.ai in [e.AI.WINDUP, e.AI.ATTACK] else 0) + bob)
	_quad(e, head + Vector2(-f * 14, -14), head + Vector2(f * 6, -10), head + Vector2(f * 13, 12), head + Vector2(-f * 8, 14), body)
	for i in 2:
		_tri(e, head + Vector2(-f * (8 - i * 8), -12), head + Vector2(f * i * 8, -10), head + Vector2(f * (22 + i * 6), -30 + i * 6), mask)
	_eye(e, head + Vector2(f * 3, -2), accent, 3.0)


# Erinnerungsdieb: hooded sneak, sack on the back once it has loot.
static func _thief(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	var loot: bool = e._carry > 0.0
	if loot:
		lean = f * 9.0
	_legs(e, -28.0, 9.0, 6.0, body.darkened(0.3))
	_quad(e, Vector2(-10 + lean, -56 + bob), Vector2(11 + lean, -56 + bob), Vector2(9, -24), Vector2(-11, -24), body)
	# Scarf
	for i in 3:
		e.draw_line(Vector2(lean - f * (6 + i * 9), -56 + bob + sin(e._anim * 10.0 + i) * 3.0), Vector2(lean - f * (15 + i * 9), -56 + bob + sin(e._anim * 10.0 + i + 1.0) * 3.0), accent.darkened(0.35), 5.0 - i)
	var head = Vector2(lean + f * 4, -64 + bob)
	_tri(e, head + Vector2(-f * 14, 8), head + Vector2(f * 10, 8), head + Vector2(-f * 6, -18), body.lightened(0.1))
	e.draw_circle(head, 9.5, body.lightened(0.1))
	e.draw_circle(head + Vector2(f * 3, 1), 7.0, mask)
	_eye(e, head + Vector2(f * 6, 0), Color(0.1, 0.1, 0.1, mask.a), 2.0)
	if loot:
		# The sack glows with the stolen energy
		var s = Vector2(lean - f * 18, -48 + bob)
		e.draw_circle(s, 24.0 + sin(e._anim * 8.0) * 3.0, Color(accent, 0.25))
		e.draw_circle(s, 16.0, Color(0.5, 0.38, 0.22, mask.a))
		e.draw_circle(s, 8.0, accent)
		e.draw_line(s, Vector2(lean + f * 8, -50 + bob), Color(0.4, 0.3, 0.18, mask.a), 4.0)
	else:
		var hand = Vector2(f * (38 if e.ai == e.AI.ATTACK else 16) + lean, -40 + bob)
		e.draw_line(Vector2(lean + f * 4, -50 + bob), hand, body, 5.5)
		_tri(e, hand + Vector2(0, -3), hand + Vector2(0, 3), hand + Vector2(f * 18, -1), Color(0.85, 0.9, 0.95, mask.a))


# Leerenritter: black plate, tower shield, greatsword of void.
static func _knight(e: Enemy, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var f: float = e.facing
	var attacking: bool = e.ai in [e.AI.WINDUP, e.AI.ATTACK]
	# Cape of void
	for i in 4:
		var sway: float = sin(e._anim * 3.0 + i) * 6.0
		_tri(e, Vector2(-f * 10 + lean, -98 + bob), Vector2(-f * (22 + i * 4) + lean, -92 + bob + i * 8), Vector2(-f * (34 + i * 5) + sway, -6 - i * 8), Color(accent.darkened(0.55), 0.8 * body.a))
	_legs(e, -50.0, 14.0, 15.0, body.darkened(0.2))
	for s in [-1.0, 1.0]:
		e.draw_circle(Vector2(s * 9.0, -34), 7.0, mask.darkened(0.35))
	_quad(e, Vector2(-26 + lean, -100 + bob), Vector2(26 + lean, -100 + bob), Vector2(19, -46), Vector2(-19, -46), body)
	# The void shows through the plate
	e.draw_polyline(PackedVector2Array([Vector2(-8 + lean, -94 + bob), Vector2(2 + lean, -80 + bob), Vector2(-5 + lean, -68 + bob), Vector2(5, -50)]), accent, 3.5)
	for s in [-1.0, 1.0]:
		var sh = Vector2(s * 27 + lean, -98 + bob)
		e.draw_circle(sh, 13.0, mask.darkened(0.3))
		_tri(e, sh + Vector2(-7, -8), sh + Vector2(7, -8), sh + Vector2(s * 9, -27), mask.darkened(0.15))
	var head = Vector2(lean + 3 * f, -112 + bob)
	_quad(e, head + Vector2(-12, -13), head + Vector2(12, -13), head + Vector2(10, 13), head + Vector2(-10, 13), mask.darkened(0.25))
	e.draw_line(head + Vector2(-2 * f, -2), head + Vector2(12 * f, -2), Color(0.02, 0, 0.05, mask.a), 6.0)
	_eye(e, head + Vector2(6 * f, -2), accent, 2.8)
	for s in [-1.0, 1.0]:
		_tri(e, head + Vector2(s * 7, -12), head + Vector2(s * 13, -6), head + Vector2(s * 19, -30), mask.darkened(0.15))
	# Sword
	var hand = Vector2(-f * 24 + lean, -66 + bob)
	var dirv = Vector2(-f * 0.35, -0.94)
	if attacking and e._move != 1:
		if e.ai == e.AI.WINDUP:
			dirv = Vector2(-f * 0.75, -0.66)
		else:
			hand = Vector2(f * 34, -60)
			dirv = Vector2(f * 0.97, 0.22)
			e.draw_arc(Vector2(0, -56), 140.0, -1.1 if f > 0.0 else PI - 0.4, 0.4 if f > 0.0 else PI + 1.1, 18, Color(accent, 0.55), 9.0)
	e.draw_line(Vector2(-f * 20 + lean, -92 + bob), hand, body.lightened(0.08), 11.0)
	var side = dirv.orthogonal()
	_quad(e, hand + dirv * 10.0 + side * 7.0, hand + dirv * 10.0 - side * 7.0, hand + dirv * 92.0 - side * 4.0, hand + dirv * 92.0 + side * 4.0, body.lightened(0.18))
	_tri(e, hand + dirv * 92.0 + side * 4.0, hand + dirv * 92.0 - side * 4.0, hand + dirv * 106.0, body.lightened(0.18))
	e.draw_line(hand + dirv * 12.0, hand + dirv * 96.0, accent, 3.0)
	e.draw_line(hand + side * 14.0 + dirv * 9.0, hand - side * 14.0 + dirv * 9.0, mask.darkened(0.2), 5.0)
	# Tower shield: in front while it guards or rushes
	if not attacking or e._move == 1:
		var sx = f * (30 + (12 if e.ai == e.AI.ATTACK else 0)) + lean
		var low = 0.0 if e.ai != e.AI.RECOVER else 16.0
		_quad(e, Vector2(sx - 11, -98 + low), Vector2(sx + 11, -98 + low), Vector2(sx + 9, -26 + low), Vector2(sx - 9, -26 + low), mask.darkened(0.45))
		_tri(e, Vector2(sx - 9, -26 + low), Vector2(sx + 9, -26 + low), Vector2(sx, -12 + low), mask.darkened(0.45))
		e.draw_line(Vector2(sx, -92 + low), Vector2(sx, -20 + low), accent, 3.0)
		e.draw_circle(Vector2(sx, -64 + low), 7.0, accent)


# ---------------------------------------------------------------------------
# Basic types (stages 1-4) and boss helpers
# ---------------------------------------------------------------------------

## Glowing eye: a soft halo plus a bright core (reads well when small).
static func _eye(e: Enemy, p: Vector2, c: Color, r := 3.0) -> void:
	e.draw_circle(p, r * 2.2, Color(c, 0.25 * c.a))
	e.draw_circle(p, r, c)


static func _lancer(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(e._anim * 11.0) * 7.0 if e.ai == Enemy.AI.CHASE else 0.0
	e.draw_line(Vector2(-6, -36), Vector2(-9 + step, 0), body, 8.0)
	e.draw_line(Vector2(6, -36), Vector2(9 - step, 0), body, 8.0)
	e.draw_colored_polygon(PackedVector2Array([
		Vector2(-14 + lean, -74 + bob), Vector2(14 + lean, -74 + bob), Vector2(12, -34), Vector2(-12, -34),
	]), body)
	# Shoulder plate
	e.draw_colored_polygon(PackedVector2Array([Vector2(-18 + lean, -74 + bob), Vector2(2 + lean, -78 + bob), Vector2(-4 + lean, -62 + bob)]), accent.darkened(0.3))
	# Spear: pulled back in the windup, thrust out in the attack
	var reach := -30.0 if e.ai == Enemy.AI.WINDUP else (60.0 if e.ai == Enemy.AI.ATTACK else 10.0)
	var grip := Vector2(lean + 10 * f, -56 + bob)
	var tail := grip + Vector2(-f * 60.0 + f * reach, 4)
	var tip := grip + Vector2(f * (80.0 + reach), -6)
	e.draw_line(tail, tip, Color(0.45, 0.32, 0.2, body.a), 4.0)
	e.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -6), tip + Vector2(f * 22, 0), tip + Vector2(0, 6)]), accent)
	# Helmet with crest and visor slit
	var head := Vector2(lean + 2 * f, -86 + bob)
	e.draw_circle(head, 12.0, mask)
	e.draw_colored_polygon(PackedVector2Array([head + Vector2(-12, -6), head + Vector2(12, -6), head + Vector2(8, -16), head + Vector2(-8, -16)]), accent.darkened(0.2))
	e.draw_line(head + Vector2(-f * 4, -16), head + Vector2(-f * 18, -26), Color(0.85, 0.25, 0.25, body.a), 4.0)
	_eye(e, head + Vector2(5 * f, -1), Color(1.0, 0.35, 0.3, mask.a), 2.2)


static func _leaper(e: Enemy, f: float, body: Color, accent: Color, mask: Color) -> void:
	var air := not e._floor()
	var crouch := 8.0 if e.ai == Enemy.AI.WINDUP else 0.0
	var stretch := 10.0 if air else 0.0
	var run := sin(e._anim * 16.0) * 6.0 if e.ai == Enemy.AI.CHASE and not air else 0.0
	var c := Vector2(0, -30 + crouch)
	# Legs (four, splayed in the air)
	for i in 2:
		var x := -12.0 + i * 24.0
		var leg_end := Vector2(x + (run if i == 0 else -run) + (f * 8.0 if air else 0.0), 0)
		e.draw_line(c + Vector2(x * 0.6, 6), leg_end + Vector2(-f * stretch, 0), body, 6.0)
	# Body
	e.draw_set_transform(c, 0.0, Vector2(1.0 + stretch * 0.03, 0.75))
	e.draw_circle(Vector2.ZERO, 22.0, body)
	e.draw_set_transform(Vector2.ZERO)
	# Tail
	e.draw_line(c + Vector2(-f * 18, -2), c + Vector2(-f * 40, -18 + sin(e._anim * 8.0) * 6.0), body, 4.0)
	# Mask head with long horns
	var head := c + Vector2(f * 22, -10 - crouch * 0.5)
	e.draw_circle(head, 11.0, mask)
	e.draw_line(head + Vector2(-f * 2, -8), head + Vector2(-f * 16, -26), mask, 3.0)
	e.draw_line(head + Vector2(f * 3, -8), head + Vector2(-f * 4, -28), mask, 3.0)
	_eye(e, head + Vector2(f * 4, -1), Color(accent, mask.a), 2.5)
	# Rift glow on the back
	e.draw_circle(c + Vector2(0, -10), 5.0 + sin(e._anim * 9.0), Color(accent, 0.6 * body.a))


static func _golem(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(e._anim * 5.0) * 6.0 if e.ai == Enemy.AI.CHASE else 0.0
	var raise := -40.0 if e.ai == Enemy.AI.WINDUP else (20.0 if e.ai == Enemy.AI.ATTACK else 0.0)
	var dark := body.darkened(0.25)
	# Legs: stone pillars
	e.draw_rect(Rect2(-34 + step * 0.5, -40, 24, 40), dark)
	e.draw_rect(Rect2(10 - step * 0.5, -40, 24, 40), dark)
	# Torso: stacked boulders
	e.draw_colored_polygon(PackedVector2Array([
		Vector2(-44 + lean, -112 + bob), Vector2(40 + lean, -118 + bob), Vector2(46, -40), Vector2(-46, -36),
	]), body)
	e.draw_colored_polygon(PackedVector2Array([Vector2(-30 + lean, -112 + bob), Vector2(0 + lean, -126 + bob), Vector2(26 + lean, -114 + bob)]), dark)
	# Glowing cracks
	var glow := Color(accent, (0.6 + 0.3 * sin(e._anim * 4.0)) * body.a)
	e.draw_polyline(PackedVector2Array([Vector2(-20 + lean, -100 + bob), Vector2(-6 + lean, -80 + bob), Vector2(-14, -60), Vector2(4, -44)]), glow, 3.0)
	e.draw_polyline(PackedVector2Array([Vector2(22 + lean, -104 + bob), Vector2(12 + lean, -84 + bob), Vector2(24, -64)]), glow, 3.0)
	# Arms: huge fists, raised in the windup, slammed down in the attack
	for side in [-1.0, 1.0]:
		var sh := Vector2(side * 44 + lean, -100 + bob)
		var fist := sh + Vector2(side * 14 + f * 10, 50 + raise)
		e.draw_line(sh, fist, dark, 18.0)
		e.draw_circle(fist, 16.0, body)
	# Small mask head sunk between the shoulders
	var head := Vector2(lean + f * 8, -124 + bob)
	e.draw_circle(head, 12.0, mask)
	_eye(e, head + Vector2(f * 4, -1), glow, 3.0)


static func _wisp(e: Enemy, f: float, body: Color, accent: Color, mask: Color) -> void:
	var c := Vector2(0, -14)
	var pulse := 1.0 + 0.15 * sin(e._anim * 10.0) + (0.4 * clampf(e._t / e.data.windup, 0.0, 1.0) if e.ai == Enemy.AI.WINDUP else 0.0)
	# Flame tail opposite to the movement
	var back := -e.velocity.normalized() if e.velocity.length() > 20.0 else Vector2(0, 1)
	for i in 4:
		e.draw_circle(c + back * (8.0 + i * 7.0), (11.0 - i * 2.2) * pulse, Color(accent, (0.45 - i * 0.1) * body.a))
	e.draw_circle(c, 16.0 * pulse, Color(accent, 0.25 * body.a))
	e.draw_circle(c, 11.0 * pulse, Color(body.lightened(0.3), body.a))
	# Tiny mask face
	e.draw_circle(c + Vector2(f * 2, 0), 7.0, mask)
	e.draw_circle(c + Vector2(f * 2 - 2.5, -1), 1.6, Color(0, 0, 0, mask.a))
	e.draw_circle(c + Vector2(f * 2 + 2.5, -1), 1.6, Color(0, 0, 0, mask.a))


static func _grunt(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(e._anim * 12.0) * 8.0 if e.ai == Enemy.AI.CHASE else 0.0
	e.draw_line(Vector2(-6, -34), Vector2(-8 + step, 0), body, 9.0)
	e.draw_line(Vector2(6, -34), Vector2(8 - step, 0), body, 9.0)
	e.draw_colored_polygon(PackedVector2Array([
		Vector2(-16 + lean, -70 + bob), Vector2(16 + lean, -70 + bob), Vector2(14, -30), Vector2(-14, -30),
	]), body)
	# Claw arm
	var arm_end := Vector2(lean + f * (34.0 if e.ai == Enemy.AI.ATTACK else 18.0), -52 + bob)
	e.draw_line(Vector2(lean + 6 * f, -62 + bob), arm_end, body, 7.0)
	for i in 3:
		e.draw_line(arm_end, arm_end + Vector2(f * 10, -6 + i * 6), accent, 2.5)
	# Bone mask with red eye slits
	var head := Vector2(lean + 2 * f, -80 + bob)
	e.draw_circle(head, 13.0, mask)
	e.draw_line(head + Vector2(2 * f, -3), head + Vector2(9 * f, -4), accent, 3.0)
	_eye(e, head + Vector2(6 * f, -3.5), Color(accent, 0.8 * mask.a), 2.0)
	e.draw_line(head + Vector2(-3 * f, 5), head + Vector2(9 * f, 5), Color(0.2, 0.2, 0.2, mask.a), 2.0)


static func _archer(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(e._anim * 12.0) * 7.0 if e.ai == Enemy.AI.CHASE else 0.0
	e.draw_line(Vector2(-5, -32), Vector2(-7 + step, 0), body, 7.0)
	e.draw_line(Vector2(5, -32), Vector2(7 - step, 0), body, 7.0)
	# Hooded cloak
	e.draw_colored_polygon(PackedVector2Array([
		Vector2(lean, -90 + bob), Vector2(15 + lean, -70 + bob), Vector2(17, -28), Vector2(-17, -28), Vector2(-15 + lean, -70 + bob),
	]), body)
	# Scarf
	e.draw_line(Vector2(lean - 10 * f, -68 + bob), Vector2(lean - 30 * f, -62 + bob + sin(e._anim * 8.0) * 4.0), accent, 4.0)
	# Face slit
	e.draw_line(Vector2(lean - 2 * f, -74 + bob), Vector2(lean + 10 * f, -74 + bob), mask, 4.0)
	e.draw_circle(Vector2(lean + 7 * f, -74 + bob), 1.5, accent)
	# Throwing arm (raised while winding up)
	var raise := -20.0 if e.ai == Enemy.AI.WINDUP else 0.0
	e.draw_line(Vector2(lean + 6 * f, -60 + bob), Vector2(lean + 22 * f, -54 + bob + raise), body, 5.0)
	if e.ai == Enemy.AI.WINDUP:
		e.draw_circle(Vector2(lean + 24 * f, -56 + bob + raise), 6.0, Color(accent, 0.8))


static func _brute(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(e._anim * 6.0) * 6.0 if e.ai == Enemy.AI.CHASE else 0.0
	e.draw_line(Vector2(-14, -40), Vector2(-16 + step, 0), body.darkened(0.3), 16.0)
	e.draw_line(Vector2(14, -40), Vector2(16 - step, 0), body.darkened(0.3), 16.0)
	# Big coat with white trim
	e.draw_colored_polygon(PackedVector2Array([
		Vector2(-34 + lean, -96 + bob), Vector2(34 + lean, -96 + bob), Vector2(30, -36), Vector2(-30, -36),
	]), body)
	e.draw_line(Vector2(-30, -38), Vector2(30, -38), accent, 4.0)
	e.draw_line(Vector2(lean, -96 + bob), Vector2(0, -38), accent, 3.0)
	# Head + cap
	var head := Vector2(lean + 4 * f, -106 + bob)
	e.draw_circle(head, 14.0, mask)
	e.draw_rect(Rect2(head + Vector2(-16, -16), Vector2(32, 8)), accent)
	e.draw_circle(head + Vector2(6 * f, -2), 2.0, Color(0.1, 0.1, 0.1, mask.a))
	# Giant fist (raised high during windup, slammed down on attack)
	var fist := Vector2(lean + 40 * f, -70 + bob)
	if e.ai == Enemy.AI.WINDUP:
		fist = Vector2(lean + 20 * f, -130)
	elif e.ai == Enemy.AI.ATTACK:
		fist = Vector2(lean + 70 * f, -30)
	e.draw_line(Vector2(lean + 24 * f, -88 + bob), fist, body, 12.0)
	e.draw_circle(fist, 13.0, mask)



static func _flyer(e: Enemy, f: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	# Bat-like hollow: round body, flapping wings, bone mask, tail
	var flap := sin(e._anim * (22.0 if e.ai == Enemy.AI.ATTACK else 12.0))
	var c := Vector2(lean, -22)
	for side in [-1.0, 1.0]:
		var tip := c + Vector2(side * 46.0, -16.0 - flap * 18.0)
		e.draw_colored_polygon(PackedVector2Array([
			c + Vector2(side * 8, -6), tip, c + Vector2(side * 34, 4 - flap * 6), c + Vector2(side * 20, 10), c + Vector2(side * 6, 6),
		]), body.lightened(0.1))
		e.draw_line(c + Vector2(side * 8, -6), tip, accent, 2.0)
	e.draw_circle(c, 15.0, body)
	e.draw_line(c + Vector2(-f * 12, 6), c + Vector2(-f * 28, 18 + sin(e._anim * 6.0) * 4.0), body, 3.0)
	e.draw_circle(c + Vector2(8 * f, -4), 9.0, mask)
	e.draw_line(c + Vector2(8 * f, -6), c + Vector2(15 * f, -7), accent, 2.5)
	if e.ai == Enemy.AI.ATTACK:
		e.draw_line(c, c - e.velocity.normalized() * 40.0, Color(accent, 0.4), 8.0)


static func _shield(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, _mask: Color) -> void:
	var step := sin(e._anim * 8.0) * 6.0 if e.ai == Enemy.AI.CHASE else 0.0
	e.draw_line(Vector2(-8, -36), Vector2(-10 + step, 0), body.darkened(0.3), 11.0)
	e.draw_line(Vector2(8, -36), Vector2(10 - step, 0), body.darkened(0.3), 11.0)
	# Armored torso + helmet with crest
	e.draw_rect(Rect2(Vector2(-18 + lean, -78 + bob), Vector2(36, 44)), body)
	e.draw_line(Vector2(-18 + lean, -60 + bob), Vector2(18 + lean, -60 + bob), accent, 3.0)
	var head := Vector2(lean + 2 * f, -88 + bob)
	e.draw_circle(head, 12.0, body.lightened(0.25))
	e.draw_rect(Rect2(head + Vector2(-2 + 5 * f, -4), Vector2(9, 3)), Color(0.05, 0.05, 0.05, body.a))
	e.draw_colored_polygon(PackedVector2Array([head + Vector2(-4, -10), head + Vector2(4, -10), head + Vector2(-f * 14, -24)]), accent)
	# Big tower shield in front (pushed forward on attack)
	var push := 18.0 if e.ai == Enemy.AI.ATTACK else (-6.0 if e.ai == Enemy.AI.WINDUP else 0.0)
	var sx := lean + f * (22.0 + push)
	var sh := Rect2(Vector2(sx - 8, -92 + bob), Vector2(16, 84))
	e.draw_rect(sh, accent.darkened(0.2))
	e.draw_rect(sh.grow(-3), body.lightened(0.15))
	e.draw_circle(sh.get_center(), 6.0, accent)


static func _bomber(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	var step := sin(e._anim * 10.0) * 7.0 if e.ai == Enemy.AI.CHASE else 0.0
	e.draw_line(Vector2(-6, -32), Vector2(-8 + step, 0), Color(0.2, 0.2, 0.3, body.a), 8.0)
	e.draw_line(Vector2(6, -32), Vector2(8 - step, 0), Color(0.2, 0.2, 0.3, body.a), 8.0)
	# Round belly in a striped shirt
	e.draw_circle(Vector2(lean, -50 + bob), 22.0, Color(0.9, 0.9, 0.95, body.a))
	for i in 3:
		e.draw_line(Vector2(lean - 20, -60 + i * 10 + bob), Vector2(lean + 20, -60 + i * 10 + bob), Color(0.2, 0.3, 0.6, body.a), 3.0)
	var head := Vector2(lean + 3 * f, -80 + bob)
	e.draw_circle(head, 12.0, mask)
	# Bandana + eye patch
	e.draw_rect(Rect2(head + Vector2(-13, -12), Vector2(26, 7)), accent)
	e.draw_circle(head + Vector2(5 * f, -1), 3.5, Color(0.05, 0.05, 0.05, body.a))
	# Bomb in hand with a burning fuse while winding up
	var hand := Vector2(lean + 22 * f, -58 + bob + (-28.0 if e.ai == Enemy.AI.WINDUP else 0.0))
	e.draw_line(Vector2(lean + 10 * f, -60 + bob), hand, body, 6.0)
	if e.ai != Enemy.AI.RECOVER:
		e.draw_circle(hand + Vector2(0, -6), 9.0, Color(0.12, 0.12, 0.14, body.a))
		var spark := 0.6 + 0.4 * sin(e._anim * 30.0)
		e.draw_circle(hand + Vector2(4 * f, -17), 3.0 * spark + 1.0, Color(1.0, 0.7, 0.2, body.a))


static func _assassin(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	# Flicker while vanishing
	if e.ai == Enemy.AI.WINDUP and int(e._anim * 30.0) % 2 == 0:
		return
	var step := sin(e._anim * 16.0) * 9.0 if e.ai == Enemy.AI.CHASE else 0.0
	e.draw_line(Vector2(-4, -30), Vector2(-8 + step, 0), body, 6.0)
	e.draw_line(Vector2(4, -30), Vector2(8 - step, 0), body, 6.0)
	e.draw_colored_polygon(PackedVector2Array([
		Vector2(-11 + lean, -64 + bob), Vector2(11 + lean, -64 + bob), Vector2(9, -28), Vector2(-9, -28),
	]), body)
	# Grey vest + animal mask
	e.draw_line(Vector2(-10 + lean, -50 + bob), Vector2(10 + lean, -50 + bob), accent, 5.0)
	var head := Vector2(lean + 2 * f, -73 + bob)
	e.draw_circle(head, 10.0, mask)
	e.draw_line(head + Vector2(-2 * f, -6), head + Vector2(6 * f, -2), Color(0.8, 0.1, 0.15, body.a), 2.0)
	e.draw_line(head + Vector2(-2 * f, 2), head + Vector2(6 * f, -1), Color(0.8, 0.1, 0.15, body.a), 2.0)
	# Short blade (reverse grip), slash arc while cutting
	var hand := Vector2(lean + 14 * f, -50 + bob)
	e.draw_line(hand, hand + Vector2(f * 6, 22), Color(0.85, 0.88, 0.95, body.a), 3.0)
	if e.ai == Enemy.AI.ATTACK and e._t > 0.2:
		e.draw_arc(hand, 46.0, -1.2 if f > 0 else PI - 1.2, 0.8 if f > 0 else PI - 0.8, 12, Color(0.85, 0.9, 1.0, 0.7), 6.0)


static func _shaman(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, mask: Color) -> void:
	# Long robe, tall hat, staff with a glowing spirit orb
	e.draw_colored_polygon(PackedVector2Array([
		Vector2(-10 + lean, -72 + bob), Vector2(10 + lean, -72 + bob), Vector2(20, 0), Vector2(-20, 0),
	]), body)
	e.draw_line(Vector2(lean, -72 + bob), Vector2(0, 0), accent.darkened(0.3), 2.0)
	var head := Vector2(lean + 2 * f, -80 + bob)
	e.draw_circle(head, 10.0, mask)
	e.draw_colored_polygon(PackedVector2Array([head + Vector2(-12, -6), head + Vector2(12, -6), head + Vector2(-f * 4, -34)]), body.darkened(0.2))
	e.draw_circle(head + Vector2(4 * f, 0), 2.0, accent)
	var staff_top := Vector2(lean + 18 * f, -104 + bob)
	e.draw_line(Vector2(lean + 18 * f, 0), staff_top, Color(0.45, 0.3, 0.18, body.a), 4.0)
	var glow := 0.5 + 0.5 * sin(e._anim * 5.0)
	if e.ai == Enemy.AI.WINDUP:
		glow = 1.0
		e.draw_circle(staff_top, 18.0 + 10.0 * clampf(e._t / e.data.windup, 0.0, 1.0), Color(accent, 0.25))
	e.draw_circle(staff_top, 7.0 + glow * 2.0, Color(accent, 0.9))


static func _charger(e: Enemy, f: float, bob: float, lean: float, body: Color, accent: Color, _mask: Color) -> void:
	# Bull-man: huge shoulders, horns, head lowered when charging
	var step := sin(e._anim * (18.0 if e.ai == Enemy.AI.ATTACK else 7.0)) * 8.0 if e.ai in [Enemy.AI.CHASE, Enemy.AI.ATTACK] else 0.0
	e.draw_line(Vector2(-16, -38), Vector2(-18 + step, 0), body.darkened(0.3), 15.0)
	e.draw_line(Vector2(16, -38), Vector2(18 - step, 0), body.darkened(0.3), 15.0)
	var low := 18.0 if e.ai in [Enemy.AI.WINDUP, Enemy.AI.ATTACK] else 0.0
	e.draw_colored_polygon(PackedVector2Array([
		Vector2(-38 + lean, -88 + bob + low * 0.4), Vector2(36 + lean, -92 + bob + low * 0.4), Vector2(28, -34), Vector2(-28, -34),
	]), body)
	e.draw_line(Vector2(-26, -36), Vector2(26, -36), Color(0.15, 0.1, 0.08, body.a), 6.0)
	var head := Vector2(lean + 36 * f, -82 + bob + low)
	e.draw_circle(head, 17.0, body.lightened(0.1))
	e.draw_circle(head + Vector2(8 * f, 6), 7.0, body.lightened(0.3))     # snout
	e.draw_circle(head + Vector2(4 * f, -5), 2.5, Color(1.0, 0.2, 0.1, body.a))
	for side in [-1.0, 1.0]:
		e.draw_polyline(PackedVector2Array([head + Vector2(side * 10, -10), head + Vector2(side * 24, -18), head + Vector2(side * 26 + f * 6, -34)]), accent, 5.0)
	if e.ai == Enemy.AI.WINDUP:
		# Stamping dust
		for i in 3:
			e.draw_circle(Vector2(-f * (20 + i * 14), -4 - fmod(e._anim * 40.0 + i * 9, 16.0)), 6.0 - i, Color(0.8, 0.7, 0.5, 0.4))

# Sonnenkugel (boss helper): a small sun with flickering rays.
static func _sunorb(e: Enemy, body: Color, accent: Color, mask: Color, alpha: float) -> void:
	var c := Vector2(0, -e.data.size.y * 0.5)
	for i in 8:
		var ang := e._anim * 1.4 + i * TAU / 8.0
		e.draw_line(c + Vector2(cos(ang), sin(ang)) * 20.0, c + Vector2(cos(ang), sin(ang)) * (32.0 + sin(e._anim * 6.0 + i) * 5.0), Color(accent, 0.8 * alpha), 3.0)
	e.draw_circle(c, 22.0, Color(accent, 0.35 * alpha))
	e.draw_circle(c, 16.0, body)
	e.draw_circle(c, 8.0, mask)


# Maskensplitter (boss helper): a spinning shard of a mask with one eye.
static func _shard(e: Enemy, accent: Color, mask: Color) -> void:
	var c := Vector2(0, -e.data.size.y * 0.5 + sin(e._anim * 5.0) * 3.0)
	var rot := e._anim * 2.0 if e.ai != Enemy.AI.ATTACK else e._anim * 14.0
	var d0 := Vector2(cos(rot), sin(rot)) * 22.0
	e.draw_colored_polygon(PackedVector2Array([c + d0, c + d0.orthogonal() * 0.5, c - d0 * 0.7]), mask)
	e.draw_colored_polygon(PackedVector2Array([c + d0, c - d0.orthogonal() * 0.45, c - d0 * 0.7]), mask.darkened(0.15))
	_eye(e, c, accent, 3.0)
