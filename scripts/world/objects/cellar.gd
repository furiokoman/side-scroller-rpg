extends "res://scripts/world/objects/map_object.gd"
## A cracked slab in the path with a room below it. Three hits break it, a
## strong one does it at once. Down there waits a chest.

const HITS := 3
const THICK := 24.0

var _left := HITS
var _shape: CollisionShape2D
var _break_t := -1.0
var _pieces: Node2D
var _opened := false
var _open_t := 0.0


func _ready() -> void:
	super()
	z_index = -1
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(ObjectData.CELLAR_W, THICK)
	_shape.shape = r
	_shape.position = r.size * 0.5
	body.add_child(_shape)
	add_child(body)
	# The slab lies over everything, also over someone in the room below.
	_pieces = Node2D.new()
	_pieces.z_index = 3
	_pieces.draw.connect(_paint_slab)
	add_child(_pieces)


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(0, -30), Vector2(ObjectData.CELLAR_W, 60))


func can_use() -> bool:
	return _left > 0 and _cool <= 0.0


func is_open() -> bool:
	return _left <= 0


func trigger(_dir: float, heavy: bool) -> void:
	if _left <= 0:
		return
	_cool = 0.2
	_left -= HITS if heavy else 1
	Sfx.play("hit", 0.5)
	if _left <= 0:
		_shape.set_deferred("disabled", true)
		_break_t = 0.0
		_glint.visible = false
		Sfx.play("explosion", 1.0)
		GameFeel.shake(6.0)
		GameFeel.hit_spark(global_position + Vector2(ObjectData.CELLAR_W * 0.5, 0), 0.0, edge, 2.4)
		queue_redraw()
	_pieces.queue_redraw()


func _chest() -> Vector2:
	return Vector2(ObjectData.CELLAR_W - 62.0, ObjectData.CELLAR_DEPTH)


func _tick(delta: float) -> void:
	if _break_t >= 0.0 and _break_t < 1.0:
		_break_t += delta
		_pieces.queue_redraw()
	if _left > 0:
		return
	if _opened:
		if _open_t < 1.0:
			_open_t += delta
			queue_redraw()
		return
	var player = get_tree().get_first_node_in_group("player")
	if player and player.is_alive() and player.global_position.distance_to(global_position + _chest()) < 46.0:
		_open(player)


## Every player of a co-op game opens the chest on their own screen.
func _open(player: Node) -> void:
	_opened = true
	Sfx.play("levelup", 1.2)
	GameFeel.hit_spark(global_position + _chest() + Vector2(0, -30), 0.0, GOLD, 2.0)
	GameFeel.text_popup(global_position + _chest() + Vector2(0, -70), "Geheimer Fund", GOLD)
	player.heal(player.stats.max_hp * 0.3)
	player.add_energy(player.stats.max_energy)
	var main := get_tree().current_scene
	if main and main.has_method("_on_xp_collected"):
		main._on_xp_collected(int(round(14.0 * GameState.enemy_mult())))


## The room: only seen once the slab is gone.
func _paint(b: MeshBrush) -> void:
	if _left > 0:
		return
	var w := ObjectData.CELLAR_W
	var d := ObjectData.CELLAR_DEPTH
	var wall := ground.darkened(0.55)
	b.grad(Rect2(0, 0, w, d), wall.lightened(0.06), wall.darkened(0.45))
	var i := 0
	var y := 12.0
	while y < d - 8.0:
		var x := -20.0 + (i % 2) * 24.0
		while x < w:
			var l := maxf(x, 2.0)
			var r := minf(x + 45.0, w - 2.0)
			if r > l:
				b.draw_rect(Rect2(l, y, r - l, 19), Color(wall.lightened(0.05 + 0.03 * ((i + int(x)) % 3)), 0.8))
			x += 48.0
		y += 22.0
		i += 1
	b.glow(Vector2(34, 58), 110, 90, Color(1.0, 0.65, 0.3, 0.4))
	b.draw_line(Vector2(26, 74), Vector2(34, 56), Color(0.3, 0.2, 0.14), 5.0)
	b.draw_colored_polygon(PackedVector2Array([Vector2(28, 58), Vector2(41, 58), Vector2(35, 38)]), Color(1.0, 0.75, 0.35))
	# The step for the way out (its collision: ObjectData._cellar).
	b.grad(Rect2(0, d * 0.5, 70, 13), wall.lightened(0.4), wall.lightened(0.12))
	b.draw_line(Vector2(4, d * 0.5 + 34), Vector2(52, d * 0.5 + 12), wall.lightened(0.15), 6.0)
	# The chest.
	var c := _chest()
	var wood := Color(0.45, 0.26, 0.15)
	b.glow(c + Vector2(0, -20), 74, 60, Color(GOLD, 0.35 + 0.25 * float(_opened)))
	b.grad(Rect2(c.x - 27, c.y - 27, 54, 27), wood, wood.darkened(0.35))
	var lift := minf(_open_t * 5.0, 1.0) * 17.0
	if _opened:
		b.draw_rect(Rect2(c.x - 24, c.y - 27 - lift, 48, lift), Color(0.12, 0.07, 0.05))
		b.glow(c + Vector2(0, -30), 60, 46, Color(1, 0.9, 0.5, 0.8 * (1.0 - minf(_open_t, 0.8))))
	b.draw_colored_polygon(PackedVector2Array([Vector2(c.x - 29, c.y - 27 - lift), Vector2(c.x - 22, c.y - 40 - lift), Vector2(c.x + 22, c.y - 40 - lift), Vector2(c.x + 29, c.y - 27 - lift)]), wood.lightened(0.12))
	for s: float in [-20.0, 14.0]:
		b.draw_rect(Rect2(c.x + s, c.y - 27, 6, 27), GOLD.darkened(0.3))
	b.draw_rect(Rect2(c.x - 5, c.y - 30, 10, 12), GOLD)


func _paint_slab() -> void:
	var w := ObjectData.CELLAR_W
	var b := MeshBrush.new()
	var stone := edge.darkened(0.42)
	if _left <= 0:
		if _break_t >= 1.0:
			return
		# It falls in.
		for i in 7:
			var k := _break_t
			var a := 1.0 - k
			b.draw_set_transform(Vector2(18 + i * w / 7.0, 12 + k * k * 420.0 + (i % 3) * 20.0 * k), (i - 3) * k * 1.4)
			b.draw_colored_polygon(PackedVector2Array([Vector2(-17, -10), Vector2(16, -12), Vector2(19, 9), Vector2(-14, 12)]), Color(stone.lightened(0.05 * (i % 3)), a))
		b.commit(_pieces)
		return
	b.grad(Rect2(0, 0, w, THICK + 4), stone.lightened(0.05), stone.darkened(0.35))
	b.draw_rect(Rect2(0, 0, w, 4), edge.lightened(0.1))
	# Hides the room below as if it were solid ground.
	b.grad(Rect2(0, THICK + 4, w, ObjectData.CELLAR_DEPTH - THICK), ground.darkened(0.2), ground.darkened(0.6))
	var crack := Color(0.03, 0.02, 0.04, 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 77 + 3
	for i in 5 + (HITS - _left) * 4:
		var p := Vector2(rng.randf_range(20, w - 20), 0)
		for k in 4:
			var q := p + Vector2(rng.randf_range(-20, 20), rng.randf_range(6, 14))
			b.draw_line(p, q, crack, 3.5 - k * 0.6)
			p = q
	b.commit(_pieces)
