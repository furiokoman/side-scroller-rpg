extends Enemy
## Stage boss. Every stage has its own (data/boss_data.gd): name, body,
## size, how it plays ("brain") and its life bars. A boss is beaten bar by
## bar; each bar has its own move set, tempo and rules, and what changes
## from bar to bar is different for every boss.
##
## Moves (all telegraphed by a windup with a "!" over the head):
##   dash   : glows, then rushes across the arena (jump or dash through it)
##   volley : fires energy orbs at low/high height (dash through them)
##   slam   : leaps at the player and sends shockwaves along the ground (jump)
##   cero   : charges a big slow energy ball at ground level (jump over it)
##   blink  : vanishes, reappears behind the player and strikes (dash away)
##   anchor : throws an anchor on a chain that comes back (jump / dash)
##   cannon : marks spots on the ground, cannonballs rain down there
##   summon : calls two soldiers into the arena
##   barrage: rapid stream of ki blasts aimed at you
##   rush   : flash step in front of you, three-hit combo
##   big_bang: huge slow energy ball that explodes on impact
##   skyfall: flies up and rains ki blasts from above, then crashes down
##   shadow_clones: two fragile clones join the fight
##   fireball: giant fire ball along the ground, leaves burning ground
##   shuriken: giant boomerang shuriken (jump or dash through it)
##   pillars: void pillars erupt one after another toward you (keep moving)
##   beam   : charges a beam across the whole arena at knee height (jump);
##            at phase 3 a second, high beam follows (stay on the ground)
##   fan    : spread of kunai aimed at you (dash through or find a gap)
##   tide   : giant wave rolling along the ground (jump over it)
##   triple_dash: three dashes in a row, turning toward you each time
##   crescent: sword wave aimed at you (several at higher phases)
##   iaido  : a line across the arena, then a cut along it in one blink
##            (jump over the line or dash through)
##   toll   : three shockwaves in a rhythm, each faster (jump, jump, jump)
##   vortex : pulls you in, then bursts (run against it, jump the burst)
##   quake  : stomps: shockwaves plus rubble falling near you
##   rain   : marks the whole arena except one gap (stand in the gap)
##   smite  : pillars erupt under your feet, one after another (keep moving)
##   nova   : ring of orbs in all directions (find a gap or dash)
##   seekers: slow orbs that follow you (outrun them or dash through)
##   embers : lobs fire bombs that leave burning ground
##   counter: guard stance; hit it from the front and it cuts back at once
##   kame   : rises to your height and fires a long beam (get above / below)
##   dive   : swoops down through your position (dash or jump aside)
##   afterimages: phantoms rush in from the arena edges (jump them)
##   drink  : channels to heal; enough damage interrupts and stuns it
##   snare  : marks the ground under you; standing there slows and hurts
##   pincer : waves from both arena edges at once (jump twice)
##   meteor : one big marked spot, a huge impact (get away from it)
##   cleave : lunge with a wide swing (jump back or over)
##   eruption: pillars at many random spots and under you at once
##
## Rules of a bar ("mods"):
##   flood     a wave rolls in from an arena edge every few seconds
##   ward      takes only a fifth of the damage while helpers are alive
##   still     never moves from its spot
##   armor     takes less damage and never flinches
##   parry     blocks hits from the front while it isn't attacking, and
##             cuts back; open after its own attacks, from behind, stunned
##   heartbeat the Siegelstein sends a shockwave every few seconds
##   sunorbs   sun orbs appear and heal the boss until they are destroyed
##   dark      the arena goes dark except around the players
##   substitute too much damage in a short time and it vanishes elsewhere
##   falter    stands frozen every few seconds and takes extra damage
##   regen     heals while nobody hits it
##   orbit     hovers high, sinks down exhausted after every attack
##   sealing   the bar drains by itself
##   burning   leaves fire where it dashes
##   debris    rubble keeps falling near the players
##   clones    keeps calling shadow clones
##   submerge  only vulnerable while attacking (lives in the ground)
##   split:N   keeps N decoys that look and fight like it
## Windups get shorter with the stage.

signal bar_changed(index: int)

const BossArt := preload("res://scripts/enemies/boss_art.gd")
const MapZone := preload("res://scripts/world/map_zone.gd")

## What the attack picker knows about a move: min / max distance it makes
## sense at, air = reaches a target high above, gap = closes the distance,
## wind = windup multiplier.
const INFO := {
	"dash": {"max": 900.0, "gap": true},
	"volley": {"min": 180.0},
	"slam": {"max": 560.0},
	"cero": {"min": 160.0},
	"blink": {"gap": true},
	"anchor": {"min": 140.0},
	"cannon": {"air": true},
	"barrage": {"min": 160.0, "air": true},
	"rush": {"gap": true},
	"big_bang": {"min": 200.0, "air": true},
	"skyfall": {"air": true},
	"fireball": {"min": 160.0},
	"shuriken": {"min": 160.0},
	"pillars": {"air": true},
	"beam": {"min": 120.0},
	"fan": {"max": 620.0, "air": true},
	"triple_dash": {"gap": true},
	"crescent": {"min": 140.0, "air": true},
	"iaido": {"gap": true, "wind": 1.5},
	"vortex": {"wind": 1.2},
	"quake": {"max": 700.0},
	"rain": {"air": true, "wind": 0.8},
	"smite": {"air": true},
	"nova": {"air": true, "max": 620.0},
	"seekers": {"air": true},
	"embers": {"min": 120.0},
	"counter": {"max": 260.0, "wind": 0.4},
	"kame": {"min": 200.0, "air": true, "wind": 1.5},
	"dive": {"air": true, "gap": true},
	"drink": {"min": 240.0, "wind": 0.6},
	"meteor": {"wind": 0.8},
	"cleave": {"max": 320.0, "gap": true, "wind": 0.8},
	"eruption": {"air": true},
}
## Moves that steer the height themselves (flying bosses let go meanwhile).
const VERTICAL := ["slam", "skyfall", "dive", "kame", "quake"]
## Decoys don't get these.
const NOT_FOR_DECOYS := ["summon", "shadow_clones", "drink", "counter", "vortex", "meteor", "rain", "eruption", "pincer", "nova", "kame", "beam"]

## Boss definition (BossData). Set before adding to the tree.
var def: Dictionary = {}
var bars: Array = []
var bar_i := 0
## A copy that looks like the boss, dies fast and hits softly ("split").
var decoy := false
var attacks: Array = []
var mods: Array = []
## Body (how it is drawn) and the title shown in the intro.
var kind := "arrancar"
var title := ""
## 1-3: how many shots / pillars / ... the shared moves use.
var phase := 1
## Look on top of the body ("lihin", "fists", "super", a throne mask, ...).
var form := ""

var _markers: Array = []       # falling rubble: [x, time_left, fired, scale]
var _rush_hits := 0
var _sky_shots := 0
var _attack := ""
var _shots_left := 0
var _shot_timer := 0.0
var _last_attack := ""
var _airborne := false
var _dashes := 0
var _windup_k := 1.0           # later stages telegraph for less time
var _wits := 1.0               # later stages dodge and chain more
var _brain: Dictionary = {}
var _total_hp := 1.0
var _bar_speed := 1.0
var _fly := false
var _hover := 0.0
var _gy := 0.0                 # ground height of the arena
var _shape: CollisionShape2D
var _shift_t := 0.0            # untouchable while a bar breaks
var _after_stun := 0.0
var _after_nova := false
var _after_fill := false
var _quick := false            # next windup is a short one (counter, chain)
var _chained := false
var _evade_t := 0.0
var _escape_cd := 0.0
var _parry_cd := 0.0
var _counter_t := 0.0
var _drink_cd := 0.0
var _drink_dmg := 0.0
var _fill := false
var _falter_t := 0.0
var _since_hit := 9.0
var _recent := 0.0             # damage of the last moments (substitute)
var _sub_cd := 0.0
var _stone_x := NAN            # Korrag's Siegelstein once he puts it down
var _split_n := 0
var _mt := {}                  # timers of the mods
var _dark: Node2D
var _dmg_k := 1.0
var _dive_v := Vector2.ZERO
var _aim := Vector2.ZERO
var _final := false


func _ready() -> void:
	if data.is_empty():
		setup("decoy" if decoy else "boss", level_mult)
	if def.is_empty():
		def = BossData.for_stage(GameState.stage)
	bars = def.bars
	_brain = BossData.brain(def)
	var d: Dictionary = data.duplicate(true)
	d.size = def.size
	d.hp = float(d.hp) * float(def.hp) * 1.25
	d.speed = def.speed
	d.poise = float(d.poise) * level_mult
	data = d
	_windup_k = maxf(0.65, 1.0 - 0.02 * float(GameState.stage - 1))
	_wits = clampf(0.7 + 0.03 * float(GameState.stage), 0.7, 1.3)
	super._ready()
	_total_hp = max_hp
	for c in get_children():
		if c is CollisionShape2D:
			_shape = c
	_gy = MapGen.floor_at((arena.x + arena.y) * 0.5) if is_finite(arena.x) and is_finite(arena.y) else MapGen.floor_at(global_position.x)
	if decoy:
		_dmg_k = 0.5
		_apply_bar(bar_i)
		attacks = attacks.filter(func(a: String) -> bool: return not a in NOT_FOR_DECOYS)
		if attacks.is_empty():
			attacks = ["dash"]
		mods = []
		max_hp = _total_hp * 0.035
		hp = max_hp
	else:
		_apply_bar(0)
	_set_ai(AI.IDLE)


func _exit_tree() -> void:
	if is_instance_valid(_dark):
		_dark.queue_free()


func damage() -> int:
	return int(round(data.damage * level_mult * _dmg_k))


func _bar_val(key: String, fallback: Variant) -> Variant:
	return bars[bar_i].get(key, fallback)


## Sets up bar `i`: moves, tempo, rules, shape. On the host it also fills
## the bar and runs its "enter" events.
func _apply_bar(i: int) -> void:
	bar_i = clampi(i, 0, bars.size() - 1)
	var b: Dictionary = bars[bar_i]
	attacks = b.attacks.duplicate()
	phase = int(b.get("phase", 1))
	_bar_speed = float(b.get("speed", 1.0))
	mods = b.get("mods", []) if not decoy else []
	kind = String(_bar_val("body", def.body))
	form = String(_bar_val("form", def.get("form", "")))
	_fly = bool(_bar_val("fly", def.get("fly", false)))
	_hover = float(_bar_val("hover", def.get("hover", 0.0)))
	_resize(_bar_val("size", def.size))
	data.weight = 60.0 if "still" in mods else 3.0
	_split_n = 0
	for m: String in mods:
		if m.begins_with("split:"):
			_split_n = int(m.get_slice(":", 1))
	_mt.clear()
	_sync_dark()
	if net_puppet or decoy:
		return
	max_hp = _total_hp * float(b.hp)
	hp = max_hp
	_poise_left = data.poise
	for ev: String in b.get("enter", []):
		_enter(ev)


func _resize(sz: Vector2) -> void:
	data.size = sz
	if _shape:
		var rect := RectangleShape2D.new()
		rect.size = sz
		_shape.shape = rect
		_shape.position = Vector2(0, -sz.y * 0.5)


## Darkness over the arena while a bar has the "dark" rule.
func _sync_dark() -> void:
	var want := "dark" in mods and ai != AI.DEAD
	if want and not is_instance_valid(_dark) and is_inside_tree():
		_dark = MapZone.new()
		_dark.kind = "dark"
		_dark.x0 = (arena.x if is_finite(arena.x) else global_position.x - 800.0) - 300.0
		_dark.x1 = (arena.y if is_finite(arena.y) else global_position.x + 800.0) + 300.0
		_dark.ground_y = _gy
		get_parent().add_child(_dark)
	elif not want and is_instance_valid(_dark):
		_dark.queue_free()
		_dark = null


## The current bar is empty. More bars left: the next one starts.
func _die(knockback: Vector2) -> void:
	if not decoy and not _final and bar_i < bars.size() - 1:
		_break_bar()
		return
	mods = []
	super._die(knockback)
	_sync_dark()


func net_kill(kb: Vector2) -> void:
	_final = true
	super.net_kill(kb)


func _break_bar() -> void:
	_shift_t = 1.25
	_flash = 0.5
	stunned = 0.0
	slowed = 0.0
	_bleed_t = 0.0
	_burn_t = 0.0
	_push_t = 0.0
	_markers.clear()
	_counter_t = 0.0
	_falter_t = 0.0
	_fill = false
	_quick = false
	_chained = false
	_airborne = false
	_recent = 0.0
	_after_stun = 0.0
	_after_nova = false
	_after_fill = false
	velocity = Vector2.ZERO
	GameFeel.shake(14.0)
	GameFeel.hitstop(0.1)
	Sfx.play("warning", 0.7)
	_ring(220.0, Color(1.0, 0.9, 0.95))
	_apply_bar(bar_i + 1)
	hovering = _fly
	_set_ai(AI.IDLE)
	bar_changed.emit(bar_i)


## One-time events of a bar ("name" or "name:argument").
func _enter(ev: String) -> void:
	var arg := ev.get_slice(":", 1) if ev.contains(":") else ""
	match ev.get_slice(":", 0):
		"stagger":
			_after_stun = float(arg)
		"nova":
			_after_nova = true
		"fill":
			hp = max_hp * float(arg)
			_after_fill = true
		"heal":
			_gift("heal", float(arg))
		"energy":
			_gift("energy", 1.0)
		"guard", "minions":
			if get_parent().has_method("spawn_minion"):
				var keys := arg.split(",")
				for i in keys.size():
					var key := String(keys[i])
					var side := -1.0 if i % 2 == 0 else 1.0
					var x: float = global_position.x + side * (150.0 + 70.0 * float(i / 2))
					var e = get_parent().spawn_minion(key.trim_suffix("!"), x, 1.0)
					if key.ends_with("!"):
						e.make_elite("gepanzert")
		"relocate":
			_relocate()
		"stone":
			_stone_x = clampf(global_position.x, arena.x + 120.0, arena.y - 120.0)
		"clear":
			_clear_minions()
		"tide":
			_tide(arena.x + 20.0, 1.0)


## A master helps the players between two bars.
func _gift(what: String, v: float) -> void:
	for p in get_tree().get_nodes_in_group("player"):
		_apply_gift(p, what, v)
	if Net.is_host() and Net.coop:
		Net.coop.host_event({"t": "bgift", "w": what, "v": v})


static func _apply_gift(p: Node, what: String, v: float) -> void:
	if not p.is_alive():
		return
	if what == "heal":
		p.heal(float(p.stats.max_hp) * v)
		GameFeel.text_popup(p.global_position + Vector2(0, -120), "+%d %% HP" % int(v * 100.0), Color(0.5, 1.0, 0.6))
	else:
		p.add_energy(9999.0)
		GameFeel.text_popup(p.global_position + Vector2(0, -120), "ENERGIE VOLL", Color(1.0, 0.85, 0.3))


func _relocate() -> void:
	var mid := (arena.x + arena.y) * 0.5
	if not is_finite(mid):
		return
	_poof()
	var margin: float = data.size.x * 0.5 + 30.0
	global_position.x = clampf(2.0 * mid - global_position.x, arena.x + margin, arena.y - margin)
	if absf(global_position.x - mid) < 200.0:
		global_position.x = arena.y - margin - 60.0
	_poof()


func _clear_minions() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Enemy and e.ai != AI.DEAD and not e.net_puppet:
			e.take_hit(int(e.hp) + 1, Vector2(0, -200), false)


func _poof() -> void:
	GameFeel.hit_spark(global_position + Vector2(0, -data.size.y * 0.5), facing, Color(0.5, 0.4, 0.6), 2.2)


func _ring(radius: float, color: Color) -> void:
	var ring := RingFx.new()
	ring.position = global_position + Vector2(0, -data.size.y * 0.5)
	ring.radius = radius
	ring.color = color
	get_parent().add_child(ring)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if delta <= 0.0 or net_puppet:
		return
	# Marked spots count down, then the rubble falls.
	for m: Array in _markers:
		m[1] -= delta
		if m[1] <= 0.0 and not m[2]:
			m[2] = true
			var k: float = m[3]
			var p := EnemyProjectile.new()
			p.style = "bomb"
			p.scale_k = 1.5 * k
			p.position = Vector2(m[0], _gy - 620.0)
			p.velocity = Vector2(0, 300.0)
			p.gravity = 1700.0
			p.blast_radius = 85.0 * k
			p.damage = int(round(damage() * (1.0 if k <= 1.0 else 1.7)))
			p.knockback = Vector2(300, -380)
			p.lifetime = 3.0
			get_parent().add_child(p)
	_markers = _markers.filter(func(m: Array) -> bool: return m[1] > -0.8)
	_floor_minions = _minions_alive() if "ward" in mods else 0
	if ai != AI.DEAD:
		_tick_mods(delta)


func _mark(x: float, delay: float, k := 1.0) -> void:
	_markers.append([clampf(x, arena.x + 40.0, arena.y - 40.0), delay, false, k])


func damage_profile() -> Array:
	return def.get("profile", [1.0, 1.0, true, 1.0])


func damage_type_mult(k: String) -> float:
	if k in ["fire", "lightning", "water"]:
		return float(def.get("elements", {}).get(k, 1.0))
	return super.damage_type_mult(k)


func spd() -> float:
	if "still" in mods:
		return 0.0
	return super.spd() * (1.5 if _submerged() else 1.0)


func _speed_mult() -> float:
	return _bar_speed


func _windup_time() -> float:
	if _quick:
		return 0.26
	return data.windup * _windup_k / _speed_mult() * float(INFO.get(_attack, {}).get("wind", 1.0))


## "submerge": in the ground (untouchable) unless it is attacking.
func _submerged() -> bool:
	return "submerge" in mods and ai in [AI.IDLE, AI.CHASE] and stunned <= 0.0 and _shift_t <= 0.0


func _deny(text: String, color: Color) -> void:
	if _type_popup <= 0.0:
		_type_popup = 0.5
		GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 24), text, color)


func take_hit(amount: int, knockback: Vector2, crit: bool) -> void:
	if ai == AI.DEAD or _shift_t > 0.0:
		return
	if net_puppet:
		super.take_hit(amount, knockback, crit)
		return
	if _evade_t > 0.0:
		_deny("AUSGEWICHEN", Color(1.0, 0.7, 0.3))
		return
	if _submerged():
		_deny("IM BODEN", Color(0.7, 0.5, 1.0))
		return
	var from_front: bool = is_instance_valid(player) and signf(player.global_position.x - global_position.x) == facing
	if _counter_t > 0.0 and from_front:
		_counter_t = 0.0
		_type_popup = 0.0
		_deny("KONTER!", Color(1.0, 0.4, 0.4))
		Sfx.play("swing", 1.6)
		_start_quick("iaido")
		return
	if "parry" in mods and from_front and ai in [AI.IDLE, AI.CHASE] and stunned <= 0.0:
		amount = maxi(1, int(round(amount * 0.1)))
		knockback = Vector2.ZERO
		_deny("PARIERT", Color(0.8, 0.9, 1.0))
		if _parry_cd <= 0.0:
			_parry_cd = 1.8
			Sfx.play("swing", 1.6)
			_start_quick(["iaido", "cleave"].pick_random())
	if "ward" in mods and _minions_alive() > 0:
		amount = maxi(1, int(round(amount * 0.2)))
		_deny("GESCHÜTZT", Color(0.7, 0.8, 1.0))
	if "armor" in mods or "still" in mods:
		_poise_left = INF
		knockback *= 0.2
	if "armor" in mods:
		amount = maxi(1, int(round(amount * 0.65)))
	if _falter_t > 0.0:
		amount = int(round(amount * 1.5))
	super.take_hit(amount, knockback, crit)
	_since_hit = 0.0
	_recent += amount
	if ai == AI.ATTACK and _attack == "drink":
		_drink_dmg += amount


func _start_quick(atk: String) -> void:
	_attack = atk
	_last_attack = atk
	_quick = true
	hovering = _fly
	_set_ai(AI.WINDUP)


func _every(key: String, period: float, delta: float) -> bool:
	var t: float = float(_mt.get(key, period)) - delta
	if t <= 0.0:
		_mt[key] = period
		return true
	_mt[key] = t
	return false


func _count(key: String) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Enemy and e.ai != AI.DEAD and e.type_key == key:
			n += 1
	return n


## Rules of the current bar that run by themselves.
func _tick_mods(delta: float) -> void:
	_since_hit += delta
	_evade_t = maxf(0.0, _evade_t - delta)
	_escape_cd = maxf(0.0, _escape_cd - delta)
	_parry_cd = maxf(0.0, _parry_cd - delta)
	_drink_cd = maxf(0.0, _drink_cd - delta)
	_sub_cd = maxf(0.0, _sub_cd - delta)
	_falter_t = maxf(0.0, _falter_t - delta)
	_recent = maxf(0.0, _recent - max_hp * 0.1 * delta)
	if _shift_t > 0.0 or decoy:
		return
	for m: String in mods:
		match m.get_slice(":", 0):
			"flood":
				if _every("flood", 7.5 / _bar_speed, delta):
					var left := randf() < 0.5
					_tide(arena.x + 20.0 if left else arena.y - 20.0, 1.0 if left else -1.0)
					Sfx.play("explosion", 0.4)
			"heartbeat":
				if _every("heart", 3.4, delta):
					var hx: float = _stone_x if not is_nan(_stone_x) else global_position.x
					_waves(hx, 460.0, 0.8)
					Sfx.play("hit", 0.4)
					_flash = maxf(_flash, 0.05)
			"sunorbs":
				var n := _count("sunorb")
				if n > 0:
					hp = minf(max_hp, hp + max_hp * 0.009 * float(n) * delta)
				if n < 3 and _every("orb", 6.5, delta) and get_parent().has_method("spawn_minion"):
					var e = get_parent().spawn_minion("sunorb", randf_range(arena.x + 120.0, arena.y - 120.0), 1.0)
					e.position.y = _gy - randf_range(150.0, 250.0)
			"regen":
				if _since_hit > 2.5 and hp < max_hp:
					hp = minf(max_hp, hp + max_hp * 0.03 * delta)
					_hp_bar = 1.0
			"falter":
				if _every("falter", 9.0, delta) and ai != AI.ATTACK:
					var w := 2.0 + 0.4 * float(bar_i)
					stunned = w
					_falter_t = w
					velocity = Vector2.ZERO
					GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 50), "LIHIN HÄLT FEST!", Color(1.0, 0.92, 0.6))
					Sfx.play("levelup", 1.4)
			"sealing":
				hp -= max_hp * 0.04 * delta
				if hp <= 0.0:
					_die(Vector2.ZERO)
					return
			"burning":
				if absf(velocity.x) > 320.0 and _every("burn", 0.2, delta):
					_fire(global_position.x, 3.0)
			"debris":
				if _every("debris", 1.6 / _bar_speed, delta) and is_instance_valid(player):
					_mark(player.global_position.x + randf_range(-320.0, 320.0), 1.0)
			"clones":
				if _every("clones", 5.0, delta) and _minions_alive() < 2:
					_shadow_clones(2)
			"substitute":
				if _recent > max_hp * 0.16 and _sub_cd <= 0.0 and stunned <= 0.0:
					_substitute()
			"split":
				if _count("decoy") < _split_n and _every("split", 9.0 if _mt.has("split_once") else 0.6, delta):
					_mt["split_once"] = 1.0
					_split()


## Kawarimi: gone in a puff, back at the far side of the arena.
func _substitute() -> void:
	_sub_cd = 4.5
	_recent = 0.0
	_evade_t = 0.5
	_bleed_t = 0.0
	_burn_t = 0.0
	GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 30), "TAUSCH!", Color(0.6, 1.0, 0.7))
	Sfx.play("dash", 1.3)
	_teleport_away()
	hovering = _fly
	_set_ai(AI.CHASE)


func _teleport_away() -> void:
	_poof()
	var margin: float = data.size.x * 0.5 + 20.0
	var px: float = player.global_position.x if is_instance_valid(player) else global_position.x
	var far: float = arena.x + margin + 40.0 if px > (arena.x + arena.y) * 0.5 else arena.y - margin - 40.0
	if is_finite(far):
		global_position.x = far + randf_range(-30.0, 30.0)
	velocity = Vector2.ZERO
	_poof()


## Fills up the decoys and shuffles everyone, so nobody knows who is real.
func _split() -> void:
	if not get_parent().has_method("spawn_decoy"):
		return
	Sfx.play("dash", 1.2)
	var missing := _split_n - _count("decoy")
	for i in missing:
		get_parent().spawn_decoy(self, global_position.x)
	var spots: Array = []
	var w: float = arena.y - arena.x
	var all: Array = [self]
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Enemy and e.type_key == "decoy" and e.ai != AI.DEAD:
			all.append(e)
	for i in all.size():
		spots.append(arena.x + w * (float(i) + 0.5 + randf_range(-0.2, 0.2)) / float(all.size()))
	spots.shuffle()
	_evade_t = 0.4
	for i in all.size():
		var e: Enemy = all[i]
		GameFeel.hit_spark(e.global_position + Vector2(0, -60), 1.0, Color(0.3, 0.2, 0.4), 2.0)
		e.global_position.x = spots[i]
		e.velocity = Vector2.ZERO
		GameFeel.hit_spark(e.global_position + Vector2(0, -60), 1.0, Color(0.3, 0.2, 0.4), 2.0)


## Flying bosses hold their height unless a move steers it.
func _hold_hover() -> void:
	if not _fly or stunned > 0.0:
		return
	if (ai == AI.ATTACK and _attack in VERTICAL) or (ai == AI.WINDUP and _attack == "kame"):
		return
	hovering = true
	var h := _hover
	if "orbit" in mods and ai == AI.RECOVER:
		h = 14.0
	velocity.y = clampf((_gy - h - global_position.y) * 5.0, -700.0, 700.0)


func _think(delta: float) -> void:
	if _shift_t > 0.0:
		_shift_t -= delta
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		hovering = _fly
		_hold_hover()
		if _shift_t <= 0.0:
			_after_shift()
		return
	if not is_instance_valid(player) or not player.is_alive():
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		_hold_hover()
		return
	var dx: float = player.global_position.x - global_position.x
	var dist := absf(dx)
	if ai in [AI.IDLE, AI.CHASE]:
		hovering = _fly
	_hold_hover()

	match ai:
		AI.IDLE:
			_reposition(delta, dx, dist)
			if _try_evade(dx, dist):
				return
			if _t > 0.8 * float(_brain.idle) / _speed_mult():
				_set_ai(AI.CHASE)
		AI.CHASE:
			_reposition(delta, dx, dist)
			if _try_evade(dx, dist):
				return
			var r: Array = _brain.range
			if _t > 0.6 or (dist >= float(r[0]) and dist <= float(r[1])) or spd() <= 0.0:
				_pick_attack(dist)
		AI.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _attack == "kame":
				# Rise (or sink) to the target's height while charging.
				hovering = true
				facing = signf(dx) if dx != 0.0 else facing
				var ty: float = clampf(player.global_position.y, _gy - 420.0, _gy) + 8.0
				velocity.y = clampf((ty - global_position.y) * 6.0, -600.0, 600.0)
			if _t >= _windup_time():
				_quick = false
				_begin_attack(dx)
		AI.ATTACK:
			_run_attack(delta)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			var rec: float = data.recover / _speed_mult() * (0.6 if phase == 3 else 1.0)
			if "orbit" in mods:
				rec = rec * 2.4 + 1.2
			elif "submerge" in mods:
				rec = rec * 1.3 + 0.5
			if _t >= rec:
				if not _chained and randf() < float(_brain.combo) * _wits * (1.0 + 0.25 * float(bar_i)):
					# Chains the next move without a break.
					_chained = true
					facing = signf(dx) if dx != 0.0 else facing
					_pick_attack(dist)
					_quick = INFO.get(_attack, {}).get("wind", 1.0) <= 1.0
				else:
					_chained = false
					_set_ai(AI.IDLE)
		_:
			_set_ai(AI.IDLE)


## What the "enter" events of a bar left for the moment the boss is back.
func _after_shift() -> void:
	if _after_nova:
		_after_nova = false
		_nova(12, 0.0)
		Sfx.play("explosion", 0.8)
	if _after_stun > 0.0:
		stunned = _after_stun
		_after_stun = 0.0
		GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 40), "BENOMMEN!", Color(1.0, 0.9, 0.4))
	if _after_fill:
		_after_fill = false
		_fill = true
		_attack = "drink"
		_last_attack = "drink"
		_set_ai(AI.WINDUP)


## Keeps the distance the boss likes: walks up, backs off a little, drops
## through roofs when the target is below, and never stays cornered.
func _reposition(delta: float, dx: float, dist: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	if is_on_floor() and global_position.y < MapGen.floor_at(global_position.x) - 10.0 \
			and player.global_position.y > global_position.y + 60.0:
		global_position.y += 6.0
	var r: Array = _brain.range
	var want := 0.0
	if dist > float(r[1]):
		want = facing
	elif dist < float(r[0]) and ai == AI.IDLE:
		want = -facing * 0.6
		var wall: float = arena.x if want < 0.0 else arena.y
		if absf(global_position.x - wall) < data.size.x * 0.5 + 90.0:
			want = 0.0
			if _escape_cd <= 0.0 and dist < 170.0 and spd() > 0.0 and not _submerged():
				_escape_cd = 5.0
				_evade(dx, true)
				return
	velocity.x = move_toward(velocity.x, want * spd() * _speed_mult(), 1500.0 * delta)


## Reads a swing or a charged beam aimed at it and gets out of the way.
func _try_evade(dx: float, dist: float) -> bool:
	if _dodge_cd > 0.0 or stunned > 0.0 or float(_brain.dodge) <= 0.0 or spd() <= 0.0 or _submerged():
		return false
	if signf(player.facing) != signf(-dx):
		return false
	var swing: bool = "state" in player and player.state == player.State.ATTACK and dist < 170.0
	var beam: bool = player.get("charging") == true and dist < 900.0
	if not swing and not beam:
		return false
	_dodge_cd = 2.4
	if randf() > float(_brain.dodge) * _wits:
		return false
	_evade(dx, beam)
	return true


func _evade(dx: float, high: bool) -> void:
	_evade_t = 0.35
	Sfx.play("dash", 1.1)
	var style := String(_brain.evade)
	if style == "hop":
		velocity = Vector2(-signf(dx) * 460.0, 0.0 if _fly else (-820.0 if high else -520.0))
		if high and not _fly and absf(global_position.x - (arena.x if dx > 0.0 else arena.y)) < 200.0:
			velocity.x = signf(dx) * 620.0   # cornered: jump over the target
	else:
		# Behind the target (blink) or straight through it (dash).
		_poof()
		var margin: float = data.size.x * 0.5 + 10.0
		var behind: float = player.global_position.x + signf(dx) * 150.0
		if behind < arena.x + margin or behind > arena.y - margin:
			behind = player.global_position.x - signf(dx) * 260.0
		global_position.x = clampf(behind, arena.x + margin, arena.y - margin)
		velocity = Vector2.ZERO
		facing = signf(player.global_position.x - global_position.x)
		_poof()
	_set_ai(AI.CHASE)
	_t = 0.35


func _pick_attack(dist: float) -> void:
	var high: bool = player.global_position.y < global_position.y - 170.0
	var charging: bool = player.get("charging") == true
	var best := ""
	var total := 0.0
	var weights := {}
	for a: String in attacks:
		var info: Dictionary = INFO.get(a, {})
		var w := 1.0
		if a == _last_attack:
			w = 0.04   # hardly ever the same move twice in a row
		if dist < float(info.get("min", 0.0)) or dist > float(info.get("max", 99999.0)):
			w *= 0.2
		if high:
			w *= 3.0 if info.get("air", false) else 0.25
		if charging and info.get("gap", false):
			w *= 4.0   # punish a long charge
		if a in ["summon", "shadow_clones"] and _minions_alive() >= 3:
			w = 0.0
		if a == "drink" and (hp > max_hp * 0.85 or _drink_cd > 0.0):
			w = 0.0
		if a == "dive" and not _fly:
			w = 0.0
		weights[a] = weights.get(a, 0.0) + w
		total += w
	if total <= 0.0:
		best = attacks[0]
	else:
		var roll := randf() * total
		for a: String in weights:
			roll -= float(weights[a])
			best = a
			if roll <= 0.0:
				break
	_attack = best
	_last_attack = best
	_set_ai(AI.WINDUP)


## Where an aimed shot should go: a bit ahead of a running target.
func _aim_point() -> Vector2:
	var p: Vector2 = player.global_position + Vector2(0, -40)
	if "velocity" in player:
		p.x += float(player.velocity.x) * float(_brain.lead) * _wits
	return p


func _shoot(dir: Vector2, speed: float, height: float, style := "kunai") -> Node2D:
	# Level shots of a hovering boss still travel at ground height.
	if is_zero_approx(dir.y):
		height += _gy - global_position.y
	return super._shoot(dir, speed, height, style)


func _waves(x: float, speed: float, dmg_k := 1.0) -> void:
	for dir in [-1.0, 1.0]:
		var p := EnemyProjectile.new()
		p.style = "wave"
		p.velocity = Vector2(dir * speed, 0.0)
		p.damage = maxi(1, int(round(damage() * dmg_k)))
		p.knockback = Vector2(dir * 300.0, -350.0)
		p.lifetime = 1.6
		p.position = Vector2(x + dir * 40.0, _gy)
		get_parent().add_child(p)


func _fire(x: float, seconds: float) -> void:
	var f := EnemyProjectile.new()
	f.style = "fire"
	f.persistent = true
	f.hit_every = 0.6
	f.damage = maxi(1, int(round(damage() * 0.5)))
	f.knockback = Vector2(0, -260.0)
	f.lifetime = seconds
	f.position = Vector2(x, MapGen.floor_at(x))
	get_parent().add_child(f)


func _nova(n: int, offset: float) -> void:
	var origin := Vector2(0, -data.size.y * 0.5)
	for i in n:
		var ang := offset + TAU * float(i) / float(n)
		var p := super._shoot(Vector2(cos(ang), sin(ang)), 380.0 * minf(_speed_mult(), 1.3), origin.y, "orb")
		p.position = global_position + origin
		p.damage = maxi(1, int(round(damage() * 0.6)))
		p.lifetime = 2.6


func _begin_attack(dx: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	_set_ai(AI.ATTACK)
	match _attack:
		"dash":
			Sfx.play("dash", 0.6)
			velocity = Vector2(facing * 950.0 * _speed_mult(), 0.0)
		"volley":
			_shots_left = 5 if phase >= 2 else 3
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
			p.position = Vector2(global_position.x + facing * 70.0, _gy - 44.0)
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
		"anchor":
			var p = _shoot(Vector2(facing, 0), 680.0 * _speed_mult(), -70.0, "anchor")
			p.boomerang = 0.65
			p.lifetime = 3.0
			p.scale_k = 1.3
			p.damage = int(round(damage() * 1.3))
			Sfx.play("swing", 0.5)
		"cannon":
			Sfx.play("warning", 1.4)
			var n := 8 if phase >= 2 else 5
			for i in n:
				var x: float = player.global_position.x + randf_range(-260.0, 260.0)
				if i == 0:
					x = player.global_position.x
				x = clampf(x, arena.x + 40.0, arena.y - 40.0)
				_mark(x, 0.9 + i * 0.12)
		"summon":
			Sfx.play("warning", 0.8)
			var keys := ["grunt", "shield"] if phase == 1 else ["shield", "bomber"]
			for i in 2:
				var x: float = arena.x + 80.0 if i == 0 else arena.y - 80.0
				var e = get_parent().spawn_minion(keys[i], x, 0.8)
				if phase >= 2:
					e.make_elite("gepanzert")
		"barrage":
			_shots_left = 14 if phase >= 2 else 9
			_shot_timer = 0.0
		"rush":
			# Flash step right in front of the player
			GameFeel.hit_spark(global_position + Vector2(0, -70), facing, Color(1.0, 0.85, 0.3), 1.8)
			var front: float = player.global_position.x + signf(global_position.x - player.global_position.x) * 70.0
			var margin2: float = data.size.x * 0.5 + 10.0
			global_position.x = clampf(front, arena.x + margin2, arena.y - margin2)
			facing = signf(player.global_position.x - global_position.x)
			velocity = Vector2.ZERO
			_rush_hits = 0
			Sfx.play("dash", 0.7)
		"big_bang":
			Sfx.play("beam", 0.5)
			GameFeel.shake(8.0)
			var target: Vector2 = player.global_position + Vector2(0, -40)
			var p = _shoot((target - (global_position + Vector2(facing * 30.0, -90.0))).normalized(), 330.0 * _speed_mult(), -90.0, "big_bang")
			p.scale_k = 1.5
			p.blast_radius = 150.0
			p.lifetime = 3.0
			p.damage = int(round(damage() * 1.8))
			p.knockback = Vector2(500, -420)
		"skyfall":
			hovering = true
			velocity = Vector2(0, -900.0)
			_sky_shots = 8 if phase >= 2 else 6
			_shot_timer = 0.45
		"shadow_clones":
			_shadow_clones(3 if phase >= 2 else 2)
		"fireball":
			Sfx.play("explosion", 0.5)
			var p = _shoot(Vector2(facing, 0), 380.0 * _speed_mult(), -46.0, "fireball")
			p.lifetime = 1.9
			p.leaves_fire = true
			p.damage = int(round(damage() * 1.4))
			p.knockback = Vector2(400, -360)
		"shuriken":
			var p = _shoot(Vector2(facing, 0), 760.0 * _speed_mult(), -60.0, "shuriken")
			p.boomerang = 0.55
			p.lifetime = 3.0
			p.scale_k = 1.7
			Sfx.play("swing", 0.4)
		"pillars":
			Sfx.play("warning", 1.1)
			var n: int = [4, 4, 6, 8][phase]
			var step := 140.0
			for i in n:
				var x: float = global_position.x + facing * (110.0 + i * step)
				if x < arena.x + 30.0 or x > arena.y - 30.0:
					break
				_pillar(x, 0.6 / _speed_mult() + i * 0.11)
			if phase >= 2:
				# One more right where the target stands.
				_pillar(clampf(player.global_position.x, arena.x + 30.0, arena.y - 30.0), 0.75 / _speed_mult())
		"beam":
			Sfx.play("beam", 0.4)
			GameFeel.shake(5.0)
			_beam(-30.0, 0.75 / _speed_mult())
			if phase == 3:
				_beam(-150.0, 1.45 / _speed_mult())
		"fan":
			_shots_left = 1 if phase == 1 else 2
			_shot_timer = 0.0
		"tide":
			Sfx.play("explosion", 0.4)
			GameFeel.shake(6.0)
			_tide(global_position.x + facing * 50.0, facing)
			if phase >= 2:
				var far: float = arena.y - 20.0 if facing < 0.0 else arena.x + 20.0
				_tide(far, facing)   # second wave from behind: jump twice
		"triple_dash":
			_dashes = 0
			_attack_hit = false
			velocity = Vector2.ZERO
		"crescent":
			Sfx.play("swing", 0.7)
			var origin: Vector2 = global_position + Vector2(facing * 30.0, -70.0)
			var aim: Vector2 = (_aim_point() - origin).normalized()
			var n: int = [1, 1, 2, 3][phase]
			for i in n:
				var p = _shoot(aim.rotated((float(i) - float(n - 1) * 0.5) * 0.28), 720.0 * minf(_speed_mult(), 1.3), -70.0, "crescent")
				p.scale_k = 1.3
				p.lifetime = 2.2
				p.damage = int(round(damage() * 1.2))
		"iaido":
			# One blink along the marked line; everything on it is cut.
			var margin: float = data.size.x * 0.5 + 10.0
			var x0 := global_position.x
			var x1: float = clampf(x0 + facing * 900.0, arena.x + margin, arena.y - margin)
			var band := Rect2(minf(x0, x1), global_position.y - 105.0, absf(x1 - x0), 105.0)
			for pl in get_tree().get_nodes_in_group("targets"):
				if pl.is_alive() and band.intersects(pl.hurtbox()):
					pl.take_hit(int(round(damage() * 1.5)), Vector2(facing * 420.0, -320.0))
			var steps := 6
			for i in steps:
				GameFeel.hit_spark(Vector2(lerpf(x0, x1, float(i) / float(steps - 1)), global_position.y - 60.0), facing, Color(0.9, 0.95, 1.0), 1.4)
			global_position.x = x1
			velocity = Vector2.ZERO
			Sfx.play("dash", 1.5)
			GameFeel.shake(6.0)
		"toll":
			_shots_left = 3
			_shot_timer = 0.0
		"vortex":
			Sfx.play("warning", 0.5)
		"quake":
			velocity = Vector2(0.0, -620.0)
			hovering = false
			_airborne = true
		"rain":
			Sfx.play("warning", 1.3)
			var step := 150.0
			var gap: float = clampf(player.global_position.x + randf_range(-320.0, 320.0), arena.x + 120.0, arena.y - 120.0)
			var x: float = arena.x + 60.0
			var i := 0
			while x < arena.y - 40.0:
				if absf(x - gap) > step * (0.95 if phase >= 3 else 1.2):
					_mark(x, 1.1 + 0.04 * float(i % 5))
				x += step
				i += 1
		"smite":
			_shots_left = 2 + phase
			_shot_timer = 0.0
		"nova":
			Sfx.play("explosion", 0.9)
			GameFeel.shake(5.0)
			_nova(8 + 2 * phase, randf() * TAU)
			_shots_left = 1 if phase >= 3 else 0
			_shot_timer = 0.45
		"seekers":
			Sfx.play("shot", 0.5)
			var n: int = 2 + (1 if phase >= 2 else 0) + (1 if phase >= 3 else 0)
			for i in n:
				var ang := -PI * 0.5 + (float(i) - float(n - 1) * 0.5) * 0.7
				var p = _shoot(Vector2(cos(ang), sin(ang)), 300.0, -data.size.y * 0.8, "spirit")
				p.homing = 2.4
				p.lifetime = 3.6
				p.damage = maxi(1, int(round(damage() * 0.7)))
		"embers":
			Sfx.play("swing", 0.8)
			var n: int = 2 + phase
			for i in n:
				var tx: float = _aim_point().x + (float(i) - float(n - 1) * 0.5) * 170.0
				var p := EnemyProjectile.new()
				p.style = "bomb"
				p.gravity = 1500.0
				p.blast_radius = 70.0
				p.leaves_fire = true
				p.lifetime = 3.0
				p.damage = maxi(1, int(round(damage() * 0.8)))
				p.knockback = Vector2(260, -320)
				p.position = global_position + Vector2(facing * 30.0, -data.size.y * 0.8)
				var air := 0.85
				p.velocity = Vector2((tx - p.position.x) / air, (_gy - p.position.y) / air - 0.5 * p.gravity * air)
				get_parent().add_child(p)
		"counter":
			_counter_t = 1.2 / minf(_speed_mult(), 1.3)
		"kame":
			Sfx.play("beam", 0.5)
			GameFeel.shake(6.0)
			velocity = Vector2.ZERO
			_beam(-50.0, 0.4 / _speed_mult(), 1.0)
			if phase >= 3:
				_beam(-50.0 - 150.0 * (1.0 if global_position.y > _gy - 120.0 else -1.0), 1.1 / _speed_mult(), 0.5)
		"dive":
			hovering = true
			_dive_v = Vector2.ZERO
			_attack_hit = false
		"afterimages":
			Sfx.play("dash", 0.8)
			var n: int = 1 + phase
			for i in n:
				var from_left := (i % 2 == 0) == (facing > 0.0)
				var p := EnemyProjectile.new()
				p.style = "phantom"
				p.arm = 0.35 + 0.4 * float(i)
				p.velocity = Vector2((1.0 if from_left else -1.0) * 820.0 * minf(_speed_mult(), 1.3), 0.0)
				p.lifetime = p.arm + (arena.y - arena.x) / absf(p.velocity.x)
				p.damage = damage()
				p.knockback = Vector2(signf(p.velocity.x) * 380.0, -300.0)
				p.position = Vector2(arena.x + 30.0 if from_left else arena.y - 30.0, _gy)
				get_parent().add_child(p)
		"drink":
			_drink_dmg = 0.0
			_drink_cd = 14.0
			Sfx.play("levelup", 0.6)
		"snare":
			Sfx.play("warning", 1.5)
			var n: int = 1 if phase == 1 else 2
			for i in n:
				var p := EnemyProjectile.new()
				p.style = "snare"
				p.arm = 0.7
				p.lifetime = p.arm + 2.6
				p.persistent = true
				p.hit_every = 0.7
				p.damage = maxi(1, int(round(damage() * 0.45)))
				p.knockback = Vector2(0, -60)
				var x: float = player.global_position.x + (0.0 if i == 0 else signf(player.velocity.x if player.velocity.x != 0.0 else player.facing) * 200.0)
				x = clampf(x, arena.x + 80.0, arena.y - 80.0)
				p.position = Vector2(x, MapGen.floor_at(x))
				get_parent().add_child(p)
		"pincer":
			Sfx.play("explosion", 0.4)
			GameFeel.shake(6.0)
			_tide(arena.x + 20.0, 1.0)
			_tide(arena.y - 20.0, -1.0)
		"meteor":
			Sfx.play("warning", 0.9)
			_mark(player.global_position.x, 1.3, 2.0)
			if phase >= 2:
				_mark(player.global_position.x + signf(player.velocity.x if player.velocity.x != 0.0 else player.facing) * 330.0, 1.9, 2.0)
		"cleave":
			Sfx.play("swing", 0.6)
			velocity.x = facing * 520.0 * minf(_speed_mult(), 1.3)
			_rush_hits = 0
		"eruption":
			Sfx.play("warning", 1.1)
			var n: int = 3 + phase
			for i in n:
				_pillar(randf_range(arena.x + 60.0, arena.y - 60.0), 0.85 / _speed_mult() + 0.05 * float(i))
			_pillar(clampf(player.global_position.x, arena.x + 30.0, arena.y - 30.0), 0.95 / _speed_mult())


func _pillar(x: float, arm_time: float) -> void:
	var p := EnemyProjectile.new()
	p.style = "pillar"
	p.arm = arm_time
	p.lifetime = arm_time + 0.45
	p.persistent = true
	p.hit_every = 1.0
	p.damage = int(round(damage() * 1.3))
	p.knockback = Vector2(200, -650)
	p.position = Vector2(x, _gy)
	get_parent().add_child(p)


func _beam(height: float, arm_time: float, hold := 0.4) -> void:
	var p := EnemyProjectile.new()
	p.style = "beam"
	p.arm = arm_time
	p.lifetime = arm_time + hold
	p.persistent = true
	p.hit_every = 1.0 if hold <= 0.4 else 0.5
	p.beam_dir = facing
	var edge: float = arena.y if facing > 0.0 else arena.x
	var reach := absf(edge - global_position.x)
	p.scale_k = clampf(reach / 1000.0, 0.3, 3.0) if is_finite(reach) else 1.6
	p.damage = int(round(damage() * 1.5))
	p.knockback = Vector2(facing * 450.0, -300.0)
	p.position = global_position + Vector2(facing * 40.0, height)
	get_parent().add_child(p)


func _tide(x: float, dir: float) -> void:
	var p := EnemyProjectile.new()
	p.style = "tide"
	p.scale_k = 2.0
	p.velocity = Vector2(dir * 420.0 * _speed_mult(), 0.0)
	var width: float = arena.y - arena.x if is_finite(arena.y - arena.x) else 1600.0
	p.lifetime = width / absf(p.velocity.x) + 0.3
	p.damage = int(round(damage() * 1.2))
	p.knockback = Vector2(dir * 420.0, -420.0)
	p.position = Vector2(x, _gy)
	get_parent().add_child(p)


func _minions_alive() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Enemy and e.ai != AI.DEAD:
			n += 1
	return n


func _shadow_clones(n: int) -> void:
	if not get_parent().has_method("spawn_minion"):
		return
	Sfx.play("dash", 1.2)
	for i in n:
		var x: float = global_position.x + (i - (n - 1) * 0.5) * 140.0
		var e = get_parent().spawn_minion("assassin", x, 0.35)
		e.display_name = "Schattenklon"
		e.theme_tint = Color(0.6, 0.1, 0.15)
		GameFeel.hit_spark(Vector2(x, -60), 1.0, Color(0.2, 0.2, 0.25), 2.0)


func _run_attack(delta: float) -> void:
	match _attack:
		"anchor", "summon", "big_bang", "fireball", "shuriken", "shadow_clones", "pillars", "tide":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > (1.1 if _attack == "anchor" else 0.6):
				_set_ai(AI.RECOVER)
		"beam":
			velocity.x = 0.0
			if _t > (2.0 if phase == 3 else 1.3) / _speed_mult():
				_set_ai(AI.RECOVER)
		"fan":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var origin: Vector2 = global_position + Vector2(facing * 30.0, -80.0)
				var aim: Vector2 = (player.global_position + Vector2(0, -40) - origin).normalized()
				var n: int = [5, 5, 7, 9][phase]
				var spread := 0.9
				# Alternate salvos are offset so the gaps move.
				var off := 0.0 if _shots_left % 2 == 1 else spread / float(n - 1) * 0.5
				for i in n:
					var ang := -spread * 0.5 + spread * float(i) / float(n - 1) + off
					var p = _shoot(aim.rotated(ang), 560.0 * _speed_mult(), -80.0, "kunai")
					p.damage = maxi(1, int(round(damage() * 0.6)))
				Sfx.play("swing", 1.3)
				_shots_left -= 1
				_shot_timer = 0.45 / _speed_mult()
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"triple_dash":
			# 3 segments: short aim pause (telegraph), then a fast dash.
			var seg := 0.62 / _speed_mult()
			var i := int(_t / seg)
			var tt := fmod(_t, seg)
			if i >= 3:
				_set_ai(AI.RECOVER)
			elif tt < 0.2 / _speed_mult():
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * 3.0 * delta)
				facing = signf(player.global_position.x - global_position.x) if player.global_position.x != global_position.x else facing
			else:
				if _dashes <= i:
					_dashes = i + 1
					_attack_hit = false
					velocity.x = facing * 1050.0 * _speed_mult()
					Sfx.play("dash", 0.6 + 0.1 * i)
				_contact_damage()
		"cannon":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > 1.2:
				_set_ai(AI.RECOVER)
		"barrage":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var origin: Vector2 = global_position + Vector2(facing * 30.0, -90.0)
				var aim: Vector2 = (player.global_position + Vector2(0, -40) - origin).normalized().rotated(randf_range(-0.18, 0.18))
				var p = _shoot(aim, 620.0, -90.0, "ki")
				p.damage = maxi(1, int(round(damage() * 0.5)))
				Sfx.play("shot", 1.4)
				_shots_left -= 1
				_shot_timer = 0.09 / _speed_mult()
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"rush":
			var hit_at := [0.25, 0.42, 0.62]
			if _rush_hits < 3 and _t >= hit_at[_rush_hits] / _speed_mult():
				_rush_hits += 1
				velocity.x = facing * 260.0
				var box := Rect2(global_position + Vector2(-100.0 if facing < 0 else 0.0, -data.size.y), Vector2(100, data.size.y))
				if box.intersects(player.hurtbox()):
					player.take_hit(int(round(damage() * (1.5 if _rush_hits == 3 else 0.7))), Vector2(facing * (650.0 if _rush_hits == 3 else 150.0), -300.0 if _rush_hits == 3 else -60.0))
				Sfx.play("hit", 0.7)
				GameFeel.shake(3.0 * _rush_hits)
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > 0.9:
				_set_ai(AI.RECOVER)
		"skyfall":
			var top := _gy - 330.0
			if global_position.y <= top:
				velocity.y = 0.0
				global_position.y = top
			if hovering:
				facing = signf(player.global_position.x - global_position.x)
				velocity.x = move_toward(velocity.x, (player.global_position.x - global_position.x) * 1.5, 1200.0 * delta)
				_shot_timer -= delta
				if _sky_shots > 0 and _shot_timer <= 0.0 and global_position.y <= top + 20.0:
					var origin: Vector2 = global_position + Vector2(0, -60.0)
					var aim: Vector2 = (player.global_position + Vector2(0, -30) - origin).normalized()
					var p = _shoot(aim, 560.0, -60.0, "ki")
					p.damage = maxi(1, int(round(damage() * 0.6)))
					Sfx.play("shot", 1.2)
					_sky_shots -= 1
					_shot_timer = 0.28 / _speed_mult()
				if _sky_shots == 0 and _shot_timer <= 0.0:
					hovering = false   # crash down
					velocity = Vector2(0, 600.0)
					_airborne = true
			elif _airborne and is_on_floor():
				_airborne = false
				GameFeel.shake(9.0)
				Sfx.play("explosion", 0.8)
				for dir in [-1.0, 1.0]:
					var p := EnemyProjectile.new()
					p.style = "wave"
					p.velocity = Vector2(dir * 480.0, 0.0)
					p.damage = damage()
					p.knockback = Vector2(dir * 300.0, -350.0)
					p.lifetime = 1.4
					p.position = global_position + Vector2(dir * 40.0, 0.0)
					get_parent().add_child(p)
				_set_ai(AI.RECOVER)
			if _t > 6.0:
				hovering = false
				_set_ai(AI.RECOVER)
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
		"crescent", "seekers", "embers", "snare", "pincer", "meteor", "eruption", "afterimages", "rain":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > 0.55:
				_set_ai(AI.RECOVER)
		"iaido":
			velocity.x = 0.0
			if _t > 0.4:
				_set_ai(AI.RECOVER)
		"toll":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var nth := 3 - _shots_left
				_waves(global_position.x, 400.0 + 110.0 * float(nth))
				_ring(150.0 + 60.0 * float(nth), Color(0.8, 0.75, 0.4))
				Sfx.play("levelup", 0.45 + 0.05 * float(nth))
				GameFeel.shake(5.0)
				_shots_left -= 1
				_shot_timer = (0.62 if phase < 3 else 0.48) / minf(_speed_mult(), 1.3)
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"vortex":
			# Pulls everyone in, then bursts.
			velocity.x = 0.0
			var pull_time := 1.4
			if _t < pull_time:
				for pl in get_tree().get_nodes_in_group("player"):
					var d: float = global_position.x - pl.global_position.x
					if absf(d) > 60.0:
						pl.env_push = signf(d) * (300.0 + 60.0 * float(phase))
						pl.env_push_t = 0.1
			elif not _attack_hit:
				_attack_hit = true
				GameFeel.shake(10.0)
				Sfx.play("explosion", 0.7)
				_ring(200.0, Color(0.6, 0.3, 0.9))
				_waves(global_position.x, 500.0)
				var c := global_position + Vector2(0, -data.size.y * 0.5)
				for pl in get_tree().get_nodes_in_group("targets"):
					if pl.is_alive() and pl.hurtbox().get_center().distance_to(c) < 190.0:
						pl.take_hit(int(round(damage() * 1.4)), Vector2(signf(pl.global_position.x - c.x) * 520.0, -420.0))
			if _t > pull_time + 0.4:
				_set_ai(AI.RECOVER)
		"quake":
			if _airborne and _t > 0.1 and (is_on_floor() or global_position.y >= _gy - 2.0):
				_airborne = false
				velocity.x = 0.0
				GameFeel.shake(11.0)
				Sfx.play("explosion", 0.6)
				_waves(global_position.x, 520.0)
				for i in 2 + phase:
					_mark(player.global_position.x + randf_range(-260.0, 260.0) * (0.0 if i == 0 else 1.0), 0.8 + 0.15 * float(i))
				_set_ai(AI.RECOVER)
			elif _t > 2.0:
				_airborne = false
				_set_ai(AI.RECOVER)
		"smite":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var lead_x: float = player.global_position.x + float(player.velocity.x) * 0.25 * float(_brain.lead) * 2.0
				_pillar(clampf(lead_x, arena.x + 30.0, arena.y - 30.0), 0.58 / minf(_speed_mult(), 1.3))
				Sfx.play("warning", 1.5)
				_shots_left -= 1
				_shot_timer = 0.4 / minf(_speed_mult(), 1.3)
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"nova":
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				_shots_left = 0
				_nova(8 + 2 * phase, randf() * TAU)
				Sfx.play("explosion", 1.0)
			if _shots_left == 0 and _t > 0.6:
				_set_ai(AI.RECOVER)
		"counter":
			velocity.x = 0.0
			facing = signf(player.global_position.x - global_position.x) if player.global_position.x != global_position.x else facing
			if _counter_t > 0.0:
				_counter_t -= delta
				if _counter_t <= 0.0:
					_set_ai(AI.RECOVER)
			elif _t > 0.1:
				_set_ai(AI.RECOVER)
		"kame":
			velocity = Vector2.ZERO
			if _t > (1.9 if phase >= 3 else 1.5) / _speed_mult():
				hovering = _fly
				_set_ai(AI.RECOVER)
		"dive":
			# Climb a little, then swoop through where the target stands.
			if _t < 0.4:
				velocity = Vector2(0.0, -420.0)
			else:
				if _dive_v == Vector2.ZERO:
					var target: Vector2 = player.global_position + Vector2(0, -10)
					_dive_v = (target - global_position).normalized() * 980.0 * minf(_speed_mult(), 1.3)
					facing = signf(_dive_v.x) if _dive_v.x != 0.0 else facing
					Sfx.play("dash", 0.8)
				velocity = _dive_v
				if global_position.y >= _gy - 6.0 and _dive_v.y > 0.0:
					_dive_v = Vector2(_dive_v.x, 0.0).normalized() * _dive_v.length()
				_contact_damage()
			if _t > 1.1:
				velocity *= 0.3
				_set_ai(AI.RECOVER)
		"drink":
			# Heals while it channels. Enough damage breaks it off.
			velocity.x = 0.0
			var limit: float = max_hp * (0.05 if _fill else 0.07)
			if _drink_dmg >= limit:
				_fill = false
				stunned = 2.2
				GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 40), "UNTERBROCHEN!", Color(1.0, 0.9, 0.4))
				Sfx.play("hit", 0.6)
				_set_ai(AI.RECOVER)
				return
			hp = minf(max_hp, hp + max_hp * (0.2 if _fill else 0.075) * delta)
			_hp_bar = 1.0
			if hp >= max_hp or _t > (4.0 if _fill else 2.6):
				_fill = false
				_set_ai(AI.RECOVER)
		"cleave":
			var hit_at := [0.16, 0.6]
			var swings := 2 if phase >= 2 else 1
			if _rush_hits < swings and _t >= hit_at[_rush_hits] / minf(_speed_mult(), 1.3):
				_rush_hits += 1
				if _rush_hits == 2:
					facing = signf(player.global_position.x - global_position.x) if player.global_position.x != global_position.x else facing
					velocity.x = facing * 380.0
				var reach: float = 150.0 + data.size.x * 0.5
				var box := Rect2(global_position + Vector2(-reach if facing < 0 else 0.0, -data.size.y), Vector2(reach, data.size.y))
				for pl in get_tree().get_nodes_in_group("targets"):
					if pl.is_alive() and box.intersects(pl.hurtbox()):
						pl.take_hit(int(round(damage() * 1.3)), Vector2(facing * 520.0, -300.0))
				Sfx.play("swing", 0.5)
				GameFeel.shake(4.0)
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if _t > (0.95 if swings == 2 else 0.5):
				_set_ai(AI.RECOVER)
		_:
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


const OLD_BODIES := ["arrancar", "admiral", "saiyan", "ninja", "nihil", "namenlos"]
const AURAS := {"arrancar": Color(0.5, 0.2, 0.9), "admiral": Color(0.4, 0.7, 1.0),
	"saiyan": Color(0.5, 0.7, 1.0), "ninja": Color(0.8, 0.1, 0.15), "nihil": Color(0.35, 0.1, 0.7),
	"namenlos": Color(0.35, 0.1, 0.7)}


func _draw() -> void:
	var white := _flash > 0.0
	var a := 1.0
	if ai == AI.DEAD:
		a = clampf(1.0 - _death_t / 0.6, 0.0, 1.0)
	if decoy and not white:
		a *= 0.92
	var f := facing
	var breathe := sin(_anim * 3.0) * 3.0
	var sz: Vector2 = data.size

	# Marked spots where rubble will fall (world space relative to the boss)
	for m: Array in _markers:
		if m[2]:
			continue
		var mx: float = float(m[0]) - global_position.x
		var my: float = _gy - global_position.y
		var mk: float = m[3]
		var k := clampf(1.0 - float(m[1]) / 1.2, 0.0, 1.0)
		draw_arc(Vector2(mx, my - 2), (30.0 + 20.0 * (1.0 - k)) * mk, 0, TAU, 20, Color(1.0, 0.2, 0.2, 0.4 + 0.5 * k), 3.0)
		if mk > 1.0:
			draw_circle(Vector2(mx, my - 2), 85.0 * mk, Color(1.0, 0.2, 0.2, 0.06 + 0.1 * k))
		draw_line(Vector2(mx - 12, my - 14), Vector2(mx + 12, my + 10), Color(1, 0.3, 0.3, 0.8), 3.0)
		draw_line(Vector2(mx + 12, my - 14), Vector2(mx - 12, my + 10), Color(1, 0.3, 0.3, 0.8), 3.0)

	# Korrag's Siegelstein, once he has put it down.
	if not is_nan(_stone_x):
		BossArt.stone(self, Vector2(_stone_x - global_position.x, _gy - global_position.y), a)

	if "submerge" in mods and ai in [AI.IDLE, AI.CHASE] and stunned <= 0.0 and _shift_t <= 0.0:
		BossArt.puddle(self, a)
		return

	# Aura: stronger with every bar and while winding up.
	if kind in OLD_BODIES:
		var aura_col: Color = AURAS.get(kind, Color(0.5, 0.2, 0.9))
		var last := bar_i == bars.size() - 1 and bars.size() > 1
		if last and form != "lihin":
			aura_col = Color(0.08, 0.0, 0.12)
		elif bar_i >= 1:
			aura_col = Color(1.0, 0.85, 0.2) if kind == "saiyan" else Color(0.9, 0.1, 0.3)
		var aura_strength := 0.15 + 0.1 * float(mini(bar_i, 3)) + (0.25 if ai == AI.WINDUP else 0.0)
		for i in 3:
			var r: float = sz.y * 0.5 + i * 14.0 + sin(_anim * 8.0 + i) * 6.0
			draw_circle(Vector2(0, -sz.y * 0.55), r, Color(aura_col, aura_strength * a / (i + 1)))
		if form == "lihin" and bar_i >= 1:
			# The Erste Wächterin fights back from inside: warm light breaks out.
			var core := Vector2(0, -sz.y * 0.62)
			for i in 8:
				var ang := _anim * 0.7 + i * TAU / 8.0
				var ln: float = (90.0 if bar_i == 1 else 150.0) + sin(_anim * 5.0 + i * 2.0) * 20.0
				draw_line(core, core + Vector2(cos(ang), sin(ang)) * ln, Color(1.0, 0.92, 0.6, (0.16 if bar_i == 1 else 0.3) * a), 5.0)
		if last and form != "lihin" and kind != "namenlos":
			# The void takes over: flames lick upward around the body.
			for i in 7:
				var x: float = (i - 3) * sz.x * 0.22
				var h: float = sz.y * (0.55 + 0.25 * sin(_anim * 9.0 + i * 1.3))
				draw_colored_polygon(PackedVector2Array([Vector2(x - 12, 0), Vector2(x + 12, 0), Vector2(x + sin(_anim * 6.0 + i) * 10.0, -h)]),
					Color(0.45, 0.1, 0.8, 0.35 * a))
	if _falter_t > 0.0:
		# Lihin holds the mask still: a cage of light.
		for i in 6:
			var x: float = (i - 2.5) * sz.x * 0.3
			draw_line(Vector2(x, 0), Vector2(x * 0.6, -sz.y - 30.0), Color(1.0, 0.92, 0.6, 0.55 * a), 4.0)
	if "ward" in mods and _floor_minions > 0:
		draw_arc(Vector2(0, -sz.y * 0.5), sz.y * 0.72, 0, TAU, 32, Color(0.7, 0.8, 1.0, (0.5 + 0.2 * sin(_anim * 6.0)) * a), 4.0)
	if "armor" in mods:
		draw_arc(Vector2(0, -sz.y * 0.5), sz.y * 0.62, -PI * 0.5 - 1.0, -PI * 0.5 + 1.0, 16, Color(0.9, 0.85, 0.7, 0.45 * a), 5.0)

	match kind:
		"admiral":
			_draw_admiral(f, breathe, white, a)
		"saiyan":
			_draw_saiyan(f, breathe, white, a)
		"ninja":
			_draw_ninja(f, breathe, white, a)
		"nihil":
			_draw_nihil(f, breathe, white, a)
		"namenlos":
			_draw_namenlos(f, breathe, white, a)
		"arrancar":
			_draw_arrancar(f, breathe, white, a)
		_:
			BossArt.draw(self, f, breathe, white, a)

	# Telegraphs
	if ai == AI.WINDUP:
		var k := clampf(_t / maxf(_windup_time(), 0.01), 0.0, 1.0)
		var top := Vector2(0, -sz.y - 50)
		draw_circle(top, 12.0 + 6.0 * k, Color(1.0, 0.3, 0.2, 0.3 + 0.5 * k))
		draw_string(ThemeDB.fallback_font, top + Vector2(-5, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		match _attack:
			"iaido":
				# The line the cut will follow.
				var reach: float = (arena.y if f > 0.0 else arena.x) - global_position.x
				reach = clampf(reach, -900.0, 900.0) if is_finite(reach) else f * 900.0
				draw_line(Vector2(0, -60), Vector2(reach, -60), Color(0.9, 0.95, 1.0, 0.25 + 0.6 * k), 3.0)
				draw_rect(Rect2(minf(0.0, reach), -105, absf(reach), 105), Color(0.9, 0.95, 1.0, 0.05 + 0.09 * k))
			"vortex", "drink":
				var col := Color(0.6, 0.3, 0.9) if _attack == "vortex" else Color(1.0, 0.9, 0.5)
				draw_arc(Vector2(0, -sz.y * 0.5), 200.0 * (1.0 - k) + 40.0, 0, TAU, 28, Color(col, 0.6 * a), 3.0)
			"kame":
				draw_circle(Vector2(f * (sz.x * 0.5 + 20.0), -50), 10.0 + 26.0 * k, Color(0.5, 0.8, 1.0, 0.4 + 0.4 * k))
	elif ai == AI.ATTACK:
		match _attack:
			"counter":
				# Guard stance: a bright edge in front.
				draw_arc(Vector2(f * 20.0, -sz.y * 0.55), sz.y * 0.45, -1.1 if f > 0.0 else PI - 1.1, 1.1 if f > 0.0 else PI + 1.1, 12, Color(0.85, 0.95, 1.0, 0.9 * a), 5.0)
			"vortex":
				for i in 3:
					var r := fmod(260.0 - (_anim * 300.0 + i * 90.0), 260.0)
					draw_arc(Vector2(0, -sz.y * 0.5), absf(r) + 30.0, 0, TAU, 28, Color(0.6, 0.3, 0.9, 0.45 * a), 3.0)
			"drink":
				for i in 6:
					var ang := _anim * 2.0 + i * TAU / 6.0
					var r := 150.0 - fmod(_anim * 160.0 + i * 25.0, 130.0)
					draw_circle(Vector2(cos(ang) * r, -sz.y * 0.5 + sin(ang) * r), 5.0, Color(1.0, 0.9, 0.5, 0.8 * a))
			"cleave":
				var arc_r: float = 150.0 + sz.x * 0.5
				draw_arc(Vector2(0, -sz.y * 0.5), arc_r, (-1.2 if f > 0.0 else PI - 1.2), (1.2 if f > 0.0 else PI + 1.2), 14, Color(1, 1, 1, 0.5 * clampf(1.0 - _t * 2.0, 0.0, 1.0)), 8.0)
	if _shift_t > 0.0:
		var k2 := 1.0 - _shift_t / 1.25
		draw_arc(Vector2(0, -sz.y * 0.5), 40.0 + 260.0 * k2, 0, TAU, 36, Color(1.0, 0.95, 1.0, 0.8 * (1.0 - k2)), 5.0)
	if "heartbeat" in mods and is_nan(_stone_x):
		var hb := fmod(float(_mt.get("heart", 3.4)), 3.4) / 3.4
		draw_arc(Vector2(0, -sz.y * 0.5), 30.0 + 60.0 * hb, 0, TAU, 20, Color(1.0, 0.4, 0.4, 0.5 * (1.0 - hb)), 3.0)


## Helpers alive (for the ward ring). Updated by the host, sent to guests.
var _floor_minions := 0


func _c(col: Color, white: bool, a: float) -> Color:
	var c := Color.WHITE if white else col
	c.a = a
	return c


func _draw_arrancar(f: float, breathe: float, white: bool, a: float) -> void:
	var body := _c(Color(0.12, 0.1, 0.14), white, a)
	var accent := _c(Color(0.9, 0.2, 0.35), white, a)
	var mask := _c(Color(0.95, 0.95, 0.9), white, a)
	draw_line(Vector2(-12, -50), Vector2(-18, 0), body, 14.0)
	draw_line(Vector2(12, -50), Vector2(18, 0), body, 14.0)
	var cape_flow := -f * (30.0 + absf(velocity.x) * 0.04)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-22, -128 + breathe), Vector2(22, -128 + breathe),
		Vector2(cape_flow + 20, -20), Vector2(cape_flow - 20, -10),
	]), Color(accent.darkened(0.5), a))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-28, -130 + breathe), Vector2(28, -130 + breathe), Vector2(20, -48), Vector2(-20, -48),
	]), body)
	draw_circle(Vector2(0, -100 + breathe), 9.0, Color(0, 0, 0, a))
	var head := Vector2(4 * f, -146 + breathe)
	draw_circle(head, 17.0, mask)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-10, -12), head + Vector2(-26, -40), head + Vector2(-4, -16)]), mask)
	draw_colored_polygon(PackedVector2Array([head + Vector2(10, -12), head + Vector2(26, -40), head + Vector2(4, -16)]), mask)
	draw_line(head + Vector2(2 * f, -3), head + Vector2(12 * f, -5), accent, 3.0)
	draw_line(head + Vector2(-8, 8), head + Vector2(8, 8), Color(0.2, 0.2, 0.2, a), 2.0)
	var ang := -1.9 if ai == AI.WINDUP else (0.2 if ai == AI.ATTACK else -0.9)
	var hand := Vector2(26 * f, -96 + breathe)
	var dir := Vector2(cos(ang) * f, sin(ang))
	draw_line(hand, hand + dir * 110.0, Color(0.75, 0.75, 0.8, a), 9.0)
	draw_line(hand, hand + dir * 110.0, Color(accent, 0.6 * a), 3.0)


## Nihil: hovering emperor of the void. Long robe without legs, crown of
## spikes, blank white mask with void eyes, two orbiting mask shards.
func _draw_nihil(f: float, breathe: float, white: bool, a: float) -> void:
	var robe := _c(Color(0.07, 0.04, 0.12), white, a)
	var trim := _c(Color(0.6, 0.4, 1.0), white, a)
	var mask := _c(Color(0.96, 0.95, 1.0), white, a)
	var hover := -14.0 + sin(_anim * 2.5) * 6.0
	var flow := -f * (24.0 + absf(velocity.x) * 0.05)
	# Robe trailing into wisps
	draw_colored_polygon(PackedVector2Array([
		Vector2(-30, -140 + breathe + hover), Vector2(30, -140 + breathe + hover),
		Vector2(44 + flow, hover), Vector2(flow, -18 + hover), Vector2(-44 + flow, hover),
	]), robe)
	draw_line(Vector2(-30, -140 + breathe + hover), Vector2(-44 + flow, hover), trim, 3.0)
	draw_line(Vector2(30, -140 + breathe + hover), Vector2(44 + flow, hover), trim, 3.0)
	# Void core in the chest
	var core := Vector2(0, -105 + breathe + hover)
	draw_circle(core, 13.0 + sin(_anim * 6.0) * 2.0, Color(0.25, 0.05, 0.5, a))
	draw_circle(core, 6.0, Color(0, 0, 0, a))
	# Head, mask, crown
	var head := Vector2(3 * f, -160 + breathe + hover)
	draw_circle(head, 18.0, mask)
	for i in 5:
		var x := -16.0 + i * 8.0
		var h := 18.0 + (10.0 if i == 2 else 0.0) + (5.0 if i in [1, 3] else 0.0)
		draw_colored_polygon(PackedVector2Array([head + Vector2(x - 4, -12), head + Vector2(x, -12 - h), head + Vector2(x + 4, -12)]), trim)
	draw_circle(head + Vector2(-6 + 3 * f, -2), 4.5, Color(0, 0, 0, a))
	draw_circle(head + Vector2(6 + 3 * f, -2), 4.5, Color(0, 0, 0, a))
	draw_line(head + Vector2(-6 + 3 * f, 2), head + Vector2(-7 + 3 * f, 14), Color(0.3, 0.1, 0.5, a), 2.0)
	if form in ["cracked", "lihin"] and phase >= 2 and not white:
		# The mask cracks from the brow down.
		var crack := Color(0.1, 0.02, 0.2, a)
		draw_polyline(PackedVector2Array([head + Vector2(2, -17), head + Vector2(-2, -8), head + Vector2(4, -1), head + Vector2(0, 9), head + Vector2(5, 17)]), crack, 2.0)
		if phase >= 3:
			draw_polyline(PackedVector2Array([head + Vector2(-2, -8), head + Vector2(-11, -11)]), crack, 2.0)
			draw_polyline(PackedVector2Array([head + Vector2(4, -1), head + Vector2(13, 4)]), crack, 2.0)
	if form == "lihin" and not white:
		# Warm light where the void core was.
		draw_circle(core, 9.0 + sin(_anim * 4.0) * 2.0, Color(1.0, 0.9, 0.55, (0.5 if phase == 1 else 0.95) * a))
		if phase >= 3:
			# Half of the mask is gone: a face, one open eye, loose hair.
			var skin := Color(0.93, 0.78, 0.66, a)
			var hair := Color(0.92, 0.9, 0.84, a)
			draw_colored_polygon(PackedVector2Array([head + Vector2(2, -18), head + Vector2(18, -6), head + Vector2(17, 8), head + Vector2(5, 18), head + Vector2(0, 9), head + Vector2(4, -1), head + Vector2(-2, -8)]), skin)
			draw_circle(head + Vector2(9, -2), 2.6, Color(0.25, 0.5, 0.6, a))
			draw_line(head + Vector2(5, -7), head + Vector2(14, -6), Color(0.5, 0.4, 0.35, a), 1.5)
			draw_line(head + Vector2(7, 8), head + Vector2(12, 7), Color(0.6, 0.35, 0.35, a), 1.5)
			for i in 3:
				var hx := 12.0 + i * 4.0
				draw_line(head + Vector2(hx, -12), head + Vector2(hx + 6.0 - f * 8.0 + sin(_anim * 3.0 + i) * 3.0, 26.0 + i * 6.0), hair, 3.0)
	# Hands of void reaching out while attacking
	var reach := 40.0 if ai in [AI.WINDUP, AI.ATTACK] else 26.0
	for side in [-1.0, 1.0]:
		var hand := Vector2(side * reach + 8 * f, -110 + breathe + hover)
		draw_line(Vector2(side * 22, -128 + breathe + hover), hand, robe, 9.0)
		draw_circle(hand, 7.0, Color(0.45, 0.2, 0.9, a))
	# Orbiting mask shards
	for i in 2:
		var ang := _anim * 1.6 + PI * i
		var c := Vector2(cos(ang) * 62.0, -110 + sin(ang) * 26.0 + hover)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -6), c + Vector2(8, -6), c + Vector2(5, 8), c + Vector2(-5, 8)]), Color(mask, 0.8 * a))


## Das Namenlose (stage 20): the void without a mask. A tall tear in the
## air with a bright rim, no face (an empty ring where a head would be),
## four arms, and what is left of the four masters' masks circling it. From
## phase 2 on the arms carry the masters' signs.
func _draw_namenlos(f: float, breathe: float, white: bool, a: float) -> void:
	var dark := _c(Color(0.01, 0.0, 0.03), white, a)
	var rim := _c(Color(0.85, 0.7, 1.0), white, a)
	var hover := -16.0 + sin(_anim * 2.0) * 7.0
	# Body: a ragged spindle whose edge never holds still.
	var pts := PackedVector2Array()
	var n := 14
	for i in n:
		var t := float(i) / float(n - 1)
		var w := sin(t * PI) * 44.0 + 6.0 + sin(_anim * 5.0 + i * 1.7) * 5.0
		pts.append(Vector2(-w, -190.0 * (1.0 - t) + hover + breathe * (1.0 - t)))
	for i in n:
		var t := float(n - 1 - i) / float(n - 1)
		var w := sin(t * PI) * 44.0 + 6.0 + sin(_anim * 5.0 + i * 2.3 + 1.0) * 5.0
		pts.append(Vector2(w, -190.0 * (1.0 - t) + hover + breathe * (1.0 - t)))
	for i in pts.size():
		var p0 := pts[i]
		var p1 := pts[(i + 1) % pts.size()]
		draw_colored_polygon(PackedVector2Array([Vector2(0, -95 + hover), p0, p1]), dark)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(rim, 0.85 * a), 3.0)
	# Where a face would be: an empty ring, and stars far behind it.
	var head := Vector2(3 * f, -150 + breathe + hover)
	draw_arc(head, 17.0, 0, TAU, 24, rim, 3.0)
	draw_circle(head, 15.0, Color(0, 0, 0, a))
	for i in 4:
		var sp := head + Vector2(cos(i * 2.4 + 1.0) * 8.0, sin(i * 1.9) * 8.0)
		draw_circle(sp, 1.2, Color(1, 1, 1, (0.5 + 0.5 * sin(_anim * 3.0 + i * 2.0)) * a))
	# Four arms of void.
	var reach := 70.0 if ai in [AI.WINDUP, AI.ATTACK] else 50.0
	var signs := [Color(0.9, 0.2, 0.35), Color(0.4, 0.7, 1.0), Color(1.0, 0.8, 0.3), Color(0.4, 0.9, 0.5)]
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var up := 0.0 if i < 2 else 1.0
		var sh := Vector2(side * 26.0, -128.0 + up * 36.0 + hover)
		var hand := sh + Vector2(side * reach, (-26.0 if up == 0.0 else 22.0) + sin(_anim * 3.0 + i * 1.6) * 10.0)
		draw_line(sh, hand, dark, 10.0)
		draw_line(sh, hand, Color(rim, 0.5 * a), 2.0)
		draw_circle(hand, 8.0, dark)
		draw_arc(hand, 8.0, 0, TAU, 12, Color(rim, 0.8 * a), 2.0)
		if phase >= 2 and not white:
			# It borrows a master's sign: blade, anchor ring, sun, shadow star.
			var sc := Color(signs[i], a)
			match i:
				0:
					draw_line(hand, hand + Vector2(side * 46.0, -40.0), sc, 5.0)
				1:
					draw_arc(hand + Vector2(0, 16), 12.0, 0.2, PI - 0.2, 10, sc, 4.0)
					draw_line(hand, hand + Vector2(0, 28), sc, 4.0)
				2:
					draw_circle(hand, 11.0 + sin(_anim * 8.0) * 2.0, Color(sc, 0.8 * a))
				3:
					for k in 4:
						var ang := _anim * 6.0 + k * PI * 0.5
						draw_line(hand, hand + Vector2(cos(ang), sin(ang)) * 16.0, sc, 3.0)
	# Broken pieces of the four masks circle it.
	for i in 4:
		var ang := _anim * 1.1 + i * TAU / 4.0
		var c := Vector2(cos(ang) * 78.0, -100 + sin(ang) * 34.0 + hover)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -7), c + Vector2(8, -5), c + Vector2(3, 9)]), Color(0.96, 0.95, 1.0, 0.85 * a))
		draw_circle(c + Vector2(0, -1), 2.0, Color(0, 0, 0, a))


func _draw_admiral(f: float, breathe: float, white: bool, a: float) -> void:
	var suit := _c(Color(0.15, 0.2, 0.35), white, a)
	var coat := _c(Color(0.95, 0.95, 0.98), white, a)
	var skin := _c(Color(0.95, 0.75, 0.6), white, a)
	var gold := _c(Color(0.95, 0.8, 0.3), white, a)
	# Legs
	draw_line(Vector2(-20, -56), Vector2(-24, 0), suit, 20.0)
	draw_line(Vector2(20, -56), Vector2(24, 0), suit, 20.0)
	# Justice coat (cape on the shoulders, flowing behind)
	var flow := -f * (40.0 + absf(velocity.x) * 0.05)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-50, -150 + breathe), Vector2(50, -150 + breathe), Vector2(flow + 46, -10), Vector2(flow - 46, -4),
	]), coat)
	# Huge torso
	draw_colored_polygon(PackedVector2Array([
		Vector2(-46, -152 + breathe), Vector2(46, -152 + breathe), Vector2(34, -54), Vector2(-34, -54),
	]), suit)
	draw_line(Vector2(0, -150 + breathe), Vector2(0, -56), gold, 3.0)
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(Vector2(side * 48 - 12, -158 + breathe), Vector2(24, 10)), gold)   # epaulettes
	# Head: cap with anchor badge, big mustache
	var head := Vector2(6 * f, -170 + breathe)
	draw_circle(head, 19.0, skin)
	draw_rect(Rect2(head + Vector2(-22, -22), Vector2(44, 12)), coat)
	draw_rect(Rect2(head + Vector2(-24, -12), Vector2(48, 5)), suit)
	draw_circle(head + Vector2(0, -16), 4.0, gold)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-16, 6), head + Vector2(0, 2), head + Vector2(16, 6), head + Vector2(0, 10)]), _c(Color(0.25, 0.2, 0.18), white, a))
	draw_circle(head + Vector2(8 * f, -3), 2.5, Color(0.05, 0.05, 0.05, a))
	# Giant fist / anchor in the throwing hand
	var hand := Vector2(56 * f, -110 + breathe)
	if ai == AI.WINDUP:
		hand = Vector2(-20 * f, -190)
	elif ai == AI.ATTACK and _attack == "slam":
		hand = Vector2(70 * f, -40)
	draw_line(Vector2(40 * f, -140 + breathe), hand, suit, 18.0)
	draw_circle(hand, 18.0, skin)
	if form != "fists" and (_attack != "anchor" or ai != AI.ATTACK):
		var down := Vector2(0, 1)
		draw_line(hand, hand + down * 70.0, Color(0.35, 0.35, 0.4, a), 8.0)
		draw_arc(hand + down * 50.0, 26.0, 0.2, PI - 0.2, 10, Color(0.35, 0.35, 0.4, a), 7.0)


func _draw_saiyan(f: float, breathe: float, white: bool, a: float) -> void:
	var suit := _c(Color(0.12, 0.15, 0.4), white, a)
	var armor := _c(Color(0.92, 0.92, 0.95), white, a)
	var pads := _c(Color(0.9, 0.75, 0.3), white, a)
	var skin := _c(Color(0.95, 0.78, 0.6), white, a)
	var hair := _c(Color(1.0, 0.85, 0.2) if bar_i >= 1 else Color(0.08, 0.06, 0.1), white, a)
	var float_y := sin(_anim * 4.0) * 4.0 if hovering else 0.0
	draw_line(Vector2(-10, -54 + float_y), Vector2(-14, 0 + float_y), suit, 13.0)
	draw_line(Vector2(10, -54 + float_y), Vector2(14, 0 + float_y), suit, 13.0)
	draw_line(Vector2(-12, -8 + float_y), Vector2(-14, 0 + float_y), armor, 13.0)   # boots
	draw_line(Vector2(12, -8 + float_y), Vector2(14, 0 + float_y), armor, 13.0)
	# Muscular torso with chest armor and shoulder pads
	draw_colored_polygon(PackedVector2Array([
		Vector2(-30, -120 + breathe + float_y), Vector2(30, -120 + breathe + float_y), Vector2(18, -52 + float_y), Vector2(-18, -52 + float_y),
	]), armor)
	for side in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(side * 22, -122 + breathe + float_y), Vector2(side * 46, -128 + breathe + float_y), Vector2(side * 44, -104 + breathe + float_y), Vector2(side * 24, -104 + breathe + float_y),
		]), pads)
	# Arms (one stretched out while firing)
	var hand := Vector2(34 * f, -86 + breathe + float_y)
	if ai == AI.ATTACK and _attack in ["barrage", "big_bang", "skyfall"]:
		hand = Vector2(58 * f, -96 + float_y)
		draw_circle(hand + Vector2(10 * f, 0), 12.0 + sin(_anim * 40.0) * 3.0, Color(0.6, 0.85, 1.0, 0.6 * a))
	draw_line(Vector2(26 * f, -112 + breathe + float_y), hand, suit, 10.0)
	draw_circle(hand, 8.0, armor)
	draw_line(Vector2(-26 * f, -112 + breathe + float_y), Vector2(-34 * f, -76 + float_y), suit, 10.0)
	# Head with tall spiky hair (flame-shaped)
	var head := Vector2(4 * f, -134 + breathe + float_y)
	draw_circle(head, 14.0, skin)
	var spikes := PackedVector2Array([head + Vector2(-14, 2), head + Vector2(-22, -20), head + Vector2(-10, -16),
		head + Vector2(-8, -42), head + Vector2(0, -20), head + Vector2(8, -46), head + Vector2(10, -18),
		head + Vector2(22, -24), head + Vector2(14, 0), head + Vector2(0, -8)])
	draw_colored_polygon(spikes, hair)
	draw_line(head + Vector2(2 * f, -2), head + Vector2(10 * f, -4), Color(0.1, 0.1, 0.1, a), 2.5)
	# Scouter
	draw_rect(Rect2(head + Vector2(-f * 12 - 4, -8), Vector2(8, 10)), Color(0.3, 1.0, 0.4, 0.7 * a))
	if bar_i >= 1 and int(_anim * 12.0) % 4 == 0:
		var p := Vector2(randf_range(-30, 30), randf_range(-140, -40))
		draw_polyline(PackedVector2Array([p, p + Vector2(8, 12), p + Vector2(-4, 18), p + Vector2(6, 30)]), Color(0.7, 0.9, 1.0, a), 2.0)


func _draw_ninja(f: float, breathe: float, white: bool, a: float) -> void:
	var cloak := _c(Color(0.06, 0.06, 0.08), white, a)
	var cloud := _c(Color(0.85, 0.1, 0.12), white, a)
	var skin := _c(Color(0.95, 0.85, 0.75), white, a)
	var hair := _c(Color(0.08, 0.08, 0.12), white, a)
	# Flicker while blinking
	if ai == AI.WINDUP and _attack == "blink" and int(_anim * 30.0) % 2 == 0:
		return
	var flow := -f * (20.0 + absf(velocity.x) * 0.04)
	# Long cloak with high collar
	draw_colored_polygon(PackedVector2Array([
		Vector2(-22, -118 + breathe), Vector2(22, -118 + breathe), Vector2(30 + flow * 0.4, -4), Vector2(-30 + flow, -2),
	]), cloak)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-18, -128 + breathe), Vector2(18, -128 + breathe), Vector2(14, -110 + breathe), Vector2(-14, -110 + breathe),
	]), cloak)
	# Red clouds with white outline
	for p: Vector2 in [Vector2(-8, -90), Vector2(10, -56), Vector2(-14, -30)]:
		draw_circle(p + Vector2(0, breathe * 0.5), 8.0, Color(1, 1, 1, a))
		draw_circle(p + Vector2(6, -2 + breathe * 0.5), 6.0, Color(1, 1, 1, a))
		draw_circle(p + Vector2(0, breathe * 0.5), 6.0, cloud)
		draw_circle(p + Vector2(6, -2 + breathe * 0.5), 4.5, cloud)
	# Head, long hair, headband with a scratch, red eyes
	var head := Vector2(3 * f, -138 + breathe)
	# Long hair as two triangles (never self-intersecting when mirrored)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-13, -4), head + Vector2(13, -4), head + Vector2(-f * 4, 30)]), hair)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-f * 13, -4), head + Vector2(-f * 4, 30), head + Vector2(-f * 22, 36)]), hair)
	draw_circle(head, 12.0, skin)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-13, -2), head + Vector2(-8, -16), head + Vector2(8, -16), head + Vector2(13, -2), head + Vector2(0, -8)]), hair)
	draw_line(head + Vector2(-12, -8), head + Vector2(12, -8), Color(0.4, 0.45, 0.55, a), 4.0)
	draw_line(head + Vector2(-3, -10), head + Vector2(3, -6), Color(0.1, 0.1, 0.1, a), 1.5)
	draw_circle(head + Vector2(5 * f, -1), 2.5, Color(0.95, 0.1, 0.1, a))
	# Hand sign while casting, kunai otherwise
	var hand := Vector2(16 * f, -92 + breathe)
	if ai == AI.WINDUP:
		hand = Vector2(6 * f, -106 + breathe)
		draw_circle(hand, 12.0, Color(1.0, 0.4, 0.1, 0.35 * a))
	draw_circle(hand, 5.0, skin)
	if ai != AI.WINDUP:
		draw_line(hand, hand + Vector2(f * 18, 10), Color(0.75, 0.78, 0.85, a), 3.0)

# --- online co-op ---
func net_state() -> Dictionary:
	var d := super.net_state()
	d["ba"] = _attack
	d["bi"] = bar_i
	d["air"] = _airborne
	d["sh"] = snappedf(maxf(_shift_t, 0.0), 0.05)
	d["mn"] = _minions_alive()
	d["fa"] = snappedf(_falter_t, 0.1)
	if not is_nan(_stone_x):
		d["sx"] = roundf(_stone_x)
	if not _markers.is_empty():
		var ms: Array = []
		for m: Array in _markers:
			if not m[2]:
				ms.append([roundf(m[0]), snappedf(m[1], 0.05), m[3]])
		d["mk"] = ms
	return d


func net_apply(d: Dictionary) -> void:
	super.net_apply(d)
	_attack = String(d.get("ba", ""))
	_airborne = bool(d.get("air", false))
	_shift_t = float(d.get("sh", 0.0))
	_floor_minions = int(d.get("mn", 0))
	_falter_t = float(d.get("fa", 0.0))
	_stone_x = float(d.get("sx", NAN))
	_markers.clear()
	for m: Array in d.get("mk", []):
		_markers.append([float(m[0]), float(m[1]), false, float(m[2])])
	var bi := int(d.get("bi", 0))
	if bi != bar_i and not decoy:
		_apply_bar(bi)
		_flash = 0.4
		bar_changed.emit(bi)
