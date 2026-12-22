extends RefCounted
## Bodies of the bosses that came after the first five (those are drawn in
## boss.gd). Everything is drawn by the boss node `b` itself; feet at the
## origin, `f` = facing, `a` = alpha, `white` = hit flash.
##
## "rig" is a humanoid built from BossData `look`:
##   bulk     width factor
##   body / trim / skin / hair   colors
##   head     hair, spiky, bald, helmet, block, blank, flame
##   weapon   katana, kunai, bell, stone, fists, claws, none
##   extras   sash, scarf, mustache, aura, drip, plates, wisps, fire, glass

static func draw(b, f: float, breathe: float, white: bool, a: float) -> void:
	match b.kind:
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


static func _tri(b, p0: Vector2, p1: Vector2, p2: Vector2, c: Color) -> void:
	b.draw_colored_polygon(PackedVector2Array([p0, p1, p2]), c)


static func _quad(b, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, c: Color) -> void:
	_tri(b, p0, p1, p2, c)
	_tri(b, p0, p2, p3, c)


# ---------------------------------------------------------------------------
# Rig
# ---------------------------------------------------------------------------

static func _rig(b, f: float, breathe: float, white: bool, a: float) -> void:
	var look: Dictionary = b.def.get("look", {})
	var sz: Vector2 = b.data.size
	var h: float = sz.y
	var w: float = sz.x * 0.5
	var bulk: float = look.get("bulk", 1.0)
	var extras: Array = look.get("extras", [])
	var body: Color = b._c(look.get("body", Color(0.15, 0.15, 0.2)), white, a)
	var trim: Color = b._c(look.get("trim", Color(0.9, 0.3, 0.3)), white, a)
	var skin: Color = b._c(look.get("skin", Color(0.95, 0.8, 0.65)), white, a)
	var hair: Color = b._c(look.get("hair", Color(0.1, 0.1, 0.12)), white, a)
	var t: float = b._anim
	var super_form: bool = b.form == "super"
	var hov := 0.0
	if b._fly:
		hov = sin(t * 3.0) * 4.0

	if "aura" in extras or super_form:
		var ac := Color(1.0, 0.85, 0.3) if not super_form else Color(0.6, 0.95, 1.0)
		for i in 3:
			b.draw_circle(Vector2(0, -h * 0.5), h * (0.5 + 0.1 * i) + sin(t * 9.0 + i) * 5.0, Color(ac, 0.14 * a / (i + 1)))
		for i in 5:
			var x := (i - 2) * w * 0.5
			_tri(b, Vector2(x - 8, 0), Vector2(x + 8, 0), Vector2(x + sin(t * 7.0 + i) * 8.0, -h * (0.7 + 0.25 * sin(t * 10.0 + i * 1.7))), Color(ac, 0.22 * a))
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
			b.draw_circle(head, hr, skin)
			match String(look.get("head", "hair")):
				"spiky":
					for i in 5:
						var x := (i - 2) * hr * 0.5
						_tri(b, head + Vector2(x - 5, -hr * 0.3), head + Vector2(x + 5, -hr * 0.3), head + Vector2(x * 1.5, -hr * (2.0 if i == 2 else 1.6)), hair)
				"bald":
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
static func stone(b, at: Vector2, a: float) -> void:
	var beat := maxf(0.0, sin(b._anim * TAU / 3.4 * 2.0))
	_quad(b, at + Vector2(-26, 0), at + Vector2(-18, -40), at + Vector2(20, -44), at + Vector2(28, 0), Color(0.35, 0.36, 0.42, a))
	b.draw_circle(at + Vector2(1, -22), 9.0 + 4.0 * beat, Color(1.0, 0.45, 0.45, (0.5 + 0.4 * beat) * a))
	b.draw_circle(at + Vector2(1, -22), 4.0, Color(1.0, 0.9, 0.9, a))


# ---------------------------------------------------------------------------
# Special bodies
# ---------------------------------------------------------------------------

## Giant cracked mask with two ghost hands; shrinks from bar to bar.
static func _mask(b, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var c := Vector2(0, -sz.y * 0.5 + sin(b._anim * 2.4) * 5.0)
	var rx := sz.x * 0.5
	var ry := sz.y * 0.5
	var bone: Color = b._c(Color(0.95, 0.94, 0.9), white, a)
	var pts := PackedVector2Array()
	for i in 16:
		var ang := TAU * float(i) / 16.0
		var jag := 1.0 - (0.16 if i in [2, 3, 11] and b.bar_i >= 1 else 0.0) - (0.2 if i in [6, 7, 13] and b.bar_i >= 2 else 0.0)
		pts.append(c + Vector2(cos(ang) * rx * jag, sin(ang) * ry * jag * (1.1 if sin(ang) > 0.0 else 0.9)))
	for i in 16:
		_tri(b, c, pts[i], pts[(i + 1) % 16], bone)
	# Horns
	for side in [-1.0, 1.0]:
		_tri(b, c + Vector2(side * rx * 0.5, -ry * 0.7), c + Vector2(side * rx * 0.85, -ry * 0.45), c + Vector2(side * rx * 1.15, -ry * 1.45), bone)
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
static func puddle(b, a: float) -> void:
	var w: float = 70.0 + sin(b._anim * 5.0) * 8.0
	b.draw_set_transform(Vector2(0, -3), 0.0, Vector2(1.0, 0.2))
	b.draw_circle(Vector2.ZERO, w, Color(0.03, 0.0, 0.08, 0.9 * a))
	b.draw_circle(Vector2.ZERO, w * 0.6, Color(0.2, 0.05, 0.35, 0.8 * a))
	b.draw_set_transform(Vector2.ZERO)
	b.draw_circle(Vector2(-12, -5), 3.0, Color(1, 1, 1, 0.9 * a))
	b.draw_circle(Vector2(12, -5), 3.0, Color(1, 1, 1, 0.9 * a))


static func _shadow(b, f: float, breathe: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var dark: Color = b._c(Color(0.03, 0.0, 0.08), white, a)
	var rim: Color = b._c(Color(0.5, 0.25, 0.85), white, a)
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
static func _throne(b, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var bob := sin(b._anim * 2.0) * 5.0
	var stone_c: Color = b._c(Color(0.09, 0.06, 0.14), white, a)
	var trim: Color = b._c(Color(0.55, 0.4, 0.9), white, a)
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
		var m: Color = b._c(Color(0.95, 0.94, 0.9) if awake else Color(0.5, 0.5, 0.55), white, a)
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
static func _blades(b, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var c := Vector2(0, -sz.y * 0.55)
	var steel: Color = b._c(Color(0.78, 0.8, 0.88), white, a)
	var dark: Color = b._c(Color(0.05, 0.02, 0.1), white, a)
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
static func _flood(b, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var w := sz.x * 0.5
	var water: Color = b._c(Color(0.03, 0.03, 0.1), white, a)
	var foam: Color = b._c(Color(0.55, 0.45, 0.95), white, a)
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
static func _sun(b, white: bool, a: float) -> void:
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
static func _kraken(b, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var w := sz.x * 0.5
	var bob := sin(b._anim * 1.6) * 6.0
	var skin: Color = b._c(Color(0.14, 0.2, 0.3), white, a)
	var belly: Color = b._c(Color(0.5, 0.6, 0.7), white, a)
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
static func _moth(b, f: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var c := Vector2(0, -sz.y * 0.5)
	var flap := sin(b._anim * (22.0 if b.stunned <= 0.0 else 4.0)) * 0.35
	var wing: Color = b._c(Color(0.2, 0.16, 0.24), white, a)
	var dust: Color = b._c(Color(0.75, 0.65, 0.5), white, a)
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
static func _rubble(b, f: float, breathe: float, white: bool, a: float) -> void:
	var sz: Vector2 = b.data.size
	var rock: Color = b._c(Color(0.33, 0.3, 0.4), white, a)
	var void_c: Color = b._c(Color(0.5, 0.3, 0.9), white, a)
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
