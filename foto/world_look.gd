class_name FotoWorld
extends RefCounted
## Surfaces and rendered pictures for everything MeshBrush draws. A region has
## one atlas (art/kit/<skyline>_N.webp + .json) made by tools/foto/kit.py.

const SHADER := preload("res://foto/world.gdshader")
const DETAILS := preload("res://foto/art/details.webp")
const DIR := "res://foto/art/kit/"

static var _mats := {}
static var _kits := {}
static var _pics := {}


static func sky() -> String:
	return String(StageData.theme(GameState.stage).get("skyline", "roofs"))


## The material of everything a brush paints in the world.
static func material(force := false) -> ShaderMaterial:
	var s := sky()
	var key := s + str(force)
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("details", DETAILS)
		m.set_shader_parameter("brown", Vector4(0, 0, 1, 0) if s == "towers" else Vector4(0, 1, 0, 0))
		m.set_shader_parameter("force", 1.0 if force else 0.0)
		_mats[key] = m
	return _mats[key]


## A new stage: lets go of the pictures of the last one (Main calls it before
## anything is drawn; what is on the screen does not hold on to its pictures).
static func begin() -> void:
	for n: String in _kits.keys():
		if not n in ["things", "rooms", sky()]:
			_kits.erase(n)
	_pics.clear()


class Kit:
	extends RefCounted
	var tex: Texture2D
	var size: Vector2
	## name -> [x, y, w, h (pixels in the picture), left, top, right, bottom (game pixels from the anchor)]
	var parts: Dictionary

	func has(n: String) -> bool:
		return parts.has(n)

	func box(n: String) -> Rect2:
		var p: Array = parts.get(n, [0, 0, 1, 1, 0.0, 0.0, 1.0, 1.0])
		return Rect2(p[4], p[5], p[6] - p[4], p[7] - p[5])


static func kit(skyline: String) -> Kit:
	if not _kits.has(skyline):
		var k: Kit = null
		if ResourceLoader.exists(DIR + skyline + ".json"):
			k = Kit.new()
			k.parts = (load(DIR + skyline + ".json") as JSON).data
			k.tex = load(DIR + skyline + ".webp")
			k.size = k.tex.get_size()
		_kits[skyline] = k
	return _kits[skyline]


## The strips of the distance: [{file, speed, left, top, width, height}], empty without pictures.
static func distance(skyline: String) -> Array:
	var f := DIR + skyline + "_back.json"
	return (load(f) as JSON).data if ResourceLoader.exists(f) else []


static func picture(file: String) -> Texture2D:
	# (Kept: a canvas item does not hold on to the pictures it has drawn.)
	if not _pics.has(file):
		_pics[file] = load(DIR + file + ".webp") if ResourceLoader.exists(DIR + file + ".webp") else null
	return _pics[file]
