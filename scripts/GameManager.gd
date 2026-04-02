extends Node

## Game state management singleton.
## Autoloaded as "GameManager" in Project Settings → AutoLoad.

enum FishType { SMALL, MEDIUM, LARGE, RARE }

enum GameState {
	MENU,
	IDLE,
	CASTING,
	WAITING,
	BITE,
	REELING,
	GAME_OVER,
}

var score: int = 0
var high_score: int = 0
var time_remaining: float = 60.0
var game_duration: float = 60.0
var current_state: GameState = GameState.MENU
var is_active: bool = false
var fish_caught: int = 0

signal score_changed(new_score: int)
signal time_changed(time_left: float)
signal state_changed(new_state: GameState)
signal game_over(final_score: int)

func start_game() -> void:
	score = 0
	fish_caught = 0
	time_remaining = game_duration
	is_active = true
	set_state(GameState.IDLE)
	score_changed.emit(score)
	time_changed.emit(time_remaining)

func _process(delta: float) -> void:
	if is_active and current_state != GameState.GAME_OVER:
		time_remaining -= delta
		time_changed.emit(time_remaining)
		if time_remaining <= 0.0:
			time_remaining = 0.0
			_trigger_game_over()

func add_score(points: int) -> void:
	score += points
	fish_caught += 1
	score_changed.emit(score)

func set_state(new_state: GameState) -> void:
	current_state = new_state
	state_changed.emit(new_state)

func _trigger_game_over() -> void:
	is_active = false
	if score > high_score:
		high_score = score
	set_state(GameState.GAME_OVER)
	game_over.emit(score)
