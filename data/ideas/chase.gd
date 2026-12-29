extends MapBuilder
## Stage 6, "Die Maske": the wrong way round, from right to left, with the
## mask right behind. Between the fights one runs; standing still is no option.


func lay() -> void:
	begin(520.0)
	for i in n:
		var from := x
		match (i + (0 if story else rng.randi() % 4)) % 4:
			0: _hurdles()
			1: _broken()
			2: _roofs()
			3: _passage()
		place("chaser", from - 420.0, x + 200.0, y, {"after": i, "until": i + 1, "way": path.slice(-1), "dir": 1})
		field([620.0, 560.0, 700.0][i % 3], "", {"bare": i % 2 == 0, "tight": true})
		_flat(120.0, "walk")
	end_right()
	if story:
		mirror()


## Walls and carts in the way.
func _hurdles() -> void:
	var a := x
	_flat(1500.0, "run")
	for k in 5:
		var h: float = [70.0, 105.0, 130.0, 80.0, 105.0][k]
		var px := a + 190.0 + 270.0 * k
		block(px, y - h, px + [60.0, 90.0, 50.0, 140.0, 60.0][k], y, "wood")
	path.resize(path.size() - 3)
	mark(a + 60.0, y)
	for k in 5:
		mark(a + 190.0 + 270.0 * k + 25.0, y - [70.0, 105.0, 130.0, 80.0, 105.0][k])
		mark(a + 190.0 + 270.0 * k + 200.0, y)
	shard(a + 780.0, y - 330.0)


## The street has fallen in, only beams are left.
func _broken() -> void:
	var w := 1450.0
	var a := x
	var px := a + 70.0
	var k := 0
	while px < a + w - 90.0:
		var pw: float = [150.0, 110.0, 190.0, 120.0][k % 4]
		var py: float = y + [0.0, -40.0, 20.0, -70.0][k % 4]
		platforms.append(Rect2(px, py, pw, 20.0))
		kinds.append("crumble_plank" if k % 2 == 1 else "plank")
		mark(px + pw * 0.5, py)
		px += pw + 105.0
		k += 1
	x += w
	pieces.append({"kind": "pit", "x0": a, "x1": x, "y": y})
	_flat(160.0, "run")


## Up and down over the roofs.
func _roofs() -> void:
	var up := [126.0, 250.0, 180.0, 300.0, 170.0]
	for k in up.size():
		var w: float = [240.0, 280.0, 220.0, 260.0, 240.0][k]
		ground_at(x, x + w, y - up[k], {"skin": "tiles"})
		mark(x + 40.0, y - up[k])
		mark(x + w - 40.0, y - up[k])
		x += w
		if k == 2:
			pool(x, x + 170.0, y, "dark", 260.0)
			x += 170.0
	_flat(220.0, "run")


## Through a cellar, ducking under the beams.
func _passage() -> void:
	var a := x
	var w := 1500.0
	ground_at(a, a + w, y, {"skin": "stone"})
	room(a, y - 330.0, a + w, y, "house")
	block(a, y - 760.0, a + w, y - 330.0, "stone")
	mark(a + 40.0, y)
	for k in 4:
		var px := a + 230.0 + 320.0 * k
		if k % 2 == 0:
			block(px, y - 330.0, px + 60.0, y - 120.0, "wood")
		else:
			block(px, y - 105.0, px + 60.0, y, "wood")
			mark(px + 30.0, y - 105.0)
		mark(px + 170.0, y)
	stash(a + 1420.0, y)
	x += w
	_flat(160.0, "run")
