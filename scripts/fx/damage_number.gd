extends Node2D
## Floating damage number: pops in, drifts up, fades out, frees itself.

const LIFETIME := 0.8

var _text := ""
var _crit := false
var _color := Color.WHITE
var _t := 0.0
var _velocity := Vector2.ZERO


func setup(amount: int, crit: bool, color := Color.WHITE) -> void:
	_color = color
	_text = str(amount) + ("!" if crit else "")
	_crit = crit
	_velocity = Vector2(randf_range(-40, 40), -170 if crit else -130)
	z_index = 100


func setup_text(text: String, color: Color) -> void:
	_text = text
	_color = color
	_velocity = Vector2(0, -90)
	z_index = 100


func _process(delta: float) -> void:
	_t += delta
	position += _velocity * delta
	_velocity.y += 220 * delta  # slow down while rising
	if _t >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var size := 34 if _crit else 24
	# Pop: start big, settle to 1.0 quickly.
	var pop := 1.0 + maxf(0.0, 0.12 - _t) * (6.0 if _crit else 3.0)
	var alpha := clampf((LIFETIME - _t) / 0.3, 0.0, 1.0)
	var color := Color(1.0, 0.85, 0.2, alpha) if _crit else Color(_color, alpha)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, MapGen.text_y()) * pop * Settings.ui_scale)
	var w := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(-w * 0.5, 0)
	draw_string_outline(font, p, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, alpha))
	draw_string(font, p, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
