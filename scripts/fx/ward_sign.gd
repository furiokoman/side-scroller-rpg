class_name WardSign
extends RefCounted
## Draws what somebody wards off (DefenseData): a small shield with the
## symbol of the skill (the one from the Skilltree) for every ward, and an
## arc of light around the body. Works on any CanvasItem, for anybody.

const GREY := Color(0.55, 0.55, 0.62)
const DARK := Color(0.05, 0.04, 0.09)
const SHAPE: Array[Vector2] = [Vector2(-0.9, -0.85), Vector2(0, -1.05), Vector2(0.9, -0.85), Vector2(0.82, 0.35), Vector2(0, 1.1), Vector2(-0.82, 0.35)]


static func color(skill: String) -> Color:
	return WeaveData.INFO[skill].color


## Row of shields centered at `at`. open = share of the time a broken ward
## still stays open (0 = closed), flip = -1 in a world on its head.
static func row(ci: CanvasItem, at: Vector2, wards: Array, size: float, open := 0.0, alpha := 1.0, flip := 1.0) -> void:
	var r := size * 0.5
	var a := alpha * (0.55 if open > 0.0 else 1.0)
	var first := at - Vector2((wards.size() - 1) * 0.5 * size * 1.12, 0)
	# First all shields, then all symbols: that way they are few draw calls.
	for i in wards.size():
		var c := first + Vector2(i * size * 1.12, 0)
		var pts := PackedVector2Array()
		for p in SHAPE:
			pts.append(c + p * r * Vector2(1.0, flip))
		Ink.poly(ci, PackedVector2Array([pts[0], pts[1], pts[4], pts[5]]), Color(DARK, 0.85 * a))
		Ink.poly(ci, PackedVector2Array([pts[1], pts[2], pts[3], pts[4]]), Color(DARK, 0.85 * a))
		var col := GREY if open > 0.0 else color(String(wards[i]))
		for k in pts.size():
			Ink.line(ci, pts[k], pts[(k + 1) % pts.size()], Color(col, a), maxf(1.5, size * 0.09))
	for i in wards.size():
		var c := first + Vector2(i * size * 1.12, 0)
		var col := GREY if open > 0.0 else color(String(wards[i]))
		ci.draw_set_transform(c, 0.0, Vector2(1.0, flip))
		var s := size * 0.68
		ci.draw_texture_rect(WeaveData.icon(WeaveData.INFO[String(wards[i])].icon), Rect2(-s * 0.5, -s * 0.54, s, s), false, Color(col.lightened(0.35), a))
		if open > 0.0:
			# Broken: a crack through it, and how long that lasts.
			ci.draw_polyline(PackedVector2Array([Vector2(0.45, -0.95) * r, Vector2(-0.1, -0.2) * r, Vector2(0.25, 0.1) * r, Vector2(-0.3, 0.9) * r]), Color(1, 1, 1, 0.9 * alpha), maxf(1.5, size * 0.08))
		ci.draw_set_transform(Vector2.ZERO)
		if open > 0.0:
			ci.draw_line(c + Vector2(-r * 0.8, r * 1.4 * flip), c + Vector2(lerpf(-r * 0.8, r * 0.8, open), r * 1.4 * flip), Color(1, 1, 1, 0.8 * alpha), 2.0)


## Light around a warded body, one stretch per ward. hit = 1 right after the
## ward stopped something, then fading to 0.
static func guard(ci: CanvasItem, center: Vector2, radius: float, wards: Array, time: float, hit: float, alpha := 1.0) -> void:
	var part := TAU / maxf(1.0, wards.size())
	var glow := 0.0 if Settings.reduce_flashes else hit
	for i in wards.size():
		var a0 := time * 0.8 + i * part
		var col := color(wards[i])
		ci.draw_arc(center, radius, a0, a0 + part * 0.7, 18, Color(col.lightened(0.5 * hit), (0.3 + 0.6 * hit) * alpha), 2.0 + 3.0 * hit)
	if glow > 0.0 and not wards.is_empty():
		ci.draw_circle(center, radius * (1.0 + 0.1 * (1.0 - hit)), Color(color(wards[0]).lightened(0.4), 0.22 * glow * alpha))
