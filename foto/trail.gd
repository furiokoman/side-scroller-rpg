extends Node2D
## The smear of the blade: light caught along the path of the swing.

const PATH: Dictionary = preload("res://foto/art/blade.gd").PATH
const STEPS := 20

var who: Node2D


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _process(_d: float) -> void:
	queue_redraw()


## At u (0..1) of the swing k: [near the guard, tip], from the rendered sword.
func _blade(k: String, u: float) -> Array:
	var l: Array = PATH[k]
	var f := clampf(u, 0.0, 1.0) * (l.size() - 1)
	var i := mini(int(f), l.size() - 2)
	var a: Array = l[i]
	var b: Array = l[i + 1]
	var g := Vector2(a[0], a[1]).lerp(Vector2(b[0], b[1]), f - i)
	var t := Vector2(a[2], a[3]).lerp(Vector2(b[2], b[3]), f - i)
	var s := Vector2(who.facing, 1)
	return [g * s, t * s]


func _draw() -> void:
	if who.state != who.State.ATTACK:
		return
	var l: Array = who.look()
	var n: int = who.fig.anims[l[0]].size()
	# The end of the smear lies on the sword of the picture that is shown.
	var u := clampf(float(int(float(l[1]) * n)) / (n - 1), 0.0, 1.0)
	var from := maxf(u - 0.24, 0.0)
	for band: Array in [[0.35, 0.8, 0.0, 0.10], [0.8, 0.97, 0.10, 0.5], [0.97, 1.02, 0.5, 0.0]]:
		for i in STEPS:
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			for e: Array in [[i, 0], [i, 1], [i + 1, 1], [i + 1, 0]]:
				var q := float(e[0]) / STEPS
				var b := _blade(l[0], lerpf(from, u, q))
				pts.append((b[0] as Vector2).lerp(b[1], band[e[1]]))
				cols.append(Color(1.0, 0.86, 0.74, q * q * float(band[2 + e[1]])))
			if (pts[3] - pts[0]).length() + (pts[2] - pts[1]).length() > 0.5:
				draw_primitive(pts, cols, PackedVector2Array())
