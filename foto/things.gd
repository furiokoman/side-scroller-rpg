class_name FotoThings
extends RefCounted
## Pictures of the objects every region shares (bells, crates, chests, the
## village ...): atlas art/kit/things, made by "kit.py things". The scripts of
## the objects put them where they belong.

static func has(n: String) -> bool:
	var k := FotoWorld.kit("things")
	return k != null and k.has(n)


## Puts picture `n` into the brush.
static func put(b: MeshBrush, n: String, at := Vector2.ZERO, c := Color.WHITE, sc := Vector2.ONE) -> void:
	if not has(n):
		return
	b.stamp(FotoWorld.kit("things"), n, at, c, sc)


## The same turned around `at`, for swinging and rolling things.
static func turn(b: MeshBrush, n: String, at: Vector2, a: float, c := Color.WHITE, sc := Vector2.ONE) -> void:
	if not has(n):
		return
	b.draw_set_transform(at, a)
	b.stamp(FotoWorld.kit("things"), n, Vector2.ZERO, c, sc)
	b.draw_set_transform(Vector2.ZERO)


## Light that is to fit onto the stones of a region.
static func shade(ground: Color) -> Color:
	return Color.WHITE.lerp(ground.lightened(0.45), 0.5)
