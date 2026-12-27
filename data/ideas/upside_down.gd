extends MapBuilder
## Stage 16, "Kopfüber": a street that hangs from the sky. Gates turn the
## world over: ground above, stars below, and whoever slips falls upward.


func lay() -> void:
	begin(460.0)
	var over := false
	var from := 0.0
	for i in n + 1:
		# A gate, and the world is the other way up.
		object("turn_gate", x - 60.0, y)
		if over:
			place("upside", from, x - 60.0, y)
		from = x - 60.0
		over = not over
		if i == n:
			break
		_flat(180.0, "bare")
		match i % 4:
			0: _roofs()
			1: _shaft_of_lanterns()
			2: _stairs(3, _dir(200.0))
			3: _roofs()
		var half: float = [640.0, 700.0, 580.0][i % 3]
		field(half, ["storey", "scatter", "stairs", "stack"][(i + (0 if story else rng.randi() % 4)) % 4])
		_flat(200.0, "bare")
		if i == 1 or n == 1:
			stash(x - 150.0, y)
		if i % 3 == 0:
			shard(x - 200.0 - half, y - 430.0)
	if over:
		# An even number of gates: the boss stands the right way up.
		place("upside", from, x + 230.0, y)
		_flat(290.0, "bare")
		object("turn_gate", x - 60.0, y)
	_flat(200.0, "walk")
	end_right()


## Roofs over nothing.
func _roofs() -> void:
	var a := x
	var w := 900.0
	pool(a, a + w, y + 120.0, "void", 300.0)
	var h := [0.0, -84.0, -24.0, -100.0]
	for k in 4:
		var px := a + 50.0 + 215.0 * k
		plat(px, y + h[k], 150.0, "tower")
		mark(px + 75.0, y + h[k])
	x = a + w


## A lift that goes up and down between two edges.
func _shaft_of_lanterns() -> void:
	var a := x
	var w := 640.0
	pool(a, a + w, y + 120.0, "void", 300.0)
	plat(a + 50.0, y - 10.0, 130.0, "plank")
	mark(a + 115.0, y - 10.0)
	movers.append({"rect": Rect2(a + 245.0, y + 10.0, 150.0, 24.0), "travel": Vector2(0.0, -110.0), "period": 5.0, "phase": 0.0})
	mark(a + 320.0, y)
	plat(a + 460.0, y - 50.0, 130.0, "plank")
	mark(a + 525.0, y - 50.0)
	x = a + w
