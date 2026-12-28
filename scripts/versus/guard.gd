extends Node2D
## Defence of one fighter in a match (child of the player, `player.guard`).
## Only the device that plays the fighter decides what a hit does to it
## (receive); the others see the result through show_state().
##
##   hold  : block. A hit from the front takes only part of the life, but wears
##           down the Haltung. When it is empty one stands wide open for a moment.
##   press : right before the hit: parry. No damage, energy, the attacker staggers.
##   Wachten (VersusData.WARDS): two of five, each stops one kind of attack.
##   caught in a combo: press to break free, for half the Overdrive.

const V := preload("res://data/versus_data.gd")

var player             # player_body.gd
var match_node         # match.gd
var wards: Array = []
var active := false    # blocking right now
var posture := V.POSTURE

var _since_press := 9.0
var _again := 0.0
var _wait := 0.0
var _broken := 0.0
var _stunned := 0.0
var _stun_sum := 0.0
var _stun_rest := 0.0
var _free := 0.0        # > 0: can't be stunned
var _slow := 0.0
var _root := 0.0
var _push := Vector2.ZERO
var _push_t := 0.0
var _burst := 0.0       # damage taken lately (share of life)
var _flash := 0.0
var _flash_c := Color.WHITE
var _parry_fx := 0.0
var _t := 0.0


func _ready() -> void:
	player = get_parent()
	z_index = 1


func has_ward(id: String) -> bool:
	return id in wards


## Which Wacht stops this kind of attack.
static func ward_for(kind: String) -> String:
	for id: String in V.WARDS:
		if V.WARDS[id].kind == kind:
			return id
	return ""


func fresh() -> void:
	posture = V.POSTURE
	active = false
	_broken = 0.0
	_stunned = 0.0
	_stun_sum = 0.0
	_free = 0.0
	_slow = 0.0
	_root = 0.0
	_push_t = 0.0
	_burst = 0.0
	queue_redraw()


## Nothing works while one is wide open or stunned.
func helpless() -> bool:
	return _broken > 0.0 or _stunned > 0.0


## Before the player moves (player_body.gd).
func tick(delta: float) -> void:
	_since_press += delta
	_again = maxf(0.0, _again - delta)
	_free = maxf(0.0, _free - delta)
	_slow = maxf(0.0, _slow - delta)
	_root = maxf(0.0, _root - delta)
	_push_t = maxf(0.0, _push_t - delta)
	_burst = maxf(0.0, _burst - delta * V.BURST / V.CAP_TIME)
	_stun_rest = maxf(0.0, _stun_rest - delta)
	if _stun_rest <= 0.0:
		_stun_sum = 0.0
	_wait = maxf(0.0, _wait - delta)
	if _wait <= 0.0 and _broken <= 0.0:
		posture = minf(V.POSTURE, posture + V.POSTURE_REGEN * delta)
	if _broken > 0.0:
		_broken -= delta
		if _broken <= 0.0:
			posture = V.POSTURE * 0.5
	_stunned = maxf(0.0, _stunned - delta)
	if not player.is_alive():
		active = false
		return
	var pressed: bool = player.inp.is_action_just_pressed("guard")
	if pressed and _broken <= 0.0 and (player.state == player.State.HURT or _stunned > 0.0) and player.overdrive >= V.BREAK_FREE_COST:
		_break_free()
	elif pressed and _again <= 0.0:
		_since_press = 0.0
		_again = V.PARRY_AGAIN
	var can: bool = not helpless() and player.state == player.State.NORMAL and not player.charging and not player.skills.powering_up()
	active = can and player.inp.is_action_pressed("guard")
	if active:
		player.flying = false


## What moves the player apart from their own legs: applied after the state.
func shape_velocity() -> void:
	if _push_t > 0.0:
		player.velocity = _push
	elif _root > 0.0:
		player.velocity.x = 0.0
		player.velocity.y = maxf(player.velocity.y, 0.0)


func speed_mult() -> float:
	return (V.GUARD_SPEED if active else 1.0) * (0.55 if _slow > 0.0 else 1.0)


func _break_free() -> void:
	player.overdrive -= V.BREAK_FREE_COST
	player.state = player.State.NORMAL
	player._iframes = maxf(player._iframes, 0.7)
	_stunned = 0.0
	_free = 1.0
	_push_t = 0.0
	match_node.burst_away(player)


# ---------------------------------------------------------------------------
# Being hit
# ---------------------------------------------------------------------------

## hit: {s: share of life, kx, ky, f: kind of attack, p: [parts], fin, x: where
## the attacker stands, st: stun}. Returns {r: what became of it, d: life lost}.
func receive(hit: Dictionary) -> Dictionary:
	if not player.is_alive() or player.invulnerable or player._iframes > 0.0:
		return {"r": "miss", "d": 0}
	var kind := String(hit.get("f", ""))
	var share := float(hit.get("s", 0.0))
	var kb := Vector2(float(hit.get("kx", 0.0)), float(hit.get("ky", 0.0)))
	var stun := float(hit.get("st", 0.0))
	if player.is_clone:
		return _lose(share, kb, stun, "hit")
	if kind == "haoshoku" and has_ward("calm"):
		_flash_with("calm")
		return {"r": "ward", "d": 0, "w": "calm"}
	var from := float(hit.get("x", player.global_position.x))
	var front := absf(from - player.global_position.x) < 14.0 or signf(from - player.global_position.x) == signf(player.facing)
	if not front or _broken > 0.0 or kind == "map":
		return _lose(share, kb, stun, "hit")
	# Parry: the key was pressed a moment ago (also when it is up again).
	var window := V.PARRY + (V.PARRY_NET if hit.has("net") else 0.0)
	if _since_press <= window and not helpless():
		_since_press = minf(_since_press, 0.05)   # the rest of the same attack, too
		_parry_fx = 0.35
		player.add_energy(V.PARRY_ENERGY if share > 0.02 else 1.0)
		player.add_overdrive(4.0 if share > 0.02 else 0.3)
		Sfx.play("crit", 1.5)
		queue_redraw()
		return {"r": "parry", "d": 0}
	if not active:
		return _lose(share, kb, stun, "hit")
	var parts: Array = hit.get("p", [])
	var stops := has_ward(ward_for(kind))
	if kind == "core":
		stops = not parts.is_empty() and parts.all(func(p: Variant) -> bool: return has_ward(ward_for(String(p))))
	if stops:
		var id := ward_for(kind if kind != "core" else String(parts[0]))
		_flash_with(id)
		if id == "mirror":
			_wear(share * 0.35)   # mirrors as long as the Haltung lasts
		return {"r": "ward", "d": 0, "w": id}
	_wear(share * (2.0 if hit.get("fin", false) else 1.0))
	_flash = 0.15
	_flash_c = Color(0.85, 0.92, 1.0)
	if _broken > 0.0:
		var out := _lose(share * V.BLOCK_PART, kb * 0.5, 0.0, "break")
		return out
	if absf(kb.x) > 60.0:
		player.velocity.x = kb.x * 0.35
	return _lose(share * V.BLOCK_PART, Vector2.ZERO, -1.0, "block")


func _wear(share: float) -> void:
	posture -= share * V.POSTURE_PER_LIFE
	_wait = V.POSTURE_WAIT
	if posture <= 0.0:
		posture = 0.0
		_broken = V.BROKEN
		active = false
		Sfx.play("explosion", 1.4)
		GameFeel.text_popup(player.global_position + Vector2(0, -130), "HALTUNG GEBROCHEN", Color(1.0, 0.5, 0.4))


## Life lost. stun < 0: blocked, one keeps standing.
func _lose(share: float, kb: Vector2, stun: float, result: String) -> Dictionary:
	if player.skills.mode != "":
		share *= 0.9
	if _burst > V.BURST:
		share *= 0.5
	_burst += share
	var life := share * V.LIFE
	if player.shield > 0.0:
		var soak := minf(player.shield, life)
		player.shield -= soak
		life -= soak
	var n := int(ceil(life))
	player.hp = maxf(0.0, player.hp - n)
	player.add_overdrive(share * 60.0)
	player.damaged.emit(n)
	if share > 0.0 or stun > 0.0:
		player.skills.on_hurt(0)
	if player.hp <= 0.0:
		player.velocity = kb
		player.charging = false
		player.state = player.State.DEAD
		active = false
		player.died.emit()
		if player.is_clone:
			player.vanish()
		return {"r": result, "d": n}
	if stun >= 0.0:
		_stagger(kb, stun)
	if not player.is_clone and n > 8 and player == match_node.main.player:
		Sfx.play("hurt")
		GameInput.vibrate(35)
		GameFeel.shake(clampf(share * 60.0, 1.0, 8.0))
	return {"r": result, "d": n}


## Pushed and unable to act, but never for long: after STUN_MAX seconds in a row
## nothing stuns for a while.
func _stagger(kb: Vector2, stun: float) -> void:
	if _root <= 0.0 and kb.length() > 30.0:
		player.velocity = kb if kb.length() > 160.0 else player.velocity.lerp(kb, 0.6)
	if _free > 0.0 or stun <= 0.0:
		return
	var left := V.STUN_MAX - _stun_sum
	var t := minf(stun, left)
	_stun_sum += t
	_stun_rest = 1.0
	if _stun_sum >= V.STUN_MAX - 0.01:
		_stun_sum = 0.0
		_free = V.STUN_FREE + t
	player.charging = false
	player._attack_queued = false
	player.state = player.State.HURT
	player._hurt_time = maxf(player._hurt_time if player._hurt_time > 0.0 else 0.0, t)


## Effects without damage: stun, slow, root, push (already allowed by whoever
## sends them; the defence still counts).
func effect(what: String, v: float, dir: Vector2, kind: String) -> void:
	if not player.is_alive() or player.invulnerable or player._iframes > 0.0:
		return
	if kind == "haoshoku" and has_ward("calm") and not player.is_clone:
		_flash_with("calm")
		return
	var stops: bool = active and has_ward(ward_for(kind))
	match what:
		"stun":
			if not active and _free <= 0.0:
				_stagger(Vector2.ZERO, v)
				_stunned = maxf(_stunned, player._hurt_time)
		"slow":
			if not stops:
				_slow = clampf(maxf(_slow, v), 0.0, 2.0)
		"root":
			if not active and _free <= 0.0:
				_root = clampf(maxf(_root, v), 0.0, 0.8)
		"push":
			if stops:
				_flash_with(ward_for(kind))
			elif not active or kind == "rasengan":
				_push = dir * (0.5 if active else 1.0)
				_push_t = 0.12
		"shove":
			if not stops and not active:
				player.velocity = dir


## Our own attack was parried.
func parried() -> void:
	if not player.is_alive():
		return
	player.state = player.State.HURT
	player._hurt_time = V.PARRY_STAGGER
	player.velocity = Vector2(-player.facing * 220.0, -60.0)
	GameFeel.text_popup(player.global_position + Vector2(0, -130), "PARIERT", Color(1.0, 0.85, 0.4))


func _flash_with(id: String) -> void:
	if _flash <= 0.0:
		Sfx.play("pick", 0.7)
	_flash = 0.25
	_flash_c = V.WARDS[id].color
	queue_redraw()


# ---------------------------------------------------------------------------
# For the other devices, and the look
# ---------------------------------------------------------------------------

func state_bits() -> int:
	return int(active) + 2 * int(_broken > 0.0) + 4 * int(_flash > 0.0) + 8 * int(_parry_fx > 0.2)


func show_state(bits: int, p: float) -> void:
	active = bits & 1
	_broken = 0.2 if bits & 2 else 0.0
	if bits & 4 and _flash <= 0.0:
		_flash = 0.2
	if bits & 8 and _parry_fx <= 0.0:
		_parry_fx = 0.35
	posture = p


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	_parry_fx = maxf(0.0, _parry_fx - delta)
	visible = player != null and player.is_alive() and not player.is_clone
	if visible:
		queue_redraw()


func _draw() -> void:
	# The two Wachten: small signs turning slowly around the belt. Seen by all.
	for i in wards.size():
		var a := _t * 0.9 + i * PI
		var at := Vector2(cos(a) * 30.0, -44.0 + sin(a) * 7.0)
		sign_of(self, wards[i], at, 5.0, Color(V.WARDS[wards[i]].color, 0.95 if sin(a) > 0.0 else 0.4))
	if active:
		var f: float = player.facing
		var full := posture / V.POSTURE
		var c := Color(1.0, 0.45, 0.35).lerp(Color(0.75, 0.88, 1.0), clampf(full * 1.4, 0.0, 1.0))
		if _flash > 0.0:
			c = _flash_c
		var mid := Vector2(f * 6.0, -44.0)
		var ang := 0.0 if f > 0.0 else PI
		draw_arc(mid, 40.0, ang - 1.05, ang + 1.05, 18, Color(c, 0.28), 13.0)
		draw_arc(mid, 46.0, ang - 1.05, ang + 1.05, 18, Color(c, 0.95), 3.0 + _flash * 14.0)
		if wards.size() > 0:
			for i in wards.size():
				var w: Color = V.WARDS[wards[i]].color
				var s := -1.0 if i == 0 else 1.0
				draw_arc(mid, 51.0, ang + s * 0.15, ang + s * 1.0, 9, Color(w, 0.7), 2.0)
	if _broken > 0.0:
		for i in 3:
			var a := _t * 5.0 + i * TAU / 3.0
			sign_of(self, "", Vector2(cos(a) * 20.0, -100.0 + sin(a) * 5.0), 4.0, Color(1.0, 0.85, 0.4))
	if _parry_fx > 0.0:
		var k := 1.0 - _parry_fx / 0.35
		var calm := 0.4 if Settings.reduce_flashes else 1.0
		draw_arc(Vector2(0, -44), 24.0 + 50.0 * k, 0, TAU, 30, Color(1.0, 0.95, 0.7, (1.0 - k) * calm), 6.0 * (1.0 - k) + 1.0)


## The signs of the Wachten, told apart by shape and not only by color.
static func sign_of(ci: CanvasItem, id: String, at: Vector2, r: float, c: Color) -> void:
	match id:
		"blade":
			ci.draw_line(at + Vector2(-r, r), at + Vector2(r, -r), c, r * 0.45)
			ci.draw_line(at + Vector2(-r * 0.9, 0), at + Vector2(0, r * 0.9), c, r * 0.35)
		"mirror":
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r * 1.2), at + Vector2(r * 0.85, 0), at + Vector2(0, r * 1.2), at + Vector2(-r * 0.85, 0)]), c)
		"root":
			ci.draw_line(at + Vector2(0, -r), at + Vector2(0, r * 0.2), c, r * 0.4)
			for s: float in [-1.0, 0.0, 1.0]:
				ci.draw_line(at + Vector2(0, 0), at + Vector2(s * r, r * 1.1), c, r * 0.35)
		"clear":
			ci.draw_arc(at, r, 0, TAU, 14, c, r * 0.35)
			ci.draw_circle(at, r * 0.4, c)
		"calm":
			for k in 2:
				ci.draw_polyline(PackedVector2Array([at + Vector2(-r, -r * 0.4 + k * r), at + Vector2(-r * 0.35, -r * 0.8 + k * r), at + Vector2(r * 0.35, -r * 0.1 + k * r), at + Vector2(r, -r * 0.5 + k * r)]), c, r * 0.35)
		_:
			ci.draw_circle(at, r, c)
