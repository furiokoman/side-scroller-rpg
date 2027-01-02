class_name MeshBrush
extends RefCounted
## Collects shapes and hands them to a canvas item as ONE triangle mesh.
##
## Polygons, circles and lines drawn directly on a canvas item cost a draw
## call each, which is what makes detailed scenery stutter on phones. The
## brush has the same draw_ methods as a CanvasItem, so art code can draw on
## either; a whole chunk of scenery then costs a single draw call, however
## many shapes it has. Use it for art that is drawn once and then only moved.

var _pts := PackedVector2Array()
var _cols := PackedColorArray()
var _idx := PackedInt32Array()
var _uvs := PackedVector2Array()
var _tex: RID
var _below: Array = []            # finished layers with another picture
var _uv := Vector2(-1, -1)        # plain shape; a picture of the kit otherwise
var smooth := false:              # light, water, air: no surface on it
	set(on):
		smooth = on
		_uv = Vector2(-0.2, -0.2) if on else Vector2(-1, -1)
var _xf := Transform2D.IDENTITY
var _moved := false


## Puts everything on the canvas item, once per offset. A repeating backdrop
## draws the same shapes several times side by side.
func commit(ci: CanvasItem, offsets: Array = [Vector2.ZERO]) -> void:
	if _idx.is_empty() and _below.is_empty():
		return
	if ci.material == null and ci is Node2D:
		ci.material = FotoWorld.material()
	for o: Vector2 in offsets:
		ci.draw_set_transform(o)
		for l: Array in _below:
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), l[0], l[1], l[2], l[3], PackedInt32Array(), PackedFloat32Array(), l[4])
		if _idx.is_empty():
			continue
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _idx, _pts, _cols, _uvs, PackedInt32Array(), PackedFloat32Array(), _tex)
	ci.draw_set_transform(Vector2.ZERO)


## Runs every color through `f` (weather of an act, the warped act IV).
func tone(f: Callable) -> void:
	for i in _cols.size():
		_cols[i] = f.call(_cols[i])
	for l: Array in _below:
		for i in l[2].size():
			l[2][i] = f.call(l[2][i])


func triangle_count() -> int:
	return _idx.size() / 3


# -- the draw_ methods of CanvasItem -----------------------------------------

func draw_set_transform(at: Vector2, rot := 0.0, sc := Vector2.ONE) -> void:
	_xf = Transform2D(rot, sc, 0.0, at)
	_moved = _xf != Transform2D.IDENTITY


func draw_rect(r: Rect2, c: Color, _filled := true, _width := -1.0) -> void:
	_quad(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), c, c, c, c)


func draw_colored_polygon(pts: PackedVector2Array, c: Color) -> void:
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(c)
	draw_polygon(pts, cols)


func draw_polygon(pts: PackedVector2Array, cols: PackedColorArray) -> void:
	var n := pts.size()
	if n < 3:
		return
	if n == 4:
		_quad(pts[0], pts[1], pts[2], pts[3], cols[0], cols[1], cols[2], cols[3])
		return
	var base := _pts.size()
	for i in n:
		_pts.append(_xf * pts[i] if _moved else pts[i])
		_cols.append(cols[i])
		_uvs.append(_uv)
	if n == 3:
		_idx.append(base)
		_idx.append(base + 1)
		_idx.append(base + 2)
		return
	for i in Geometry2D.triangulate_polygon(pts):
		_idx.append(base + i)


func draw_circle(at: Vector2, r: float, c: Color) -> void:
	_fan(at, r, r, c, c)


func draw_line(a: Vector2, b: Vector2, c: Color, w := 1.0, _aa := false) -> void:
	var side := (b - a).normalized().orthogonal() * maxf(w, 1.0) * 0.5
	_quad(a + side, b + side, b - side, a - side, c, c, c, c)


func draw_polyline(pts: PackedVector2Array, c: Color, w := 1.0, _aa := false) -> void:
	for i in pts.size() - 1:
		# Slightly longer pieces close the gaps at the corners.
		var d := (pts[i + 1] - pts[i]).normalized() * w * 0.2
		draw_line(pts[i] - d, pts[i + 1] + d, c, w)


func draw_arc(at: Vector2, r: float, from: float, to: float, n: int, c: Color, w := 1.0, _aa := false) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := lerpf(from, to, i / float(n - 1))
		pts.append(at + Vector2(cos(a), sin(a)) * r)
	draw_polyline(pts, c, w)


# -- pictures of the region's kit (FotoWorld) ---------------------------------

## Picture `n` of the kit with its anchor at `at`. cut: part of it in shares of
## its box (0..1); to: where that part goes, otherwise its own size.
func stamp(k: FotoWorld.Kit, n: String, at: Vector2, c := Color.WHITE, sc := Vector2.ONE) -> void:
	if not k.has(n):
		return
	var b := k.box(n)
	part(k, n, Rect2(0, 0, 1, 1), Rect2(at + b.position * sc, b.size * sc), c, c)


func part(k: FotoWorld.Kit, n: String, cut: Rect2, to: Rect2, top: Color, low: Color) -> void:
	if not k.has(n):
		return
	_picture(k.tex.get_rid())
	var p: Array = k.parts[n]
	var u0 := Vector2(p[0] + p[2] * cut.position.x, p[1] + p[3] * cut.position.y) / k.size
	var u1 := Vector2(p[0] + p[2] * cut.end.x, p[1] + p[3] * cut.end.y) / k.size
	var base := _pts.size()
	for q: Array in [[to.position, u0, top], [Vector2(to.end.x, to.position.y), Vector2(u1.x, u0.y), top], [to.end, u1, low], [Vector2(to.position.x, to.end.y), Vector2(u0.x, u1.y), low]]:
		_uv = q[1]
		_add(q[0], q[2])
	smooth = smooth
	_tri(base, base + 1, base + 2)
	_tri(base, base + 2, base + 3)


## Everything from here on uses picture `t`; what was drawn with another one is a layer below.
func _picture(t: RID) -> void:
	if _tex.is_valid() and _tex != t and not _idx.is_empty():
		_below.append([_idx, _pts, _cols, _uvs, _tex])
		_idx = PackedInt32Array()
		_pts = PackedVector2Array()
		_cols = PackedColorArray()
		_uvs = PackedVector2Array()
	_tex = t


# -- extras --------------------------------------------------------------------

## Rectangle that runs from one color to another, top to bottom.
func grad(r: Rect2, top: Color, low: Color) -> void:
	_quad(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), top, top, low, low)


## Soft light: bright in the middle, nothing at the rim. Cheap, no texture.
func glow(at: Vector2, rx: float, ry: float, c: Color) -> void:
	const N := 18
	const RINGS := [[0.22, 0.62], [0.5, 0.22], [1.0, 0.0]]
	var was := smooth
	smooth = true
	var base := _pts.size()
	_add(at, c)
	for ring: Array in RINGS:
		var rc := Color(c, c.a * float(ring[1]))
		for i in N:
			var a := TAU * i / N
			_add(at + Vector2(cos(a) * rx, sin(a) * ry) * float(ring[0]), rc)
	for i in N:
		var j := (i + 1) % N
		_tri(base, base + 1 + i, base + 1 + j)
		for k in RINGS.size() - 1:
			var o := base + 1 + k * N
			_tri(o + i, o + N + i, o + N + j)
			_tri(o + i, o + N + j, o + j)
	smooth = was


## Curved temple roof between x0 and x1, its eaves at height y.
func eave(x0: float, x1: float, y: float, h: float, c: Color) -> void:
	var m := (x0 + x1) * 0.5
	var w := (x1 - x0) * 0.5
	const N := 7
	for i in N:
		var a := i / float(N)
		var b := (i + 1) / float(N)
		var ya := y - h * pow(a, 1.7)
		var yb := y - h * pow(b, 1.7)
		var da := w * (1.0 - 0.86 * a)
		var db := w * (1.0 - 0.86 * b)
		_quad(Vector2(m - da, ya), Vector2(m + da, ya), Vector2(m + db, yb), Vector2(m - db, yb), c, c, c, c)
	_quad(Vector2(x0, y), Vector2(x1, y), Vector2(x1 - 8, y + 7), Vector2(x0 + 8, y + 7), c, c, c, c)


## A sail or an awning: hangs from the upper edge of `r`, full of wind, torn below.
func sail(r: Rect2, c: Color, wind := 14.0, torn := 22.0) -> void:
	const N := 14
	const M := 5
	var was := _uv
	_uv = Vector2(-0.7, -1)
	var base := _pts.size()
	for j in M + 1:
		var v := j / float(M)
		for i in N + 1:
			var u := i / float(N)
			var tear := torn * (0.5 + 0.5 * sin(r.position.x * 0.7 + i * 2.9)) * (1.0 if i % 3 == 1 else 0.35)
			var at := Vector2(r.position.x + r.size.x * u + sin(v * PI) * wind * (0.4 + u), r.position.y + (r.size.y + sin(u * PI) * 16.0 - tear) * v)
			var fold := 0.1 * cos(u * PI * 7.0) * (1.0 - 0.5 * v)
			_add(at, Color(c * (1.0 + fold + 0.16 * sin(v * PI) - 0.26 * v), c.a))
	for j in M:
		for i in N:
			var o := base + j * (N + 1) + i
			_tri(o, o + 1, o + N + 2)
			_tri(o, o + N + 2, o + N + 1)
	_uv = was


## Rough stone.
func rock(at: Vector2, rx: float, ry: float, c: Color, rng: RandomNumberGenerator) -> void:
	const N := 8
	var base := _pts.size()
	_add(at, c)
	for i in N:
		var a := TAU * i / N
		# Lit from above.
		_add(at + Vector2(cos(a) * rx, sin(a) * ry) * rng.randf_range(0.76, 1.06), c.lightened(0.08) if sin(a) < -0.3 else c.darkened(0.08))
	for i in N:
		_tri(base, base + 1 + i, base + 1 + (i + 1) % N)


func _fan(at: Vector2, rx: float, ry: float, inner: Color, rim: Color) -> void:
	var n := clampi(int(rx * 0.7), 8, 40)
	var base := _pts.size()
	_add(at, inner)
	for i in n:
		var a := TAU * i / n
		_add(at + Vector2(cos(a) * rx, sin(a) * ry), rim)
	for i in n:
		_tri(base, base + 1 + i, base + 1 + (i + 1) % n)


func _add(p: Vector2, c: Color) -> void:
	_pts.append(_xf * p if _moved else p)
	_cols.append(c)
	_uvs.append(_uv)


func _tri(a: int, b: int, c: int) -> void:
	_idx.append(a)
	_idx.append(b)
	_idx.append(c)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var base := _pts.size()
	_add(a, ca)
	_add(b, cb)
	_add(c, cc)
	_add(d, cd)
	_tri(base, base + 1, base + 2)
	_tri(base, base + 2, base + 3)
