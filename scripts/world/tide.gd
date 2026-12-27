extends Node2D
## The tide of the Nebelhafen. Every CYCLE seconds the water rises over the
## ground of the whole harbor, stays, and drains again. Whoever stands in
## it is slowed (players and enemies) and players lose a little HP, so the
## fight moves up onto the decks. The water never kills.
##
## Timing comes from MapClock: the same for every player in co-op.

const CYCLE := 26.0
const WARN := 3.0        # bell and ripples before the water comes
const RISE := 2.0
const HIGH := 7.0
const FALL := 2.0
## Water surface above the ground at high tide (decks are ~140 up: dry).
const DEPTH := 74.0
const DAMAGE := 0.015    # share of max HP per second
const DRY_START := 12.0  # no flood in the first seconds of a stage

var _level := 0.0        # 0..1
var _warned := false
var _told := false       # the banner only explains the first flood
var _tick := 0.0
var _age := 0.0


func _ready() -> void:
	z_index = 4


## 0..1 height of the water at clock time t; negative while warning.
static func level_at(t: float) -> float:
	var p := fmod(t, CYCLE)
	var start := CYCLE - (RISE + HIGH + FALL)
	if p < start - WARN:
		return 0.0
	if p < start:
		return -1.0
	p -= start
	if p < RISE:
		return p / RISE
	if p < RISE + HIGH:
		return 1.0
	return 1.0 - (p - RISE - HIGH) / FALL


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	MapClock.tick(delta)
	_age += delta
	var l := level_at(MapClock.now()) if _age > DRY_START else 0.0
	if l < 0.0:
		if not _warned:
			_warned = true
			Sfx.play("warning", 1.4)
			var main := get_tree().current_scene
			if not _told and main and main.get("hud"):
				_told = true
				main.hud.banner("DIE FLUT KOMMT", "Hinauf auf die Decks!", 2.6)
		l = 0.0
	else:
		_warned = _warned and l > 0.0
	_level = l
	queue_redraw()
	if _level <= 0.05:
		return
	var depth := DEPTH * _level
	_tick += delta
	var hurt := _tick >= 0.5
	if hurt:
		_tick = 0.0
	for p in get_tree().get_nodes_in_group("player"):
		if not p.is_alive():
			continue
		var gy := MapGen.ground_at(p.global_position.x, p.global_position.y - 40.0)
		if is_finite(gy) and not _dry(p.global_position.x) and absf(p.global_position.y - gy + depth * 0.5) < depth * 0.5 + 20.0:
			p.env_slow_t = 0.2
			if hurt and p.hp > 1.0:
				p.hp = maxf(1.0, p.hp - p.stats.max_hp * DAMAGE * 0.5)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is CharacterBody2D) or e.get("slowed") == null:
			continue
		var gy2 := MapGen.ground_at(e.global_position.x, e.global_position.y - 40.0)
		if is_finite(gy2) and not _dry(e.global_position.x) and absf(e.global_position.y - gy2 + depth * 0.5) < depth * 0.5 + 20.0 and e.is_on_floor():
			e.slowed = maxf(e.slowed, 0.3)


## The boss arena stays dry: that fight has its own rules.
func _dry(x: float) -> bool:
	if MapGen.place_at(x, 60.0).get("kind", "") in ["storm_ship", "ship"]:
		return true   # the ship rides on it
	return absf(x - float(MapGen.current.get("boss_at", INF))) < MapGen.BOSS_HALF + 60.0


func _draw() -> void:
	if _level <= 0.0 and not _warned:
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var half := get_viewport_rect().size.x / cam.zoom.x * 0.5 + 80.0
	var cx := cam.get_screen_center_position().x
	var t := MapClock.now()
	for g: Dictionary in MapGen.current.get("ground", []):
		var a := maxf(float(g.x0), cx - half)
		var b := minf(float(g.x1), cx + half)
		# The boss arena is the last stretch of the map, at one of its ends.
		var boss := float(MapGen.current.get("boss_at", INF))
		if a < boss:
			b = minf(b, boss - MapGen.BOSS_HALF - 60.0)
		else:
			a = maxf(a, boss + MapGen.BOSS_HALF + 60.0)
		if b <= a or g.has("look"):
			continue
		var gy: float = g.get("lid", g.y)
		if _level <= 0.0:
			# Warning: thin ripples creep over the ground.
			var wx := ceilf(a / 60.0) * 60.0
			while wx < b - 24.0:
				draw_line(Vector2(wx + sin(t * 3.0 + wx) * 6.0, gy - 3), Vector2(wx + 24.0 + sin(t * 3.0 + wx) * 6.0, gy - 3), Color(0.7, 0.9, 1.0, 0.6), 2.0)
				wx += 60.0
			continue
		var top := gy - DEPTH * _level
		draw_rect(Rect2(a, top, b - a, gy - top), Color(0.15, 0.4, 0.55, 0.42))
		draw_rect(Rect2(a, top, b - a, 4), Color(0.75, 0.92, 1.0, 0.7))
		var wx2 := ceilf(a / 54.0) * 54.0
		while wx2 < b - 20.0:
			var bob := sin(t * 2.4 + wx2 * 0.05) * 3.0
			draw_line(Vector2(wx2, top + 12 + bob), Vector2(wx2 + 22, top + 12 + bob), Color(0.8, 0.95, 1.0, 0.35), 2.0)
			wx2 += 54.0
