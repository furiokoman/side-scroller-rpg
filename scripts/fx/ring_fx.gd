extends Node2D
## Expanding shockwave ring (explosions, aura burst, Lihins Wille).

var radius := 120.0
var color := Color.WHITE
var thick := false
var _t := 0.0
const LIFE := 0.35


func _ready() -> void:
	z_index = 40


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
	if GameFeel.on_screen(global_position, radius):
		queue_redraw()


func _draw() -> void:
	var k := _t / LIFE
	var r := radius * (0.3 + 0.7 * (1.0 - pow(1.0 - k, 3.0)))
	var a := (1.0 - k) * (0.4 if Settings.reduce_flashes else 1.0)
	if thick and k < 0.6:
		FotoGlow.of(self, FotoGlow.ORB).begin().ball(Vector2.ZERO, r * 1.1, Color(color, a * (1.0 - k / 0.6)))
	FotoGlow.of(self, FotoGlow.RING).begin().ball(Vector2.ZERO, r * 1.14, Color(color, minf(1.0, a * (1.5 if thick else 1.1))))
