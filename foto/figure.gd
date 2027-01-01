extends RefCounted
## One photo figure: draws the pictures of an atlas (art/<name>_N.png,
## places in art/<name>_frames.gd), feet at the origin.

## Game pixels per metre: the figure is 1.8 m and 88 px tall.
const UNITS := 49.0

var pages: Array[Texture2D] = []
var anims: Dictionary
var k := UNITS / 160.0
## Lifts the figure off the dark ruins.
var gain := 1.2


func _init(name: String) -> void:
	var f: GDScript = load("res://foto/art/%s_frames.gd" % name)
	anims = f.ANIMS
	k = UNITS / f.PX_PER_M
	for i: int in f.PAGES:
		pages.append(load("res://foto/art/%s_%d.webp" % [name, i]))


## t: 0..1 through the animation. flip: looks to the left.
func draw(ci: CanvasItem, anim: String, t: float, flip: bool, col := Color.WHITE, loop := false) -> void:
	var list: Array = anims[anim]
	var n := list.size()
	var i := int(fposmod(t, 1.0) * n) % n if loop else clampi(int(t * n), 0, n - 1)
	var f: Array = list[i]
	col = Color(col.r * gain, col.g * gain, col.b * gain, col.a)
	var r := Rect2(f[5] * k, f[6] * k, f[3] * k, f[4] * k)
	if flip:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	ci.draw_texture_rect_region(pages[f[0]], r, Rect2(f[1], f[2], f[3], f[4]), col)
	if flip:
		ci.draw_set_transform(Vector2.ZERO)
