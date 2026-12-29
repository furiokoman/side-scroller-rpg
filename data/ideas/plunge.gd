extends MapBuilder
## Stage 5, "Der Sturz": one fights on slabs of rock that hang in the rift.
## When a wave is won the slab breaks, and down one goes to the next.

const DROP := 1050.0
const HALF := 660.0


func lay() -> void:
	must = true
	weather = "wind" if story else ""
	turns = false
	var c := x + HALF + 460.0
	begin(460.0)
	var from := x
	var top := y
	for i in n:
		var gy := top + DROP * i
		var forms := ["flat", "stairs", "split", "bowl"]
		var form: String = forms[(i + (0 if story else rng.randi() % 4)) % 4]
		var a := c - HALF
		var b := c + HALF
		var own := {"own": true, "look": "slab", "n": i, "thick": 110.0}
		var first := platforms.size()
		match form:
			"flat":
				ground_at(a, b, gy, own)
			"stairs":
				ground_at(a, c - 220.0, gy, own)
				ground_at(c - 220.0, c + 220.0, gy - 66.0, own)
				ground_at(c + 220.0, b, gy, own)
			"split":
				ground_at(a, c - 90.0, gy, own)
				ground_at(c + 90.0, b, gy, own)
				plat(c - 110.0, gy, 220.0, "plank")
			"bowl":
				ground_at(a, c - 200.0, gy - 66.0, own)
				ground_at(c - 200.0, c + 200.0, gy, own)
				ground_at(c + 200.0, b, gy - 66.0, own)
		if i == 0:
			mark(a + 60.0, gy - (66.0 if form == "bowl" else 0.0))
		arena(c, gy, HALF - 20.0, {"bare": true})
		mark(c, gy - (66.0 if form == "stairs" else 0.0))
		fill(["scatter", "stack", "storey"][i % 3], a + 120.0, b - 120.0, gy - (66.0 if form == "bowl" else 0.0))
		place("shatter", a, b, gy, {"after": i + 1, "slab": i, "groups": [i + 1]})
		bundle(i + 1, first)
		if i > 0:
			shard(c + (300.0 if i % 2 == 0 else -300.0), gy - 560.0)
	var low := top + DROP * n
	# The shaft. On the left it begins below the first ledge.
	block(from - 170.0, top + 900.0, from, low + 700.0)
	block(c + HALF, top - 1400.0, c + HALF + 170.0, low - 420.0)
	y = low
	x = from
	ground_at(x, c + HALF + 170.0, y)
	stash(from + 70.0, y)
	mark(c, y)
	x = c + HALF + 170.0
	mark(x - 60.0, y)
	_flat(300.0, "walk")
	if story:
		_rift_fall()
	end_right()
