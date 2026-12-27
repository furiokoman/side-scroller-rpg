extends MapBuilder
## Stage 19, "Der Wald, der vergisst": the ground is only there while one is
## near it. Ahead it grows out of the dark, behind it is forgotten; fireflies
## know the way.


func lay() -> void:
	begin(420.0)
	var from := x
	for i in n:
		if story and i == 2:
			_flat(160.0, "bare")
			_climb("giant_tree")
		else:
			match (i + (0 if story else rng.randi() % 3)) % 3:
				0: _trail(i)
				1: _crossroads(i)
				2: _trail(i)
		var a := x
		var half: float = [640.0, 700.0, 590.0][i % 3]
		_flat(half * 2.0, "arena")
		arena(a + half, y, half, {"bare": true})
		# Branches over the clearing that come and go as well
		var steps := []
		for k in 5:
			steps.append(Rect2(a + 130.0 + k * (half * 2.0 - 450.0) * 0.25, y - (135.0 if k % 2 == 0 else 255.0), 190.0, 24.0))
		place("vanishing", a, x, y, {"steps": steps, "trail": []})
		if i % 2 == 1:
			zones.append({"kind": "dark", "x0": a - 60.0, "x1": x + 60.0, "y": y})
	_flat(200.0, "walk")
	end_right()


## Roots and stones over nothing.
func _trail(i: int) -> void:
	_flat(200.0, "bare")
	var a := x
	var count := 7
	var steps := []
	var trail := []
	var py := y
	for k in count:
		var px := a + 40.0 + 195.0 * k
		var goal: float = y + [-20.0, -90.0, -150.0, -90.0, -10.0, -80.0, -20.0][k]
		py = goal
		steps.append(Rect2(px, py, 135.0, 24.0))
		trail.append(Vector2(px + 67.0, py - 60.0))
		mark(px + 67.0, py)
	x = a + 40.0 + 195.0 * count
	pool(a, x, y + 130.0, "void", 300.0)
	place("vanishing", a, x, y, {"steps": steps, "trail": trail})
	if i % 2 == 0:
		shard(a + 40.0 + 195.0 * 3 + 67.0, y - 400.0)
	else:
		object("vine", a + 235.0, y, "vine")
	_flat(180.0, "bare")


## Two ways: the fireflies take the right one, the other one ends at a chest.
func _crossroads(i: int) -> void:
	_flat(240.0, "bare")
	var a := x
	var steps := []
	var trail := []
	var up := i % 2 == 1
	for k in 6:
		var px := a + 40.0 + 200.0 * k
		var k2 := sin(PI * minf(1.0, (k + 0.6) / 5.0))
		var high := y - 40.0 - 230.0 * k2
		var low := y + 10.0 + 60.0 * k2
		var good := high if up else low
		steps.append(Rect2(px, good, 140.0, 24.0))
		trail.append(Vector2(px + 70.0, good - 60.0))
		mark(px + 70.0, good)
		if k > 0 and k < 4:
			steps.append(Rect2(px, low if up else high, 140.0, 24.0))
			if k == 3 and i < 5:
				stash(px + 70.0, low if up else high)
	x = a + 40.0 + 200.0 * 6
	pool(a, x, y + 160.0, "void", 300.0)
	place("vanishing", a, x, y, {"steps": steps, "trail": trail})
	_flat(200.0, "bare")
