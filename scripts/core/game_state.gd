extends Node
## Autoload "GameState": data that survives scene reloads (current stage,
## and later the player's level/build across stages).

var stage := 1


func enemy_mult() -> float:
	return 1.0 + EnemyData.STAGE_SCALING * (stage - 1)


func reset() -> void:
	stage = 1
