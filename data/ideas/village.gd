extends MapBuilder
## Stage 1, "Das brennende Dorf": in through the front door, out through the
## chimney, over the roofs and down a hatch. What lies behind you burns.

const HIGH := 430.0      # from the street to the roofs


func lay() -> void:
	begin(460.0)
	var up := false
	for i in n:
		match i % 4:
			0:
				if up:
					_down()
					up = false
				if i > 0:
					_stairs(2, -1.0)
				field(620.0, "scatter" if i == 0 else "")
				_flat(140.0, "walk")
			1:
				_hall(true, i)
				up = true
			2:
				_roofs()
			3:
				_hall(false, i)
				up = false
	if up:
		_down()
	if story:
		_flat(160.0, "walk")
		_climb("fire_tower")
	end_right()


## A long house one crosses inside. `rise`: in at the door and up the chimney,
## otherwise in through the hatch and out at the door.
func _hall(rise: bool, i: int) -> void:
	var w := 1560.0
	var a := x
	var street := y if rise else y + HIGH
	var roof := street - HIGH
	var shaft := 280.0
	ground_at(a, a + w, street, {"skin": "boards"})
	room(a, roof + 60.0, a + w, street, "house")
	# The end with the way up or down has no roof.
	if rise:
		ground_at(a - 20.0, a + w - shaft, roof, {"skin": "tiles", "thick": 60.0})
		block(a, roof + 60.0, a + 26.0, street - 190.0, "wood")
		block(a + w - 26.0, roof, a + w, street + 10.0, "wood")
		mark(a + 60.0, street)
		arena(a + 660.0, street, 570.0, {"bare": true})
		mark(a + 660.0, street)
		mark(a + w - shaft - 30.0, street)
		climb_ledges(a + w - shaft + 10.0, a + w - 36.0, street, roof, "plank")
		mark(a + w + 60.0, roof)
		y = roof
	else:
		ground_at(a + shaft, a + w + 20.0, roof, {"skin": "tiles", "thick": 60.0})
		block(a, roof, a + 26.0, street + 10.0, "wood")
		block(a + w - 26.0, roof + 60.0, a + w, street - 190.0, "wood")
		plat(a + 40.0, roof + 150.0, 120.0, "plank")
		plat(a + 150.0, roof + 285.0, 120.0, "plank")
		mark(a - 40.0, roof)
		mark(a + 100.0, roof + 150.0)
		mark(a + 210.0, roof + 285.0)
		mark(a + shaft, street)
		arena(a + 900.0, street, 570.0, {"bare": true})
		mark(a + 900.0, street)
		mark(a + w - 60.0, street)
		y = street
	# A loft on one side, tables on the other.
	plat(a + 430.0, street - 142.0, 300.0, "plank")
	plat(a + 860.0, street - 142.0, 260.0, "plank")
	if rng.randf() < 0.5 or i == 1:
		stash(a + w - shaft - 90.0 if rise else a + shaft + 70.0, street)
	place("blaze", a, a + w, street, {"h": HIGH - 60.0, "after": i + 1, "dir": 1})
	x = a + w
	if not rise:
		_flat(200.0, "walk")


## A wave on the ridge, over an alley.
func _roofs() -> void:
	var a := x
	ground_at(a, a + 660.0, y, {"skin": "tiles"})
	ground_at(a + 860.0, a + 1520.0, y, {"skin": "tiles"})
	# The alley: a way up on both sides for whoever slips.
	ground_at(a + 660.0, a + 860.0, y + HIGH)
	for k in 3:
		plat(a + 664.0 + (112.0 if k % 2 == 0 else 0.0), y + HIGH - 112.0 * (k + 1), 80.0, "plank")
	mark(a + 80.0, y)
	mark(a + 600.0, y)
	plat(a + 650.0, y, 220.0, "plank")
	mark(a + 760.0, y)
	mark(a + 920.0, y)
	arena(a + 760.0, y, 640.0)
	fill("scatter", a + 130.0, a + 620.0, y)
	fill("storey", a + 900.0, a + 1390.0, y)
	if story:
		shard(a + 760.0, y - 420.0)
	x = a + 1520.0
	mark(x - 60.0, y)


## From the roofs back to the street.
func _down() -> void:
	ground_at(x, x + 160.0, y, {"skin": "tiles"})
	x += 160.0
	mark(x - 60.0, y)
	y += HIGH
	plat(x + 20.0, y - 280.0, 130.0, "plank")
	plat(x + 170.0, y - 140.0, 130.0, "plank")
	mark(x + 85.0, y - 280.0)
	mark(x + 235.0, y - 140.0)
	_flat(420.0, "walk")
