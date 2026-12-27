extends "res://scripts/world/objects/map_object.gd"
## A chest walled up behind cracked stone. Three hits, or one heavy one, and
## it lies open. Counts as a secret of the stage.

const Treasure := preload("res://scripts/world/objects/treasure.gd")
const HITS := 3

var _left := HITS
var _opened := false
var _open_t := 0.0


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-46, -84), Vector2(92, 84))


func can_use() -> bool:
	return _left > 0 and _cool <= 0.0


func is_open() -> bool:
	return _left <= 0


func trigger(dir: float, heavy: bool) -> void:
	if _left <= 0:
		return
	_cool = 0.2
	_left -= HITS if heavy else 1
	Sfx.play("hit", 0.5)
	if _left <= 0:
		Sfx.play("explosion", 1.0)
		GameFeel.shake(5.0)
		GameFeel.hit_spark(global_position + Vector2(0, -40), dir, edge, 2.2)
	queue_redraw()


func _tick(delta: float) -> void:
	if _left > 0:
		return
	if _opened:
		if _open_t < 1.0:
			_open_t += delta
			queue_redraw()
		return
	var player = get_tree().get_first_node_in_group("player")
	if player and player.is_alive() and player.global_position.distance_to(global_position) < 55.0:
		_opened = true
		Treasure.give(player, global_position, id, true)


func _paint(b: MeshBrush) -> void:
	if _left <= 0:
		Treasure.paint(b, Vector2.ZERO, _opened, _open_t)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = id + 5
	var c := ground.lightened(0.2)
	for p: Vector2 in [Vector2(-26, -20), Vector2(24, -22), Vector2(-4, -52), Vector2(2, -18)]:
		b.rock(p, 32, 27, c.darkened(rng.randf() * 0.2), rng)
	for i in (HITS - _left) * 2 + 2:
		var at := Vector2(rng.randf_range(-28, 24), rng.randf_range(-62, -26))
		b.draw_polyline(PackedVector2Array([at, at + Vector2(9, 12), at + Vector2(2, 24)]), c.darkened(0.7), 2.5)
