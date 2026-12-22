extends Node2D
## Leerenkristall on top of a sky tower: a splinter of the Himmelssiegel.
## Touching it gives essence and heals a quarter of your HP. Every player
## has their own crystals (in co-op everyone can climb up and take one).
## It also shows an "Erinnerungssplitter": one line of backstory.

const RADIUS := 48.0

## Which crystal of the stage this is (picks its memory, StoryData.memory).
var index := 0

var _t := randf() * TAU
var _taken := false
var _fade := 0.0


func _ready() -> void:
	z_index = 5


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	if _taken:
		_fade += delta
		if _fade > 0.5:
			queue_free()
		queue_redraw()
		return
	var player = get_tree().get_first_node_in_group("player")
	if player and player.is_alive() and player.global_position.distance_to(global_position + Vector2(0, 40)) < RADIUS + 30.0:
		_collect(player)
	queue_redraw()


func _collect(player) -> void:
	_taken = true
	Challenges.crystal_taken()
	Sfx.play("levelup", 1.3)
	GameFeel.hit_spark(global_position, 1.0, Color(0.7, 0.9, 1.0), 2.0)
	GameFeel.text_popup(global_position + Vector2(0, -50), "Leerenkristall", Color(0.75, 0.9, 1.0))
	player.hp = minf(player.stats.max_hp, player.hp + player.stats.max_hp * 0.25)
	var main := get_tree().current_scene
	if main and main.has_method("_on_xp_collected"):
		main._on_xp_collected(int(round(12.0 * GameState.enemy_mult())))
	# The daily stage is no part of the story: its crystals hold no memory.
	if not Challenges.daily_running() and main and main.has_method("show_memory"):
		main.show_memory(StoryData.memory(GameState.stage, index))


func _draw() -> void:
	var a := 1.0 - clampf(_fade / 0.5, 0.0, 1.0)
	var bob := sin(_t * 2.2) * 6.0
	var c := Color(0.55, 0.8, 1.0, a)
	var glow := 0.18 + 0.08 * sin(_t * 4.0)
	draw_circle(Vector2(0, bob), 40.0 + _fade * 60.0, Color(0.5, 0.75, 1.0, glow * a))
	draw_circle(Vector2(0, bob), 24.0, Color(0.6, 0.85, 1.0, 0.25 * a))
	var s := 1.0 + _fade
	var pts := PackedVector2Array([Vector2(0, -26) * s, Vector2(12, -4) * s, Vector2(0, 22) * s, Vector2(-12, -4) * s])
	for i in pts.size():
		pts[i] += Vector2(0, bob)
	draw_colored_polygon(pts, c)
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], Vector2(0, bob)]), Color(0.9, 0.97, 1.0, a))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1, 1, 1, 0.7 * a), 2.0)
	# Little shards orbiting
	for i in 3:
		var ang := _t * 1.6 + i * TAU / 3.0
		var p := Vector2(cos(ang) * 30.0, sin(ang) * 10.0 + bob)
		draw_circle(p, 3.0, Color(0.85, 0.95, 1.0, 0.8 * a))
