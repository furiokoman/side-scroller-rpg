extends Node2D
## Enemy projectile. Moves in a straight line (optionally with gravity),
## hits the player's hurtbox, disappears after its lifetime.
## Styles: "kunai" (ninja), "orb" (boss energy ball), "wave" (ground shockwave),
## "cero" (big slow boss ball, jump over it), "pillar" (void pillar erupting
## from the ground after a warning), "beam" (horizontal arena beam after a
## warning, jump over it), "tide" (big ground wave, use scale_k),
## "crescent" (sword wave), "phantom" (afterimage rushing along the ground
## after a warning), "snare" (marked ground that slows and hurts),
## "hook" (chain hook: its knockback drags the target to the thrower),
## "glass" (splinters lying on the ground), "splinter" (flying glass),
## thrown back skills (DefenseData.THROWN): "ray" (light), "rift" (slash),
## "whirl" (Mahlstrom).

var velocity := Vector2.ZERO
var damage := 5
var knockback := Vector2(200, -120)
var style := "kunai"
var lifetime := 2.5
var gravity := 0.0
## Player skills can reflect projectiles (Aura burst in step 3).
var reflected := false
## > 0: explodes on touching the ground (or the player) with this radius.
var blast_radius := 0.0
## > 0: steers toward the player (turn rate).
var homing := 0.0
## > 0: flies out and comes back after this many seconds (anchor, shuriken).
var boomerang := 0.0
## Stays until its lifetime ends and hurts every `hit_every` seconds (fire).
var persistent := false
var hit_every := 0.5
## Draw size multiplier (giant shuriken / big bang).
var scale_k := 1.0
## Leaves a burning patch on the ground when it expires (boss fireball).
var leaves_fire := false
## Seconds of warning before the projectile becomes dangerous (pillar, beam).
## While arming it only draws its telegraph.
var arm := 0.0
## Beam direction (-1 / 1); the beam reaches scale_k * 1000 px that way.
var beam_dir := 1.0

var _hit_cd := 0.0
var _origin := Vector2.ZERO

var _t := 0.0

# --- online co-op ---
var net_id := 0
## Guest side: mirror of the host's projectile (no damage, just drawn).
var net_puppet := false
var _net_target := Vector2.ZERO
var _net_seen := 0.0


func _ready() -> void:
	add_to_group("enemy_projectiles")
	z_index = 20
	_origin = global_position
	_net_target = position
	if not net_puppet and net_id == 0:
		net_id = Net.new_id()


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	if net_puppet:
		_net_seen += delta
		_net_target += velocity * delta
		position = position.lerp(_net_target, 1.0 - exp(-14.0 * delta))
		queue_redraw()
		return
	if _t < arm:
		queue_redraw()
		return
	_hit_cd -= delta
	velocity.y += gravity * delta
	var player = _nearest_target()
	if homing > 0.0 and not reflected and player:
		var want: Vector2 = (player.global_position + Vector2(0, -45) - global_position).normalized() * velocity.length()
		velocity = velocity.lerp(want, clampf(homing * delta, 0.0, 1.0))
	if boomerang > 0.0 and _t > boomerang and not reflected:
		# Fly back to where it came from
		var back := (_origin - global_position)
		velocity = velocity.lerp(back.normalized() * maxf(velocity.length(), 500.0), clampf(4.0 * delta, 0.0, 1.0))
		if back.length() < 40.0:
			queue_free()
			return
	position += velocity * delta
	if _t >= lifetime:
		if blast_radius > 0.0:
			_blast()
		if leaves_fire:
			_leave_fire()
		queue_free()
		return
	if blast_radius > 0.0 and global_position.y >= MapGen.floor_at(global_position.x) - 6.0 and velocity.y > 0.0:
		_blast()
		if leaves_fire:
			_leave_fire()
		queue_free()
		return

	if reflected:
		_hit_enemies()
	elif _hit_cd <= 0.0 and _touching() != null:
		player = _touching()
		if blast_radius > 0.0:
			_blast()
			queue_free()
			return
		if style == "snare" and "env_slow_t" in player:
			player.env_slow_t = maxf(player.env_slow_t, 0.8)
		if "shield" in player and player.shield > 0.0 and player.skills.form_perk("gear", "mirror"):
			reflect()   # Gegenstrom
			if reflected:
				Sfx.play("dash", 1.3)
				return
		if player.take_hit(damage, knockback):
			GameFeel.hit_spark(global_position, signf(velocity.x), Color(1, 0.5, 0.5))
			if not persistent and boomerang <= 0.0:
				queue_free()
				return
		elif "guard" in player and player.guard and player.guard.has_method("parried_now") and player.guard.parried_now():
			reflect()   # parried: back to where it came from, if it can turn around
			if reflected:
				return
		_hit_cd = hit_every
	queue_redraw()


func _leave_fire() -> void:
	var f = get_script().new()
	f.style = "fire"
	f.persistent = true
	f.hit_every = 0.6
	f.damage = maxi(1, damage / 2)
	f.knockback = Vector2(signf(velocity.x) * 150.0, -260.0)
	f.lifetime = 3.5
	f.position = Vector2(global_position.x, MapGen.floor_at(global_position.x))
	get_parent().add_child(f)


func _blast() -> void:
	var ring := preload("res://scripts/fx/ring_fx.gd").new()
	ring.position = global_position
	ring.radius = blast_radius
	ring.color = Color(1.0, 0.55, 0.2)
	get_parent().add_child(ring)
	Sfx.play("explosion", 1.1)
	GameFeel.shake(4.0)
	if net_puppet:
		return
	for pl in get_tree().get_nodes_in_group("targets"):
		if pl.is_alive() and pl.hurtbox().get_center().distance_to(global_position) < blast_radius + 20.0:
			var dir := signf(pl.global_position.x - global_position.x)
			pl.take_hit(damage, Vector2(dir * absf(knockback.x), knockback.y))


func _nearest_target() -> Node:
	var best: Node = null
	var best_d := INF
	for t in get_tree().get_nodes_in_group("targets"):
		if t.is_alive():
			var d: float = t.global_position.distance_squared_to(global_position)
			if d < best_d:
				best_d = d
				best = t
	return best


## First living player whose hurtbox this projectile overlaps.
func _touching() -> Node:
	var r := _rect()
	for t in get_tree().get_nodes_in_group("targets"):
		if t.is_alive() and r.intersects(t.hurtbox()):
			return t
	return null


# --- online co-op ---
func net_state() -> Dictionary:
	return {"id": net_id, "s": style, "x": roundf(global_position.x), "y": roundf(global_position.y),
		"vx": roundf(velocity.x), "vy": roundf(velocity.y), "k": scale_k, "r": reflected, "b": blast_radius,
		"ar": snappedf(maxf(arm - _t, 0.0), 0.01), "bd": beam_dir}


func net_apply(d: Dictionary) -> void:
	_net_seen = 0.0
	_net_target = Vector2(float(d.x), float(d.y))
	velocity = Vector2(float(d.get("vx", 0)), float(d.get("vy", 0)))
	reflected = bool(d.get("r", false))
	beam_dir = float(d.get("bd", beam_dir))
	var ar := float(d.get("ar", 0.0))
	if ar > 0.0 or arm > _t:
		arm = _t + ar


## Sends the projectile back at enemies (used by deflect skills).
func reflect() -> void:
	if reflected or style in ["pillar", "beam", "tide", "fire", "phantom", "snare", "glass"]:
		return
	if net_puppet:
		Net.send({"t": "refl", "id": net_id})
	reflected = true
	velocity.x = -velocity.x * 1.3
	knockback.x = -knockback.x
	_t = 0.0


func _hit_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		if e.hurtbox_rect().intersects(_rect()):
			e.take_hit(damage * 2, knockback, false)
			GameFeel.hit_spark(global_position, signf(velocity.x), Color(0.6, 0.9, 1.0))
			queue_free()
			return


func _rect() -> Rect2:
	if style in ["shuriken", "anchor", "big_bang"]:
		var r := 34.0 * scale_k
		return Rect2(global_position - Vector2(r, r), Vector2(r, r) * 2.0)
	if style == "fire" or style == "glass":
		return Rect2(global_position + Vector2(-40, -36), Vector2(80, 36))
	if style == "crescent":
		return Rect2(global_position + Vector2(-20, -44) * scale_k, Vector2(40, 88) * scale_k)
	if style == "rift":
		return Rect2(global_position + Vector2(-20, -46), Vector2(40, 92))
	if style == "whirl":
		return Rect2(global_position - Vector2(26, 26), Vector2(52, 52))
	if style == "phantom":
		return Rect2(global_position + Vector2(-26, -104), Vector2(52, 104))
	if style == "snare":
		return Rect2(global_position + Vector2(-80, -30), Vector2(160, 30))
	if style == "fireball":
		return Rect2(global_position - Vector2(36, 36), Vector2(72, 72))
	if style == "cero":
		return Rect2(global_position - Vector2(30, 30), Vector2(60, 60))
	if style == "wave" or style == "tide":
		return Rect2(global_position + Vector2(-18, -50) * scale_k, Vector2(36, 50) * scale_k)
	if style == "pillar":
		return Rect2(global_position + Vector2(-30, -340) * scale_k, Vector2(60, 340) * scale_k)
	if style == "beam":
		var length := 1000.0 * scale_k
		return Rect2(global_position + Vector2(0.0 if beam_dir > 0.0 else -length, -26.0), Vector2(length, 52.0))
	return Rect2(global_position - Vector2(12, 8), Vector2(24, 16))


func _draw() -> void:
	var d := signf(velocity.x) if velocity.x != 0.0 else 1.0
	var tint := Color(0.6, 0.9, 1.0) if reflected else Color.WHITE
	match style:
		"orb":
			var c := Color(0.85, 0.2, 0.4) * tint
			draw_circle(Vector2.ZERO, 16.0, Color(c, 0.3))
			draw_circle(Vector2.ZERO, 10.0, c)
			draw_circle(Vector2.ZERO, 5.0, Color(1, 0.9, 0.9))
			draw_line(Vector2.ZERO, Vector2(-d * 30.0, 0), Color(c, 0.4), 8.0)
		"ray":
			var way := velocity.normalized()
			var c := Color(1.0, 0.8, 0.3) * tint
			draw_line(-way * 46.0, way * 16.0, Color(c, 0.35), 14.0)
			draw_line(-way * 30.0, way * 18.0, c, 7.0)
			draw_line(-way * 16.0, way * 16.0, Color(1, 1, 0.92), 3.0)
		"rift":
			# The player's own rift, turned around: its edge glows red.
			var way := velocity.normalized() if velocity != Vector2.ZERO else Vector2(d, 0)
			var side := way.orthogonal()
			var hurt := Color(1.0, 0.35, 0.4) * tint
			draw_colored_polygon(PackedVector2Array([side * 56.0 - way * 12.0, way * 20.0, -side * 56.0 - way * 12.0, -way * 16.0]), hurt)
			draw_colored_polygon(PackedVector2Array([side * 44.0 - way * 10.0, way * 12.0, -side * 44.0 - way * 10.0, -way * 10.0]), Color(0.6, 0.35, 0.95) * tint)
			draw_line(side * 34.0 - way * 6.0, -side * 34.0 - way * 6.0, Color(0.1, 0.03, 0.2), 6.0)
			draw_line(-way * 24.0, -way * 60.0, Color(hurt, 0.35), 18.0)
		"whirl":
			var hurt := Color(1.0, 0.35, 0.4) * tint
			draw_circle(Vector2.ZERO, 32.0, Color(hurt, 0.25))
			draw_circle(Vector2.ZERO, 25.0, Color(0.05, 0.25, 0.3, 0.9))
			for i in 4:
				draw_arc(Vector2.ZERO, 22.0 - i * 3.0, -_t * 16.0 + i * TAU / 4.0, -_t * 16.0 + i * TAU / 4.0 + 2.2, 10, Color(0.3, 0.9, 0.85) * tint, 4.0)
			draw_arc(Vector2.ZERO, 28.0, 0, TAU, 24, hurt, 3.0)
		"cero":
			var c := Color(0.95, 0.15, 0.3) * tint
			var pulse := 1.0 + sin(_t * 25.0) * 0.08
			draw_circle(Vector2.ZERO, 46.0 * pulse, Color(c, 0.2))
			draw_circle(Vector2.ZERO, 32.0 * pulse, Color(c, 0.55))
			draw_circle(Vector2.ZERO, 18.0, Color(1, 0.85, 0.9))
			draw_line(Vector2.ZERO, Vector2(-d * 70.0, 0), Color(c, 0.35), 30.0)
		"pillar":
			_draw_pillar(tint)
		"beam":
			_draw_beam()
		"tide":
			var kk := scale_k
			var wob := sin(_t * 18.0) * 4.0
			var crest := PackedVector2Array([Vector2(-22 * kk * d, 0), Vector2(-10 * kk * d, -52 * kk + wob),
				Vector2(8 * kk * d, -58 * kk), Vector2(22 * kk * d, -30 * kk), Vector2(20 * kk * d, 0)])
			draw_colored_polygon(crest, Color(0.2, 0.5, 0.95, 0.85) * tint)
			draw_polyline(PackedVector2Array([Vector2(-10 * kk * d, -52 * kk + wob), Vector2(8 * kk * d, -58 * kk), Vector2(22 * kk * d, -30 * kk)]), Color(0.85, 0.95, 1.0), 4.0)
			for i in 4:
				draw_circle(Vector2((14 + i * 6) * kk * d, (-44 + i * 9) * kk), 4.0 + i, Color(1, 1, 1, 0.7))
		"wave":
			var k := 0.8 + sin(_t * 30.0) * 0.2
			draw_colored_polygon(PackedVector2Array([
				Vector2(-16, 0), Vector2(-4 * d, -46 * k), Vector2(16, 0),
			]), Color(0.9, 0.3, 0.4, 0.85) * tint)
			draw_line(Vector2(-20, 0), Vector2(20, 0), Color(1, 0.8, 0.8), 3.0)
		"bomb":
			var bk := maxf(scale_k / 1.5, 0.67) if scale_k != 1.0 else 1.0
			draw_circle(Vector2.ZERO, 10.0 * bk, Color(0.12, 0.12, 0.14))
			draw_circle(Vector2(-3, -3) * bk, 3.0 * bk, Color(0.5, 0.5, 0.55))
			draw_circle(Vector2(4, -11) * bk, 3.0 * bk + sin(_t * 30.0), Color(1.0, 0.7, 0.2))
		"crescent":
			# Sword wave: a bright arc bulging the way it flies.
			var cdir := velocity.normalized() if velocity != Vector2.ZERO else Vector2(d, 0)
			var c := Color(0.75, 0.85, 1.0) * tint
			var mid := cdir.angle()
			for i in 3:
				draw_arc(-cdir * (22.0 + 10.0 * i) * scale_k, 46.0 * scale_k, mid - 0.95 + 0.12 * i, mid + 0.95 - 0.12 * i, 12, Color(c, 0.9 - 0.3 * i), 7.0 - 2.0 * i)
		"phantom":
			# Afterimage: flickers where it will start, then rushes.
			var dark := Color(0.12, 0.05, 0.2, 0.85 if _t >= arm else (0.5 if int(_t * 24.0) % 2 == 0 else 0.15))
			var lean := d * (18.0 if _t >= arm else 0.0)
			draw_colored_polygon(PackedVector2Array([Vector2(-16, 0), Vector2(16, 0), Vector2(14 + lean, -78), Vector2(-14 + lean, -78)]), dark)
			draw_circle(Vector2(lean, -90), 13.0, dark)
			draw_circle(Vector2(lean + 5.0 * d, -92), 3.0, Color(1, 0.3, 0.3, dark.a))
			if _t >= arm:
				for i in 3:
					draw_rect(Rect2(-d * (40.0 + i * 26.0) - 8.0, -80.0 + i * 12.0, 16.0, 60.0), Color(0.3, 0.1, 0.5, 0.25 - 0.07 * i))
			else:
				draw_line(Vector2(0, -40), Vector2(d * 140.0, -40), Color(1.0, 0.3, 0.3, 0.5), 3.0)
		"snare":
			var armed := _t >= arm
			var fade3 := clampf(lifetime - _t, 0.0, 1.0)
			var p3 := clampf(_t / maxf(arm, 0.01), 0.0, 1.0)
			draw_set_transform(Vector2(0, -3), 0.0, Vector2(1.0, 0.22))
			draw_circle(Vector2.ZERO, 80.0, Color(0.1, 0.0, 0.2, (0.3 + 0.4 * p3) * fade3))
			draw_arc(Vector2.ZERO, 80.0, 0, TAU, 24, Color(0.8, 0.4, 1.0, (0.4 + 0.5 * p3) * fade3), 6.0)
			draw_set_transform(Vector2.ZERO)
			if armed:
				for i in 5:
					var hx := -60.0 + i * 30.0
					var hh := 26.0 + sin(_t * 9.0 + i * 1.9) * 12.0
					draw_line(Vector2(hx, 0), Vector2(hx + sin(_t * 5.0 + i) * 6.0, -hh), Color(0.15, 0.02, 0.3, 0.9 * fade3), 6.0)
		"hook":
			var c := Color(0.6, 0.62, 0.68) * tint
			var back := _origin - global_position
			var n := int(back.length() / 16.0)
			for i in n:
				draw_circle(back * (float(i) / maxf(n, 1.0)), 2.5, Color(c, 0.8))
			draw_arc(Vector2(d * 4.0, 0), 10.0, -PI * 0.5 if d > 0.0 else PI * 0.5, (PI * 0.6) if d > 0.0 else PI * 1.6, 8, c, 4.0)
			draw_line(Vector2(-d * 8.0, 0), Vector2(d * 4.0, 0), c, 4.0)
		"glass":
			var fade4 := clampf(lifetime - _t, 0.0, 1.0)
			for i in 6:
				var x := -36.0 + i * 14.0
				var h := 10.0 + fmod(float(i) * 7.3 + position.x * 0.13, 12.0)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 0), Vector2(x + 5, 0), Vector2(x + (i % 3 - 1) * 4.0, -h)]), Color(0.75, 0.92, 1.0, 0.8 * fade4))
			draw_line(Vector2(-40, -1), Vector2(40, -1), Color(1, 1, 1, 0.35 * fade4), 2.0)
		"splinter":
			var sd := velocity.normalized() if velocity != Vector2.ZERO else Vector2(d, 0)
			draw_colored_polygon(PackedVector2Array([sd * 14.0, sd.orthogonal() * 4.0 - sd * 6.0, -sd.orthogonal() * 4.0 - sd * 6.0]), Color(0.8, 0.95, 1.0) * tint)
		"spirit":
			var c := Color(0.4, 1.0, 0.55) * tint
			draw_circle(Vector2.ZERO, 14.0, Color(c, 0.25))
			draw_circle(Vector2.ZERO, 8.0, c)
			draw_line(Vector2.ZERO, -velocity.normalized() * 28.0, Color(c, 0.35), 7.0)
		"ki":
			var c := Color(1.0, 0.85, 0.3) * tint
			draw_circle(Vector2.ZERO, 9.0, Color(c, 0.5))
			draw_circle(Vector2.ZERO, 5.0, Color(1, 1, 0.9))
		"big_bang":
			var c := Color(0.4, 0.7, 1.0) * tint
			var pulse := 1.0 + sin(_t * 20.0) * 0.1
			draw_circle(Vector2.ZERO, 40.0 * scale_k * pulse, Color(c, 0.25))
			draw_circle(Vector2.ZERO, 26.0 * scale_k, Color(c, 0.7))
			draw_circle(Vector2.ZERO, 12.0 * scale_k, Color(1, 1, 1))
		"fireball":
			var c := Color(1.0, 0.45, 0.1) * tint
			draw_circle(Vector2.ZERO, 38.0, Color(c, 0.3))
			draw_circle(Vector2.ZERO, 26.0, Color(c, 0.8))
			draw_circle(Vector2.ZERO, 12.0, Color(1.0, 0.9, 0.5))
			for i in 4:
				draw_circle(Vector2(-d * (30 + i * 14), sin(_t * 20.0 + i) * 8.0), 14.0 - i * 3, Color(c, 0.4))
		"fire":
			var fade2 := clampf(lifetime - _t, 0.0, 1.0)
			for i in 5:
				var x := -36.0 + i * 18.0
				var h := 22.0 + sin(_t * 14.0 + i * 1.7) * 10.0
				draw_colored_polygon(PackedVector2Array([Vector2(x - 9, 0), Vector2(x + 9, 0), Vector2(x, -h)]), Color(1.0, 0.45 + i * 0.05, 0.1, 0.8 * fade2))
		"shuriken", "anchor":
			var r := 30.0 * scale_k
			var rot := _t * (18.0 if style == "shuriken" else 9.0)
			if style == "shuriken":
				for i in 4:
					var a := rot + i * PI * 0.5
					draw_colored_polygon(PackedVector2Array([
						Vector2.ZERO + Vector2(cos(a + 0.4), sin(a + 0.4)) * r * 0.3,
						Vector2(cos(a), sin(a)) * r,
						Vector2(cos(a - 0.4), sin(a - 0.4)) * r * 0.3,
					]), Color(0.75, 0.78, 0.85) * tint)
				draw_circle(Vector2.ZERO, r * 0.18, Color(0.2, 0.2, 0.25))
			else:
				var dirv := Vector2(cos(rot), sin(rot))
				draw_line(-dirv * r, dirv * r, Color(0.35, 0.35, 0.4) * tint, 8.0)
				draw_line(dirv.orthogonal() * r * 0.5 + dirv * r * 0.6, -dirv.orthogonal() * r * 0.5 + dirv * r * 0.6, Color(0.35, 0.35, 0.4) * tint, 6.0)
				draw_arc(-dirv * r * 0.6, r * 0.6, rot, rot + PI, 10, Color(0.35, 0.35, 0.4) * tint, 6.0)
			if style == "anchor" and get_parent():
				var back := _origin - global_position
				draw_line(Vector2.ZERO, back.limit_length(400.0), Color(0.5, 0.5, 0.55, 0.6), 2.0)
		_:
			# Kunai with a purple chakra trail
			draw_line(Vector2(-d * 26.0, 0), Vector2(0, 0), Color(0.6, 0.3, 0.9, 0.4) * tint, 6.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(d * 14.0, 0), Vector2(0, -4), Vector2(-d * 6.0, 0), Vector2(0, 4),
			]), Color(0.8, 0.85, 0.9) * tint)
			draw_circle(Vector2(-d * 9.0, 0), 3.0, Color(0.4, 0.3, 0.3))


func _draw_pillar(tint: Color) -> void:
	var k := scale_k
	if _t < arm:
		# Warning: a cracking glow on the ground that grows until it erupts.
		var p := clampf(_t / maxf(arm, 0.01), 0.0, 1.0)
		var w := 30.0 * k
		draw_rect(Rect2(-w, -4, w * 2.0, 6), Color(0.7, 0.2, 1.0, 0.25 + 0.5 * p))
		draw_rect(Rect2(-w * p, -340 * k, w * 2.0 * p, 340 * k), Color(0.6, 0.2, 1.0, 0.07 + 0.08 * p))
		for i in 3:
			var x := (i - 1) * w * 0.6
			draw_line(Vector2(x, 0), Vector2(x + sin(_t * 30.0 + i) * 6.0, -14.0 * p), Color(0.9, 0.6, 1.0, p), 2.0)
		return
	var age := _t - arm
	var rise := clampf(age / 0.12, 0.0, 1.0)
	var fade := clampf((lifetime - _t) / 0.25, 0.0, 1.0)
	var h := 340.0 * k * rise
	var c := Color(0.45, 0.1, 0.85, 0.85 * fade) * tint
	draw_rect(Rect2(-34 * k, -h, 68 * k, h), Color(c, 0.3 * fade))
	draw_rect(Rect2(-24 * k, -h, 48 * k, h), c)
	draw_rect(Rect2(-8 * k, -h, 16 * k, h), Color(0.95, 0.85, 1.0, 0.9 * fade))
	for i in 5:
		var y := -fmod(age * 600.0 + i * 70.0, maxf(h, 1.0))
		draw_circle(Vector2(sin(age * 20.0 + i) * 18.0 * k, y), 5.0, Color(1, 0.9, 1, 0.8 * fade))


func _draw_beam() -> void:
	var length := 1000.0 * scale_k
	var x0 := 0.0 if beam_dir > 0.0 else -length
	if _t < arm:
		var p := clampf(_t / maxf(arm, 0.01), 0.0, 1.0)
		draw_rect(Rect2(x0, -2, length, 4), Color(1.0, 0.3, 0.4, 0.3 + 0.6 * p))
		draw_rect(Rect2(x0, -26 * p, length, 52 * p), Color(1.0, 0.2, 0.3, 0.08 + 0.1 * p))
		draw_circle(Vector2.ZERO, 10.0 + 22.0 * p, Color(1.0, 0.4, 0.5, 0.5 + 0.4 * p))
		return
	var fade := clampf((lifetime - _t) / 0.2, 0.0, 1.0)
	var pulse := 1.0 + sin(_t * 40.0) * 0.12
	draw_rect(Rect2(x0, -34 * pulse, length, 68 * pulse), Color(0.95, 0.15, 0.3, 0.3 * fade))
	draw_rect(Rect2(x0, -22, length, 44), Color(0.95, 0.2, 0.35, 0.85 * fade))
	draw_rect(Rect2(x0, -8, length, 16), Color(1.0, 0.9, 0.95, fade))
	draw_circle(Vector2.ZERO, 40.0 * pulse, Color(1.0, 0.85, 0.9, 0.9 * fade))
