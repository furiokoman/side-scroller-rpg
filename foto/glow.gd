class_name FotoGlow
extends Node2D
## Light, fire and water of the skills: a child of the thing that shows it.
## The thing calls begin() and then the shapes, each time it draws itself.

enum {BEAM, WHIRL, ORB, FIRE, WAVE, RING, TEAR}

const SHADER := preload("res://foto/glow.gdshader")
const NOISE := preload("res://foto/art/noise.png")

static var _mats := {}


## The layer of `host` for one kind of light; made when it is first needed.
static func of(host: Node2D, mode: int, behind := false) -> FotoGlow:
	var key := "_glow%d%s" % [mode, behind]
	if host.has_meta(key):
		return host.get_meta(key)
	if not _mats.has(mode):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("mode", mode)
		m.set_shader_parameter("noise", NOISE)
		_mats[mode] = m
	var g := FotoGlow.new()
	g.material = _mats[mode]
	g.show_behind_parent = behind
	host.set_meta(key, g)
	host.set_meta("_glows", host.get_meta("_glows", []) + [g])
	host.add_child(g, false, Node.INTERNAL_MODE_BACK)
	return g


## For things that do not show their light all the time.
static func clear(host: Node2D) -> void:
	for g: FotoGlow in host.get_meta("_glows", []):
		g.begin()


func begin() -> FotoGlow:
	RenderingServer.canvas_item_clear(get_canvas_item())
	return self


func quad(pts: PackedVector2Array, uvs: PackedVector2Array, c: Color) -> void:
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), pts, PackedColorArray([c, c, c, c]), uvs)


const AROUND: PackedVector2Array = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]


## Whirl, orb or ring of radius r (what one sees as its edge), turned by a, squeezed by sq.
func ball(at: Vector2, r: float, c: Color, a := 0.0, sq := Vector2.ONE) -> void:
	var t := Transform2D(a, at)
	quad(PackedVector2Array([t * (Vector2(-r, -r) * sq), t * (Vector2(r, -r) * sq), t * (Vector2(r, r) * sq), t * (Vector2(-r, r) * sq)]), AROUND, c)


## Beam from a to b; h: its full height without the glow.
func beam(a: Vector2, b: Vector2, h: float, c: Color) -> void:
	var side := (b - a).normalized().orthogonal() * h * 1.05
	var l := a.distance_to(b) / maxf(h * 0.5, 1.0)
	quad(PackedVector2Array([a + side, b + side, b - side, a - side]), PackedVector2Array([Vector2(0, 1), Vector2(l, 1), Vector2(l, -1), Vector2(0, -1)]), c)


## Flames standing at `at`, w wide and h high, along `up`. n: pattern.
func fire(at: Vector2, w: float, h: float, c: Color, n := 0, up := Vector2.UP) -> void:
	var s := up.orthogonal() * -w * 0.5
	var u := n * 4.0
	quad(PackedVector2Array([at - s, at + s, at + s + up * h, at - s + up * h]), PackedVector2Array([Vector2(u - 1, 0), Vector2(u + 1, 0), Vector2(u + 1, 1), Vector2(u - 1, 1)]), c)


## Wave or tear in the box r, moving towards d (1 right, -1 left).
func box(r: Rect2, d: float, c: Color) -> void:
	var l := r.position.x if d > 0.0 else r.end.x
	var e := r.end.x if d > 0.0 else r.position.x
	quad(PackedVector2Array([Vector2(l, r.end.y), Vector2(e, r.end.y), Vector2(e, r.position.y), Vector2(l, r.position.y)]), PackedVector2Array([Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]), c)


func tear(at: Vector2, h: float, a: float, c: Color) -> void:
	var t := Transform2D(a, at)
	quad(PackedVector2Array([t * Vector2(-h * 1.15, -h), t * Vector2(h * 1.15, -h), t * Vector2(h * 1.15, h), t * Vector2(-h * 1.15, h)]), AROUND, c)
