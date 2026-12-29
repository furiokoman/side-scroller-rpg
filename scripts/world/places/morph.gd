extends "res://scripts/world/places/place.gd"
## Changes the furniture of a hall: platform group number k of `groups` stands
## while k groups (from `after` on) are beaten. A tremor and dust announce it.

var _shown := -1
var _dust := 0.0
var _art: Node2D
var _boxes: Array = []


func _build() -> void:
	_art = _layer(3, _paint)
	_switch.call_deferred(true)


func _switch(quiet: bool) -> void:
	var ids: Array = place.groups
	var k := mini(MapGen.won_of(int(place.after), int(place.after) + ids.size()), ids.size() - 1)
	if k == _shown:
		return
	_shown = k
	for i in ids.size():
		get_tree().call_group("plats_%d" % ids[i], "show_all", i == k, quiet)
	if quiet:
		return
	_boxes.clear()
	for i: int in MapGen.current.groups:
		if MapGen.current.groups[i] == ids[k]:
			_boxes.append(MapGen.current.platforms[i])
	_dust = 1.0
	Sfx.play("explosion", 0.55)
	GameFeel.shake(7.0)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_switch(false)
	if _dust > 0.0:
		_dust = maxf(0.0, _dust - delta * 1.4)
		_art.queue_redraw()


func _paint(b: MeshBrush) -> void:
	if _dust <= 0.0:
		return
	for r: Rect2 in _boxes:
		var n := int(r.size.x / 36.0)
		for i in n:
			var at := Vector2(r.position.x + (i + 0.5) * r.size.x / n, r.end.y + 40.0 * (1.0 - _dust) + (i * 13) % 17)
			b.draw_circle(at, 17.0 * _dust, Color(0.75, 0.68, 0.72, 0.5 * _dust))
