extends "res://scripts/world/places/place.gd"
## One of the trials of the masters. While its wave is fought, the hall
## changes what a hit is worth (MapGen.trial, asked in player_body.gd):
##   air      stronger while the fighter is in the air
##   circle   stronger inside a circle of light that wanders
##   combo    every hit in a row is stronger than the one before
##   calm     whoever stands still for a moment lands a heavy blow
##   thunder  lightning strikes where it announced itself, friend or foe
##   swift    the faster the hall is won, the more it heals
## Hits are never worth much less than usual, so every trial can be won in
## any way.

const NAMES := {
	"air": ["PRÜFUNG DER LUFT", "Treffer aus der Luft sind stärker"],
	"circle": ["PRÜFUNG DES LICHTS", "Kämpfe im wandernden Lichtkreis"],
	"combo": ["PRÜFUNG DER KETTE", "Jeder Treffer in Folge ist stärker"],
	"calm": ["PRÜFUNG DER RUHE", "Steh kurz still, dann schlag zu"],
	"thunder": ["PRÜFUNG DES DONNERS", "Der Blitz trifft auch deine Gegner"],
	"swift": ["PRÜFUNG DER EILE", "Je schneller der Sieg, desto mehr Heilung"],
}
const RADIUS := 230.0

var _rule := ""
var _on := false
var _over := false
var _time := 0.0
var _art: Node2D
var _bolt := Vector2.ZERO
var _bolt_t := -1.0
var _bolt_n := -1


func _build() -> void:
	_rule = place.rule
	_layer(-2, _paint_sign)
	_art = _layer(3, _paint)


func _exit_tree() -> void:
	if _on:
		MapGen.trial = {}


func circle_x() -> float:
	return lerpf(x0 + 330.0, x1 - 330.0, 0.5 - 0.5 * cos(MapClock.now() * 0.55))


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or _over:
		return
	var d := get_tree().current_scene.get("director") as Node
	var here: bool = d != null and d.in_arena() and MapGen.cleared == int(place.after) and _me() != null and absf(MapGen.eye_y + 40.0 - y) < 60.0
	if here and not _on:
		_on = true
		_time = 0.0
		MapGen.trial = {"rule": _rule, "place": self}
		var main := get_tree().current_scene
		if main.get("hud"):
			get_tree().create_timer(2.6).timeout.connect(func() -> void:
				if _on and is_instance_valid(main) and main.hud:
					main.hud.banner(NAMES[_rule][0], NAMES[_rule][1], 3.0))
	elif _on and not here:
		_on = false
		MapGen.trial = {}
		if MapGen.cleared > int(place.after):
			_over = true
			if _rule == "swift":
				var p := _me()
				if p:
					p.heal(p.stats.max_hp * clampf(0.5 - _time * 0.012, 0.05, 0.5))
	if not _on:
		_art.visible = false
		return
	_art.visible = true
	_t += delta
	_time += delta
	MapClock.tick(delta)
	if _rule == "thunder":
		_thunder(delta)
	_art.queue_redraw()


func _thunder(_delta: float) -> void:
	var now := MapClock.now()
	var k := int(now / 2.6)
	var t := fmod(now, 2.6)
	if k != _bolt_n:
		_bolt_n = k
		_bolt_t = 0.0
		_bolt = Vector2(lerpf(x0 + 220.0, x1 - 220.0, fposmod(sin(k * 78.233 + x0) * 43758.5, 1.0)), y)
	var before := _bolt_t
	_bolt_t = t
	if before < 1.2 and t >= 1.2:
		Sfx.play("explosion", 1.3)
		GameFeel.shake(6.0)
		var p := _me()
		if p and absf(p.global_position.x - _bolt.x) < 74.0 and not p.invulnerable:
			_sting(p, 0.06)
			p.throw_up(Vector2(signf(p.global_position.x - _bolt.x) * 240.0, -320.0))
			Sfx.play("hurt")
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD and absf(e.global_position.x - _bolt.x) < 84.0 and absf(e.global_position.y - y) < 700.0:
				MapObject.hurt(e, 0.34, Vector2(signf(e.global_position.x - _bolt.x) * 200.0, -260.0))


## What a hit of this player is worth right now.
func worth(p: Node2D) -> float:
	match _rule:
		"air":
			return 0.85 if p.is_on_floor() else 1.6
		"circle":
			return 1.5 if absf(p.global_position.x - circle_x()) < RADIUS else 0.8
		"combo":
			var hud: Object = get_tree().current_scene.get("hud")
			return clampf(0.8 + 0.07 * float(hud.hits() if hud else 0), 0.8, 2.0)
		"calm":
			return 2.4 if p.get_meta("still", 0.0) > 0.45 else 0.9
	return 1.0


func _paint_sign(b: MeshBrush) -> void:
	# The sign of the trial, large on the wall.
	var c := Vector2((x0 + x1) * 0.5, y - float(place.h) + 120.0)
	var ink := Color(0.16, 0.07, 0.07)
	b.draw_circle(c, 74, Color(0.88, 0.76, 0.55))
	b.draw_arc(c, 66, 0, TAU, 36, Color(0.62, 0.16, 0.13), 7.0)
	match _rule:
		"air":
			for i in 3:
				b.draw_arc(c + Vector2(-6, -22 + i * 22), 26, -0.3, 2.6, 14, ink, 6.0)
		"circle":
			b.draw_circle(c, 20, ink)
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0)
				b.draw_line(c + d * 29, c + d * 46, ink, 6.0)
		"combo":
			for i in 3:
				b.draw_arc(c + Vector2(-28 + i * 28, 0), 18, 0, TAU, 18, ink, 6.0)
		"calm":
			b.draw_rect(Rect2(c + Vector2(-40, -3), Vector2(80, 7)), ink)
			b.draw_circle(c + Vector2(0, -26), 11, ink)
		"thunder":
			b.draw_polyline(PackedVector2Array([c + Vector2(12, -46), c + Vector2(-18, 4), c + Vector2(12, 0), c + Vector2(-10, 46)]), ink, 10.0)
		"swift":
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(-26, -40), c + Vector2(26, -40), c + Vector2(0, 0)]), ink)
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(-26, 40), c + Vector2(26, 40), c + Vector2(0, 0)]), ink)


func _paint(b: MeshBrush) -> void:
	match _rule:
		"circle":
			var cx := circle_x()
			b.draw_polygon(PackedVector2Array([Vector2(cx - 60, y - float(place.h)), Vector2(cx + 60, y - float(place.h)), Vector2(cx + RADIUS, y), Vector2(cx - RADIUS, y)]),
				PackedColorArray([Color(1, 0.92, 0.6, 0.02), Color(1, 0.92, 0.6, 0.02), Color(1, 0.9, 0.5, 0.24), Color(1, 0.9, 0.5, 0.24)]))
			b.draw_rect(Rect2(cx - RADIUS, y - 4, RADIUS * 2.0, 5), Color(1.0, 0.94, 0.65, 0.9))
		"calm":
			var p := _me()
			if p:
				var k: float = clampf(p.get_meta("still", 0.0) / 0.45, 0.0, 1.0)
				b.draw_arc(p.global_position + Vector2(0, -44), 62.0 - 14.0 * k, -PI * 0.5, -PI * 0.5 + TAU * k, 30, Color(1.0, 0.9, 0.6, 0.35 + 0.5 * floorf(k)), 4.0)
		"thunder":
			if _bolt_t < 0.0 or _bolt_t > 1.6:
				return
			if _bolt_t < 1.2:
				var k := _bolt_t / 1.2
				b.draw_rect(Rect2(_bolt.x - 74.0, y - 5, 148, 6), Color(0.7, 0.85, 1.0, 0.25 + 0.6 * k))
				b.grad(Rect2(_bolt.x - 74.0, y - 230, 148, 230), Color(0.6, 0.8, 1.0, 0.0), Color(0.6, 0.8, 1.0, 0.22 * k))
				return
			var a := 1.0 - (_bolt_t - 1.2) / 0.4
			var at := Vector2(_bolt.x + 30, y - float(place.h))
			for i in 8:
				var to := Vector2(_bolt.x + sin(i * 5.1 + _bolt_n) * 34.0 * (1.0 - i / 8.0), y - float(place.h) * (1.0 - (i + 1) / 8.0))
				b.draw_line(at, to, Color(0.75, 0.88, 1.0, a), 13.0)
				b.draw_line(at, to, Color(1, 1, 1, a), 5.0)
				at = to
			if not Settings.reduce_flashes:
				b.glow(Vector2(_bolt.x, y - 60), 260, 200, Color(0.7, 0.85, 1.0, 0.5 * a))
		"swift":
			# Sand that runs down along the wall.
			var k := clampf(1.0 - _time * 0.012 / 0.45, 0.0, 1.0)
			b.draw_rect(Rect2(x0 + 60, y - 330, 16, 290), Color(0.1, 0.06, 0.05, 0.8))
			b.draw_rect(Rect2(x0 + 62, y - 42 - 286 * k, 12, 286 * k), Color(1.0, 0.82, 0.45))
