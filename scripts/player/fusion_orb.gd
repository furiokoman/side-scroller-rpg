extends Node2D
## Fusion core ("Fusionskern"): the one technique a free fusion creates.
## It never fires the original skills; every part adds a trait
## (SkillData.FUSION_TRAITS) and the number of parts adds bonus tiers
## (SkillData.FUSION_TIERS):
##   getsuga    : pierces everything, small rifts circle the core
##   kamehameha : the finale fires a beam forward AND backward
##   rasengan   : multi-hit grinding, sucks enemies in
##   clones     : the core splits in three (see skills.gd)
##   haoshoku   : launch shockwave (skills.gd), stuns, bigger finale
## Tiers: 3 = bigger finale, 4 = pull, 5 = second blast + screen-wide finale.

const BeamFx := preload("res://scripts/fx/beam_fx.gd")

var player
var parts: Array = []
var damage := 40.0          # contact damage (prof + power already applied)
var velocity := Vector2.ZERO
var lifetime := 1.3
var radius := 26.0
var split := false          # a split-off copy (smaller, no further effects)

var _t := 0.0
var _hit_cd := {}           # enemy -> time until it can be hit again
var _grind := 0.0           # rasengan: time spent grinding a target
var _done := false
var _color := Color.WHITE
var _n := 2


func _ready() -> void:
	z_index = 31
	_n = parts.size()
	_color = SkillData.fusion_color(parts)
	radius = (18.0 if split else 22.0) + 5.0 * _n


func has(part: String) -> bool:
	return parts.has(part)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or _done:
		return
	_t += delta
	var speed_k := 1.0
	if _grind > 0.0:
		_grind -= delta
		speed_k = 0.25
		if _grind <= 0.0 and not has("getsuga"):
			_finish()
			return
	position += velocity * speed_k * delta
	for e in _hit_cd.keys():
		_hit_cd[e] = float(_hit_cd[e]) - delta
	if (has("rasengan") or (_n >= 4 and not split)):
		_pull(delta)
	_check_hits()
	if _t >= lifetime:
		_finish()
	if GameFeel.on_screen(global_position, radius * 3.0):
		queue_redraw()


func _enemies() -> Array:
	return player.skills.alive_enemies() if player else []


func _pull(delta: float) -> void:
	var reach := 150.0 + 25.0 * _n
	var force := 900.0 if has("rasengan") else 600.0
	for e in _enemies():
		if e.type_key == "boss" or e.wards_off(parts):
			continue
		var c: Vector2 = e.hurtbox_rect().get_center()
		var d := global_position - c
		if d.length() < reach and d.length() > 10.0:
			e.velocity.x = move_toward(e.velocity.x, signf(d.x) * 260.0, force * delta)


func _check_hits() -> void:
	var r := radius + (30.0 if has("getsuga") else 0.0)
	var rehit := 0.15 if has("rasengan") else 999.0
	for e in _enemies():
		if float(_hit_cd.get(e, 0.0)) > 0.0:
			continue
		var rect: Rect2 = e.hurtbox_rect()
		var closest := Vector2(clampf(global_position.x, rect.position.x, rect.end.x), clampf(global_position.y, rect.position.y, rect.end.y))
		if closest.distance_to(global_position) > r:
			continue
		_hit_cd[e] = rehit
		var dmg := damage * (0.4 if has("rasengan") else 1.0)
		var kb := Vector2(signf(velocity.x) * (60.0 if has("rasengan") else 320.0), -160.0)
		var stopped: bool = e.wards_off(parts, player.is_clone)
		_core(func() -> void: player.deal_damage(e, dmg, kb, "skill", false, "", parts))
		if stopped and not VersusData.on() and e.countered in ["deflect", "return"]:
			_thrown(e.countered)
			return
		if has("haoshoku") and not stopped and "stunned" in e:
			e.stunned = maxf(e.stunned, 0.4 if e.type_key == "boss" else 1.4)
		if not has("getsuga"):
			if has("rasengan"):
				if _grind <= 0.0:
					_grind = 0.6
			else:
				_finish()
				return


## The enemy flung it off, or threw it back (then its own projectile goes on).
func _thrown(countered: String) -> void:
	if countered == "return":
		_done = true
		GameFeel.hit_spark(global_position, -signf(velocity.x), _color, 1.8)
		queue_free()
		return
	player = null   # harmless from now on
	_grind = 0.0
	velocity = Vector2(-signf(velocity.x) * 0.55, -1.0).normalized() * 900.0
	lifetime = _t + 0.5


func _finish() -> void:
	if _done:
		return
	_done = true
	if player == null or split:
		if player:
			_core(func() -> void: player.skills.explode(global_position, 70.0, damage * 0.6, _color, 380.0, false, parts))
		queue_free()
		return
	var r := 110.0 + 12.0 * _n
	if has("haoshoku"):
		r *= 1.6
	if _n >= 3:
		r *= 1.5
	_core(_finale.bind(r))
	if _n >= 5:
		GameFeel.shake(14.0)
		var pos := global_position
		var tree := get_tree()
		hide()
		await tree.create_timer(0.35, false).timeout
		if is_instance_valid(player):
			_core(func() -> void: player.skills.explode(pos, r * 0.8, damage * 0.5, _color.lightened(0.3), 500.0, false, parts))
	GameFeel.hitstop(0.08)
	queue_free()


## Everything a core does goes through here, so the shadows of Zwielicht know
## where the damage comes from.
func _core(what: Callable) -> void:
	player.skills.core_hits += 1
	what.call()
	player.skills.core_hits -= 1


func _finale(r: float) -> void:
	var skills = player.skills
	skills.explode(global_position, r, damage * 0.9, _color, 600.0, false, parts)
	if has("kamehameha"):
		var h := 46.0 + 8.0 * _n
		for f in [1.0, -1.0]:
			skills.beam_at(global_position, f, 1000.0, h, damage * 1.1, Color(1.0, 0.78, 0.28), _color.lightened(0.6), parts)
	if _n >= 5:
		for e in _enemies():
			player.deal_damage(e, damage * 0.6, Vector2(0, -260), "skill", false, "", parts)


func _draw() -> void:
	var fade := clampf((lifetime - _t) / 0.15, 0.0, 1.0)
	var spin := _t * 9.0
	var d := signf(velocity.x) if velocity.x != 0.0 else 1.0
	# Trail + glow
	Ink.line(self, Vector2(-d * radius * 2.2, 0), Vector2.ZERO, Color(_color, 0.3 * fade), radius * 1.2)
	Ink.disc(self, Vector2.ZERO, radius * 1.5, Color(_color, 0.15 * fade))
	if has("haoshoku"):
		draw_arc(Vector2.ZERO, radius * 1.35, 0, TAU, 24, Color(0.6, 0.92, 1.0, 0.8 * fade), 6.0)
	Ink.disc(self, Vector2.ZERO, radius, Color(_color, 0.75 * fade))
	# One rotating ring segment per part, in that part's colour.
	var seg := TAU / _n
	for i in _n:
		var c: Color = SkillData.FUSION_TRAITS[parts[i]].color
		var a := spin + i * seg
		draw_arc(Vector2.ZERO, radius * 0.75, a, a + seg * 0.7, 10, Color(c.lightened(0.3), fade), 4.0)
	if has("rasengan"):
		for i in 3:
			var a := -spin * 2.0 + i * TAU / 3.0
			draw_arc(Vector2.ZERO, radius * 0.45, a, a + 1.4, 8, Color(1, 1, 1, 0.9 * fade), 3.0)
	if has("getsuga"):
		for i in 2:
			var a := spin * 1.4 + i * PI
			var p := Vector2.from_angle(a) * (radius + 18.0)
			var out := Vector2.from_angle(a)
			Ink.poly(self, PackedVector2Array([p - out.orthogonal() * 17.0, p + out * 5.0, p + out.orthogonal() * 17.0, p - out * 5.0]), Color(0.75, 0.55, 1.0, 0.95 * fade))
	Ink.disc(self, Vector2.ZERO, radius * 0.35, Color(1, 1, 1, 0.95 * fade))
