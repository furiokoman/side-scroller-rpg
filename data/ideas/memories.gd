extends MapBuilder
## Stage 14, "Die Erinnerungen": every stretch is a place from the way so far,
## torn out and hung into the dark. In the middle of a fight it remembers
## another day, and what one stands on is somewhere else.


func lay() -> void:
	var home := MapGen.region(stage)
	begin(360.0)
	for i in n:
		_flat(120.0, "bare")
		_gap()
		var region := (home + 1 + i) % 5
		var from := x
		var half: float = [660.0, 600.0, 700.0][i % 3]
		var keep := kit
		kit = MapGen.KITS[region]
		var keep_m := mechanic
		mechanic = ""
		_flat(110.0, "bare")
		var a := x
		match i % 3:
			1:   # a step in the ground
				ground_at(a, a + half, y)
				ground_at(a + half, a + half * 2.0, y - 64.0)
				mark(a + 60.0, y)
				mark(a + half, y - 64.0)
				mark(a + half * 2.0 - 60.0, y - 64.0)
				x = a + half * 2.0
			_:
				_flat(half * 2.0, "bare")
		arena(a + half, y, half, {"bare": true})
		# Then and now
		var ids := []
		for k in 2:
			var first := platforms.size()
			fill([["storey", "scatter"], ["stack", "storey"], ["scatter", "stairs"]][(i + (0 if story else rng.randi() % 3)) % 3][k], a + 120.0, a + half * 2.0 - 120.0, y - (64.0 if i % 3 == 1 else 0.0))
			bundle(i * 2 + k + 1, first)
			ids.append(i * 2 + k + 1)
		if i % 3 == 1:
			y -= 64.0
		_flat(110.0, "bare")
		place("flicker", from, x, y, {"after": i, "until": i + 1, "groups": ids})
		areas.append({"x0": from - 40.0, "x1": x + 40.0, "region": region})
		if i % 3 == 0:
			shard(a + half, y - 430.0)
		if i == mini(1, n - 1):
			stash(x - 60.0, y)
		kit = keep
		mechanic = keep_m
	_gap()
	_flat(200.0, "walk")
	end_right()


## Nothing between two memories but a few splinters.
func _gap() -> void:
	var w := 430.0
	pool(x, x + w, y + 90.0, "void", 300.0)
	plat(x + 80.0, y - 10.0, 90.0, "island")
	plat(x + 262.0, y - 46.0, 90.0, "island")
	mark(x + 125.0, y - 10.0)
	mark(x + 307.0, y - 46.0)
	x += w
