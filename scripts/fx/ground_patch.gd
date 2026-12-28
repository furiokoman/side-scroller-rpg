extends Node2D
## Something that stays on a spot for a while:
##   ember   : burning trail, hurts enemies standing in it (Glutspur)
##   blossom : heals the player who picks it up (Samen)
##   roots   : roots breaking out of the ground (looks only, see
##             skills_forms.gd for what they do)
## player == null: drawn only (partner's screen).

var player                   # owner; null = drawn only
var style := "ember"
var width := 60.0
var lifetime := 2.5
var damage := 0.0            # ember: per tick
var heal_share := 0.0        # blossom: share of max HP

const TICK := 0.4

var _t := 0.0
var _tick := 0.0


func _ready() -> void:
	z_index = 5


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	if _t >= lifetime:
		queue_free()
		return
	queue_redraw()
	if not is_instance_valid(player):
		return
	if style == "blossom" and _t > 0.3 and player.is_alive() and player.hurtbox().grow(14.0).has_point(global_position + Vector2(0, -12)):
		player.heal(player.stats.max_hp * heal_share)
		GameFeel.hit_spark(global_position + Vector2(0, -16), 0.0, Color(0.7, 1.0, 0.5), 1.0)
		queue_free()
	elif style == "ember":
		_tick -= delta
		if _tick <= 0.0:
			_tick = TICK
			var area := Rect2(global_position + Vector2(-width * 0.5 - 10.0, -60), Vector2(width + 20.0, 70))
			for e in player.skills.alive_enemies():
				if area.intersects(e.hurtbox_rect()):
					player.deal_damage(e, damage, Vector2.ZERO, "skill", false, "fire")


func _draw() -> void:
	var fade := clampf((lifetime - _t) / 0.4, 0.0, 1.0)
	match style:
		"ember":
			Ink.line(self, Vector2(-width * 0.5, 0), Vector2(width * 0.5, 0), Color(1.0, 0.45, 0.12, 0.5 * fade), 6.0)
			for i in int(width / 14.0) + 1:
				var x := -width * 0.5 + i * 14.0
				var h := 10.0 + 9.0 * absf(sin(_t * 7.0 + i * 1.9))
				Ink.poly(self, PackedVector2Array([Vector2(x - 6, 0), Vector2(x + 1.5, -h * fade), Vector2(x + 7, 0)]), Color(1.0, 0.5 + 0.2 * sin(i * 2.3), 0.15, 0.8 * fade))
		"blossom":
			var grow := minf(_t * 3.0, 1.0)
			Ink.line(self, Vector2.ZERO, Vector2(0, -14.0 * grow), Color(0.4, 0.75, 0.3, fade), 3.0)
			for i in 5:
				var a := i * TAU / 5.0 + sin(_t * 1.5) * 0.2
				Ink.disc(self, Vector2(0, -16.0 * grow) + Vector2.from_angle(a) * 5.0 * grow, 4.0 * grow, Color(0.75, 1.0, 0.6, fade))
			Ink.disc(self, Vector2(0, -16.0 * grow), 3.0 * grow, Color(1.0, 0.95, 0.5, fade))
		"roots":
			var up := sin(clampf(_t / lifetime, 0.0, 1.0) * PI)
			for i in 5:
				var x := (i - 2) * width * 0.2
				var top := Vector2(x * 0.4 + sin(i * 2.1) * 8.0, -(38.0 + 10.0 * sin(i * 1.7)) * up)
				draw_polyline(PackedVector2Array([Vector2(x, 2), Vector2(x * 1.25, top.y * 0.5), top]), Color(0.5, 0.8, 0.35, 0.95 * fade), 5.0)
