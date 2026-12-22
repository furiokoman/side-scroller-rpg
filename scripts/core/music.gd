extends Node
## Autoload "Music": background music with crossfades.
##
## The tracks are pre-rendered OGG loops in res://assets/music/ (made by
## tools/music/generate_music.py), so nothing is synthesized at runtime and
## playing them costs about as much as one more sound effect.
##
##   Music.play_stage(GameState.stage)   # stage theme
##   Music.play_boss(GameState.stage)    # boss version of the stage theme
##   Music.play("title")
##   Music.stop()
##
## Follows Sfx.muted, and plays quieter while the game is paused (pause
## menu, skill tree).

const DIR := "res://assets/music/"
## One track per stage theme, same order as StageData.THEMES.
const STAGE_TRACKS := ["village", "harbor", "desert", "forest", "rift"]

## Music sits under the sound effects.
const VOLUME_DB := -9.0
const PAUSED_DUCK_DB := -9.0

var current := ""
var _players: Array[AudioStreamPlayer] = []
var _active := 0            # index of the player that is fading in / playing
var _fade_time := 1.0
var _level := [0.0, 0.0]    # linear volume of each player (0..1)
var _target := [0.0, 0.0]
var _duck := 1.0
var _streams := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		p.bus = "Music"
		add_child(p)
		_players.append(p)


static func stage_track(stage: int) -> String:
	return STAGE_TRACKS[(maxi(stage, 1) - 1) % STAGE_TRACKS.size()]


func play_stage(stage: int) -> void:
	play(stage_track(stage))


func play_boss(stage: int) -> void:
	play(stage_track(stage) + "_boss", 1.2)


## Crossfades to `track`. Does nothing if it is already playing, so a scene
## reload (retry, next stage with the same theme) doesn't restart the song.
func play(track: String, fade := 1.0) -> void:
	if track == current and _target[_active] > 0.0:
		return
	var stream := _load(track)
	if stream == null:
		return
	current = track
	_fade_time = maxf(fade, 0.05)
	_target[_active] = 0.0          # fade out what's playing
	_active = 1 - _active
	var p := _players[_active]
	p.stream = stream
	p.play()
	_level[_active] = 0.0
	_target[_active] = 1.0


func stop(fade := 1.0) -> void:
	current = ""
	_fade_time = maxf(fade, 0.05)
	_target[0] = 0.0
	_target[1] = 0.0


func _load(track: String) -> AudioStream:
	if _streams.has(track):
		return _streams[track]
	var path := DIR + track + ".ogg"
	if not ResourceLoader.exists(path):
		push_warning("Music: missing " + path)
		return null
	var s: AudioStream = load(path)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	_streams[track] = s
	return s


func _process(delta: float) -> void:
	# Real time, so slow motion / hitstop don't slow the fades down.
	var dt := delta / maxf(Engine.time_scale, 0.01)
	var paused := get_tree().paused and current != "title"
	_duck = move_toward(_duck, db_to_linear(PAUSED_DUCK_DB) if paused else 1.0, dt * 2.0)
	for i in 2:
		_level[i] = move_toward(_level[i], _target[i], dt / _fade_time)
		var p := _players[i]
		if _level[i] <= 0.0 and _target[i] <= 0.0:
			if p.playing:
				p.stop()
			continue
		var vol: float = _level[i] * _duck
		p.volume_db = -80.0 if Sfx.muted or vol <= 0.001 else VOLUME_DB + linear_to_db(vol)
