extends MapBuilder
## Stage 8, "Unter dem Sand": down into the caves below the dunes. The tunnels
## are filled with sand one has to dig through, and something digs along.

const CAVE := 470.0

var _top := 0.0


func lay() -> void:
	begin(560.0)
	var top := y
	_top = y
	# The way down: a hole in the dune.
	_drop(300.0, true)
	_drop(300.0, true)
	for i in n:
		_tunnel(i)
		var half: float = [640.0, 560.0, 700.0][i % 3]
		var a := x
		var w := half * 2.0 + 120.0
		ground_at(a, a + w, y)
		room(a, y - CAVE, a + w, y, "cave")
		block(a, _top, a + w, y - CAVE)
		mark(a + 60.0, y)
		mark(a + w * 0.5, y)
		mark(a + w - 60.0, y)
		arena(a + w * 0.5, y, half, {"bare": i % 2 == 0})
		fill(["scatter", "stairs", "storey", "stack"][(i + (0 if story else rng.randi() % 4)) % 4], a + 150.0, a + w - 150.0, y)
		zones.append({"kind": "sand", "x0": a + w * 0.5 - 170.0, "x1": a + w * 0.5 + 170.0, "y": y})
		place("worm", a + 40.0, a + w - 40.0, y, {"after": i, "until": i + 1})
		x = a + w
		if i % 3 == 1:
			shard(a + w * 0.5, y - 440.0)
		# The next cave lies higher or lower.
		if i < n - 1:
			if i % 2 == 0:
				_drop(260.0)
			else:
				_rise(260.0)
	_tunnel(n)
	while y - top > 330.0:
		_rise(300.0)
	_rise(maxf(y - top, 60.0))
	_flat(260.0, "walk")
	end_right()


## A shaft one lets oneself fall into.
func _drop(h: float, open := false) -> void:
	var a := x
	y += h
	ground_at(a, a + 280.0, y)
	if open:
		room(a, _top + 60.0, a + 280.0, y, "cave")
	else:
		room(a, y - h - 330.0, a + 320.0, y, "cave")
		block(a, _top, a + 320.0, y - h - 330.0)
	block(a + 280.0, _top, a + 320.0, y - 200.0)
	mark(a + 140.0, y)
	plat(a + 10.0, y - h * 0.5, 110.0)
	x = a + 280.0
	ground_at(x, x + 40.0, y)
	x += 40.0


func _rise(h: float) -> void:
	var a := x
	ground_at(a, a + 320.0, y)
	mark(a + 40.0, y)
	climb_ledges(a + 20.0, a + 300.0, y, y - h)
	if y - h - 330.0 > _top + 20.0:
		room(a, y - h - 330.0, a + 380.0, y, "cave")
		block(a, _top, a + 380.0, y - h - 330.0)
	else:
		room(a, _top + 70.0, a + 320.0, y, "cave")
		block(a - 40.0, _top, a, y - 230.0)
	y -= h
	x = a + 320.0
	ground_at(x, x + 60.0, y)
	mark(x + 40.0, y)
	x += 60.0


## Blocks of sand from the floor to the ceiling, three rows deep.
func _tunnel(i: int) -> void:
	var a := x
	var w := 680.0
	ground_at(a, a + w, y)
	room(a, y - 230.0, a + w, y, "cave")
	block(a, _top, a + w, y - 230.0)
	mark(a + 40.0, y)
	for c in 5:
		for r in 3:
			if (c + r + i) % 5 == 3:
				continue
			object("sand_block", a + 170.0 + 76.0 * c, y - 76.0 * r, "")
	if i == mini(1, n - 1):
		stash(a + 610.0, y)
	x = a + w
	mark(x - 40.0, y)
