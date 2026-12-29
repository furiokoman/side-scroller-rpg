extends Enemy
## What every boss is: its life bars, the rules of a bar ("mods"), how it
## decides (when to attack, evade, reposition), the tools its moves are
## built from (shots, waves, pillars, beams) and the co-op mirroring.
## The moves themselves and the look are in boss.gd (class Boss), which
## builds on this file.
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
## Moves that work as an answer to a warded skill.
const STRIKES := ["dash", "crescent", "cleave", "iaido", "triple_dash", "rush", "slam", "fan", "volley", "seekers"]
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
var kind := "vael"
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
## Bosses shake off stuns and flinches: after one they stand firm for a while
## (EnemyData.BOSS_*_REST). `_stun_ok` = how long the running stun may last.
var _stun_ok := 0.0
var _stun_rest := 0.0
var _flinch_rest := 0.0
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
## Wards against skills (DefenseData): what this bar always wards, how much
## damage every skill did lately, and what the boss has learned (seconds left).
var _bar_wards: Array = []
var _studied := {}
var _learned := {}
var _final := false


func _ready() -> void:
	if data.is_empty():
		setup("decoy" if decoy else "boss", level_mult)
	if def.is_empty():
		def = StageData.boss_def(GameState.stage)
	bars = def.bars
	_brain = BossData.brain(def)
	var d: Dictionary = data.duplicate(true)
	d.size = def.size
	d.hp = float(d.hp) * float(def.hp) * 1.25
	d.speed = def.speed
	d.damage = float(d.damage) * float(def.get("damage", 1.0))
	d.poise = float(d.poise) * level_mult * EnemyData.hp_surge(GameState.stage)
	data = d
	_windup_k = maxf(0.65, 1.0 - 0.02 * float(GameState.power_stage() - 1)) * DifficultyData.val("windup")
	_wits = clampf(0.7 + 0.03 * float(GameState.power_stage()), 0.7, 1.3) * DifficultyData.val("wits")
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
	if not net_puppet:
		_choose_wards()
	_studied.clear()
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
		if e != self and e is Enemy and e.ai != AI.DEAD and e.grp < 0 and not e.net_puppet:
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
	if _shift_t > 0.0 and not net_puppet:
		# Nothing holds a boss between two life bars. A stun or a push would
		# stop the timer of the change, and with it the boss would stay
		# untouchable for as long as the hits keep coming.
		stunned = 0.0
		_push_t = 0.0
		if ai == AI.HURT:
			_set_ai(AI.IDLE)
	if not net_puppet:
		_tick_resist(delta)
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


## New hits don't make a running stun longer, and between two stuns the boss
## gets to act. (With a stun on every other hit it never did.)
func _tick_resist(delta: float) -> void:
	_flinch_rest = maxf(0.0, _flinch_rest - delta)
	if _stun_ok > 0.0:
		_stun_ok -= delta
		if _stun_ok <= 0.0 or stunned <= 0.0:
			_stun_ok = 0.0
			stunned = 0.0
			_stun_rest = EnemyData.BOSS_STUN_REST
	elif _stun_rest > 0.0:
		_stun_rest -= delta
		stunned = 0.0
	elif stunned > 0.0:
		_stun_ok = stunned


## Stuns that belong to the fight itself always work, at full length.
func _stun_self(seconds: float) -> void:
	_stun_rest = 0.0
	_stun_ok = seconds
	stunned = seconds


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
	if _flinch_rest > 0.0:
		_poise_left = maxf(_poise_left, float(amount) + 1.0)
	super.take_hit(amount, knockback, crit)
	if ai == AI.HURT and _flinch_rest <= 0.0:
		_flinch_rest = EnemyData.BOSS_FLINCH_REST
	_since_hit = 0.0
	_recent += amount
	if ai == AI.ATTACK and _attack == "drink":
		_drink_dmg += amount


# --- wards: what the bar brings along, and what the boss learns ---

func _choose_wards() -> void:
	_bar_wards = DefenseData.boss_wards(String(def.get("id", "")), bar_i, level() - GameState.level, GameState.power_stage())
	counters = DefenseData.boss_counters(String(def.get("id", "")), level() - GameState.level, GameState.power_stage())
	ward_open = 0.0
	_know()
	_ward_left = _ward_points()


func _ward_points() -> float:
	return DefenseData.POINTS if decoy else DefenseData.POINTS_BOSS


func _ward_open_time() -> float:
	return DefenseData.OPEN_TIME_BOSS


func wards_off(used: Array, by_clone := false) -> bool:
	return _shift_t <= 0.0 and not _submerged() and super.wards_off(used, by_clone)


## Whoever keeps using one skill teaches it to the boss.
func study(used: Array, amount: int, by_clone: bool) -> void:
	if decoy or def.get("id", "") not in DefenseData.BOSSES or GameState.power_stage() < DefenseData.LEARN_FROM:
		return
	var by: Array = ["clones"] if by_clone else used
	for skill: String in by:
		if skill in wards:
			continue
		_studied[skill] = float(_studied.get(skill, 0.0)) + float(amount) / by.size()
		if _studied[skill] >= max_hp * DefenseData.learn_share(level() - GameState.level):
			_studied.erase(skill)
			if net_puppet:
				Net.send({"t": "learn", "id": net_id, "k": skill})
			else:
				learn(skill)
			return


## What is warded now: the wards of the bar and everything learned.
func _know() -> void:
	wards = _bar_wards.duplicate()
	for skill: String in _learned:
		if not skill in wards and wards.size() < DefenseData.MAX_WARDS:
			wards.append(skill)


## From now on (for a while) this skill is warded too. Nothing announces it.
func learn(skill: String) -> void:
	if not DefenseData.WARDS.has(skill) or skill in wards or ai == AI.DEAD:
		return
	if wards.size() >= DefenseData.MAX_WARDS:
		return
	_learned[skill] = DefenseData.LEARN_TIME
	_know()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Boss and e.decoy and e.ai != AI.DEAD:
			e.wards = wards.duplicate()   # or it gives the real one away


func _can_strike() -> bool:
	return super._can_strike() and _shift_t <= 0.0 and _falter_t <= 0.0 and not _submerged()


## One of the quick moves of this life bar.
func _strike_back() -> void:
	var dist := absf(player.global_position.x - global_position.x)
	var can := attacks.filter(func(a: String) -> bool:
		var info: Dictionary = INFO.get(a, {})
		return a in STRIKES and dist >= float(info.get("min", 0.0)) and dist <= float(info.get("max", 99999.0)))
	facing = signf(player.global_position.x - global_position.x) if dist > 1.0 else facing
	_start_quick(String(can.pick_random()) if not can.is_empty() else ("cleave" if dist < 200.0 else "crescent"))


func _tick_learning(delta: float) -> void:
	for skill: String in _studied:
		_studied[skill] = maxf(0.0, float(_studied[skill]) - max_hp * DefenseData.LEARN_FADE * delta)
	for skill: String in _learned.keys():
		_learned[skill] -= delta
		if _learned[skill] <= 0.0:
			_learned.erase(skill)
			_know()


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
		if e != self and e is Enemy and e.ai != AI.DEAD and e.grp < 0 and e.type_key == key:
			n += 1
	return n


## Rules of the current bar that run by themselves.
func _tick_mods(delta: float) -> void:
	_tick_learning(delta)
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
					_stun_self(w)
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
		_stun_self(_after_stun)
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


# ---------------------------------------------------------------------------
# The moves themselves are in boss.gd
# ---------------------------------------------------------------------------

## The windup is over: the move `_attack` starts.
func _begin_attack(_dx: float) -> void:
	pass


## Every frame while the move lasts.
func _run_attack(_delta: float) -> void:
	pass


# ---------------------------------------------------------------------------
# Tools the moves are built from
# ---------------------------------------------------------------------------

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
		if e != self and e is Enemy and e.ai != AI.DEAD and e.grp < 0:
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


func _contact_damage() -> void:
	if _attack_hit:
		return
	var sz: Vector2 = data.size
	var r := Rect2(global_position + Vector2(-sz.x * 0.5 - 10, -sz.y), sz + Vector2(20, 0))
	if r.intersects(player.hurtbox()):
		_attack_hit = true
		var kb: Vector2 = data.knockback
		player.take_hit(damage(), Vector2(kb.x * facing, kb.y))


## Helpers alive (for the ward ring). Updated by the host, sent to guests.
var _floor_minions := 0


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
