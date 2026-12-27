extends MapBuilder
## Stage 18, "Die Schwarze Sonne": when it opens its eye there is no place in
## the open. From shade to shade, and on the wide field a cloth that wanders.


func lay() -> void:
	mechanic = ""
	begin(420.0)
	var from := x - 420.0
	var forked := false
	for i in n:
		var look := (i + (0 if story else rng.randi() % 4)) % 4
		if story and i == 1:
			_fork(0)
			forked = true
		else:
			match look:
				0: _canopies()
				1: _colonnade()
				2: _dunes()
				3: _canopies()
		var a := x
		var half: float = [700.0, 640.0, 680.0][i % 3]
		_flat(half * 2.0, "arena")
		arena(a + half, y, half, {"bare": true})
		match i % 4:
			0: fill("storey", a + 140.0, x - 140.0, y)
			1:   # a cloth that wanders over the open field
				movers.append({"rect": Rect2(a + 150.0, y - 270.0, 330.0, 24.0), "travel": Vector2(half * 2.0 - 630.0, 0.0), "period": 15.0, "phase": 0.0, "look": "shade"})
				plat(a + 110.0, y - 140.0, 170.0, "shade")
				plat(x - 280.0, y - 140.0, 170.0, "shade")
			2: fill("stack", a + 140.0, x - 140.0, y)
			3:
				for k in 3:
					plat(a + 170.0 + k * (half * 2.0 - 550.0) * 0.5, y - 145.0 - 40.0 * (k % 2), 210.0, "shade")
		if i % 3 == 1:
			shard(a + half, y - 440.0)
		if i == n - 1 and not forked:
			stash(x - 90.0, y)
	_flat(240.0, "walk")
	place("black_sun", from, x, y)
	end_right()


## Cloths on poles, a dash apart.
func _canopies() -> void:
	_flat(120.0, "bare")
	for k in 3:
		_flat(290.0, "bare")
		plat(x - 250.0, y - 150.0 - 30.0 * (k % 2), 210.0, "shade")
		if k == 1:
			_flat(170.0, "bare")
	_flat(160.0, "bare")


## A roofed walk with holes in the roof.
func _colonnade() -> void:
	_flat(100.0, "bare")
	var a := x
	_flat(1180.0, "bare")
	for k in 3:
		room(a + 400.0 * k, y - 330.0, a + 400.0 * k + 300.0, y, "temple")
		block(a + 400.0 * k - 20.0, y - 400.0, a + 400.0 * k + 320.0, y - 330.0, "stone")
	_flat(100.0, "bare")


## Up and down, shade only in the hollows.
func _dunes() -> void:
	var up := _dir(192.0)
	_flat(160.0, "bare")
	_stairs(2, up)
	_flat(260.0, "bare")
	plat(x - 240.0, y - 150.0, 220.0, "shade")
	_stairs(2, -up)
	_flat(260.0, "bare")
	plat(x - 240.0, y - 150.0, 220.0, "shade")
