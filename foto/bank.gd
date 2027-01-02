class_name FotoBank
extends RefCounted
## All figures of the photo look, loaded when somebody first needs them.
## A figure is a picture atlas made by tools/foto (art/fig/<name>_N.webp and
## <name>.json with the places of the pictures and of head, hands and blade).

const DIR := "res://foto/art/fig/"
const UNITS := 49.0        # game pixels per metre of the model

class Fig:
	extends RefCounted
	var pages: Array[Texture2D] = []
	var anims: Dictionary
	var at: Dictionary       # anim -> per picture [head, right hand, left hand, guard, tip]
	var k := 1.0

	func index(anim: String, t: float, loop: bool) -> int:
		var n: int = anims[anim].size()
		return int(fposmod(t, 1.0) * n) % n if loop else clampi(int(t * n), 0, n - 1)

	## t: 0..1 through the animation; s: size; flip: looks to the left.
	func draw(ci: CanvasItem, anim: String, t: float, flip: bool, col := Color.WHITE, loop := false, s := 1.0, off := Vector2.ZERO, turn := 0.0) -> void:
		if not anims.has(anim):
			anim = "idle" if anims.has("idle") else String(anims.keys()[0])
			loop = true
		var f: Array = anims[anim][index(anim, t, loop)]
		var q := k * s
		ci.draw_set_transform(off, turn, Vector2(-1, 1) if flip else Vector2.ONE)
		ci.draw_texture_rect_region(pages[f[0]], Rect2(f[5] * q, f[6] * q, f[3] * q, f[4] * q), Rect2(f[1], f[2], f[3], f[4]), col)
		ci.draw_set_transform(Vector2.ZERO)

	## Where head (0), right (1) and left hand (2), guard (3) or tip (4) are.
	func spot(anim: String, t: float, which: int, flip: bool, loop := false, s := 1.0) -> Vector2:
		if not at.has(anim):
			return Vector2(0, -76.0 * s) if which == 0 else Vector2(0, -50.0 * s)
		var l: Array = at[anim][index(anim, t, loop)]
		var p: Array = l[mini(which, l.size() - 1)]
		return Vector2(-p[0] if flip else p[0], p[1]) * s


static var _figs := {}
static var _wanted: Array[String] = []


static func has(name: String) -> bool:
	return _figs.has(name) or ResourceLoader.exists(DIR + name + ".json")


static func fig(name: String) -> Fig:
	if not _figs.has(name):
		var f := Fig.new()
		var j: Dictionary = (load(DIR + name + ".json") as JSON).data
		f.anims = j.anims
		f.at = j.get("at", {})
		f.k = UNITS / float(j.px)
		for i in int(j.pages):
			f.pages.append(load(DIR + "%s_%d.webp" % [name, i]))
		_figs[name] = f
	return _figs[name]


## Loads what the next stage needs and lets go of the rest.
static func prepare(names: Array) -> void:
	_wanted.clear()
	for n: String in _figs.keys():
		if not n in names and not n.begins_with("hero"):
			_figs.erase(n)
	for n: String in names:
		if has(n):
			fig(n)




## Will be needed soon: loaded by `step`, one after the other, so that no
## enemy stops the game when he first comes into the picture.
static func want(n: String) -> void:
	if not _figs.has(n) and not n in _wanted and has(n):
		_wanted.append(n)


static func step() -> void:
	if not _wanted.is_empty():
		fig(_wanted.pop_front())
