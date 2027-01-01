extends "res://scripts/enemies/enemy.gd"
## Maskenkrieger of the photo test piece: behaviour of the real game, look
## made of rendered pictures.

const Figure := preload("res://foto/figure.gd")
const Corpse := preload("res://foto/corpse.gd")

static var fig: Figure
const STRIDE := 78.0
const RUN_STRIDE := 150.0
var _walk := randf()
var _tone := randf_range(0.82, 1.0)


func _ready() -> void:
	if fig == null:
		fig = Figure.new("foe")
		fig.gain = 1.35
	super()
	var s: Node2D = preload("res://foto/shade.gd").new()
	s.who = self
	s.wide = 1.1
	add_child(s)
	died.connect(_leave_body)


func _physics_process(delta: float) -> void:
	super(delta)
	_walk += absf(velocity.x) * delta / (RUN_STRIDE if absf(velocity.x) > 95.0 else STRIDE)


func _leave_body(_e: Enemy) -> void:
	var c: Node2D = Corpse.new()
	c.position = position
	c.fig = fig
	c.flip = facing < 0.0
	c.tone = _tone
	c.slide = velocity.x
	get_parent().add_child(c)
	visible = false


func _draw() -> void:
	var col := Color(_tone, _tone, _tone)
	if _flash > 0.0 and not Settings.reduce_flashes:
		col = Color(1.9, 1.7, 1.6)
	var flip := facing < 0.0
	match ai:
		AI.DEAD:
			return
		AI.WINDUP:
			fig.draw(self, "windup", _t / data.windup, flip, col)
		AI.ATTACK:
			fig.draw(self, "attack", _t / (data.active + data.recover), flip, col)
		AI.RECOVER:
			fig.draw(self, "attack", (data.active + _t) / (data.active + data.recover), flip, col)
		AI.HURT:
			fig.draw(self, "hurt", _t / 0.3, flip, col)
		_:
			if absf(velocity.x) > 95.0:
				fig.draw(self, "run", _walk, flip, col, true)
			elif absf(velocity.x) > 12.0:
				fig.draw(self, "walk", _walk, flip, col, true)
			else:
				fig.draw(self, "idle", _anim * 0.5, flip, col, true)
	if _hp_bar > 0.0:
		var a := clampf(_hp_bar, 0.0, 1.0)
		draw_rect(Rect2(-25, -108, 50, 3), Color(0, 0, 0, 0.55 * a))
		draw_rect(Rect2(-25, -108, 50.0 * clampf(hp / max_hp, 0.0, 1.0), 3), Color(0.85, 0.22, 0.12, a))
