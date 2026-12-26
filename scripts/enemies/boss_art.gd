extends RefCounted
## How every boss looks. Static functions that draw on the boss node `b`
## itself (called from Boss._draw); feet at the origin, `f` = facing,
## `a` = alpha, `white` = hit flash.
##
## "rig" is a humanoid built from BossData `look`:
##   bulk     width factor
##   body / trim / skin / hair   colors
##   head     hair, sun, bald, helmet, block, blank, flame
##   weapon   katana, wood, kunai, bell, stone, fists, claws, none
##   extras   sash, scarf, mustache, aura, drip, plates, wisps, fire, glass

static func draw(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	match b.kind:
		# The first five (Akt I) and Das Namenlose
		"vael":
			_vael(b, f, breathe, white, a)
		"korrag":
			_korrag(b, f, breathe, white, a)
		"sarukh":
			_sarukh(b, f, breathe, white, a)
		"ren":
			_ren(b, f, breathe, white, a)
		"nihil":
			_nihil(b, f, breathe, white, a)
		"namenlos":
			_namenlos(b, f, breathe, white, a)
		"rig":
			_rig(b, f, breathe, white, a)
		"mask":
			_mask(b, f, white, a)
		"shadow":
			_shadow(b, f, breathe, white, a)
		"throne":
			_throne(b, f, white, a)
		"blades":
			_blades(b, f, white, a)
		"flood":
			_flood(b, f, white, a)
		"sun":
			_sun(b, white, a)
		"kraken":
			_kraken(b, f, white, a)
		"moth":
			_moth(b, f, white, a)
		"rubble":
			_rubble(b, f, breathe, white, a)
		_:
			_rig(b, f, breathe, white, a)


static func _tri(b: Boss, p0: Vector2, p1: Vector2, p2: Vector2, c: Color) -> void:
	b.draw_colored_polygon(PackedVector2Array([p0, p1, p2]), c)


static func _quad(b: Boss, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, c: Color) -> void:
	_tri(b, p0, p1, p2, c)
	_tri(b, p0, p2, p3, c)


# ---------------------------------------------------------------------------
# Rig
# ---------------------------------------------------------------------------

static func _rig(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	var look: Dictionary = b.def.get("look", {})
	var sz: Vector2 = b.data.size
	var h: float = sz.y
	var w: float = sz.x * 0.5
	var bulk: float = look.get("bulk", 1.0)
	var extras: Array = look.get("extras", [])
	var body: Color = _c(look.get("body", Color(0.15, 0.15, 0.2)), white, a)
	var trim: Color = _c(look.get("trim", Color(0.9, 0.3, 0.3)), white, a)
	var skin: Color = _c(look.get("skin", Color(0.95, 0.8, 0.65)), white, a)
	var hair: Color = _c(look.get("hair", Color(0.1, 0.1, 0.12)), white, a)
	var t: float = b._anim
	var super_form: bool = b.form == "super"
	var hov := 0.0
	if b._fly:
		hov = sin(t * 3.0) * 4.0

	if "aura" in extras or super_form:
		var ac := Color(1.0, 0.85, 0.3) if not super_form else Color(0.6, 0.95, 1.0)
		for i in 3:
			b.draw_circle(Vector2(0, -h * 0.5), h * (0.5 + 0.1 * i) + sin(t * 9.0 + i) * 5.0, Color(ac, 0.14 * a / (i + 1)))
		# Sparks of light rising around the body
		for i in 7:
			var k := fmod(t * 0.7 + i * 0.29, 1.0)
			b.draw_circle(Vector2(sin(i * 2.6) * w * 1.2, -h * 1.05 * k), 4.0 * (1.0 - k) + 1.0, Color(ac, 0.8 * (1.0 - k) * a))
		if super_form:
			sun_disc(b, Vector2(-f * 4.0, -h * 0.86 + hov), 24.0, true, a)
	if "fire" in extras:
		for i in 6:
			var x := (i - 2.5) * w * 0.4
			var fh := h * (0.75 + 0.3 * sin(t * 11.0 + i * 1.3))
			_tri(b, Vector2(x - 10, 0), Vector2(x + 10, 0), Vector2(x + sin(t * 8.0 + i) * 9.0, -fh), Color(1.0, 0.5 + 0.06 * i, 0.1, 0.4 * a))
	if "wisps" in extras:
		for i in 5:
			var ang := t * 1.5 + i * TAU / 5.0
			b.draw_circle(Vector2(cos(ang) * (w + 26.0), -h * 0.5 + sin(ang * 1.3) * h * 0.4), 5.0, Color(trim, 0.5 * a))

	var hip := Vector2(0, -h * 0.36 + hov)
	var sh := Vector2(0, -h * 0.8 + breathe + hov)
	var leg_w := 9.0 * bulk + 3.0
	# Legs (a hovering boss lets them hang together)
	var spread := w * 0.45 if not b._fly else w * 0.2
	var step := sin(t * 10.0) * 6.0 if absf(b.velocity.x) > 40.0 and not b._fly else 0.0
	b.draw_line(hip + Vector2(-spread * 0.6, 0), Vector2(-spread + step, hov), body.darkened(0.25), leg_w)
	b.draw_line(hip + Vector2(spread * 0.6, 0), Vector2(spread - step, hov), body.darkened(0.25), leg_w)
	# Scarf / cape behind
	var flow: float = -f * (22.0 + absf(b.velocity.x) * 0.05)
	if "scarf" in extras:
		_quad(b, sh + Vector2(-6, 2), sh + Vector2(6, 2), sh + Vector2(flow * 2.2, 14 + sin(t * 6.0) * 6.0), sh + Vector2(flow * 2.0, 2), trim)
	# Torso: wide shoulders, narrow waist
	var shw := w * 0.95 * minf(bulk, 1.3)
	_quad(b, sh + Vector2(-shw, 0), sh + Vector2(shw, 0), hip + Vector2(w * 0.55, 0), hip + Vector2(-w * 0.55, 0), body)
	if "sash" in extras:
		b.draw_line(sh + Vector2(-shw * 0.8, 4), hip + Vector2(w * 0.5, -6), trim, 6.0)
		b.draw_line(hip + Vector2(-w * 0.55, -3), hip + Vector2(w * 0.55, -3), trim, 5.0)
	if "plates" in extras:
		# Name tablets as armor: one falls off with every bar.
		var left: int = b.bars.size() - 1 - b.bar_i
		for i in left:
			var py := lerpf(sh.y + 10.0, hip.y - 26.0, float(i) / 3.0)
			var px := (-1.0 if i % 2 == 0 else 1.0) * shw * 0.45
			b.draw_rect(Rect2(px - shw * 0.42, py, shw * 0.84, 24.0), trim.darkened(0.35))
			for k in 3:
				b.draw_line(Vector2(px - shw * 0.3, py + 6.0 + k * 6.0), Vector2(px + shw * 0.3, py + 6.0 + k * 6.0), trim, 2.0)
		if left == 0:
			b.draw_circle((sh + hip) * 0.5, 16.0 + sin(t * 8.0) * 3.0, Color(1.0, 0.9, 0.5, 0.9 * a))
	if "drip" in extras:
		for i in 4:
			var ph := fmod(t * 0.9 + i * 0.27, 1.0)
			b.draw_rect(Rect2(Vector2((i - 1.5) * w * 0.45, sh.y + (hip.y - sh.y + 60.0) * ph), Vector2(3, 8)), Color(0.5, 0.8, 0.9, 0.7 * (1.0 - ph) * a))
	if "glass" in extras:
		b.draw_line(sh + Vector2(-shw * 0.6, 6), hip + Vector2(w * 0.2, -4), Color(1, 1, 1, 0.55 * a), 2.0)
		b.draw_line(sh + Vector2(shw * 0.1, 4), hip + Vector2(w * 0.5, -20), Color(1, 1, 1, 0.35 * a), 2.0)

	# Head
	var hr := clampf(h * 0.095, 11.0, 20.0) * (1.15 if bulk > 1.4 else 1.0)
	var head := sh + Vector2(3.0 * f, -hr - 3.0)
	match String(look.get("head", "hair")):
		"helmet":
			# Diving helmet with a round window.
			b.draw_circle(head, hr * 1.25, trim.darkened(0.3))
			b.draw_circle(head + Vector2(4 * f, 0), hr * 0.7, Color(0.05, 0.1, 0.12, a))
			b.draw_circle(head + Vector2(6 * f, -1), 3.0, Color(0.7, 1.0, 0.95, a))
			b.draw_arc(head + Vector2(4 * f, 0), hr * 0.7, 0, TAU, 14, trim, 3.0)
		"block":
			b.draw_rect(Rect2(head + Vector2(-hr * 1.2, -hr), Vector2(hr * 2.4, hr * 2.0)), body.lightened(0.1))
			b.draw_rect(Rect2(head + Vector2(-hr * 0.8 + 3 * f, -3), Vector2(hr * 1.6, 5)), Color(1.0, 0.8, 0.3, a))
		"blank":
			b.draw_circle(head, hr, body)
			b.draw_arc(head, hr, 0, TAU, 16, Color(trim, 0.7 * a), 2.0)
			b.draw_circle(head + Vector2(5 * f, -1), 3.0, Color(1, 1, 1, a))
		"flame":
			b.draw_circle(head, hr, skin)
			for i in 5:
				var x := (i - 2) * hr * 0.45
				_tri(b, head + Vector2(x - 5, -hr * 0.4), head + Vector2(x + 5, -hr * 0.4), head + Vector2(x - f * 6.0 + sin(t * 12.0 + i) * 4.0, -hr * (1.6 + 0.5 * sin(t * 9.0 + i))), trim)
			b.draw_circle(head + Vector2(5 * f, -1), 2.5, Color(0.2, 0.05, 0.0, a))
		_:
			if String(look.get("head", "hair")) == "sun":
				sun_disc(b, head + Vector2(-f * 4.0, 0), hr * 1.6, true, a)
			b.draw_circle(head, hr, skin)
			match String(look.get("head", "hair")):
				"bald", "sun":
					pass
				_:
					_tri(b, head + Vector2(-hr, -2), head + Vector2(hr, -2), head + Vector2(0, -hr * 1.35), hair)
					_tri(b, head + Vector2(-f * hr, -4), head + Vector2(-f * hr * 0.3, -hr), head + Vector2(-f * (hr + 10.0), hr * 1.4 + sin(t * 4.0) * 3.0), hair)
			b.draw_line(head + Vector2(2 * f, -2), head + Vector2(hr * 0.7 * f, -3), Color(0.1, 0.1, 0.1, a), 2.5)
			if "mustache" in extras:
				_tri(b, head + Vector2(-hr * 0.7, hr * 0.35), head + Vector2(hr * 0.7, hr * 0.35), head + Vector2(0, hr * 0.7), hair.lightened(0.6))

	# Arms and weapon
	var wind: bool = b.ai == b.AI.WINDUP
	var atk: bool = b.ai == b.AI.ATTACK
	var arm_w := 7.0 * bulk + 3.0
	var hand := sh + Vector2(f * (shw + 14.0), h * 0.22)
	if wind:
		hand = sh + Vector2(-f * 8.0, -h * 0.16)
	elif atk:
		hand = sh + Vector2(f * (shw + 30.0), h * 0.1)
	var back_hand := sh + Vector2(-f * (shw + 8.0), h * 0.24)
	var weapon := String(look.get("weapon", "none"))
	if b.form == "fists":
		weapon = "fists"
	if weapon == "stone":
		# Carries the Siegelstein on the shoulder.
		back_hand = sh + Vector2(-f * shw * 0.6, -h * 0.12)
		stone(b, back_hand + Vector2(0, 14.0), a)
	b.draw_line(sh + Vector2(-f * shw * 0.9, 6), back_hand, body.darkened(0.15), arm_w)
	b.draw_circle(back_hand, arm_w * 0.7, skin)
	b.draw_line(sh + Vector2(f * shw * 0.9, 6), hand, body, arm_w)
	b.draw_circle(hand, arm_w * 0.75, skin)
	match weapon:
		"katana":
			var ang := -2.0 if wind else (0.25 if atk else -0.8)
			var dir := Vector2(cos(ang) * f, sin(ang))
			b.draw_line(hand, hand + dir * h * 0.72, Color(0.82, 0.86, 0.92, a), 5.0)
			b.draw_line(hand, hand + dir * h * 0.72, Color(trim, 0.5 * a), 2.0)
			b.draw_line(hand - dir.orthogonal() * 8.0, hand + dir.orthogonal() * 8.0, trim, 4.0)
		"wood":
			# Practice sword
			var ang := -2.0 if wind else (0.25 if atk else 0.9)
			var dir := Vector2(cos(ang) * f, sin(ang))
			b.draw_line(hand - dir * 10.0, hand + dir * h * 0.6, Color(0.62, 0.43, 0.25, a), 6.0)
			b.draw_line(hand - dir * 10.0, hand + dir * 10.0, Color(0.35, 0.22, 0.14, a), 7.0)
		"kunai":
			b.draw_line(hand, hand + Vector2(f * 20.0, 8.0), Color(0.75, 0.78, 0.85, a), 3.0)
			b.draw_line(back_hand, back_hand + Vector2(-f * 16.0, 10.0), Color(0.75, 0.78, 0.85, a), 3.0)
		"claws":
			for i in 3:
				b.draw_line(hand, hand + Vector2(f * 26.0, -8.0 + i * 8.0), Color(trim, a), 3.0)
				b.draw_line(back_hand, back_hand + Vector2(-f * 20.0, -6.0 + i * 7.0), Color(trim, 0.8 * a), 2.0)
		"bell":
			# Ship's bell on a chain; swings while he walks.
			var sw := sin(t * 3.0) * 0.4 + (1.2 * f if atk else 0.0)
			var bp := hand + Vector2(sin(sw) * 54.0, cos(sw) * 54.0)
			b.draw_line(hand, bp, Color(0.4, 0.4, 0.42, a), 3.0)
			_quad(b, bp + Vector2(-12, -6), bp + Vector2(12, -6), bp + Vector2(24, 30), bp + Vector2(-24, 30), trim)
			b.draw_circle(bp + Vector2(0, 32), 6.0, trim.darkened(0.4))
		"fists":
			b.draw_circle(hand, arm_w * 1.25, skin)
			b.draw_circle(back_hand, arm_w * 1.1, skin)


## Siegelstein: a rough stone with a beating light inside.
static func stone(b: Boss, at: Vector2, a: float) -> void:
	var beat := maxf(0.0, sin(b._anim * TAU / 3.4 * 2.0))
	_quad(b, at + Vector2(-26, 0), at + Vector2(-18, -40), at + Vector2(20, -44), at + Vector2(28, 0), Color(0.35, 0.36, 0.42, a))
	b.draw_circle(at + Vector2(1, -22), 9.0 + 4.0 * beat, Color(1.0, 0.45, 0.45, (0.5 + 0.4 * beat) * a))
	b.draw_circle(at + Vector2(1, -22), 4.0, Color(1.0, 0.9, 0.9, a))


# ---------------------------------------------------------------------------
# Special bodies
# ---------------------------------------------------------------------------

## Giant cracked mask with two ghost hands; shrinks from bar to bar.
static func _mask(b: Boss, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var c := Vector2(0, -sz.y * 0.5 + sin(b._anim * 2.4) * 5.0)
	var rx := sz.x * 0.5
	var ry := sz.y * 0.5
	var bone: Color = _c(Color(0.95, 0.94, 0.9), white, a)
	var pts := PackedVector2Array()
	for i in 16:
		var ang := TAU * float(i) / 16.0
		var jag := 1.0 - (0.16 if i in [2, 3, 11] and b.bar_i >= 1 else 0.0) - (0.2 if i in [6, 7, 13] and b.bar_i >= 2 else 0.0)
		pts.append(c + Vector2(cos(ang) * rx * jag, sin(ang) * ry * jag * (1.1 if sin(ang) > 0.0 else 0.9)))
	for i in 16:
		_tri(b, c, pts[i], pts[(i + 1) % 16], bone)
	# Splinters that broke off the rim float above it
	for i in 5:
		var ang := -PI * 0.5 + (i - 2) * 0.42
		var at := c + Vector2(cos(ang) * rx * 1.2, sin(ang) * ry * 1.25 + sin(b._anim * 3.0 + i * 1.4) * 4.0)
		var d := Vector2.from_angle(ang) * (15.0 if i % 2 == 0 else 10.0)
		_tri(b, at + d, at + d.orthogonal() * 0.45 - d * 0.4, at - d.orthogonal() * 0.45 - d * 0.6, bone)
	# Eyes: the second one goes out in the last bar
	var eye := Color(0.9, 0.15, 0.3, a)
	b.draw_circle(c + Vector2(rx * 0.36 * f + 4.0 * f, -ry * 0.12), rx * 0.17, Color(0, 0, 0, a))
	b.draw_circle(c + Vector2(rx * 0.36 * f + 7.0 * f, -ry * 0.12), rx * 0.07, eye)
	b.draw_circle(c + Vector2(-rx * 0.36 * f + 4.0 * f, -ry * 0.12), rx * 0.17, Color(0, 0, 0, a))
	if b.bar_i < 2 or b.def.get("id", "") == "kaisermaske":
		b.draw_circle(c + Vector2(-rx * 0.36 * f + 7.0 * f, -ry * 0.12), rx * 0.07, eye)
	# Cracks
	var crack := Color(0.1, 0.02, 0.2, a)
	b.draw_polyline(PackedVector2Array([c + Vector2(0, -ry * 0.9), c + Vector2(-rx * 0.1, -ry * 0.3), c + Vector2(rx * 0.12, 0), c + Vector2(-rx * 0.05, ry * 0.5), c + Vector2(rx * 0.1, ry)]), crack, 3.0)
	if b.bar_i >= 1:
		b.draw_polyline(PackedVector2Array([c + Vector2(-rx * 0.1, -ry * 0.3), c + Vector2(-rx * 0.6, -ry * 0.5)]), crack, 2.5)
		b.draw_polyline(PackedVector2Array([c + Vector2(rx * 0.12, 0), c + Vector2(rx * 0.7, ry * 0.3)]), crack, 2.5)
	b.draw_line(c + Vector2(-rx * 0.3, ry * 0.45), c + Vector2(rx * 0.3, ry * 0.45), Color(0.2, 0.2, 0.2, a), 2.0)
	# Ghost hands holding a blade of light
	var reach := 1.5 if b.ai in [b.AI.WINDUP, b.AI.ATTACK] else 1.15
	for side in [-1.0, 1.0]:
		var hand := c + Vector2(side * rx * reach, ry * 0.5 + sin(b._anim * 3.0 + side) * 8.0)
		b.draw_circle(hand, 9.0, Color(0.6, 0.4, 1.0, 0.7 * a))
		if side == f:
			b.draw_line(hand, hand + Vector2(f * 70.0, -50.0 if b.ai != b.AI.ATTACK else 10.0), Color(0.85, 0.8, 1.0, 0.85 * a), 5.0)


## The sold shadow: flat on the ground, rises as a long thin thing to strike.
static func puddle(b: Boss, a: float) -> void:
	var w: float = 70.0 + sin(b._anim * 5.0) * 8.0
	b.draw_set_transform(Vector2(0, -3), 0.0, Vector2(1.0, 0.2))
	b.draw_circle(Vector2.ZERO, w, Color(0.03, 0.0, 0.08, 0.9 * a))
	b.draw_circle(Vector2.ZERO, w * 0.6, Color(0.2, 0.05, 0.35, 0.8 * a))
	b.draw_set_transform(Vector2.ZERO)
	b.draw_circle(Vector2(-12, -5), 3.0, Color(1, 1, 1, 0.9 * a))
	b.draw_circle(Vector2(12, -5), 3.0, Color(1, 1, 1, 0.9 * a))


static func _shadow(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var dark: Color = _c(Color(0.03, 0.0, 0.08), white, a)
	var rim: Color = _c(Color(0.5, 0.25, 0.85), white, a)
	# How far it has risen out of the ground.
	var up := 1.0
	if b.ai == b.AI.WINDUP:
		up = clampf(b._t / 0.25, 0.2, 1.0)
	var h: float = sz.y * up
	b.draw_set_transform(Vector2(0, -3), 0.0, Vector2(1.0, 0.2))
	b.draw_circle(Vector2.ZERO, 60.0, Color(0.03, 0.0, 0.08, 0.85 * a))
	b.draw_set_transform(Vector2.ZERO)
	var sway := sin(b._anim * 4.0) * 8.0
	_quad(b, Vector2(-30, 0), Vector2(30, 0), Vector2(16 + sway, -h + breathe), Vector2(-16 + sway, -h + breathe), dark)
	b.draw_polyline(PackedVector2Array([Vector2(-30, 0), Vector2(-16 + sway, -h + breathe), Vector2(16 + sway, -h + breathe), Vector2(30, 0)]), Color(rim, 0.6 * a), 2.0)
	var head := Vector2(sway + 4.0 * f, -h + breathe - 8.0)
	b.draw_circle(head, 15.0, dark)
	b.draw_circle(head + Vector2(5 * f, -2), 3.0, Color(1, 1, 1, a))
	b.draw_circle(head + Vector2(-4 * f, -2), 2.5, Color(1, 1, 1, 0.8 * a))
	# Long arms ending in blades
	var reach := 110.0 if b.ai == b.AI.ATTACK else 60.0
	for side in [-1.0, 1.0]:
		var shd := Vector2(sway + side * 14.0, -h * 0.8)
		var hand := shd + Vector2(side * reach * (1.0 if side == f else 0.5), 30.0 + sin(b._anim * 6.0 + side) * 10.0)
		b.draw_line(shd, hand, dark, 8.0)
		_tri(b, hand + Vector2(0, -6), hand + Vector2(0, 6), hand + Vector2(side * 34.0, 0), rim)


## Nihil's throne: a tall seat of black stone carrying the four masters'
## masks. The mask of the current bar is awake, broken ones are gone.
static func _throne(b: Boss, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var bob := sin(b._anim * 2.0) * 5.0
	var stone_c: Color = _c(Color(0.09, 0.06, 0.14), white, a)
	var trim: Color = _c(Color(0.55, 0.4, 0.9), white, a)
	var w := sz.x * 0.5
	_quad(b, Vector2(-w * 0.75, -sz.y + bob), Vector2(w * 0.75, -sz.y + bob), Vector2(w * 0.6, -sz.y * 0.35 + bob), Vector2(-w * 0.6, -sz.y * 0.35 + bob), stone_c)
	_quad(b, Vector2(-w, -sz.y * 0.42 + bob), Vector2(w, -sz.y * 0.42 + bob), Vector2(w * 0.8, -14 + bob), Vector2(-w * 0.8, -14 + bob), stone_c.lightened(0.06))
	for i in 5:
		var x := (i - 2) * w * 0.34
		_tri(b, Vector2(x - 9, -sz.y + bob), Vector2(x + 9, -sz.y + bob), Vector2(x, -sz.y - (34.0 if i == 2 else 20.0) + bob), trim)
	# Void dripping from the seat
	for i in 4:
		var x := (i - 1.5) * w * 0.4
		_tri(b, Vector2(x - 10, -14 + bob), Vector2(x + 10, -14 + bob), Vector2(x + sin(b._anim * 3.0 + i) * 6.0, 6 + bob + 10.0 * sin(b._anim * 2.0 + i)), Color(0.3, 0.1, 0.6, 0.6 * a))
	# A dim figure sits and watches.
	b.draw_circle(Vector2(0, -sz.y * 0.62 + bob), 15.0, Color(0.9, 0.9, 1.0, 0.16 * a))
	_quad(b, Vector2(-20, -sz.y * 0.55 + bob), Vector2(20, -sz.y * 0.55 + bob), Vector2(28, -sz.y * 0.38 + bob), Vector2(-28, -sz.y * 0.38 + bob), Color(0.9, 0.9, 1.0, 0.08 * a))
	var cols := [Color(0.9, 0.2, 0.35), Color(0.4, 0.7, 1.0), Color(1.0, 0.8, 0.3), Color(0.4, 0.9, 0.5)]
	var spots := [Vector2(-w * 0.55, -sz.y * 0.82), Vector2(w * 0.55, -sz.y * 0.82), Vector2(-w * 0.72, -sz.y * 0.28), Vector2(w * 0.72, -sz.y * 0.28)]
	for i in 4:
		if i < b.bar_i:
			continue
		var p: Vector2 = spots[i] + Vector2(0, bob)
		var awake: bool = i == b.bar_i
		var m: Color = _c(Color(0.95, 0.94, 0.9) if awake else Color(0.5, 0.5, 0.55), white, a)
		var r := 20.0 if awake else 15.0
		b.draw_circle(p, r, m)
		if awake:
			b.draw_circle(p, r + 8.0 + sin(b._anim * 8.0) * 3.0, Color(cols[i], 0.3 * a))
			b.draw_circle(p + Vector2(-6 + 2 * f, -2), 4.0, Color(cols[i], a))
			b.draw_circle(p + Vector2(6 + 2 * f, -2), 4.0, Color(cols[i], a))
		else:
			b.draw_line(p + Vector2(-9, -2), p + Vector2(-3, -2), Color(0, 0, 0, a), 2.0)
			b.draw_line(p + Vector2(3, -2), p + Vector2(9, -2), Color(0, 0, 0, a), 2.0)


## A knot of blades and nobody holding them.
static func _blades(b: Boss, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var c := Vector2(0, -sz.y * 0.55)
	var steel: Color = _c(Color(0.78, 0.8, 0.88), white, a)
	var dark: Color = _c(Color(0.05, 0.02, 0.1), white, a)
	var n: int = [14, 10, 7][clampi(b.bar_i, 0, 2)]
	var spin: float = b._anim * (2.0 + b.bar_i) * (3.0 if b.ai == b.AI.ATTACK else 1.0)
	# Legs: four blades stabbing the ground in turn
	for i in 4:
		var x := (i - 1.5) * sz.x * 0.3
		var lift := maxf(0.0, sin(b._anim * 9.0 + i * 1.6)) * 14.0 if absf(b.velocity.x) > 40.0 else 0.0
		b.draw_line(c + Vector2(x * 0.4, 10), Vector2(x, -lift), steel, 4.0)
	for i in n:
		var ang := spin + TAU * float(i) / float(n)
		var ln := sz.y * (0.5 + 0.14 * sin(b._anim * 3.0 + i * 2.1))
		var dir := Vector2(cos(ang), sin(ang) * 0.85)
		_tri(b, c + dir.orthogonal() * 5.0, c - dir.orthogonal() * 5.0, c + dir * ln, steel if i % 2 == 0 else steel.darkened(0.25))
	b.draw_circle(c, 22.0, dark)
	b.draw_arc(c, 22.0, 0, TAU, 16, Color(0.6, 0.4, 1.0, 0.8 * a), 2.0)
	b.draw_circle(c + Vector2(6 * f, 0), 5.0, Color(1, 1, 1, a))


## The black flood: a standing wave with too many eyes.
static func _flood(b: Boss, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var w := sz.x * 0.5
	var water: Color = _c(Color(0.03, 0.03, 0.1), white, a)
	var foam: Color = _c(Color(0.55, 0.45, 0.95), white, a)
	var pts := PackedVector2Array()
	var n := 9
	for i in n:
		var k := float(i) / float(n - 1)
		var x := lerpf(-w * 1.2, w * 1.2, k)
		var crest := sin(k * PI) * sz.y * (0.85 + 0.12 * sin(b._anim * 3.0 + k * 5.0))
		pts.append(Vector2(x + f * crest * 0.25 * k, -crest - 6.0))
	for i in n - 1:
		_quad(b, Vector2(pts[i].x, 0), pts[i], pts[i + 1], Vector2(pts[i + 1].x, 0), water)
	b.draw_polyline(pts, foam, 4.0)
	for i in 5:
		var k := 0.25 + 0.12 * i
		var e := Vector2(lerpf(-w, w, k) + f * 10.0, -sz.y * (0.35 + 0.3 * sin(k * PI)) + sin(b._anim * 2.0 + i) * 6.0)
		b.draw_circle(e, 5.0, Color(1, 1, 1, 0.9 * a))
		b.draw_circle(e + Vector2(2 * f, 0), 2.0, Color(0, 0, 0, a))
	# Drops falling upward (the flood flows the wrong way)
	for i in 6:
		var ph := fmod(b._anim * 0.8 + i * 0.17, 1.0)
		b.draw_rect(Rect2(Vector2((i - 2.5) * w * 0.4, -sz.y * (0.6 + 0.8 * ph)), Vector2(3, 9)), Color(foam, 0.7 * (1.0 - ph) * a))
	if b.ai in [b.AI.WINDUP, b.AI.ATTACK]:
		for side in [-1.0, 1.0]:
			b.draw_line(Vector2(side * w * 0.5, -sz.y * 0.5), Vector2(side * (w + 50.0), -sz.y * 0.75 + sin(b._anim * 7.0 + side) * 14.0), water, 14.0)


## Black sun (form "core": what is left of the rubble emperor).
static func _sun(b: Boss, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var c := Vector2(0, -sz.y * 0.5)
	var r := sz.x * 0.42
	var core: bool = b.form == "core"
	var ray := Color(1.0, 0.75, 0.3) if not core else Color(0.7, 0.5, 1.0)
	var n := 12
	for i in n:
		var ang: float = b._anim * 0.6 + TAU * float(i) / float(n)
		var ln := r * (1.5 + 0.25 * sin(b._anim * 4.0 + i * 1.9)) * (1.3 if b.ai == b.AI.WINDUP else 1.0)
		var dir := Vector2(cos(ang), sin(ang))
		_tri(b, c + dir.orthogonal() * r * 0.22, c - dir.orthogonal() * r * 0.22, c + dir * ln, Color(ray, 0.75 * a))
	b.draw_circle(c, r * 1.12, Color(ray, 0.9 * a))
	b.draw_circle(c, r, Color(1, 1, 1, a) if white else Color(0.02, 0.0, 0.04, a))
	if core:
		# A crown and one tired eye.
		for i in 3:
			var x := (i - 1) * r * 0.45
			_tri(b, c + Vector2(x - 7, -r * 0.9), c + Vector2(x + 7, -r * 0.9), c + Vector2(x, -r * 1.5), Color(0.6, 0.4, 1.0, a))
		b.draw_circle(c, r * 0.3, Color(0.9, 0.85, 1.0, a))
		b.draw_circle(c, r * 0.12, Color(0, 0, 0, a))
	else:
		for i in 3:
			var ang2: float = -b._anim * 0.9 + i * TAU / 3.0
			b.draw_arc(c, r * (0.35 + 0.2 * i), ang2, ang2 + 2.2, 12, Color(0.45, 0.2, 0.7, 0.7 * a), 3.0)


## Kraken in the fog: a dome of a head, lantern eyes, arms that never rest.
static func _kraken(b: Boss, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var w := sz.x * 0.5
	var bob := sin(b._anim * 1.6) * 6.0
	var skin: Color = _c(Color(0.14, 0.2, 0.3), white, a)
	var belly: Color = _c(Color(0.5, 0.6, 0.7), white, a)
	for i in 6:
		var side := -1.0 if i < 3 else 1.0
		var k := float(i % 3)
		var base := Vector2(side * w * (0.3 + 0.2 * k), -sz.y * 0.28 + bob)
		var lift := 70.0 if b.ai in [b.AI.WINDUP, b.AI.ATTACK] else 0.0
		var pts := PackedVector2Array([base])
		for s in 5:
			var t := float(s + 1) / 5.0
			pts.append(base + Vector2(side * (30.0 + 46.0 * k) * t + sin(b._anim * 3.0 + i + t * 4.0) * 14.0 * t, sz.y * 0.28 * t - lift * sin(t * PI) - bob * t))
		b.draw_polyline(pts, skin, 16.0 - 2.0 * k)
		b.draw_polyline(pts, Color(belly, 0.5 * a), 4.0)
	var c := Vector2(0, -sz.y * 0.6 + bob)
	var dome := PackedVector2Array()
	for i in 13:
		var ang := PI + PI * float(i) / 12.0
		dome.append(c + Vector2(cos(ang) * w * 0.8, sin(ang) * sz.y * 0.42))
	for i in 12:
		_tri(b, c + Vector2(0, sz.y * 0.3), dome[i], dome[i + 1], skin)
	_quad(b, c + Vector2(-w * 0.8, 0), c + Vector2(w * 0.8, 0), c + Vector2(w * 0.55, sz.y * 0.32), c + Vector2(-w * 0.55, sz.y * 0.32), skin)
	for side in [-1.0, 1.0]:
		var e := c + Vector2(side * w * 0.36 + 6.0 * f, sz.y * 0.08)
		b.draw_circle(e, 15.0, Color(1.0, 0.85, 0.4, a))
		b.draw_rect(Rect2(e + Vector2(-10, -3), Vector2(20, 6)), Color(0, 0, 0, a))
	for i in 4:
		b.draw_circle(c + Vector2((i - 1.5) * w * 0.3, -sz.y * 0.22 + (i % 2) * 14.0), 6.0, Color(belly, 0.35 * a))


## Moth that eats light: dusty wings with eye spots, a glowing belly that
## fills while it feeds.
static func _moth(b: Boss, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var c := Vector2(0, -sz.y * 0.5)
	var flap := sin(b._anim * (22.0 if b.stunned <= 0.0 else 4.0)) * 0.35
	var wing: Color = _c(Color(0.2, 0.16, 0.24), white, a)
	var dust: Color = _c(Color(0.75, 0.65, 0.5), white, a)
	for side in [-1.0, 1.0]:
		var tip_up := c + Vector2(side * sz.x * 0.85, -sz.y * (0.55 + flap))
		var tip_dn := c + Vector2(side * sz.x * 0.6, sz.y * (0.35 - flap * 0.5))
		_tri(b, c, tip_up, c + Vector2(side * sz.x * 0.75, 0), wing)
		_tri(b, c, c + Vector2(side * sz.x * 0.75, 0), tip_dn, wing.darkened(0.2))
		b.draw_line(c, tip_up, dust, 2.0)
		var spot := c + Vector2(side * sz.x * 0.5, -sz.y * (0.18 + flap * 0.5))
		b.draw_circle(spot, 12.0, dust)
		b.draw_circle(spot, 6.0, Color(0, 0, 0, a))
	var full: float = clampf(b.hp / maxf(b.max_hp, 1.0), 0.0, 1.0)
	b.draw_line(c + Vector2(0, -22), c + Vector2(0, 30), wing.lightened(0.15), 18.0)
	b.draw_circle(c + Vector2(0, 14), 9.0 + 3.0 * full, Color(1.0, 0.9, 0.5, (0.3 + 0.6 * full) * a))
	b.draw_circle(c + Vector2(0, -28), 11.0, wing.lightened(0.2))
	b.draw_circle(c + Vector2(5 * f, -30), 3.5, Color(1.0, 0.3, 0.2, a))
	for side in [-1.0, 1.0]:
		b.draw_polyline(PackedVector2Array([c + Vector2(side * 4, -36), c + Vector2(side * 14, -54), c + Vector2(side * 24, -52)]), dust, 2.0)


## The emperor rebuilt from rubble: floating blocks held by threads of void.
static func _rubble(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var rock: Color = _c(Color(0.33, 0.3, 0.4), white, a)
	var void_c: Color = _c(Color(0.5, 0.3, 0.9), white, a)
	var seated: bool = "still" in b.mods
	var gone: int = b.bar_i   # pieces fall off with every bar
	var blocks := [
		[Vector2(-34, -40), Vector2(30, 60)], [Vector2(8, -40), Vector2(30, 60)],          # legs
		[Vector2(-44, -120), Vector2(88, 76)],                                            # chest
		[Vector2(-78, -128), Vector2(30, 70)], [Vector2(48, -128), Vector2(30, 70)],       # arms
		[Vector2(-22, -166), Vector2(44, 42)],                                            # head
	]
	var k := sz.y / 200.0
	for i in blocks.size():
		var off := Vector2(sin(b._anim * 1.7 + i * 2.0) * 4.0, cos(b._anim * 2.1 + i) * 4.0 + breathe * 0.5)
		if seated and i < 2:
			off += Vector2(0, 14)
		var pos: Vector2 = Vector2(blocks[i][0]) * k + off + Vector2(0, -6)
		var size: Vector2 = Vector2(blocks[i][1]) * k
		if gone >= 2 and i in [3, 4]:
			# The cloak fell: arms are only void now.
			b.draw_line(pos + Vector2(size.x * 0.5, 0), pos + Vector2(size.x * 0.5 + f * 10.0, size.y), Color(void_c, 0.8 * a), 10.0)
			continue
		b.draw_line(Vector2(0, -sz.y * 0.5), pos + size * 0.5, Color(void_c, 0.45 * a), 3.0)
		b.draw_rect(Rect2(pos, size), rock if i % 2 == 0 else rock.lightened(0.07))
		b.draw_rect(Rect2(pos, Vector2(size.x, 4)), rock.lightened(0.2))
	var head := Vector2(0, -150.0 * k + breathe * 0.5)
	b.draw_circle(head + Vector2(-8 + 3 * f, 0), 4.0, Color(void_c.lightened(0.4), a))
	b.draw_circle(head + Vector2(8 + 3 * f, 0), 4.0, Color(void_c.lightened(0.4), a))
	if gone < 1:
		# Crown and throne back
		for i in 5:
			var x := (i - 2) * 11.0 * k
			_tri(b, head + Vector2(x - 5, -20 * k), head + Vector2(x + 5, -20 * k), head + Vector2(x, (-44.0 if i == 2 else -34.0) * k), void_c)
		b.draw_rect(Rect2(Vector2(-60 * k, -sz.y - 10), Vector2(120 * k, 12)), rock.darkened(0.2))
	b.draw_circle(Vector2(0, -88 * k), 12.0 + sin(b._anim * 6.0) * 2.0, Color(void_c, 0.9 * a))
	b.draw_circle(Vector2(0, -88 * k), 5.0, Color(0, 0, 0, a))


# ---------------------------------------------------------------------------
# The first five bosses (Akt I) and Das Namenlose
# ---------------------------------------------------------------------------

static func _c(col: Color, white: bool, a: float) -> Color:
	var c := Color.WHITE if white else col
	c.a = a
	return c


static func _vael(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	# The first of the four masters: a hooded blade master in a slate coat,
	# half his face behind a smooth mask, his sword broken into pieces.
	var coat := _c(Color(0.24, 0.27, 0.34), white, a)
	var lining := _c(Color(0.45, 0.24, 0.62), white, a)
	var steel := _c(Color(0.72, 0.76, 0.84), white, a)
	var skin := _c(Color(0.82, 0.7, 0.62), white, a)
	var mask := _c(Color(0.88, 0.88, 0.92), white, a)
	b.draw_line(Vector2(-10, -56), Vector2(-14, 0), coat.darkened(0.35), 14.0)
	b.draw_line(Vector2(10, -56), Vector2(14, 0), coat.darkened(0.35), 14.0)
	# Coat tails, torn into strips
	var flow := -f * (14.0 + absf(b.velocity.x) * 0.05)
	for i in 4:
		var x := -21.0 + i * 14.0
		_tri(b, Vector2(x - 8, -62), Vector2(x + 8, -62), Vector2(x * 1.2 + flow + sin(b._anim * 3.0 + i) * 4.0, -8.0 - (i % 2) * 10.0), lining if i % 2 == 0 else coat.darkened(0.15))
	_quad(b, Vector2(-28, -118 + breathe), Vector2(28, -118 + breathe), Vector2(19, -52), Vector2(-19, -52), coat)
	b.draw_line(Vector2(-24 * f, -116 + breathe), Vector2(15 * f, -56), lining, 5.0)
	b.draw_line(Vector2(-19, -62), Vector2(19, -62), steel.darkened(0.35), 5.0)
	# Shoulder guard on the sword side
	_quad(b, Vector2(14 * f, -124 + breathe), Vector2(38 * f, -118 + breathe), Vector2(36 * f, -104 + breathe), Vector2(16 * f, -106 + breathe), steel.darkened(0.2))
	# Hood and half mask with one slit
	var head := Vector2(4 * f, -132 + breathe)
	b.draw_circle(head, 18.0, coat)
	_tri(b, head + Vector2(-f * 17, -6), head + Vector2(-f * 2, -18), head + Vector2(-f * 27, 12), coat)
	b.draw_circle(head + Vector2(4 * f, 2), 12.0, skin.darkened(0.25))
	_quad(b, head + Vector2(3 * f, -11), head + Vector2(16 * f, -6), head + Vector2(15 * f, 7), head + Vector2(5 * f, 14), mask)
	b.draw_line(head + Vector2(7 * f, 0), head + Vector2(15 * f, -1), Color(0.55, 0.25, 0.95, a), 3.0)
	# Broken blade: a stump, the rest floats in front of it
	var hand := Vector2(34 * f, -86 + breathe)
	var ang := -0.5
	if b.ai == Enemy.AI.WINDUP:
		hand = Vector2(-12 * f, -128)
		ang = -1.9
	elif b.ai == Enemy.AI.ATTACK:
		hand = Vector2(48 * f, -84)
		ang = 0.15
	b.draw_line(Vector2(24 * f, -110 + breathe), hand, coat.lightened(0.08), 10.0)
	b.draw_line(Vector2(-24 * f, -110 + breathe), Vector2(-30 * f, -72 + breathe), coat.darkened(0.15), 10.0)
	b.draw_circle(hand, 7.0, skin)
	var dir := Vector2(cos(ang) * f, sin(ang))
	var side := dir.orthogonal()
	b.draw_line(hand - side * 9.0, hand + side * 9.0, lining, 5.0)
	_quad(b, hand - side * 4.0, hand + side * 4.0, hand + dir * 32.0 + side * 4.0, hand + dir * 22.0 - side * 4.0, steel)
	for i in 3:
		var at := hand + dir * (44.0 + i * 19.0) + side * sin(b._anim * 4.0 + i * 1.5) * 3.0
		_quad(b, at - dir * 8.0, at + side * (6.0 - i), at + dir * 9.0, at - side * (6.0 - i), steel)
		b.draw_line(at - dir * 8.0, at + dir * 9.0, Color(0.6, 0.3, 1.0, 0.8 * a), 1.5)


## Nihil: b.hovering emperor of the void. Long robe without legs, crown of
## spikes, blank white mask with void eyes, two orbiting mask shards.
static func _nihil(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	var robe := _c(Color(0.07, 0.04, 0.12), white, a)
	var trim := _c(Color(0.6, 0.4, 1.0), white, a)
	var mask := _c(Color(0.96, 0.95, 1.0), white, a)
	var hover := -14.0 + sin(b._anim * 2.5) * 6.0
	var flow := -f * (24.0 + absf(b.velocity.x) * 0.05)
	# Robe trailing into wisps
	b.draw_colored_polygon(PackedVector2Array([
		Vector2(-30, -140 + breathe + hover), Vector2(30, -140 + breathe + hover),
		Vector2(44 + flow, hover), Vector2(flow, -18 + hover), Vector2(-44 + flow, hover),
	]), robe)
	b.draw_line(Vector2(-30, -140 + breathe + hover), Vector2(-44 + flow, hover), trim, 3.0)
	b.draw_line(Vector2(30, -140 + breathe + hover), Vector2(44 + flow, hover), trim, 3.0)
	# Void core in the chest
	var core := Vector2(0, -105 + breathe + hover)
	b.draw_circle(core, 13.0 + sin(b._anim * 6.0) * 2.0, Color(0.25, 0.05, 0.5, a))
	b.draw_circle(core, 6.0, Color(0, 0, 0, a))
	# Head, mask, crown
	var head := Vector2(3 * f, -160 + breathe + hover)
	b.draw_circle(head, 18.0, mask)
	for i in 5:
		var x := -16.0 + i * 8.0
		var h := 18.0 + (10.0 if i == 2 else 0.0) + (5.0 if i in [1, 3] else 0.0)
		b.draw_colored_polygon(PackedVector2Array([head + Vector2(x - 4, -12), head + Vector2(x, -12 - h), head + Vector2(x + 4, -12)]), trim)
	b.draw_circle(head + Vector2(-6 + 3 * f, -2), 4.5, Color(0, 0, 0, a))
	b.draw_circle(head + Vector2(6 + 3 * f, -2), 4.5, Color(0, 0, 0, a))
	b.draw_line(head + Vector2(-6 + 3 * f, 2), head + Vector2(-7 + 3 * f, 14), Color(0.3, 0.1, 0.5, a), 2.0)
	if b.form in ["cracked", "lihin"] and b.phase >= 2 and not white:
		# The mask cracks from the brow down.
		var crack := Color(0.1, 0.02, 0.2, a)
		b.draw_polyline(PackedVector2Array([head + Vector2(2, -17), head + Vector2(-2, -8), head + Vector2(4, -1), head + Vector2(0, 9), head + Vector2(5, 17)]), crack, 2.0)
		if b.phase >= 3:
			b.draw_polyline(PackedVector2Array([head + Vector2(-2, -8), head + Vector2(-11, -11)]), crack, 2.0)
			b.draw_polyline(PackedVector2Array([head + Vector2(4, -1), head + Vector2(13, 4)]), crack, 2.0)
	if b.form == "lihin" and not white:
		# Warm light where the void core was.
		b.draw_circle(core, 9.0 + sin(b._anim * 4.0) * 2.0, Color(1.0, 0.9, 0.55, (0.5 if b.phase == 1 else 0.95) * a))
		if b.phase >= 3:
			# Half of the mask is gone: a face, one open eye, loose hair.
			var skin := Color(0.93, 0.78, 0.66, a)
			var hair := Color(0.92, 0.9, 0.84, a)
			b.draw_colored_polygon(PackedVector2Array([head + Vector2(2, -18), head + Vector2(18, -6), head + Vector2(17, 8), head + Vector2(5, 18), head + Vector2(0, 9), head + Vector2(4, -1), head + Vector2(-2, -8)]), skin)
			b.draw_circle(head + Vector2(9, -2), 2.6, Color(0.25, 0.5, 0.6, a))
			b.draw_line(head + Vector2(5, -7), head + Vector2(14, -6), Color(0.5, 0.4, 0.35, a), 1.5)
			b.draw_line(head + Vector2(7, 8), head + Vector2(12, 7), Color(0.6, 0.35, 0.35, a), 1.5)
			for i in 3:
				var hx := 12.0 + i * 4.0
				b.draw_line(head + Vector2(hx, -12), head + Vector2(hx + 6.0 - f * 8.0 + sin(b._anim * 3.0 + i) * 3.0, 26.0 + i * 6.0), hair, 3.0)
	# Hands of void reaching out while attacking
	var reach := 40.0 if b.ai in [Enemy.AI.WINDUP, Enemy.AI.ATTACK] else 26.0
	for side in [-1.0, 1.0]:
		var hand := Vector2(side * reach + 8 * f, -110 + breathe + hover)
		b.draw_line(Vector2(side * 22, -128 + breathe + hover), hand, robe, 9.0)
		b.draw_circle(hand, 7.0, Color(0.45, 0.2, 0.9, a))
	# Orbiting mask shards
	for i in 2:
		var ang := b._anim * 1.6 + PI * i
		var c := Vector2(cos(ang) * 62.0, -110 + sin(ang) * 26.0 + hover)
		b.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -6), c + Vector2(8, -6), c + Vector2(5, 8), c + Vector2(-5, 8)]), Color(mask, 0.8 * a))


## Das Namenlose (stage 20): the void without a mask. A tall tear in the
## air with a bright rim, no face (an empty ring where a head would be),
## four arms, and what is left of the four masters' masks circling it. From
## b.phase 2 on the arms carry the masters' signs.
static func _namenlos(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	var dark := _c(Color(0.01, 0.0, 0.03), white, a)
	var rim := _c(Color(0.85, 0.7, 1.0), white, a)
	var hover := -16.0 + sin(b._anim * 2.0) * 7.0
	# Body: a ragged spindle whose edge never holds still.
	var pts := PackedVector2Array()
	var n := 14
	for i in n:
		var t := float(i) / float(n - 1)
		var w := sin(t * PI) * 44.0 + 6.0 + sin(b._anim * 5.0 + i * 1.7) * 5.0
		pts.append(Vector2(-w, -190.0 * (1.0 - t) + hover + breathe * (1.0 - t)))
	for i in n:
		var t := float(n - 1 - i) / float(n - 1)
		var w := sin(t * PI) * 44.0 + 6.0 + sin(b._anim * 5.0 + i * 2.3 + 1.0) * 5.0
		pts.append(Vector2(w, -190.0 * (1.0 - t) + hover + breathe * (1.0 - t)))
	for i in pts.size():
		var p0 := pts[i]
		var p1 := pts[(i + 1) % pts.size()]
		b.draw_colored_polygon(PackedVector2Array([Vector2(0, -95 + hover), p0, p1]), dark)
	var outline := pts.duplicate()
	outline.append(pts[0])
	b.draw_polyline(outline, Color(rim, 0.85 * a), 3.0)
	# Where a face would be: an empty ring, and stars far behind it.
	var head := Vector2(3 * f, -150 + breathe + hover)
	b.draw_arc(head, 17.0, 0, TAU, 24, rim, 3.0)
	b.draw_circle(head, 15.0, Color(0, 0, 0, a))
	for i in 4:
		var sp := head + Vector2(cos(i * 2.4 + 1.0) * 8.0, sin(i * 1.9) * 8.0)
		b.draw_circle(sp, 1.2, Color(1, 1, 1, (0.5 + 0.5 * sin(b._anim * 3.0 + i * 2.0)) * a))
	# Four arms of void.
	var reach := 70.0 if b.ai in [Enemy.AI.WINDUP, Enemy.AI.ATTACK] else 50.0
	var signs := [Color(0.9, 0.2, 0.35), Color(0.4, 0.7, 1.0), Color(1.0, 0.8, 0.3), Color(0.4, 0.9, 0.5)]
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var up := 0.0 if i < 2 else 1.0
		var sh := Vector2(side * 26.0, -128.0 + up * 36.0 + hover)
		var hand := sh + Vector2(side * reach, (-26.0 if up == 0.0 else 22.0) + sin(b._anim * 3.0 + i * 1.6) * 10.0)
		b.draw_line(sh, hand, dark, 10.0)
		b.draw_line(sh, hand, Color(rim, 0.5 * a), 2.0)
		b.draw_circle(hand, 8.0, dark)
		b.draw_arc(hand, 8.0, 0, TAU, 12, Color(rim, 0.8 * a), 2.0)
		if b.phase >= 2 and not white:
			# It borrows a master's sign: blade, anchor ring, sun, shadow star.
			var sc := Color(signs[i], a)
			match i:
				0:
					b.draw_line(hand, hand + Vector2(side * 46.0, -40.0), sc, 5.0)
				1:
					b.draw_arc(hand + Vector2(0, 16), 12.0, 0.2, PI - 0.2, 10, sc, 4.0)
					b.draw_line(hand, hand + Vector2(0, 28), sc, 4.0)
				2:
					b.draw_circle(hand, 11.0 + sin(b._anim * 8.0) * 2.0, Color(sc, 0.8 * a))
				3:
					for k in 4:
						var ang := b._anim * 6.0 + k * PI * 0.5
						b.draw_line(hand, hand + Vector2(cos(ang), sin(ang)) * 16.0, sc, 3.0)
	# Broken pieces of the four masks circle it.
	for i in 4:
		var ang := b._anim * 1.1 + i * TAU / 4.0
		var c := Vector2(cos(ang) * 78.0, -100 + sin(ang) * 34.0 + hover)
		b.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -7), c + Vector2(8, -5), c + Vector2(3, 9)]), Color(0.96, 0.95, 1.0, 0.85 * a))
		b.draw_circle(c + Vector2(0, -1), 2.0, Color(0, 0, 0, a))


static func _korrag(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	# Master of the tides: a broad sea captain with a two-pointed hat, a beard
	# of kelp and a brass collar, his anchor on a rope.
	var coat := _c(Color(0.07, 0.33, 0.36), white, a)
	var dark := _c(Color(0.08, 0.17, 0.2), white, a)
	var skin := _c(Color(0.62, 0.46, 0.38), white, a)
	var brass := _c(Color(0.8, 0.58, 0.28), white, a)
	var kelp := _c(Color(0.25, 0.5, 0.3), white, a)
	var iron := _c(Color(0.35, 0.38, 0.42), white, a)
	# Legs in heavy boots
	for side: float in [-1.0, 1.0]:
		b.draw_line(Vector2(side * 20, -56), Vector2(side * 24, 0), dark, 20.0)
		b.draw_line(Vector2(side * 23, -18), Vector2(side * 24, 0), brass.darkened(0.45), 25.0)
	# Open coat, its hem moves like water
	var flow := -f * (10.0 + absf(b.velocity.x) * 0.04)
	for i in 5:
		var x := -40.0 + i * 20.0
		_tri(b, Vector2(x - 13, -66), Vector2(x + 13, -66), Vector2(x * 1.15 + flow, -20.0 + sin(b._anim * 2.5 + i * 1.2) * 6.0), coat.darkened(0.2))
	_quad(b, Vector2(-50, -150 + breathe), Vector2(50, -150 + breathe), Vector2(38, -54), Vector2(-38, -54), coat)
	_quad(b, Vector2(-13, -148 + breathe), Vector2(13, -148 + breathe), Vector2(16, -54), Vector2(-16, -54), dark)
	for i in 4:
		b.draw_line(Vector2(-10, -132 + i * 18 + breathe * 0.5), Vector2(10, -126 + i * 18 + breathe * 0.5), brass, 3.0)   # rope lacing
	b.draw_line(Vector2(-38, -60), Vector2(38, -60), brass.darkened(0.3), 8.0)
	# Barnacles on the shoulders
	for side: float in [-1.0, 1.0]:
		for i in 3:
			b.draw_circle(Vector2(side * (34 + i * 8), -150 + i * 5 + breathe), 6.0 - i, brass.lightened(0.25))
	# Head: brass collar, kelp beard, bicorne across the head
	var head := Vector2(6 * f, -170 + breathe)
	b.draw_circle(head, 18.0, skin)
	for i in 5:
		var x := -14.0 + i * 7.0
		_tri(b, head + Vector2(x - 5, 4), head + Vector2(x + 5, 4), head + Vector2(x * 1.2 + sin(b._anim * 2.0 + i) * 3.0, 32.0 - absf(x) * 0.6), kelp if i % 2 == 0 else kelp.darkened(0.2))
	_quad(b, Vector2(-27, -156 + breathe), Vector2(-20, -156 + breathe), Vector2(-14, -142 + breathe), Vector2(-24, -142 + breathe), brass)
	_quad(b, Vector2(27, -156 + breathe), Vector2(20, -156 + breathe), Vector2(14, -142 + breathe), Vector2(24, -142 + breathe), brass)
	_tri(b, head + Vector2(-33, -7), head + Vector2(0, -36), head + Vector2(0, -8), dark)
	_tri(b, head + Vector2(33, -7), head + Vector2(0, -36), head + Vector2(0, -8), dark)
	b.draw_line(head + Vector2(-33, -7), head + Vector2(33, -7), brass, 3.0)
	b.draw_circle(head + Vector2(0, -19), 5.0, Color(0.4, 0.85, 0.9, a))   # pearl
	b.draw_circle(head + Vector2(8 * f, -1), 2.8, Color(0.6, 1.0, 0.95, a))
	# Fist and the anchor
	var hand := Vector2(56 * f, -110 + breathe)
	if b.ai == Enemy.AI.WINDUP:
		hand = Vector2(-20 * f, -190)
	elif b.ai == Enemy.AI.ATTACK and b._attack == "slam":
		hand = Vector2(70 * f, -40)
	b.draw_line(Vector2(-42 * f, -140 + breathe), Vector2(-54 * f, -92 + breathe), coat.darkened(0.1), 18.0)
	b.draw_circle(Vector2(-54 * f, -88 + breathe), 13.0, skin)
	b.draw_line(Vector2(40 * f, -140 + breathe), hand, coat, 18.0)
	b.draw_circle(hand, 17.0, skin)
	if b.form != "fists" and (b._attack != "anchor" or b.ai != Enemy.AI.ATTACK):
		b.draw_line(hand, hand + Vector2(0, 70), iron, 8.0)
		b.draw_arc(hand + Vector2(0, 50), 26.0, 0.2, PI - 0.2, 10, iron, 7.0)
		b.draw_line(hand + Vector2(-13, 14), hand + Vector2(13, 14), brass, 5.0)


static func _sarukh(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	# Master of energy: a bald sun priest from the desert in an ochre robe. The
	# sun disc behind the head wakes up with the second bar.
	var robe := _c(Color(0.74, 0.44, 0.17), white, a)
	var cloth := _c(Color(0.93, 0.87, 0.72), white, a)
	var skin := _c(Color(0.5, 0.33, 0.23), white, a)
	var gold := _c(Color(0.95, 0.76, 0.3), white, a)
	var awake: bool = b.bar_i >= 1
	var fy := sin(b._anim * 4.0) * 4.0 if b.hovering else 0.0
	var head := Vector2(4 * f, -134 + breathe + fy)
	# Sun disc on the back
	sun_disc(b, head + Vector2(-f * 5, 2), 25.0, awake, a)
	# Long robe, split in front, over bare feet
	b.draw_line(Vector2(-9, -20 + fy), Vector2(-12, -2 + fy), skin, 9.0)
	b.draw_line(Vector2(9, -20 + fy), Vector2(12, -2 + fy), skin, 9.0)
	var flow := -f * absf(b.velocity.x) * 0.04
	_quad(b, Vector2(-17, -70 + fy), Vector2(1, -70 + fy), Vector2(-3 + flow, -14 + fy), Vector2(-27 + flow, -10 + fy), robe.darkened(0.12))
	_quad(b, Vector2(-1, -70 + fy), Vector2(17, -70 + fy), Vector2(27 + flow, -10 + fy), Vector2(5 + flow, -14 + fy), robe)
	_quad(b, Vector2(-27, -118 + breathe + fy), Vector2(27, -118 + breathe + fy), Vector2(17, -64 + fy), Vector2(-17, -64 + fy), robe)
	_tri(b, Vector2(-13, -118 + breathe + fy), Vector2(13, -118 + breathe + fy), Vector2(0, -86 + fy), skin)
	b.draw_line(Vector2(-24 * f, -112 + breathe + fy), Vector2(16 * f, -68 + fy), cloth, 8.0)
	b.draw_line(Vector2(-18, -66 + fy), Vector2(18, -66 + fy), gold, 6.0)
	b.draw_line(Vector2(3 * f, -64 + fy), Vector2(6 * f + flow, -26 + fy), cloth, 6.0)
	# Wide collar of gold plates
	for i in 7:
		var ang := PI * (0.1 + 0.8 * i / 6.0)
		b.draw_circle(Vector2(cos(ang) * 25.0, -122 + sin(ang) * 14.0 + breathe + fy), 4.5, gold if i % 2 == 0 else Color(0.2, 0.6, 0.62, a))
	# Arms with wide sleeves (one stretched out while firing)
	var hand := Vector2(34 * f, -84 + breathe + fy)
	if b.ai == Enemy.AI.ATTACK and b._attack in ["barrage", "big_bang", "skyfall"]:
		hand = Vector2(58 * f, -96 + fy)
		b.draw_circle(hand + Vector2(10 * f, 0), 12.0 + sin(b._anim * 40.0) * 3.0, Color(1.0, 0.85, 0.45, 0.6 * a))
	var sh := Vector2(24 * f, -112 + breathe + fy)
	var mid := sh.lerp(hand, 0.65)
	b.draw_line(sh, hand, skin, 7.0)
	_tri(b, sh, mid + Vector2(0, -6), mid + Vector2(-f * 4, 17), robe.lightened(0.08))
	b.draw_circle(hand, 6.5, skin)
	b.draw_line(Vector2(-24 * f, -112 + breathe + fy), Vector2(-33 * f, -76 + fy), skin, 7.0)
	_tri(b, Vector2(-24 * f, -114 + breathe + fy), Vector2(-28 * f, -86 + fy), Vector2(-40 * f, -72 + fy), robe.darkened(0.1))
	# Bald head, gold sign on the brow, long white chin beard
	b.draw_circle(head, 13.5, skin)
	_tri(b, head + Vector2(1 * f, 9), head + Vector2(11 * f, 7), head + Vector2(8 * f, 27), cloth)
	b.draw_line(head + Vector2(2 * f, -3), head + Vector2(10 * f, -3), Color(1.0, 0.9, 0.5, a) if awake else Color(0.12, 0.08, 0.06, a), 2.5)
	b.draw_circle(head + Vector2(6 * f, -8), 2.5, gold)


static func _ren(b: Boss, f: float, breathe: float, white: bool, a: float) -> void:
	# Master of the shadows: a thin wanderer under a cone hat, in a mantle of
	# leaves, with a curved dagger.
	var leaf := _c(Color(0.2, 0.33, 0.22), white, a)
	var bark := _c(Color(0.3, 0.22, 0.17), white, a)
	var straw := _c(Color(0.72, 0.6, 0.36), white, a)
	var skin := _c(Color(0.7, 0.56, 0.46), white, a)
	var ribbon := _c(Color(0.8, 0.22, 0.2), white, a)
	# Flicker while blinking
	if b.ai == Enemy.AI.WINDUP and b._attack == "blink" and int(b._anim * 30.0) % 2 == 0 and not Settings.reduce_flashes:
		return
	var flow := -f * (12.0 + absf(b.velocity.x) * 0.04)
	b.draw_line(Vector2(-7, -44), Vector2(-10, 0), bark, 8.0)
	b.draw_line(Vector2(7, -44), Vector2(10, 0), bark, 8.0)
	_quad(b, Vector2(-15, -112 + breathe), Vector2(15, -112 + breathe), Vector2(12, -40), Vector2(-12, -40), bark)
	# Mantle: three rows of leaves, each row wider than the one above
	for row in 3:
		var y := -58.0 - row * 21.0 + breathe * 0.5
		var half := 28.0 - row * 5.0
		for i in 6:
			var x := lerpf(-half, half, i / 5.0)
			var tip := Vector2(x * 1.15 + flow * (1.0 - row * 0.3), y + 27.0 + sin(b._anim * 3.0 + i * 1.3 + row) * 3.0)
			_tri(b, Vector2(x - 7, y - 4), Vector2(x + 7, y - 4), tip, leaf.lightened(0.05 * row + (0.09 if i % 2 == 0 else 0.0)))
	_quad(b, Vector2(-15, -118 + breathe), Vector2(15, -118 + breathe), Vector2(24, -98 + breathe), Vector2(-24, -98 + breathe), leaf.darkened(0.15))
	# Head in the shadow of the hat: only the eyes are clear
	var head := Vector2(3 * f, -131 + breathe)
	b.draw_circle(head, 11.0, skin.darkened(0.55))
	b.draw_circle(head + Vector2(6 * f, 0), 2.4, Color(1.0, 0.75, 0.25, a))
	b.draw_circle(head + Vector2(0, 0), 2.0, Color(1.0, 0.75, 0.25, a))
	_tri(b, head + Vector2(-29, -3), head + Vector2(29, -3), head + Vector2(0, -26), straw)
	b.draw_line(head + Vector2(-29, -3), head + Vector2(29, -3), straw.darkened(0.35), 3.0)
	for i in 3:
		b.draw_line(head + Vector2(0, -25), head + Vector2(-14 + i * 14, -4), straw.darkened(0.2), 1.5)
	# Two ribbons on the rim
	for i in 2:
		var top := head + Vector2(-f * (20 + i * 6), -3)
		b.draw_polyline(PackedVector2Array([top, top + Vector2(flow * 0.5, 15 + sin(b._anim * 5.0 + i) * 3.0), top + Vector2(flow * 1.2, 30)]), ribbon, 3.0)
	# Dagger; while casting both hands gather shadow
	var hand := Vector2(20 * f, -86 + breathe)
	if b.ai == Enemy.AI.WINDUP:
		hand = Vector2(10 * f, -102 + breathe)
		b.draw_circle(hand, 13.0, Color(0.1, 0.25, 0.15, 0.7 * a))
		b.draw_arc(hand, 13.0, b._anim * 6.0, b._anim * 6.0 + 4.0, 12, Color(0.6, 1.0, 0.6, 0.8 * a), 2.0)
	b.draw_line(Vector2(12 * f, -104 + breathe), hand, bark.lightened(0.1), 6.0)
	b.draw_circle(hand, 5.0, skin)
	if b.ai != Enemy.AI.WINDUP:
		var c0 := hand + Vector2(4 * f, -2)
		_tri(b, c0, c0 + Vector2(16 * f, -7), c0 + Vector2(13 * f, 2), Color(0.8, 0.85, 0.82, a))
		_tri(b, c0 + Vector2(16 * f, -7), c0 + Vector2(13 * f, 2), c0 + Vector2(25 * f, -19), Color(0.8, 0.85, 0.82, a))


## Sun disc worn behind the head: dull metal at first, shining with rays
## once it is awake.
static func sun_disc(b: Boss, at: Vector2, r: float, awake: bool, a: float) -> void:
	var gold := Color(1.0, 0.82, 0.36, a) if awake else Color(0.6, 0.46, 0.24, a)
	if awake:
		b.draw_circle(at, r * 1.9, Color(gold, 0.16 * a))
	for i in 12:
		var d := Vector2.from_angle((b._anim * 0.5 if awake else 0.0) + i * TAU / 12.0)
		var ln := r * (1.35 if not awake else 1.65 + 0.2 * sin(b._anim * 5.0 + i * 2.0))
		_tri(b, at + d * r + d.orthogonal() * r * 0.14, at + d * ln, at + d * r - d.orthogonal() * r * 0.14, gold)
	b.draw_arc(at, r, 0, TAU, 28, gold, 4.0)
	b.draw_arc(at, r * 0.8, 0, TAU, 28, Color(gold, 0.5 * a), 1.5)
