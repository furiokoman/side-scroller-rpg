extends StaticBody2D
## Brittle roof / rotten plank (Ascheheim). Holds for a moment when someone
## stands on it, shakes, then breaks away and comes back a little later.
## Players and enemies both set it off. Every client runs its own (a guest
## sees an enemy drop a moment after the host does).

const HOLD := 0.55       # standing time before it gives way
const GONE := 3.2        # how long it stays broken
const BACK := 0.5        # fading back in

var rect := Rect2()
var body_color := Color(0.4, 0.3, 0.3)
var edge_color := Color(0.6, 0.5, 0.5)
## Floating rock instead of a roof: a tapering underside.
var island := false
## Tiled roof of a house (RegionArt draws the house below).
var roof := false

var _shape: CollisionShape2D
var _load := 0.0
var _gone := 0.0
var _fall := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	z_index = -1
	position = rect.position
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = rect.size
	_shape.shape = r
	_shape.position = rect.size * 0.5
	_shape.one_way_collision = true
	add_child(_shape)


func _stood_on() -> bool:
	var top := rect.position.y
	for group in ["player", "bots", "remote_player", "enemies"]:
		for n in get_tree().get_nodes_in_group(group):
			if not (n is CharacterBody2D) or not (n.puppet_floor if n.get("puppet") else n.is_on_floor()):
				continue
			var p: Vector2 = n.global_position
			if absf(p.y - top) < 5.0 and p.x > rect.position.x - 6.0 and p.x < rect.end.x + 6.0:
				return true
	return false


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	if _gone > 0.0:
		_gone -= delta
		_fall += delta
		if _gone <= 0.0:
			_shape.set_deferred("disabled", false)
			_load = 0.0
		queue_redraw()
		return
	if _stood_on():
		_load += delta
		if _load >= HOLD:
			_gone = GONE
			_fall = 0.0
			_shape.set_deferred("disabled", true)
			Sfx.play("hit", 0.6)
			GameFeel.hit_spark(global_position + rect.size * 0.5, 1.0, edge_color, 1.4)
		queue_redraw()
	elif _load > 0.0:
		_load = maxf(0.0, _load - delta * 0.5)
		queue_redraw()


func _draw() -> void:
	var b := MeshBrush.new()
	var size := rect.size
	var off := Vector2.ZERO
	var a := 1.0
	if _gone > 0.0:
		if _gone > BACK:
			# Pieces fall away.
			var k := _fall
			for i in 4:
				var w := size.x / 4.0
				var p := Vector2(i * w, k * k * 520.0 + i * 8.0 * k)
				b.draw_rect(Rect2(p + Vector2(2, 0), Vector2(w - 4, size.y)), Color(body_color, clampf(1.0 - k * 1.4, 0.0, 1.0)))
			b.commit(self)
			return
		a = 1.0 - _gone / BACK
	elif _load > 0.0:
		off = Vector2(sin(_load * 70.0) * 3.0 * (_load / HOLD), 0)
	var kit := FotoRegion.make(b, FotoWorld.sky(), StoryData.is_warped(GameState.stage))
	if kit:
		kit.alpha = a
		kit.platform(Rect2(off, size), "plat", island)
		b.smooth = true
	elif island:
		b.draw_colored_polygon(PackedVector2Array([off + Vector2(4, size.y), off + Vector2(size.x - 4, size.y),
			off + Vector2(size.x * 0.6, size.y + 46), off + Vector2(size.x * 0.35, size.y + 34)]), Color(body_color.darkened(0.35), a))
	else:
		b.draw_rect(Rect2(off + Vector2(0, 6), size + Vector2(0, 8)), Color(body_color.darkened(0.3), a))
	if not kit:
		b.draw_rect(Rect2(off, size), Color(body_color, a))
	if roof and not kit:
		# Loose tiles, paler than the ones that hold.
		var tx := 6.0
		while tx < size.x - 4.0:
			b.draw_rect(Rect2(off + Vector2(tx, 7), Vector2(6, size.y + 1)), Color(edge_color.darkened(0.25), a))
			tx += 13.0
	if not kit:
		b.draw_rect(Rect2(off, Vector2(size.x, 5)), Color(edge_color, a))
	# Cracks: this is how a brittle roof is told from a sound one.
	var crack := Color(0.08, 0.05, 0.06, 0.85 * a)
	var x := 22.0
	var i := 0
	while x < size.x - 14.0:
		var dy := 10.0 if i % 2 == 0 else 16.0
		b.draw_polyline(PackedVector2Array([off + Vector2(x, 0), off + Vector2(x + 7, dy * 0.5), off + Vector2(x - 3, dy), off + Vector2(x + 5, size.y)]), crack, 2.0)
		x += 46.0
		i += 1
	b.smooth = false
	b.commit(self)
