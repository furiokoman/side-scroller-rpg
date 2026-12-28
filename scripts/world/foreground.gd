extends Node2D
## Dark shapes right in front of the camera (fence posts, ropes, ferns). They
## scroll faster than the world and give the picture depth. They only reach
## up to the ground line, so they never cover a fight, and they sink away when
## the camera climbs a tower. Off with the option "Dunkler Hintergrund",
## which exists for players who want a calm picture.

const FACTOR := 1.35
const PERIOD := 2600.0
const FULL := 118.0       # highest shape, in screen px of a 720 high picture



func _ready() -> void:
	z_index = 40
	draw.connect(_paint)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or not cam.has_method("rest_ground_y"):
		return
	var size := get_viewport_rect().size
	var center: Vector2 = cam.get_screen_center_position()
	# Room between the ground line and the lower edge of the screen.
	var room: float = size.y - cam.rest_ground_y(size)
	var up: float = maxf(0.0, cam.ground_height() - center.y - 130.0)
	modulate.a = clampf(1.0 - up / 160.0, 0.0, 1.0)
	visible = modulate.a > 0.0 and not MapGen.shaft_at(center.x) and not MapGen.indoors(center + Vector2(0, 60)) and not MapGen.view_at(center).has_area() and not Settings.dim_background and MapGen.upside == null and not GameFeel.light
	if not visible:
		return
	var k := clampf(room * 0.8 / FULL, 0.4, 1.3)
	scale = Vector2.ONE * k / cam.zoom.x
	var off := fposmod(center.x * cam.zoom.x * FACTOR, PERIOD * k)
	var corner := center + Vector2(-size.x, size.y) * 0.5 / cam.zoom
	global_position = corner + Vector2(-off, up * 0.5) / cam.zoom.x


func _paint() -> void:
	var b := MeshBrush.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.stage * 101 + 9
	var x := 60.0
	while x < PERIOD - 420.0:
		_group(b, String(StageData.theme(GameState.stage).get("skyline", "roofs")), x, rng)
		x += rng.randf_range(520.0, 900.0)
	b.commit(self, [Vector2(-PERIOD, 0), Vector2.ZERO, Vector2(PERIOD, 0)])


## One cluster of shapes from x on; y = 0 is the lower edge of the screen.
func _group(b: MeshBrush, sky: String, x: float, rng: RandomNumberGenerator) -> void:
	match sky:
		"roofs":   # charred fence
			var c := Color(0.025, 0.015, 0.035)
			var n := rng.randi_range(6, 10)
			for i in n:
				var h := rng.randf_range(48, 108)
				var px := x + i * 34.0
				b.draw_rect(Rect2(px, -h, 18, h + 200), c)
				b.draw_colored_polygon(PackedVector2Array([Vector2(px, -h), Vector2(px + 9, -h - 12), Vector2(px + 18, -h)]), c)
			b.draw_rect(Rect2(x - 12, -44, n * 34 + 10, 9), c)
		"masts":   # mooring post and a slack rope
			var c := Color(0.012, 0.028, 0.045)
			b.draw_rect(Rect2(x - 15, -96, 30, 300), c)
			b.draw_circle(Vector2(x, -98), 19, c)
			for k in 3:
				b.draw_rect(Rect2(x - 18, -76 + k * 11, 36, 7), Color(0.1, 0.13, 0.15))
			var pts := PackedVector2Array()
			for i in 19:
				var k := i / 18.0
				pts.append(Vector2(x + k * 380.0, -66.0 + sin(k * PI) * 58.0))
			b.draw_polyline(pts, c, 8.0)
			b.draw_rect(Rect2(x + 370, -88, 24, 300), c)
			b.draw_circle(Vector2(x + 382, -90), 15, c)
		"towers":   # broken stones and dry grass
			var c := Color(0.075, 0.03, 0.03)
			for i in 4:
				b.rock(Vector2(x + i * 62.0, 6.0 - rng.randf() * 14.0), rng.randf_range(34, 62), rng.randf_range(30, 62), c, rng)
			for i in 16:
				var px := x - 30.0 + i * 19.0
				b.draw_line(Vector2(px, 4), Vector2(px + rng.randf_range(-22, 22), -rng.randf_range(50, 112)), c, 3.0)
		"pines":   # ferns
			var c := Color(0.012, 0.038, 0.03)
			for q in 2:
				var o := Vector2(x + q * 150.0, 14.0)
				for i in 9:
					var a := -PI * 0.5 + (i - 4) * 0.27
					var p := o
					for k in range(1, 8):
						var e := o + Vector2(cos(a), sin(a)) * k * 17.0 + Vector2(0, k * k * 1.1)
						b.draw_line(p, e, c, 4.0)
						var side := (e - p).normalized().orthogonal() * (17.0 - k * 1.8)
						b.draw_line(e - side, e + side, c, 4.5)
						p = e
		_:   # crystals of the void
			var c := Color(0.04, 0.015, 0.09)
			for i in 6:
				var px := x + i * 38.0
				var h := rng.randf_range(40, 112)
				var lean := rng.randf_range(-24, 24)
				b.draw_colored_polygon(PackedVector2Array([Vector2(px - 20, 10), Vector2(px + 20, 10), Vector2(px + lean, -h)]), c)
				b.draw_line(Vector2(px + 9, 0), Vector2(px + lean, -h), Color(0.45, 0.22, 0.75, 0.7), 2.0)
