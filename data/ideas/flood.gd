extends MapBuilder
## Stage 7, "Die Flut im Turm": up through a flooded tower. With every wave won
## the water climbs one floor, and one swims up with it.

const RISE := 620.0
const W := 1560.0


func lay() -> void:
	begin(420.0)
	var a := x
	var base := y
	var top := base - RISE * n
	mark(a + 60.0, base)
	ground_at(a, a + W, base, {"skin": "stone"})
	for i in n:
		var fy := base - RISE * i
		var right := i % 2 == 0      # where the hole in the ceiling is
		room(a, fy - RISE, a + W, fy, "shaft" if i % 3 != 2 else "fort")
		var hole := 270.0
		var up := fy - RISE
		if right:
			ground_at(a, a + W - hole, up, {"skin": "stone", "thick": 70.0})
		else:
			ground_at(a + hole, a + W, up, {"skin": "stone", "thick": 70.0})
		# In the middle of the floor, clear of the hole one came up through.
		var c := a + W * 0.5 + (0.0 if i == 0 else hole * (0.5 if right else -0.5))
		arena(c, fy, 620.0, {"bare": true})
		mark(c, fy)
		fill(["storey", "scatter", "stack"][(i + (0 if story else rng.randi() % 3)) % 3], a + 300.0, a + W - 300.0, fy)
		var la := a + W - hole + 10.0 if right else a + 10.0
		mark(la + (-60.0 if right else 310.0), fy)
		climb_ledges(la, la + hole - 20.0, fy, up, "plank")
		mark(la + (-70.0 if right else 330.0), up)
		if i % 3 == 1:
			shard(a + W * 0.5, fy - 440.0)
	# Tower walls. The way out is on the right, at the top.
	block(a - 40.0, top - 700.0, a, base - 230.0, "stone")
	block(a + W, top, a + W + 90.0, base + 40.0, "stone")
	block(a - 40.0, top - 760.0, a + W + 90.0, top - 700.0, "stone")
	room(a, top - 700.0, a + W, top, "shaft")
	stash(a + W - 70.0 if (n - 1) % 2 == 1 else a + 70.0, base)
	place("rising_water", a, a + W, base, {"rise": RISE, "after": 0, "until": n, "extra": 0.0})
	y = top
	x = a + W
	mark(x + 45.0, y)
	ground_at(x, x + 90.0, y)
	x += 90.0
	_flat(260.0, "walk")
	end_right()
