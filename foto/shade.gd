extends Node2D
## Soft shadow on the ground below a figure; fainter and smaller in the air.

const TEX := preload("res://foto/art/shade.png")
var who: Node2D
var wide := 1.0


func _ready() -> void:
	show_behind_parent = true


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var gy := MapGen.floor_at(who.global_position.x, who.global_position.y - 30.0)
	for r: Rect2 in MapGen.current.platforms:
		if who.global_position.x > r.position.x and who.global_position.x < r.end.x and who.global_position.y <= r.position.y + 4.0:
			gy = minf(gy, r.position.y)
	var h := maxf(0.0, gy - who.global_position.y)
	var k := clampf(1.0 - h / 260.0, 0.0, 1.0)
	var w := 92.0 * wide * (0.65 + 0.35 * k)
	draw_texture_rect(TEX, Rect2(-w * 0.5 - 6.0, h - 9.0, w, 19.0), false, Color(1, 1, 1, 0.85 * k))
