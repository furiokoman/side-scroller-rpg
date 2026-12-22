extends "res://scripts/player/player_body.gd"
## The player (also the co-op partner's copy and every shadow clone).
## This file is the look: body, sword or fists, auras, charge effects, all
## drawn by code, no image files needed. What the player does (movement,
## combo, damage, co-op) is in player_body.gd.


## Current sword angle in radians (0 = pointing forward).
func _sword_angle() -> float:
	if state != State.ATTACK:
		return deg_to_rad(-120.0) if _floor() else deg_to_rad(-60.0)
	var move: Dictionary = _move()
	var arc: Vector2 = move.arc
	var t := _attack_time
	var k: float
	if t < move.startup:
		k = 0.0
	else:
		k = clampf((t - move.startup) / float(move.active), 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)  # ease out = snappy
	return deg_to_rad(lerpf(arc.x, arc.y, k))


## Aura color: evolution mode first, then the most-used path.
func _aura() -> Color:
	if skills and skills.mode != "":
		return SkillData.MODES[skills.mode].color
	var p := puppet_path if puppet else GameState.dominant_path()
	if p == "":
		return Color(0, 0, 0, 0)
	return SkillData.PATHS[p].color


func _player_hair(id: int) -> Color:
	return PLAYER_HAIR[clampi(id - 1, 0, PLAYER_HAIR.size() - 1)]


func _draw() -> void:
	if is_clone:
		# Small HP bar over every clone (yours and the partner's).
		var cw := 32.0 * clampf(hp / maxf(1.0, float(stats.get("max_hp", 100.0))), 0.0, 1.0)
		draw_rect(Rect2(-16, -104, 32, 3), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(-16, -104, cw, 3), Color(0.85, 0.9, 1.0))
	elif puppet:
		# Name tag over the partner.
		var font := ThemeDB.fallback_font
		var tag := "Spieler %d  %s" % [net_owner, puppet_name]
		var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string_outline(font, Vector2(-w * 0.5, -112), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(-w * 0.5, -112), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _player_hair(net_owner).lightened(0.3))
		var hpw := 40.0 * clampf(hp / maxf(1.0, float(stats.get("max_hp", 100.0))), 0.0, 1.0)
		draw_rect(Rect2(-20, -106, 40, 4), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-20, -106, hpw, 4), Color(0.4, 1.0, 0.5))
	var f := facing
	# Blink while invulnerable after a hit.
	var blinking: bool = _iframes > 0.0 and state != State.HURT
	self_modulate.a = 0.55 if blinking and Settings.reduce_flashes else 1.0
	if blinking and not Settings.reduce_flashes and int(_iframes * 20.0) % 2 == 0:
		return

	var path := puppet_path if puppet else GameState.dominant_path()
	var mode: String = skills.mode if skills else ""

	# --- Super-Saiyajin: stage shown (flickers while transforming) ---
	var modes: Array = skills.modes if skills else []
	var powering: bool = skills != null and skills.powering_up()
	var ssj: int = skills.ssj_stage if (skills and "super_saiyan" in modes) else 0
	if powering and (Settings.reduce_flashes or int(_anim * 14.0) % 2 == 0):
		ssj = skills.powerup_target
	var ssj_lvl := puppet_ssj_lvl if puppet else GameState.prof_level("super_saiyan")

	# --- Aura (behind the body) ---
	var aura := _aura()
	if ssj > 0 or powering:
		_draw_ssj_aura(ssj, ssj_lvl, powering)
	elif aura.a > 0.0:
		var strength := 0.25 if mode != "" else clampf((puppet_path_lvl if puppet else GameState.path_level(path)) * 0.04, 0.0, 0.18)
		for i in 3:
			var r := 46.0 + i * 12.0 + sin(_anim * 9.0 + i * 1.7) * 5.0
			draw_circle(Vector2(0, -44), r, Color(aura, strength / (i + 1)))
		if mode != "":
			# Flame tongues rising from the aura
			for i in 5:
				var x := sin(_anim * 5.0 + i * 2.3) * 26.0
				var h := 60.0 + fmod(_anim * 160.0 + i * 37.0, 50.0)
				draw_line(Vector2(x, -10), Vector2(x * 0.6, -h - 30.0), Color(aura, 0.35), 5.0)
	if ssj > 0:
		_draw_ssj_sparks(ssj, ssj_lvl)
	if "gear" in modes:
		for i in 4:
			var y := -fmod(_anim * 90.0 + i * 25.0, 100.0)
			draw_circle(Vector2(sin(_anim * 3.0 + i) * 20.0, y - 10.0), 8.0 + i * 2.0, Color(1, 1, 1, 0.12))
	if shield > 0.0:
		draw_arc(Vector2(0, -44), 52.0, 0, TAU, 32, Color(0.5, 0.8, 1.0, 0.6), 3.0)
	if flying:
		# Ki trail under the feet while flying.
		for i in 3:
			var y := 6.0 + i * 14.0 + fmod(_anim * 120.0, 14.0)
			draw_circle(Vector2(sin(_anim * 20.0 + i) * 4.0, y), 10.0 - i * 3.0, Color(0.7, 0.95, 1.0, 0.35 - i * 0.1))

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
	var hair := _player_hair(net_owner if puppet else (Net.spieler if Net.in_room() else 1))
	var scarf := Color(0.9, 0.2, 0.25)
	if path == "technique":
		scarf = Color(1.0, 0.5, 0.1)
	elif path == "power":
		scarf = Color(0.3, 0.5, 0.95)
	if ssj > 0:
		hair = Color(1.0, 0.9, 0.3) if ssj < 2 else Color(1.0, 0.93, 0.45)
		if ssj >= 4:
			hair = Color(0.3, 0.75, 1.0)   # SSJ Blue
	if "bankai" in modes:
		coat = Color(0.05, 0.03, 0.05)
		scarf = Color(0.6, 0.05, 0.08)
	if "sage" in modes:
		scarf = Color(1.0, 0.5, 0.1)
	if is_fist() and modes.is_empty():
		# Brawler look: open vest, red sash
		coat = coat.lerp(Color(0.35, 0.2, 0.12), 0.6) if state != State.HURT else coat

	# Legs (simple run cycle)
	var moving := absf(velocity.x) > 30.0 and _floor() and state == State.NORMAL
	var swing := sin(_run_cycle) * 10.0 if moving else 0.0
	var air := not _floor()
	var leg_l := Vector2(-6 + swing, 0) if not air else Vector2(-10, -8)
	var leg_r := Vector2(6 - swing, 0) if not air else Vector2(8, -14)
	if ssj == 3:
		# SSJ3: long mane down the back (behind the body).
		var back := -f
		var sway := sin(_anim * 6.0) * 3.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-10 * back, -88), Vector2(14 * back, -84),
			Vector2(22 * back + sway, -50), Vector2(18 * back + sway, -24),
			Vector2(8 * back + sway, -30), Vector2(2 * back, -60),
		]), hair)
	draw_line(Vector2(-5, -30), leg_l, coat, 8.0)
	draw_line(Vector2(5, -30), leg_r, coat, 8.0)

	# Torso / coat
	var lean := 4.0 * f if (moving or state != State.NORMAL) else 0.0
	var torso := PackedVector2Array([
		Vector2(-13 + lean, -64), Vector2(13 + lean, -64),
		Vector2(16, -26), Vector2(-16, -26),
	])
	draw_colored_polygon(torso, coat)
	draw_line(Vector2(-15, -36), Vector2(15, -36), trim, 3.0)  # belt
	# Scarf flowing behind
	var flow := -f * (14.0 + absf(velocity.x) * 0.03)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8 + lean, -66), Vector2(8 + lean, -66),
		Vector2(flow + lean, -58 + sin(_run_cycle * 0.7) * 3.0),
	]), scarf)

	# Head + spiky hair
	var head := Vector2(lean, -76)
	draw_circle(head, 11.0, skin)
	var spike: float = MasteryData.SSJ_STAGES[ssj - 1].spike if ssj > 0 else 1.0
	var hair_pts := PackedVector2Array()
	for p: Vector2 in [Vector2(-13, 2), Vector2(-16, -12), Vector2(-6, -12), Vector2(-2, -22),
			Vector2(4, -13), Vector2(13, -16), Vector2(12, -4), Vector2(0, -7)]:
		hair_pts.append(head + Vector2(p.x * f, p.y * spike))  # mirror with facing
	draw_colored_polygon(hair_pts, hair)
	if path == "technique" or "sage" in modes:
		# Forehead protector
		draw_line(head + Vector2(-11, -5), head + Vector2(11, -5), Color(0.2, 0.25, 0.5), 4.0)
		draw_rect(Rect2(head + Vector2(-4 + 3 * f, -7), Vector2(8, 4)), Color(0.8, 0.85, 0.9))
	if "sage" in modes:
		draw_line(head + Vector2(3 * f, -1), head + Vector2(9 * f, -1), Color(1.0, 0.4, 0.1), 3.0)
	draw_circle(head + Vector2(5 * f, -1), 2.0, Color(0.1, 0.1, 0.15) if not "bankai" in modes else Color(0.9, 0.1, 0.1))
	if powering:
		# Scream: open mouth and shout lines.
		var mouth := head + Vector2(6 * f, 5)
		draw_circle(mouth, 3.0 + sin(_anim * 40.0) * 0.8, Color(0.25, 0.05, 0.05))
		for i in 3:
			var ray := deg_to_rad(-35.0 + i * 30.0)
			var d := Vector2(cos(ray) * f, sin(ray))
			var r0 := 16.0 + fmod(_anim * 120.0 + i * 7.0, 14.0)
			draw_line(mouth + d * r0, mouth + d * (r0 + 9.0), Color(1, 1, 1, 0.8), 2.0)
	if is_fist():
		_draw_fists(f, lean, modes)
		draw_set_transform(Vector2.ZERO)
		_draw_charge(f)
		return

	# Sword: hand at shoulder, blade rotates with the swing
	var hand := Vector2(8 * f + lean, -50)
	var ang := _sword_angle()
	var dir := Vector2(cos(ang) * f, sin(ang))
	var blade_len := 62.0 * stat("reach_mult")
	var blade_col := Color(0.85, 0.9, 1.0)
	var blade_w := 4.0
	if path == "sword" or "bankai" in modes:
		blade_col = Color(0.12, 0.1, 0.12) if "bankai" in modes else Color(0.75, 0.78, 0.85)
		blade_w = 6.0
	if path == "power" and mode == "":
		# Haki-hardened fist
		draw_circle(hand + dir * 4.0, 7.0, Color(0.15, 0.12, 0.2))
	draw_line(hand - dir * 10.0, hand, Color(0.3, 0.2, 0.15), 5.0)          # grip
	draw_line(hand + dir.orthogonal() * 6.0, hand - dir.orthogonal() * 6.0, Color(0.85, 0.7, 0.2), 4.0)  # guard
	draw_line(hand, hand + dir * blade_len, blade_col, blade_w)              # blade
	draw_line(hand, hand + dir * blade_len, Color(1, 1, 1, 0.6) if not "bankai" in modes else Color(0.9, 0.1, 0.1, 0.8), 1.5)

	# Slash trail during active frames
	if state == State.ATTACK:
		var move: Dictionary = _move()
		var t := _attack_time
		if t >= move.startup and t <= move.startup + move.active + 0.06:
			var arc: Vector2 = move.arc
			var a0 := deg_to_rad(arc.x)
			var a1 := ang
			var fade := 1.0 - clampf((t - move.startup - move.active) / 0.06, 0.0, 1.0)
			var trail_col := Color(0.7, 0.9, 1.0, 0.55 * fade)
			if _combo_index == _combo().size() - 1:
				trail_col = Color(1.0, 0.8, 0.4, 0.65 * fade)
			if "bankai" in modes:
				trail_col = Color(0.8, 0.05, 0.1, 0.7 * fade)
			elif aura.a > 0.0:
				trail_col = Color(aura.lerp(trail_col, 0.5), trail_col.a)
			# Mirror angles when facing left.
			if f < 0.0:
				a0 = PI - a0
				a1 = PI - a1
			draw_arc(hand, blade_len * 0.8, a0, a1, 16, trail_col, 18.0)
			draw_arc(hand, blade_len * 0.98, a0, a1, 16, Color(1, 1, 1, 0.8 * fade), 3.0)

	draw_set_transform(Vector2.ZERO)
	_draw_charge(f)


## Super-Saiyajin aura: grows with the stage and the SSJ mastery; while
## transforming it flares into a pillar of light.
func _draw_ssj_aura(stage: int, lvl: int, powering: bool) -> void:
	var gold := Color(1.0, 0.85, 0.2) if stage < 4 else Color(0.25, 0.65, 1.0)
	var aura := MasteryData.ssj_aura_scale(lvl) * float(MasteryData.SSJ_STAGES[maxi(stage, 1) - 1].aura)
	if powering:
		aura *= 1.25 + 0.15 * sin(_anim * 30.0)
		# Light pillar
		var w := 34.0 * aura
		draw_rect(Rect2(-w * 0.5, -260, w, 266), Color(1.0, 0.95, 0.6, 0.18))
		draw_rect(Rect2(-w * 0.2, -260, w * 0.4, 266), Color(1, 1, 1, 0.22))
		# Ground ring
		var rr := fmod(_anim * 220.0, 90.0) * aura
		draw_arc(Vector2(0, 0), 20.0 + rr, PI, TAU, 20, Color(gold, 0.5 * (1.0 - rr / (90.0 * aura))), 3.0)
	# Bigger aura = thinner, so the fight stays readable.
	var strength := (0.28 if stage < 3 else 0.32) / sqrt(aura)
	for i in 3:
		var r := (46.0 + i * 12.0 + sin(_anim * 9.0 + i * 1.7) * 5.0) * aura
		draw_circle(Vector2(0, -44), r, Color(gold, strength / (i + 1)))
	# Flame tongues rising from the aura: more and taller with stage / mastery.
	var tongues := 5 + 2 * maxi(stage, 1)
	for i in tongues:
		var x := sin(_anim * 5.0 + i * 2.3) * 26.0 * aura
		var h := (60.0 + fmod(_anim * 160.0 + i * 37.0, 50.0)) * aura
		draw_line(Vector2(x, -10), Vector2(x * 0.6, -h - 30.0), Color(gold.lightened(0.2), 0.3), 4.0 + aura)


## Blue-white lightning around the body: from SSJ2 on always, and more
## and bigger sparks with mastery.
func _draw_ssj_sparks(stage: int, lvl: int) -> void:
	var rate := MasteryData.ssj_spark_rate(lvl) * (1.0 + 0.8 * (stage - 1))
	var size := MasteryData.ssj_spark_size(lvl) * (1.0 + 0.2 * (stage - 1))
	# Expected sparks this frame (redrawn every physics frame, ~60/s).
	if Settings.reduce_flashes:
		rate *= 0.25
	var n := int(rate / 20.0) + (1 if randf() < fmod(rate / 20.0, 1.0) else 0)
	var spread := 30.0 * MasteryData.ssj_aura_scale(lvl)
	for i in n:
		var a := Vector2(randf_range(-spread, spread), randf_range(-100, -10))
		var pts := PackedVector2Array([a])
		for k in 3:
			a += Vector2(randf_range(-7, 7), randf_range(6, 12)) * size
			pts.append(a)
		draw_polyline(pts, Color(0.7, 0.9, 1.0), 2.0 * size)
		draw_polyline(pts, Color(1, 1, 1, 0.7), 0.8 * size)


## Energy ball in front of the hands while charging a beam; grows with the
## charge (no limit on power, the drawing stops growing at some point).
func _draw_charge(f: float) -> void:
	if skills == null or skills.charge_t < 0.0:
		return
	var pw: float = skills.charge_power()
	var r := MasteryData.kame_ball_radius(pw)
	var elev: float = puppet_aim if puppet else skills.aim
	var dirv: Vector2 = skills.aim_dir(f, elev)
	# The ball touches the hands and grows away from the player.
	var pos := Vector2(0, -48.0) + dirv * (14.0 + r)
	# Aim guide: where the beam will go.
	if skills.charge_t >= 0.15:
		for i in 6:
			var p0 := pos + dirv * (r + 30.0 + i * 46.0)
			draw_line(p0, p0 + dirv * 22.0, Color(0.6, 0.9, 1.0, 0.5 - i * 0.07), 3.0)
	# Super / 10× Kamehameha: own colors and a bigger halo.
	var tier: int = puppet_kame_tier if puppet else skills.kame_tier()
	var cols: Array = MasteryData.kame_colors(tier)
	var col: Color = cols[0]
	var flick := 1.0 + 0.08 * sin(_anim * 40.0)
	draw_circle(pos, r * (1.6 + 0.5 * tier) * flick, Color(col, 0.18))
	draw_circle(pos, r * flick, Color(col, 0.75))
	draw_circle(pos, r * 0.45, Color(cols[1], 0.95))
	if tier >= 2:
		for i in 3:
			var la := _anim * 17.0 + i * 2.1
			var p1 := pos + Vector2.from_angle(la) * r * 1.1
			draw_line(p1, p1 + Vector2.from_angle(la + 1.2) * r * 0.7, Color(0.85, 0.8, 1.0, 0.9), 2.0)
	# Sparks being pulled in
	for i in 4:
		var a := _anim * 6.0 + i * TAU / 4.0
		var d := r * 2.2 - fmod(_anim * 120.0 + i * 13.0, r * 1.4)
		draw_line(pos + Vector2.from_angle(a) * d, pos + Vector2.from_angle(a) * (d - 8.0), Color(col.lightened(0.4), 0.8), 2.0)


## Fist style: sword on the back, two fists that punch with the combo.
func _draw_fists(f: float, lean: float, modes: Array) -> void:
	# Sheathed sword across the back
	draw_line(Vector2(-14 * f + lean, -70), Vector2(10 * f + lean, -30), Color(0.25, 0.2, 0.2), 5.0)
	var skin := Color(1.0, 0.82, 0.66)
	var fist_col := skin
	if (GameState.has_flag("armament") and not puppet) or "gear" in modes:
		fist_col = Color(0.12, 0.1, 0.16)   # Haki-hardened
	var size := 7.0 * (1.6 if "gear" in modes else 1.0)
	var shoulder := Vector2(6 * f + lean, -56)
	var back_shoulder := Vector2(-4 * f + lean, -56)
	# Guard pose
	var front := shoulder + Vector2(16 * f, 4)
	var back := back_shoulder + Vector2(12 * f, -2)
	if state == State.ATTACK:
		var move: Dictionary = _move()
		var t := _attack_time
		var k := 0.0
		if t >= move.startup:
			k = clampf((t - move.startup) / float(move.active), 0.0, 1.0)
			k = 1.0 - pow(1.0 - k, 3.0)
		var reach := 40.0 * stat("reach_mult") * fist_reach()
		var hgt: float = -float(move.get("punch", 0.0)) * 30.0
		var punch_end := shoulder + Vector2(reach * f, hgt)
		if _combo_index % 2 == 1:
			back = back_shoulder.lerp(back_shoulder + Vector2(reach * 1.1 * f, hgt), k)
		else:
			front = front.lerp(punch_end, k)
		# Impact streaks
		if k > 0.2 and k < 1.0:
			var tip := back if _combo_index % 2 == 1 else front
			var c := _aura() if _aura().a > 0.0 else Color(1.0, 0.85, 0.5)
			for i in 3:
				draw_line(tip - Vector2(f * (12 + i * 8), -6 + i * 6), tip - Vector2(f * (26 + i * 10), -6 + i * 6), Color(c, 0.6 * (1.0 - k)), 3.0)
			if _combo_index == _combo().size() - 1:
				draw_circle(tip, 20.0 * k, Color(c, 0.25 * (1.0 - k)))
	# Sleeve up to the elbow, then (stretched) rubber arm in skin color.
	for arm: Array in [[back_shoulder, back], [shoulder, front]]:
		var a0: Vector2 = arm[0]
		var a1: Vector2 = arm[1]
		var elbow := a0 + (a1 - a0).limit_length(20.0)
		draw_line(a0, elbow, Color(0.15, 0.12, 0.18), 6.0)
		if a0.distance_to(a1) > 20.0:
			draw_line(elbow, a1, skin.darkened(0.1), 4.0 if a0.distance_to(a1) > 60.0 else 5.0)
	draw_circle(back, size, fist_col.darkened(0.2))
	draw_circle(front, size, fist_col)
	# Wraps on the fists
	draw_line(front + Vector2(-size * 0.6, 0), front + Vector2(size * 0.6, 0), Color(0.9, 0.9, 0.95, 0.8), 2.0)
