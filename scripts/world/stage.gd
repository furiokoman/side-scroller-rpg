extends Node2D
## Builds the level geometry from data and draws it procedurally.
## Every stage has its own layout and look (see EnemyData.layout / THEMES).

## Ground is one long strip; the level is linear, left to right.
## Length and platforms come from EnemyData.layout(stage).
var length := 5600.0
var ground_y := 0.0
var platforms: Array = []
var _theme: Dictionary


const SkyShard := preload("res://scripts/world/sky_shard.gd")
const Ambient := preload("res://scripts/world/ambient.gd")
const Watchfire := preload("res://scripts/world/watchfire.gd")

## Act IV look (StoryData.is_warped): wrong colors, buildings hang upside down.
var _warped := false


func _ready() -> void:
	var lay := EnemyData.layout(GameState.stage)
	length = lay.length
	platforms = lay.platforms
	_theme = EnemyData.theme(GameState.stage)
	_add_solid(Rect2(0, ground_y, length, 400))           # ground
	_add_solid(Rect2(-200, ground_y - 2400, 200, 2800))   # left wall
	_add_solid(Rect2(length, ground_y - 2400, 200, 2800)) # right wall
	for r: Rect2 in platforms:
		_add_solid(r, true)
	_warped = StoryData.is_warped(GameState.stage)
	if _warped:
		# Act IV: the void's bad copy of the region. Dark ground, sick edge.
		_theme = _theme.duplicate()
		_theme.ground = Color(_theme.ground).darkened(0.45).lerp(Color(0.1, 0.02, 0.16), 0.5)
		_theme.edge = Color(_theme.edge).lerp(Color(0.75, 0.3, 1.0), 0.65)
	var shard_i := 0
	for v: Vector2 in lay.get("shards", []):
		var shard := SkyShard.new()
		shard.position = v
		shard.index = shard_i
		shard_i += 1
		add_child(shard)
	var fire := StoryData.watchfire(GameState.stage)
	if fire != "":
		var wf := Watchfire.new()
		wf.position = Vector2(float(lay.boss_at), ground_y)
		wf.lit = fire == "lit"
		wf.keeper = StoryData.keeper(GameState.stage)
		add_child(wf)
	_build_chunks()
	var amb := Ambient.new()
	amb.style = String(_theme.get("skyline", "roofs"))
	add_child(amb)


func _add_solid(r: Rect2, one_way := false) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	shape.position = r.get_center()
	shape.one_way_collision = one_way
	body.add_child(shape)
	add_child(body)


## The level art is split into chunks, each its own canvas item: Godot culls
## a canvas item as a whole, so one item for the whole level sent every
## prop, tuft and tile to the GPU each frame (hundreds of draw calls, the
## main cause of stutter on phones). Now only the visible chunks draw.
const CHUNK := 640.0
var _ci: CanvasItem = self


func _build_chunks() -> void:
	var x0 := -200.0
	var i := 0
	while x0 < length + 200.0:
		# Back layer (structures, props) and front layer (ground, platforms),
		# so a prop of one chunk never covers a platform of the next.
		for front in [false, true]:
			var c := Node2D.new()
			c.z_index = -1 if front else -2
			c.draw.connect(_draw_chunk.bind(c, i, x0, minf(x0 + CHUNK, length + 200.0), front))
			add_child(c)
		x0 += CHUNK
		i += 1


func _draw_chunk(c: CanvasItem, idx: int, x0: float, x1: float, front: bool) -> void:
	_ci = c
	var ground: Color = _theme.ground
	var edge: Color = _theme.edge
	var sky := String(_theme.get("skyline", "roofs"))
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.stage * 7919 + idx * 31 + 5
	if front:
		_draw_front(idx, x0, x1, ground, edge, sky, rng)
		return
	# Big structures far behind (darker), then props on the ground.
	if idx % 2 == 0 and x0 > 0.0 and x0 < length - 300.0:
		var sp := Vector2(x0 + rng.randf_range(80.0, 400.0), ground_y)
		if _warped and idx % 4 == 0:
			# Hangs upside down in the sky: mirrored around a line above the ground.
			var pivot := ground_y - rng.randf_range(250.0, 330.0)
			c.draw_set_transform(Vector2(0, 2.0 * pivot), 0.0, Vector2(1, -1))
			_structure(sky, sp, rng, ground, edge)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_structure(sky, sp, rng, ground, edge)
	var x := maxf(x0, 120.0) + rng.randf_range(0.0, 200.0)
	while x < minf(x1, length - 100.0):
		_prop(sky, Vector2(x, ground_y), rng, ground, edge)
		x += rng.randf_range(200.0, 460.0)


func _draw_front(idx: int, x0: float, x1: float, ground: Color, edge: Color, sky: String, rng: RandomNumberGenerator) -> void:
	var x := 0.0
	# Ground
	_ci.draw_rect(Rect2(x0, ground_y, x1 - x0, 60), ground)
	_ci.draw_rect(Rect2(x0, ground_y + 60, x1 - x0, 340), ground.darkened(0.25))
	_ci.draw_rect(Rect2(x0, ground_y, x1 - x0, 8), edge)
	# Stone tiles with a few cracks and pebbles
	x = ceilf(x0 / 96.0) * 96.0
	while x < x1:
		_ci.draw_rect(Rect2(x - 1, ground_y + 8, 2, 52), Color(0.1, 0.08, 0.1))
		if rng.randf() < 0.35:
			var cx := x + rng.randf_range(10.0, 80.0)
			_ci.draw_line(Vector2(cx, ground_y + 20), Vector2(cx + 14, ground_y + 34), ground.darkened(0.4), 2.0)
		var r := rng.randf_range(2.0, 5.0)
		_ci.draw_rect(Rect2(x + rng.randf_range(0, 90), ground_y + rng.randf_range(70, 140), r * 2.0, r * 1.4), ground.lightened(0.08))
		x += 96.0
	# Grass / ash tufts on the edge
	_tufts(Vector2(x0, ground_y), x1 - x0, sky, edge, rng)
	# Distance markers every 500 px
	for m in range(int(ceilf(maxf(x0, 500.0) / 500.0)) * 500, int(minf(x1, length)), 500):
		_ci.draw_rect(Rect2(m - 1.5, ground_y - 40, 3, 40), Color(0.6, 0.5, 0.45))
		_ci.draw_string(ThemeDB.fallback_font, Vector2(m + 6, ground_y - 28), "%dm" % (m / 50), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.7, 0.6))
	# Platforms: low ones stand on posts, high ones float with roots / chains /
	# crystals hanging below. Each belongs to the chunk of its left edge.
	for pr: Rect2 in platforms:
		if pr.position.x >= x0 and pr.position.x < x1:
			_platform(pr, sky, ground, edge, rng)


func _platform(r: Rect2, sky: String, ground: Color, edge: Color, rng: RandomNumberGenerator) -> void:
	var body := ground.lightened(0.15)
	var under := ground.darkened(0.2)
	if r.position.y > -260.0:
		for px in [r.position.x + 18.0, r.end.x - 18.0]:
			_ci.draw_rect(Rect2(px - 5, r.end.y, 10, ground_y - r.end.y), under)
			_ci.draw_line(Vector2(px - 5, r.end.y + 20), Vector2(px + 5, r.end.y + 50), under.darkened(0.3), 2.0)
	else:
		var n := int(r.size.x / 40.0)
		for i in n:
			var hx := r.position.x + 20.0 + i * 40.0 + rng.randf_range(-8, 8)
			var hl := rng.randf_range(16.0, 52.0)
			match sky:
				"masts":
					_ci.draw_line(Vector2(hx, r.end.y), Vector2(hx + 4, r.end.y + hl), Color(0.45, 0.42, 0.38), 2.0)
				"ruins":
					_ci.draw_colored_polygon(PackedVector2Array([Vector2(hx - 7, r.end.y), Vector2(hx + 7, r.end.y), Vector2(hx, r.end.y + hl)]), Color(edge, 0.8))
				"towers":
					_ci.draw_colored_polygon(PackedVector2Array([Vector2(hx - 9, r.end.y), Vector2(hx + 9, r.end.y), Vector2(hx, r.end.y + hl * 0.6)]), under)
				_:
					_ci.draw_line(Vector2(hx, r.end.y), Vector2(hx + sin(hx) * 6.0, r.end.y + hl), edge.darkened(0.3), 3.0)
	_ci.draw_rect(Rect2(r.position + Vector2(0, 6), r.size + Vector2(0, 8)), under)
	_ci.draw_rect(r, body)
	_ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 5)), edge.lightened(0.2))
	# Plank / block seams
	var sx := r.position.x + 34.0
	while sx < r.end.x - 10.0:
		_ci.draw_line(Vector2(sx, r.position.y + 6), Vector2(sx, r.end.y), under, 2.0)
		sx += 34.0 if sky in ["masts", "roofs"] else 56.0
	_tufts(r.position, r.size.x, sky, edge, rng)


func _tufts(at: Vector2, width: float, sky: String, edge: Color, rng: RandomNumberGenerator) -> void:
	var col := edge.lightened(0.15)
	if sky == "pines":
		col = Color(0.35, 0.6, 0.3)
	elif sky == "towers":
		col = Color(0.75, 0.6, 0.35)
	var x := at.x + rng.randf_range(4.0, 30.0)
	while x < at.x + width - 6.0:
		var h := rng.randf_range(5.0, 12.0)
		if sky == "ruins":
			_ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 3, at.y), Vector2(x + 3, at.y), Vector2(x, at.y - h)]), Color(0.7, 0.5, 1.0, 0.8))
		else:
			_ci.draw_line(Vector2(x, at.y), Vector2(x - 3, at.y - h), col, 2.0)
			_ci.draw_line(Vector2(x + 3, at.y), Vector2(x + 5, at.y - h * 0.8), col, 2.0)
		x += rng.randf_range(18.0, 60.0)


## One background prop per theme, standing at `p` on the ground.
func _prop(sky: String, p: Vector2, rng: RandomNumberGenerator, ground: Color, edge: Color) -> void:
	var dark := ground.darkened(0.35)
	var pick := rng.randi() % 6
	if pick >= 3:
		_prop_extra(sky, p, rng, ground, edge, pick)
		return
	match sky:
		"roofs":   # Ascheheim: lanterns, broken fences, ash piles
			if pick == 0:
				_ci.draw_rect(Rect2(p.x - 3, p.y - 120, 6, 120), dark)
				_ci.draw_rect(Rect2(p.x - 3, p.y - 120, 34, 5), dark)
				_ci.draw_circle(Vector2(p.x + 28, p.y - 96), 26.0, Color(1.0, 0.55, 0.25, 0.12))
				_ci.draw_rect(Rect2(p.x + 19, p.y - 110, 18, 24), Color(0.95, 0.45, 0.2))
				_ci.draw_rect(Rect2(p.x + 19, p.y - 112, 18, 4), dark)
			elif pick == 1:
				for i in 5:
					var h := rng.randf_range(30.0, 50.0)
					_ci.draw_rect(Rect2(p.x + i * 16, p.y - h, 8, h), dark)
				_ci.draw_line(Vector2(p.x - 4, p.y - 30), Vector2(p.x + 76, p.y - 24), dark, 4.0)
			else:
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 40, p.y), Vector2(p.x, p.y - 22), Vector2(p.x + 40, p.y)]), Color(0.3, 0.27, 0.27))
				_ci.draw_circle(Vector2(p.x + 6, p.y - 8), 3.0, Color(1.0, 0.5, 0.2, 0.8))
		"masts":   # Nebelhafen: crates, barrels, bollards with rope
			if pick == 0:
				_ci.draw_rect(Rect2(p.x, p.y - 44, 44, 44), Color(0.35, 0.25, 0.16))
				_ci.draw_rect(Rect2(p.x + 4, p.y - 40, 36, 36), Color(0.42, 0.3, 0.19))
				_ci.draw_line(Vector2(p.x + 4, p.y - 40), Vector2(p.x + 40, p.y - 4), Color(0.3, 0.2, 0.12), 3.0)
				if rng.randf() < 0.5:
					_ci.draw_rect(Rect2(p.x + 10, p.y - 74, 30, 30), Color(0.38, 0.27, 0.17))
			elif pick == 1:
				for i in 2:
					var bx := p.x + i * 34
					_ci.draw_rect(Rect2(bx, p.y - 40, 28, 40), Color(0.3, 0.2, 0.14))
					_ci.draw_rect(Rect2(bx, p.y - 32, 28, 4), Color(0.2, 0.2, 0.22))
					_ci.draw_rect(Rect2(bx, p.y - 12, 28, 4), Color(0.2, 0.2, 0.22))
			else:
				_ci.draw_rect(Rect2(p.x - 8, p.y - 30, 16, 30), Color(0.2, 0.22, 0.25))
				_ci.draw_rect(Rect2(p.x - 11, p.y - 34, 22, 6), Color(0.25, 0.27, 0.3))
				_ci.draw_arc(Vector2(p.x + 50, p.y - 26), 50.0, PI * 0.15, PI * 0.85, 10, Color(0.55, 0.5, 0.4), 2.0)
		"towers":   # Sonnenfeste: urns, banners, sandstone blocks
			if pick == 0:
				_ci.draw_circle(Vector2(p.x, p.y - 22), 20.0, Color(0.6, 0.35, 0.2))
				_ci.draw_rect(Rect2(p.x - 8, p.y - 52, 16, 14), Color(0.55, 0.32, 0.18))
				_ci.draw_line(Vector2(p.x - 18, p.y - 24), Vector2(p.x + 18, p.y - 24), Color(0.85, 0.65, 0.3), 3.0)
			elif pick == 1:
				_ci.draw_rect(Rect2(p.x - 3, p.y - 150, 6, 150), Color(0.4, 0.28, 0.18))
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x + 3, p.y - 148), Vector2(p.x + 43, p.y - 148), Vector2(p.x + 43, p.y - 80), Vector2(p.x + 23, p.y - 92), Vector2(p.x + 3, p.y - 80)]), Color(0.75, 0.2, 0.15))
				_ci.draw_circle(Vector2(p.x + 23, p.y - 122), 8.0, Color(0.95, 0.75, 0.3))
			else:
				_ci.draw_rect(Rect2(p.x, p.y - 36, 70, 36), Color(0.55, 0.4, 0.25))
				_ci.draw_rect(Rect2(p.x + 14, p.y - 62, 44, 26), Color(0.6, 0.45, 0.28))
				_ci.draw_line(Vector2(p.x + 35, p.y - 36), Vector2(p.x + 35, p.y), Color(0.45, 0.32, 0.2), 2.0)
		"pines":   # Waldtempel: stone lanterns, bamboo, ferns
			if pick == 0:
				var st := Color(0.4, 0.42, 0.38)
				_ci.draw_rect(Rect2(p.x - 6, p.y - 40, 12, 40), st)
				_ci.draw_rect(Rect2(p.x - 16, p.y - 50, 32, 10), st)
				_ci.draw_rect(Rect2(p.x - 12, p.y - 70, 24, 20), st.darkened(0.2))
				_ci.draw_rect(Rect2(p.x - 6, p.y - 66, 12, 12), Color(1.0, 0.8, 0.4))
				_ci.draw_circle(Vector2(p.x, p.y - 60), 22.0, Color(1.0, 0.8, 0.4, 0.1))
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 22, p.y - 70), Vector2(p.x, p.y - 88), Vector2(p.x + 22, p.y - 70)]), st)
			elif pick == 1:
				for i in 3:
					var bx := p.x + i * 14.0
					var h := rng.randf_range(120.0, 190.0)
					_ci.draw_line(Vector2(bx, p.y), Vector2(bx + 6, p.y - h), Color(0.3, 0.5, 0.28), 5.0)
					for k in range(30, int(h), 36):
						_ci.draw_line(Vector2(bx + k * 0.05 - 3, p.y - k), Vector2(bx + k * 0.05 + 4, p.y - k), Color(0.2, 0.35, 0.2), 2.0)
					_ci.draw_line(Vector2(bx + 6, p.y - h), Vector2(bx + 22, p.y - h + 10), Color(0.35, 0.6, 0.3), 3.0)
			else:
				for i in 5:
					var ang := -PI * 0.5 + (i - 2) * 0.35
					_ci.draw_line(Vector2(p.x, p.y), Vector2(p.x, p.y) + Vector2(cos(ang), sin(ang)) * 34.0, Color(0.25, 0.45, 0.25), 3.0)
		_:   # Himmelsriss: floating rubble, broken columns, void crystals
			if pick == 0:
				var st := Color(0.28, 0.24, 0.36)
				_ci.draw_rect(Rect2(p.x - 14, p.y - 90, 28, 90), st)
				_ci.draw_rect(Rect2(p.x - 20, p.y - 8, 40, 8), st.lightened(0.1))
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 14, p.y - 90), Vector2(p.x + 14, p.y - 90), Vector2(p.x + 14, p.y - 104), Vector2(p.x - 2, p.y - 96)]), st)
				_ci.draw_rect(Rect2(p.x + 26, p.y - 140 - rng.randf_range(0, 40), 22, 16), st)
			elif pick == 1:
				for i in 3:
					var h := rng.randf_range(24.0, 60.0)
					var cx := p.x + i * 18.0
					_ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - 8, p.y), Vector2(cx + 8, p.y), Vector2(cx + 2, p.y - h)]), Color(0.6, 0.35, 0.95, 0.85))
				_ci.draw_circle(Vector2(p.x + 18, p.y - 20), 30.0, Color(0.6, 0.3, 1.0, 0.1))
			else:
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 30, p.y), Vector2(p.x - 10, p.y - 18), Vector2(p.x + 22, p.y - 12), Vector2(p.x + 34, p.y)]), Color(0.22, 0.18, 0.3))


## More props per region (variants 3-5).
func _prop_extra(sky: String, p: Vector2, rng: RandomNumberGenerator, ground: Color, edge: Color, pick: int) -> void:
	var dark := ground.darkened(0.35)
	match sky:
		"roofs":   # cart wheel, well, hanging laundry line
			if pick == 3:
				_ci.draw_arc(Vector2(p.x, p.y - 26), 24.0, 0, TAU, 14, dark, 4.0)
				for i in 4:
					var a := i * PI / 4.0
					_ci.draw_line(Vector2(p.x, p.y - 26) - Vector2(cos(a), sin(a)) * 22.0, Vector2(p.x, p.y - 26) + Vector2(cos(a), sin(a)) * 22.0, dark, 2.0)
			elif pick == 4:
				_ci.draw_rect(Rect2(p.x - 24, p.y - 30, 48, 30), Color(0.3, 0.27, 0.28))
				_ci.draw_rect(Rect2(p.x - 28, p.y - 34, 56, 6), Color(0.36, 0.32, 0.33))
				_ci.draw_rect(Rect2(p.x - 22, p.y - 84, 4, 50), dark)
				_ci.draw_rect(Rect2(p.x + 18, p.y - 84, 4, 50), dark)
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 32, p.y - 82), Vector2(p.x, p.y - 104), Vector2(p.x + 32, p.y - 82)]), dark)
			else:
				_ci.draw_rect(Rect2(p.x, p.y - 110, 4, 110), dark)
				_ci.draw_rect(Rect2(p.x + 120, p.y - 110, 4, 110), dark)
				_ci.draw_line(Vector2(p.x + 2, p.y - 104), Vector2(p.x + 122, p.y - 104), dark, 2.0)
				for i in 3:
					var cx := p.x + 20 + i * 34
					_ci.draw_rect(Rect2(cx, p.y - 104, 22, 30 + rng.randf_range(0, 12)), [Color(0.55, 0.25, 0.22), Color(0.4, 0.38, 0.5), Color(0.6, 0.55, 0.42)][i])
		"masts":   # anchor, fishing net, lamp post
			if pick == 3:
				var c := Color(0.25, 0.27, 0.3)
				_ci.draw_rect(Rect2(p.x - 3, p.y - 60, 6, 56), c)
				_ci.draw_rect(Rect2(p.x - 16, p.y - 56, 32, 5), c)
				_ci.draw_arc(Vector2(p.x, p.y - 22), 20.0, 0.2, PI - 0.2, 10, c, 5.0)
			elif pick == 4:
				for i in 6:
					_ci.draw_line(Vector2(p.x + i * 14, p.y - 70), Vector2(p.x + i * 14 + 10, p.y), Color(0.5, 0.48, 0.4, 0.7), 1.5)
				for j in 4:
					_ci.draw_line(Vector2(p.x, p.y - 70 + j * 18), Vector2(p.x + 80, p.y - 64 + j * 18), Color(0.5, 0.48, 0.4, 0.7), 1.5)
				_ci.draw_rect(Rect2(p.x - 3, p.y - 76, 6, 76), Color(0.35, 0.25, 0.16))
			else:
				_ci.draw_rect(Rect2(p.x - 3, p.y - 140, 6, 140), Color(0.2, 0.22, 0.25))
				_ci.draw_rect(Rect2(p.x - 10, p.y - 156, 20, 18), Color(0.95, 0.85, 0.55))
				_ci.draw_circle(Vector2(p.x, p.y - 147), 34.0, Color(1.0, 0.9, 0.6, 0.08))
		"towers":   # cactus-like palm, weapon rack, sand dune
			if pick == 3:
				_ci.draw_rect(Rect2(p.x - 5, p.y - 130, 10, 130), Color(0.45, 0.32, 0.2))
				for i in 5:
					var a := -PI + i * PI / 4.0
					_ci.draw_line(Vector2(p.x, p.y - 130), Vector2(p.x, p.y - 130) + Vector2(cos(a), sin(a) * 0.5 + 0.35) * 46.0, Color(0.35, 0.5, 0.25), 6.0)
			elif pick == 4:
				_ci.draw_rect(Rect2(p.x, p.y - 60, 70, 6), Color(0.4, 0.28, 0.18))
				_ci.draw_rect(Rect2(p.x, p.y - 60, 6, 60), Color(0.4, 0.28, 0.18))
				_ci.draw_rect(Rect2(p.x + 64, p.y - 60, 6, 60), Color(0.4, 0.28, 0.18))
				for i in 3:
					_ci.draw_line(Vector2(p.x + 16 + i * 18, p.y - 2), Vector2(p.x + 20 + i * 18, p.y - 86), Color(0.7, 0.7, 0.72), 3.0)
			else:
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 90, p.y), Vector2(p.x - 20, p.y - 26), Vector2(p.x + 40, p.y - 18), Vector2(p.x + 100, p.y)]), Color(0.62, 0.45, 0.25))
		"pines":   # torii gate, mushrooms, prayer flags
			if pick == 3:
				var red := Color(0.7, 0.18, 0.14)
				_ci.draw_rect(Rect2(p.x, p.y - 140, 10, 140), red)
				_ci.draw_rect(Rect2(p.x + 90, p.y - 140, 10, 140), red)
				_ci.draw_rect(Rect2(p.x - 14, p.y - 150, 128, 12), red)
				_ci.draw_rect(Rect2(p.x - 4, p.y - 118, 108, 8), red)
				_ci.draw_rect(Rect2(p.x - 18, p.y - 156, 136, 6), Color(0.15, 0.12, 0.12))
			elif pick == 4:
				for i in 3:
					var mx := p.x + i * 16
					var h := 10.0 + i * 6.0
					_ci.draw_rect(Rect2(mx - 2, p.y - h, 4, h), Color(0.85, 0.82, 0.7))
					_ci.draw_circle(Vector2(mx, p.y - h), 8.0 + i * 2.0, Color(0.75, 0.25, 0.2))
			else:
				_ci.draw_line(Vector2(p.x, p.y - 90), Vector2(p.x + 150, p.y - 70), Color(0.3, 0.25, 0.2), 1.5)
				for i in 6:
					var fx := p.x + 10 + i * 23
					var fy := p.y - 89 + i * 3.2
					_ci.draw_colored_polygon(PackedVector2Array([Vector2(fx, fy), Vector2(fx + 14, fy), Vector2(fx + 7, fy + 18)]), [Color(0.8, 0.2, 0.2), Color(0.9, 0.8, 0.3), Color(0.3, 0.6, 0.4), Color(0.3, 0.4, 0.8), Color(0.95, 0.95, 0.9), Color(0.8, 0.2, 0.2)][i])
		_:   # rift: floating rock, void-crack, chained stone
			if pick == 3:
				var y := p.y - 120.0 - rng.randf_range(0, 80)
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 40, y), Vector2(p.x + 40, y), Vector2(p.x + 20, y + 30), Vector2(p.x - 6, y + 46), Vector2(p.x - 30, y + 24)]), Color(0.24, 0.2, 0.32))
				_ci.draw_rect(Rect2(p.x - 40, y - 4, 80, 6), edge.darkened(0.2))
			elif pick == 4:
				_ci.draw_line(Vector2(p.x, p.y), Vector2(p.x + 14, p.y - 60), Color(0.75, 0.45, 1.0, 0.8), 3.0)
				_ci.draw_line(Vector2(p.x + 14, p.y - 60), Vector2(p.x + 4, p.y - 110), Color(0.75, 0.45, 1.0, 0.6), 2.0)
				_ci.draw_circle(Vector2(p.x + 8, p.y - 60), 26.0, Color(0.6, 0.3, 1.0, 0.08))
			else:
				_ci.draw_rect(Rect2(p.x - 18, p.y - 36, 36, 36), Color(0.26, 0.22, 0.34))
				for i in 2:
					_ci.draw_line(Vector2(p.x - 14 + i * 28, p.y - 36), Vector2(p.x - 30 + i * 60, p.y - 160), Color(0.45, 0.42, 0.5), 2.0)


## Large background structure per region, darker than the props.
func _structure(sky: String, p: Vector2, rng: RandomNumberGenerator, ground: Color, edge: Color) -> void:
	var c := ground.lightened(0.06)
	var c2 := ground.darkened(0.15)
	match sky:
		"roofs":   # burnt house facade
			_ci.draw_rect(Rect2(p.x, p.y - 150, 170, 150), c)
			_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 20, p.y - 150), Vector2(p.x + 85, p.y - 215), Vector2(p.x + 190, p.y - 150)]), c2)
			_ci.draw_rect(Rect2(p.x + 22, p.y - 120, 30, 34), Color(1.0, 0.6, 0.25, 0.55))
			_ci.draw_rect(Rect2(p.x + 112, p.y - 120, 30, 34), c2)
			_ci.draw_rect(Rect2(p.x + 66, p.y - 62, 36, 62), c2)
		"masts":   # beached boat hull
			_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x, p.y - 70), Vector2(p.x + 260, p.y - 70), Vector2(p.x + 220, p.y), Vector2(p.x + 30, p.y)]), c)
			_ci.draw_rect(Rect2(p.x + 120, p.y - 230, 8, 160), c2)
			_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x + 128, p.y - 225), Vector2(p.x + 210, p.y - 110), Vector2(p.x + 128, p.y - 100)]), Color(0.75, 0.75, 0.7, 0.35))
			for i in 5:
				_ci.draw_rect(Rect2(p.x + 30 + i * 44, p.y - 60, 4, 50), c2)
		"towers":   # sandstone wall with arch
			_ci.draw_rect(Rect2(p.x, p.y - 170, 230, 170), c)
			for i in 5:
				_ci.draw_rect(Rect2(p.x + i * 48, p.y - 190, 30, 20), c)
			_ci.draw_rect(Rect2(p.x + 85, p.y - 110, 60, 110), c2)
			_ci.draw_circle(Vector2(p.x + 115, p.y - 110), 30.0, c2)
		"pines":   # small shrine
			_ci.draw_rect(Rect2(p.x + 20, p.y - 110, 150, 110), c)
			_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 10, p.y - 105), Vector2(p.x + 95, p.y - 165), Vector2(p.x + 200, p.y - 105)]), c2)
			_ci.draw_rect(Rect2(p.x + 75, p.y - 70, 40, 70), Color(0.9, 0.7, 0.35, 0.35))
		_:   # broken arch of the sky temple
			_ci.draw_rect(Rect2(p.x, p.y - 200, 34, 200), c)
			_ci.draw_rect(Rect2(p.x + 170, p.y - 140, 34, 140), c)
			_ci.draw_arc(Vector2(p.x + 102, p.y - 200), 85.0, PI, PI * 1.65, 12, c, 30.0)
			_ci.draw_rect(Rect2(p.x + 190, p.y - 260 - rng.randf_range(0, 40), 40, 26), c2)
