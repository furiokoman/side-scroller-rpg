extends Node2D
## Builds the level geometry from data and draws it procedurally.
## Every stage has its own layout and look (see EnemyData.layout / THEMES).

## Ground is one long strip; the level is linear, left to right.
## Length and platforms come from EnemyData.layout(stage).
var length := 5600.0
var ground_y := 0.0
var platforms: Array = []
var _theme: Dictionary


func _ready() -> void:
	var lay := EnemyData.layout(GameState.stage)
	length = lay.length
	platforms = lay.platforms
	_theme = EnemyData.theme(GameState.stage)
	_add_solid(Rect2(0, ground_y, length, 400))           # ground
	_add_solid(Rect2(-200, ground_y - 2000, 200, 2400))   # left wall
	_add_solid(Rect2(length, ground_y - 2000, 200, 2400)) # right wall
	for r: Rect2 in platforms:
		_add_solid(r, true)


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
	# Ground
	var ground: Color = _theme.ground
	var edge: Color = _theme.edge
	draw_rect(Rect2(-200, ground_y, length + 400, 400), ground)
	draw_rect(Rect2(-200, ground_y, length + 400, 8), edge)
	# Stone tiles
	var x := 0.0
	while x < length:
		draw_line(Vector2(x, ground_y + 8), Vector2(x, ground_y + 60), Color(0.1, 0.08, 0.1), 2.0)
		x += 96.0
	# Distance markers every 500 px (later: meters until boss)
	for m in range(500, int(length), 500):
		draw_line(Vector2(m, ground_y), Vector2(m, ground_y - 40), Color(0.6, 0.5, 0.45), 3.0)
		draw_string(ThemeDB.fallback_font, Vector2(m + 6, ground_y - 28), "%dm" % (m / 50), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.7, 0.6))
	# Platforms
	for r: Rect2 in platforms:
		draw_rect(r, ground.lightened(0.15))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 5)), edge.lightened(0.2))
