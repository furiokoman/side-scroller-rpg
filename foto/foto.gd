extends Node2D
## Test piece "photo look": a short stretch of stage 1 with the player, the
## Maskenkrieger and the Leerenschnitt. Movement, combat and enemies are the
## ones of the real game; menus, skill tree and everything else stay out.
## How the pictures are made: tools/foto/README.md.

const PlayerScene := preload("res://scenes/player.tscn")
const FotoPlayer := preload("res://foto/foto_player.gd")
const FotoEnemy := preload("res://foto/foto_enemy.gd")
const Cam := preload("res://foto/camera.gd")
const Backdrop := preload("res://foto/backdrop.gd")
const Air := preload("res://foto/air.gd")
const Fx := preload("res://foto/fx.gd")
const Hud := preload("res://foto/foto_hud.gd")

const LENGTH := 3600.0
## Ledges one can stand on, painted into the picture of the ruins.
const LEDGES: Array = preload("res://foto/art/layers.gd").LEDGES
## x of every group and how many stand there.
const GROUPS := [[1250.0, 1], [1950.0, 2], [2600.0, 3], [3180.0, 3]]
const USED := ["move_left", "move_right", "jump", "fly_down", "dash", "attack", "guard", "skill_1"]

var player: Node2D
var camera: Camera2D
var hud: CanvasLayer
var left := 0
var done := false
var _foes: Array = []


func _ready() -> void:
	Engine.time_scale = 1.0
	GameState.show_title = false
	GameState.stage = 1
	GameState.style = "sword"
	if GameState.difficulty == "":
		GameState.difficulty = "normal"
	if not GameState.has_skill("getsuga"):
		GameState.skills.append("getsuga")
	for a: String in GameInput.keys:
		if not a in USED:
			InputMap.action_erase_events(a)
	_set_map()
	var back := Backdrop.new()
	add_child(back)
	player = PlayerScene.instantiate()
	player.set_script(FotoPlayer)
	player.position = Vector2(330, 0)
	add_child(player)
	camera = Cam.new()
	camera.target = player
	camera.limit_left = 0
	camera.limit_right = int(LENGTH)
	add_child(camera)
	camera.make_current()
	back.camera = camera
	GameFeel.camera = camera
	add_child(Fx.new())
	var shots := Node2D.new()
	shots.z_index = 20
	add_child(shots)
	GameFeel.fx_root = shots
	var air := Air.new()
	air.camera = camera
	add_child(air)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	player.died.connect(func() -> void:
		await get_tree().create_timer(1.6).timeout
		hud.end(false))
	for g: Array in GROUPS:
		for i: int in g[1]:
			_foe(float(g[0]) + (i - (g[1] - 1) * 0.5) * 92.0)
	camera.snap()
	Music.play_stage(1)


func _set_map() -> void:
	var m := {"layered": true, "kinds": [], "mechanic": "", "free": [], "groups": {}, "start": Vector2(330, 0), "length": LENGTH, "bottom": 900.0, "boss_at": 99999.0}
	for key: String in MapBuilder.LISTS:
		if not m.has(key):
			m[key] = []
	m.ground = [{"x0": 0.0, "x1": LENGTH, "y": 0.0}]
	_solid(Rect2(0, 0, LENGTH, 400))
	_solid(Rect2(-100, -2000, 130, 2400))
	_solid(Rect2(LENGTH - 30, -2000, 130, 2400))
	for l: Array in LEDGES:
		var r := Rect2(l[0], l[1], l[2], 14.0)
		m.platforms.append(r)
		m.kinds.append("plat")
		_solid(r, true)
	for x in range(100, int(LENGTH), 300):
		m.path.append(Vector2(x, 0))
	MapGen.current = m
	MapGen.eye_y = -40.0


func _solid(r: Rect2, one_way := false) -> void:
	var b := StaticBody2D.new()
	var s := CollisionShape2D.new()
	var q := RectangleShape2D.new()
	q.size = r.size
	s.shape = q
	s.position = r.get_center()
	s.one_way_collision = one_way
	b.add_child(s)
	add_child(b)


func _foe(x: float) -> void:
	var e: Enemy = FotoEnemy.new()
	e.setup("grunt", 1.0)
	e.position = Vector2(x, 0)
	e.awake = false
	e.home = e.position
	e.stroll = 26.0
	e.way = MapGen.way_index(e.position)
	e.facing = -1.0
	e._spawn_t = e.SPAWN_TIME
	e._anim = randf() * 10.0
	e.z_index = 5
	e.died.connect(_on_foe_died)
	add_child(e)
	_foes.append(e)
	left += 1


func _on_foe_died(e: Enemy) -> void:
	_foes.erase(e)
	left -= 1
	if left == 0 and not done:
		done = true
		await get_tree().create_timer(2.2).timeout
		hud.end(true)


func _physics_process(_delta: float) -> void:
	MapGen.eye_y = -40.0
	for e: Enemy in _foes:
		if not e.awake and absf(e.position.x - player.position.x) < 430.0:
			e.wake(true)


func again() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
