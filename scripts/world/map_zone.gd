extends Node2D
## A stretch of an arena with its own rule (see MapGen `zones`):
##   "sand" Sonnenfeste: quicksand, slows everyone who walks through it
##   "sun"  Sonnenfeste: a beam of sunlight wanders back and forth; it burns
##          players and blinds (slows) enemies, shade under any platform
##   "dark" Waldtempel: darkness, only the surroundings of a player are lit
## The beam follows MapClock, so every co-op player sees it in one place.

const BEAM_W := 150.0
const BEAM_DAMAGE := 0.03     # share of max HP per second, never lethal
const LIGHT_R := 250.0

const DARK_SHADER := """
shader_type canvas_item;
uniform vec2 lights[16];
uniform int count = 0;
uniform float radius = 250.0;
uniform vec2 span = vec2(0.0, 1000.0);
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	float a = 0.86;
	for (int i = 0; i < count; i++) {
		a = min(a, 0.86 * smoothstep(radius * 0.45, radius, distance(world, lights[i])));
	}
	a *= smoothstep(span.x, span.x + 160.0, world.x) * (1.0 - smoothstep(span.y - 160.0, span.y, world.x));
	COLOR = vec4(0.01, 0.02, 0.03, a);
}
"""

var kind := "sand"
var x0 := 0.0
var x1 := 0.0
var ground_y := 0.0
## Upper end of the darkness.
var top := -1600.0
var period := 10.0
var phase := 0.0
## Platforms of the map (shade for the sun beam).
var platforms: Array = []

var _tick := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	match kind:
		"sand":
			z_index = 1
		"sun":
			z_index = 3
		"dark":
			z_index = 12
			var sh := Shader.new()
			sh.code = DARK_SHADER
			_mat = ShaderMaterial.new()
			_mat.shader = sh
			_mat.set_shader_parameter("span", Vector2(x0, x1))
			_mat.set_shader_parameter("radius", LIGHT_R)
			material = _mat


func beam_x() -> float:
	var k := 0.5 - 0.5 * cos((MapClock.now() / period + phase) * TAU)
	return lerpf(x0 + BEAM_W * 0.5, x1 - BEAM_W * 0.5, k)


func _shaded(p: Vector2) -> bool:
	for r: Rect2 in platforms:
		if p.x > r.position.x and p.x < r.end.x and r.position.y < p.y - 30.0 and r.position.y > p.y - 520.0:
			return true
	return false


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	MapClock.tick(delta)
	match kind:
		"sand":
			for n in get_tree().get_nodes_in_group("player"):
				if _on_sand(n):
					n.env_slow_t = 0.15
			for e in get_tree().get_nodes_in_group("enemies"):
				if e is CharacterBody2D and e.get("slowed") != null and _on_sand(e):
					e.slowed = maxf(e.slowed, 0.2)
		"sun":
			var bx := beam_x()
			_tick += delta
			var hurt := _tick >= 0.5
			if hurt:
				_tick = 0.0
			for n in get_tree().get_nodes_in_group("player"):
				var p: Vector2 = n.global_position
				if n.is_alive() and absf(p.x - bx) < BEAM_W * 0.5 and p.y <= ground_y + 4.0 and not _shaded(p):
					if hurt and n.hp > 1.0:
						n.hp = maxf(1.0, n.hp - n.stats.max_hp * BEAM_DAMAGE * 0.5)
						GameFeel.hit_spark(p + Vector2(0, -40), 1.0, Color(1.0, 0.85, 0.4), 0.8)
			for e in get_tree().get_nodes_in_group("enemies"):
				if e is CharacterBody2D and e.get("slowed") != null:
					var q: Vector2 = e.global_position
					if absf(q.x - bx) < BEAM_W * 0.5 and not _shaded(q):
						e.slowed = maxf(e.slowed, 0.3)
			queue_redraw()
		"dark":
			var pts: Array[Vector2] = []
			for g in ["player", "remote_player"]:
				for n in get_tree().get_nodes_in_group(g):
					if pts.size() < 8:
						pts.append(n.global_position + Vector2(0, -40))
			for l in get_tree().get_nodes_in_group("lamps"):
				if l.lit and pts.size() < 16 and l._awake():
					pts.append(l.global_position + Vector2(0, -88))
			while pts.size() < 16:
				pts.append(Vector2(-99999, -99999))
			_mat.set_shader_parameter("lights", pts)
			_mat.set_shader_parameter("count", 16)


func _on_sand(n: Node2D) -> bool:
	var p := n.global_position
	return p.x > x0 and p.x < x1 and absf(p.y - ground_y) < 8.0 and n.is_on_floor()


func _process(_delta: float) -> void:
	if kind == "sand":
		queue_redraw()


func _draw() -> void:
	match kind:
		"sand":
			var t := MapClock.now()
			draw_rect(Rect2(x0, ground_y - 3, x1 - x0, 15), Color(0.86, 0.7, 0.38))
			draw_rect(Rect2(x0, ground_y - 3, x1 - x0, 3), Color(0.96, 0.84, 0.5))
			var x := x0 + 14.0
			var i := 0
			while x < x1 - 30.0:
				# Slow ripples drifting toward the middle: it pulls.
				var dir := 1.0 if x < (x0 + x1) * 0.5 else -1.0
				var o := fmod(t * 14.0 * dir + i * 9.0, 26.0)
				draw_line(Vector2(x + o, ground_y + 3), Vector2(x + o + 12.0, ground_y + 3), Color(0.6, 0.45, 0.22), 2.0)
				draw_line(Vector2(x + 13.0 - o * 0.5 * dir, ground_y + 8), Vector2(x + 21.0 - o * 0.5 * dir, ground_y + 8), Color(0.66, 0.5, 0.26), 2.0)
				x += 30.0
				i += 1
		"sun":
			var bx := beam_x()
			var top := ground_y - 1500.0
			var c0 := Color(1.0, 0.9, 0.55, 0.05)
			var c1 := Color(1.0, 0.86, 0.45, 0.3)
			draw_polygon(PackedVector2Array([Vector2(bx - BEAM_W * 0.4, top), Vector2(bx + BEAM_W * 0.4, top),
				Vector2(bx + BEAM_W * 0.5, ground_y), Vector2(bx - BEAM_W * 0.5, ground_y)]),
				PackedColorArray([c0, c0, c1, c1]))
			draw_rect(Rect2(bx - BEAM_W * 0.5, ground_y - 4, BEAM_W, 6), Color(1.0, 0.95, 0.7, 0.7))
		"dark":
			draw_rect(Rect2(x0, top, x1 - x0, ground_y + 800.0 - top), Color.WHITE)
