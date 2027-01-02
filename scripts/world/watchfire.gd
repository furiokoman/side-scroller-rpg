extends Node2D
## Wachfeuer: one of the five fires that carry the new seal (story act IV,
## docs/STORY.md). Stands in the boss arena. In act IV it is cold until the
## boss falls (main calls light() through the "watchfire" group); in the
## endless epilogue it burns from the start. Decoration only.

var lit := false
## Who keeps this fire (shown as a small sign).
var keeper := ""

var _t := 0.0
var _glow := 0.0


func _ready() -> void:
	add_to_group("watchfire")
	z_index = -1
	_glow = 1.0 if lit else 0.0


func light() -> void:
	if lit:
		return
	lit = true
	GameFeel.hit_spark(global_position + Vector2(0, -150), 1.0, Color(1.0, 0.8, 0.4), 2.5)
	GameFeel.text_popup(global_position + Vector2(0, -230), "Wachfeuer entzündet", Color(1.0, 0.85, 0.5))


func _process(delta: float) -> void:
	_t += delta
	_glow = move_toward(_glow, 1.0 if lit else 0.0, delta * 1.5)
	# Flames only move while lit; the cold brazier never needs a redraw.
	if _glow > 0.0 and _glow < 1.0 or lit:
		queue_redraw()


func _draw() -> void:
	var b := MeshBrush.new()
	var stone := Color(0.3, 0.27, 0.33)
	var dark := Color(0.16, 0.14, 0.2)
	# Stone pillar with a bowl
	if not FotoThings.put(b, "firebowl"):
		b.draw_colored_polygon(PackedVector2Array([Vector2(-34, 0), Vector2(34, 0), Vector2(20, -22), Vector2(-20, -22)]), dark)
		b.draw_rect(Rect2(-14, -118, 28, 96), stone)
		b.draw_rect(Rect2(-14, -118, 8, 96), stone.lightened(0.12))
		b.draw_colored_polygon(PackedVector2Array([Vector2(-44, -146), Vector2(44, -146), Vector2(26, -116), Vector2(-26, -116)]), dark)
		b.draw_rect(Rect2(-46, -152, 92, 8), stone.lightened(0.2))
	# Five marks, one per path
	var marks := [Color(0.9, 0.3, 0.4), Color(0.4, 0.7, 1.0), Color(1.0, 0.8, 0.3), Color(0.4, 0.9, 0.5), Color(0.68, 0.5, 0.98)]
	for i in 5:
		b.draw_rect(Rect2(-5, -110 + i * 18, 10, 10), Color(marks[i], 0.25 + 0.75 * _glow))
	if keeper != "":
		var sign_text := Lang.t(keeper)
		var w := ThemeDB.fallback_font.get_string_size(sign_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(ThemeDB.fallback_font, Vector2(-w * 0.5, 16), sign_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.85, 0.75, 0.7))
	if _glow <= 0.0:
		# Cold ash
		b.draw_rect(Rect2(-22, -156, 44, 5), Color(0.1, 0.09, 0.12))
		b.commit(self)
		return
	var g := _glow
	var base := Vector2(0, -152)
	b.glow(base + Vector2(0, -30), 190.0, 180.0, Color(1.0, 0.6, 0.25, 0.4 * g))
	b.smooth = true
	for i in 5:
		var x := (i - 2) * 13.0
		var h := (46.0 + 26.0 * sin(_t * 7.0 + i * 1.9) + (22.0 if i == 2 else 0.0)) * g
		var tip := base + Vector2(x * 0.5 + sin(_t * 5.0 + i) * 6.0, -h)
		b.draw_colored_polygon(PackedVector2Array([base + Vector2(x - 11, 0), base + Vector2(x + 11, 0), tip]), Color(1.0, 0.55, 0.15, 0.85 * g))
		b.draw_colored_polygon(PackedVector2Array([base + Vector2(x - 5, 0), base + Vector2(x + 5, 0), base + Vector2(x * 0.5, -h * 0.55)]), Color(1.0, 0.92, 0.6, 0.9 * g))
	for i in 4:
		var k := fmod(_t * 0.6 + i * 0.25, 1.0)
		b.draw_circle(base + Vector2(sin(_t * 2.0 + i * 2.1) * 18.0, -40.0 - k * 110.0), 2.0, Color(1.0, 0.8, 0.4, (1.0 - k) * g))
	b.commit(self)
