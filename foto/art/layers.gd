extends RefCounted
## Written by tools/foto/layers.py: the pictures of the landscape, far to near.
const LAYERS := [
	{"files": ["sky.webp"], "speed": 0.04, "scale": 0.82, "x": -590.0, "y": -494.8, "z": -100},
	{"files": ["far_0.webp", "far_1.webp"], "speed": 0.14, "scale": 0.4, "x": -620.0, "y": -374.0, "z": -90},
	{"files": ["mid_0.webp", "mid_1.webp", "mid_2.webp"], "speed": 0.33, "scale": 0.4, "x": -620.0, "y": -404.0, "z": -80},
	{"files": ["main_0.webp", "main_1.webp", "main_2.webp", "main_3.webp"], "speed": 1.0, "scale": 0.49, "x": -196.0, "y": -421.4, "z": -50},
]
## Ledges one can stand on: x, y, width.
const LEDGES := [[900.0, -120.0, 230.0], [1480.0, -150.0, 320.0], [2350.0, -130.0, 270.0]]
## Where it burns: x, y, width of the flames.
const FIRES := [[485.0, -20.0, 58.0], [1004.0, -26.0, 50.0], [1539.0, -18.0, 64.0], [1970.0, -22.0, 46.0], [2818.0, -24.0, 60.0], [3283.0, -20.0, 54.0]]
