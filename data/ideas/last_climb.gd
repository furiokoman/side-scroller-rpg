extends MapBuilder
## Stage 20, "Der letzte Aufstieg": up the mountain of all five regions. On
## every terrace a watchfire waits to burn again; from the top one sees them all.


func lay() -> void:
	begin(420.0)
	var order := [0, 1, 2, 3, 4]
	for i in n:
		var region: int = order[i % 5]
		var from := x
		var keep := kit
		var keep_m := mechanic
		kit = MapGen.KITS[region]
		mechanic = ""
		_flat(120.0, "bare")
		_ascend(region if story else (region + rng.randi() % 5) % 5)
		var a := x
		var half: float = [600.0, 660.0, 640.0, 600.0, 700.0][i % 5]
		_flat(half * 2.0, "arena")
		arena(a + half, y, half, {"bare": true})
		fill(["storey", "stack", "stairs", "scatter", "storey"][i % 5], a + 130.0, x - 130.0, y)
		_flat(280.0, "bare")
		place("beacon", x - 210.0, x - 50.0, y, {"after": i + 1, "mark": region})
		areas.append({"x0": from, "x1": x, "region": region})
		if i % 3 == 1:
			shard(a + half, y - 440.0)
		if i == mini(1, n - 1):
			stash(from + 70.0, areas_floor(from))
		kit = keep
		mechanic = keep_m
	_flat(240.0, "walk")
	end_right()


func areas_floor(px: float) -> float:
	for g: Dictionary in ground:
		if px >= g.x0 and px < g.x1:
			return g.y
	return y


## A different way up in every region, about 380 high.
func _ascend(region: int) -> void:
	var a := x
	match region:
		0:   # over the roofs of a burning street
			_flat(760.0, "bare")
			for k in 2:
				plat(a + 60.0 + 240.0 * k, y - 125.0 * (k + 1), 220.0, "tower")
				mark(a + 170.0 + 240.0 * k, y - 125.0 * (k + 1))
			plat(a + 540.0, y - 330.0, 170.0, "tower")
			mark(a + 625.0, y - 330.0)
			y -= 380.0
		1:   # cranes over deep water
			pool(a, a + 900.0, y + 110.0, "water", 300.0)
			plat(a + 60.0, y - 20.0, 150.0, "plank")
			mark(a + 135.0, y - 20.0)
			plat(a + 260.0, y - 130.0, 150.0, "plank")
			mark(a + 335.0, y - 130.0)
			movers.append({"rect": Rect2(a + 460.0, y - 180.0, 160.0, 22.0), "travel": Vector2(0.0, -130.0), "period": 5.0, "phase": 0.0})
			mark(a + 540.0, y - 200.0)
			plat(a + 680.0, y - 350.0, 160.0, "plank")
			mark(a + 760.0, y - 350.0)
			x = a + 900.0
			y -= 380.0
		2:   # the great stair
			_flat(80.0, "bare")
			_stairs(6, -1.0)
		3:   # inside a hollow trunk
			_flat(360.0, "bare")
			climb_ledges(x - 330.0, x - 20.0, y, y - 380.0, "branch")
			y -= 380.0
		4:   # islands that lead into the sky
			pool(a, a + 1000.0, y + 110.0, "void", 300.0)
			for k in 5:
				plat(a + 40.0 + 195.0 * k, y - 20.0 - 78.0 * k, 140.0, "island")
				mark(a + 110.0 + 195.0 * k, y - 20.0 - 78.0 * k)
			x = a + 1000.0
			y -= 380.0
