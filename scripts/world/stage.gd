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
	for v: Vector2 in lay.get("shards", []):
		var shard := SkyShard.new()
		shard.position = v
		add_child(shard)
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


func _draw() -> void:
	var ground: Color = _theme.ground
	var edge: Color = _theme.edge
	var sky := String(_theme.get("skyline", "roofs"))
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.stage * 31 + 5
	# Props behind the fighters, standing on the ground.
	var x := 120.0
	while x < length - 100.0:
		_prop(sky, Vector2(x, ground_y), rng, ground, edge)
		x += rng.randf_range(260.0, 620.0)
	# Ground
	draw_rect(Rect2(-200, ground_y, length + 400, 400), ground)
	draw_rect(Rect2(-200, ground_y + 60, length + 400, 340), ground.darkened(0.25))
	draw_rect(Rect2(-200, ground_y, length + 400, 8), edge)
	# Stone tiles with a few cracks and pebbles
	x = 0.0
	while x < length:
		draw_line(Vector2(x, ground_y + 8), Vector2(x, ground_y + 60), Color(0.1, 0.08, 0.1), 2.0)
		if rng.randf() < 0.35:
			var cx := x + rng.randf_range(10.0, 80.0)
			draw_line(Vector2(cx, ground_y + 20), Vector2(cx + 14, ground_y + 34), ground.darkened(0.4), 2.0)
		draw_circle(Vector2(x + rng.randf_range(0, 90), ground_y + rng.randf_range(70, 140)), rng.randf_range(2.0, 5.0), ground.lightened(0.08))
		x += 96.0
	# Grass / ash tufts on the edge
	_tufts(Vector2(-200, ground_y), length + 400, sky, edge, rng)
	# Distance markers every 500 px
	for m in range(500, int(length), 500):
		draw_line(Vector2(m, ground_y), Vector2(m, ground_y - 40), Color(0.6, 0.5, 0.45), 3.0)
		draw_string(ThemeDB.fallback_font, Vector2(m + 6, ground_y - 28), "%dm" % (m / 50), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.7, 0.6))
	# Platforms: low ones stand on posts, high ones float with roots / chains /
	# crystals hanging below.
	for r: Rect2 in platforms:
		_platform(r, sky, ground, edge, rng)


func _platform(r: Rect2, sky: String, ground: Color, edge: Color, rng: RandomNumberGenerator) -> void:
	var body := ground.lightened(0.15)
	var under := ground.darkened(0.2)
	if r.position.y > -260.0:
		for px in [r.position.x + 18.0, r.end.x - 18.0]:
			draw_rect(Rect2(px - 5, r.end.y, 10, ground_y - r.end.y), under)
			draw_line(Vector2(px - 5, r.end.y + 20), Vector2(px + 5, r.end.y + 50), under.darkened(0.3), 2.0)
	else:
		var n := int(r.size.x / 40.0)
		for i in n:
			var hx := r.position.x + 20.0 + i * 40.0 + rng.randf_range(-8, 8)
			var hl := rng.randf_range(16.0, 52.0)
			match sky:
				"masts":
					draw_line(Vector2(hx, r.end.y), Vector2(hx + 4, r.end.y + hl), Color(0.45, 0.42, 0.38), 2.0)
				"ruins":
					draw_colored_polygon(PackedVector2Array([Vector2(hx - 7, r.end.y), Vector2(hx + 7, r.end.y), Vector2(hx, r.end.y + hl)]), Color(edge, 0.8))
				"towers":
					draw_colored_polygon(PackedVector2Array([Vector2(hx - 9, r.end.y), Vector2(hx + 9, r.end.y), Vector2(hx, r.end.y + hl * 0.6)]), under)
				_:
					draw_line(Vector2(hx, r.end.y), Vector2(hx + sin(hx) * 6.0, r.end.y + hl), edge.darkened(0.3), 3.0)
	draw_rect(Rect2(r.position + Vector2(0, 6), r.size + Vector2(0, 8)), under)
	draw_rect(r, body)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 5)), edge.lightened(0.2))
	# Plank / block seams
	var sx := r.position.x + 34.0
	while sx < r.end.x - 10.0:
		draw_line(Vector2(sx, r.position.y + 6), Vector2(sx, r.end.y), under, 2.0)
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
			draw_colored_polygon(PackedVector2Array([Vector2(x - 3, at.y), Vector2(x + 3, at.y), Vector2(x, at.y - h)]), Color(0.7, 0.5, 1.0, 0.8))
		else:
			draw_line(Vector2(x, at.y), Vector2(x - 3, at.y - h), col, 2.0)
			draw_line(Vector2(x + 3, at.y), Vector2(x + 5, at.y - h * 0.8), col, 2.0)
		x += rng.randf_range(18.0, 60.0)


## One background prop per theme, standing at `p` on the ground.
func _prop(sky: String, p: Vector2, rng: RandomNumberGenerator, ground: Color, edge: Color) -> void:
	var dark := ground.darkened(0.35)
	var pick := rng.randi() % 3
	match sky:
		"roofs":   # Ascheheim: lanterns, broken fences, ash piles
			if pick == 0:
				draw_rect(Rect2(p.x - 3, p.y - 120, 6, 120), dark)
				draw_rect(Rect2(p.x - 3, p.y - 120, 34, 5), dark)
				draw_circle(Vector2(p.x + 28, p.y - 96), 26.0, Color(1.0, 0.55, 0.25, 0.12))
				draw_rect(Rect2(p.x + 19, p.y - 110, 18, 24), Color(0.95, 0.45, 0.2))
				draw_rect(Rect2(p.x + 19, p.y - 112, 18, 4), dark)
			elif pick == 1:
				for i in 5:
					var h := rng.randf_range(30.0, 50.0)
					draw_rect(Rect2(p.x + i * 16, p.y - h, 8, h), dark)
				draw_line(Vector2(p.x - 4, p.y - 30), Vector2(p.x + 76, p.y - 24), dark, 4.0)
			else:
				draw_colored_polygon(PackedVector2Array([Vector2(p.x - 40, p.y), Vector2(p.x, p.y - 22), Vector2(p.x + 40, p.y)]), Color(0.3, 0.27, 0.27))
				draw_circle(Vector2(p.x + 6, p.y - 8), 3.0, Color(1.0, 0.5, 0.2, 0.8))
		"masts":   # Nebelhafen: crates, barrels, bollards with rope
			if pick == 0:
				draw_rect(Rect2(p.x, p.y - 44, 44, 44), Color(0.35, 0.25, 0.16))
				draw_rect(Rect2(p.x + 4, p.y - 40, 36, 36), Color(0.42, 0.3, 0.19))
				draw_line(Vector2(p.x + 4, p.y - 40), Vector2(p.x + 40, p.y - 4), Color(0.3, 0.2, 0.12), 3.0)
				if rng.randf() < 0.5:
					draw_rect(Rect2(p.x + 10, p.y - 74, 30, 30), Color(0.38, 0.27, 0.17))
			elif pick == 1:
				for i in 2:
					var bx := p.x + i * 34
					draw_rect(Rect2(bx, p.y - 40, 28, 40), Color(0.3, 0.2, 0.14))
					draw_rect(Rect2(bx, p.y - 32, 28, 4), Color(0.2, 0.2, 0.22))
					draw_rect(Rect2(bx, p.y - 12, 28, 4), Color(0.2, 0.2, 0.22))
			else:
				draw_rect(Rect2(p.x - 8, p.y - 30, 16, 30), Color(0.2, 0.22, 0.25))
				draw_rect(Rect2(p.x - 11, p.y - 34, 22, 6), Color(0.25, 0.27, 0.3))
				draw_arc(Vector2(p.x + 50, p.y - 26), 50.0, PI * 0.15, PI * 0.85, 10, Color(0.55, 0.5, 0.4), 2.0)
		"towers":   # Sonnenfeste: urns, banners, sandstone blocks
			if pick == 0:
				draw_circle(Vector2(p.x, p.y - 22), 20.0, Color(0.6, 0.35, 0.2))
				draw_rect(Rect2(p.x - 8, p.y - 52, 16, 14), Color(0.55, 0.32, 0.18))
				draw_line(Vector2(p.x - 18, p.y - 24), Vector2(p.x + 18, p.y - 24), Color(0.85, 0.65, 0.3), 3.0)
			elif pick == 1:
				draw_rect(Rect2(p.x - 3, p.y - 150, 6, 150), Color(0.4, 0.28, 0.18))
				draw_colored_polygon(PackedVector2Array([Vector2(p.x + 3, p.y - 148), Vector2(p.x + 43, p.y - 148), Vector2(p.x + 43, p.y - 80), Vector2(p.x + 23, p.y - 92), Vector2(p.x + 3, p.y - 80)]), Color(0.75, 0.2, 0.15))
				draw_circle(Vector2(p.x + 23, p.y - 122), 8.0, Color(0.95, 0.75, 0.3))
			else:
				draw_rect(Rect2(p.x, p.y - 36, 70, 36), Color(0.55, 0.4, 0.25))
				draw_rect(Rect2(p.x + 14, p.y - 62, 44, 26), Color(0.6, 0.45, 0.28))
				draw_line(Vector2(p.x + 35, p.y - 36), Vector2(p.x + 35, p.y), Color(0.45, 0.32, 0.2), 2.0)
		"pines":   # Waldtempel: stone lanterns, bamboo, ferns
			if pick == 0:
				var st := Color(0.4, 0.42, 0.38)
				draw_rect(Rect2(p.x - 6, p.y - 40, 12, 40), st)
				draw_rect(Rect2(p.x - 16, p.y - 50, 32, 10), st)
				draw_rect(Rect2(p.x - 12, p.y - 70, 24, 20), st.darkened(0.2))
				draw_rect(Rect2(p.x - 6, p.y - 66, 12, 12), Color(1.0, 0.8, 0.4))
				draw_circle(Vector2(p.x, p.y - 60), 22.0, Color(1.0, 0.8, 0.4, 0.1))
				draw_colored_polygon(PackedVector2Array([Vector2(p.x - 22, p.y - 70), Vector2(p.x, p.y - 88), Vector2(p.x + 22, p.y - 70)]), st)
			elif pick == 1:
				for i in 3:
					var bx := p.x + i * 14.0
					var h := rng.randf_range(120.0, 190.0)
					draw_line(Vector2(bx, p.y), Vector2(bx + 6, p.y - h), Color(0.3, 0.5, 0.28), 5.0)
					for k in range(30, int(h), 36):
						draw_line(Vector2(bx + k * 0.05 - 3, p.y - k), Vector2(bx + k * 0.05 + 4, p.y - k), Color(0.2, 0.35, 0.2), 2.0)
					draw_line(Vector2(bx + 6, p.y - h), Vector2(bx + 22, p.y - h + 10), Color(0.35, 0.6, 0.3), 3.0)
			else:
				for i in 5:
					var ang := -PI * 0.5 + (i - 2) * 0.35
					draw_line(Vector2(p.x, p.y), Vector2(p.x, p.y) + Vector2(cos(ang), sin(ang)) * 34.0, Color(0.25, 0.45, 0.25), 3.0)
		_:   # Himmelsriss: floating rubble, broken columns, void crystals
			if pick == 0:
				var st := Color(0.28, 0.24, 0.36)
				draw_rect(Rect2(p.x - 14, p.y - 90, 28, 90), st)
				draw_rect(Rect2(p.x - 20, p.y - 8, 40, 8), st.lightened(0.1))
				draw_colored_polygon(PackedVector2Array([Vector2(p.x - 14, p.y - 90), Vector2(p.x + 14, p.y - 90), Vector2(p.x + 14, p.y - 104), Vector2(p.x - 2, p.y - 96)]), st)
				draw_rect(Rect2(p.x + 26, p.y - 140 - rng.randf_range(0, 40), 22, 16), st)
			elif pick == 1:
				for i in 3:
					var h := rng.randf_range(24.0, 60.0)
					var cx := p.x + i * 18.0
					draw_colored_polygon(PackedVector2Array([Vector2(cx - 8, p.y), Vector2(cx + 8, p.y), Vector2(cx + 2, p.y - h)]), Color(0.6, 0.35, 0.95, 0.85))
				draw_circle(Vector2(p.x + 18, p.y - 20), 30.0, Color(0.6, 0.3, 1.0, 0.1))
			else:
				draw_colored_polygon(PackedVector2Array([Vector2(p.x - 30, p.y), Vector2(p.x - 10, p.y - 18), Vector2(p.x + 22, p.y - 12), Vector2(p.x + 34, p.y)]), Color(0.22, 0.18, 0.3))
