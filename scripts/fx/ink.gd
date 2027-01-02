class_name Ink
extends RefCounted
## Draws the simple shapes of things that move all the time (figures, shots,
## effects) so that the graphics card gets them in one go.
##
## Godot sends every draw_circle() and draw_colored_polygon() as a mesh of its
## own, built anew each time: a dozen fighters were more than 300 of them per
## frame, which phones can't keep up with. Shapes of four corners with the same
## picture are collected into one call instead, also across nodes. So everything
## here is made of them, all with the picture of a white disc: discs show all of
## it, the rest only its middle. (Scenery that stands still: MeshBrush.)

## The picture holds two: a disc on the left, a soft glow on the right. Discs one
## can see through are light in this version, so they get the glow.
const DISC_UV: PackedVector2Array = [Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0, 1)]
const GLOW_UV: PackedVector2Array = [Vector2(0.5, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0.5, 1)]
const FULL_UV: PackedVector2Array = [Vector2(0.25, 0.5), Vector2(0.25, 0.5), Vector2(0.25, 0.5), Vector2(0.25, 0.5)]
const GLOW_BELOW := 0.55
const SIZE := 128

static var _picture: ImageTexture


static func picture() -> ImageTexture:
	if _picture == null:
		var img := Image.create_empty(SIZE * 2, SIZE, false, Image.FORMAT_RGBA8)
		var mid := (SIZE - 1) * 0.5
		for y in SIZE:
			for x in SIZE:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(SIZE * 0.5 - Vector2(x - mid, y - mid).length(), 0.0, 1.0)))
				var q := maxf(0.0, 1.0 - Vector2(x - mid, y - mid).length() / mid)
				img.set_pixel(SIZE + x, y, Color(1, 1, 1, q * q * (3.0 - 2.0 * q)))
		_picture = ImageTexture.create_from_image(img)
	return _picture


static func disc(ci: CanvasItem, at: Vector2, r: float, c: Color) -> void:
	var uv := DISC_UV
	if c.a < GLOW_BELOW:
		uv = GLOW_UV
		r *= 1.35
		c.a = minf(1.0, c.a * 1.5)
	ci.draw_primitive(PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(r, r), at + Vector2(-r, r)]),
		PackedColorArray([c, c, c, c]), uv, picture())


static func line(ci: CanvasItem, a: Vector2, b: Vector2, c: Color, w := 1.0) -> void:
	var side := (b - a).normalized().orthogonal() * w * 0.5
	ci.draw_primitive(PackedVector2Array([a + side, b + side, b - side, a - side]), PackedColorArray([c, c, c, c]), FULL_UV, picture())


static func rect(ci: CanvasItem, r: Rect2, c: Color) -> void:
	ci.draw_primitive(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([c, c, c, c]), FULL_UV, picture())


## Any shape without crossing edges.
static func poly(ci: CanvasItem, pts: PackedVector2Array, c: Color) -> void:
	var cols := PackedColorArray([c, c, c, c])
	var n := pts.size()
	if n == 3:
		ci.draw_primitive(PackedVector2Array([pts[0], pts[1], pts[2], pts[2]]), cols, FULL_UV, picture())
		return
	if n == 4:
		ci.draw_primitive(pts, cols, FULL_UV, picture())
		return
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in range(0, idx.size(), 3):
		var last := pts[idx[i + 2]]
		ci.draw_primitive(PackedVector2Array([pts[idx[i]], pts[idx[i + 1]], last, last]), cols, FULL_UV, picture())
