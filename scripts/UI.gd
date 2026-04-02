extends CanvasLayer

## Handles all HUD elements and connects to GameManager signals.

@onready var score_label:      Label  = $TopBar/ScoreLabel
@onready var timer_label:      Label  = $TopBar/TimerLabel
@onready var cast_button:      Button = $CastButton
@onready var status_label:     Label  = $StatusLabel
@onready var bite_alert:       Label  = $BiteAlert
@onready var game_over_panel:  Panel  = $GameOverPanel
@onready var final_score_label: Label = $GameOverPanel/VBox/FinalScoreLabel
@onready var play_again_button: Button = $GameOverPanel/VBox/PlayAgainButton

signal cast_pressed()
signal play_again_pressed()

var _bite_tween: Tween = null

# ── Lifecycle ─────────────────────────────────────────────────────────────────

func _ready() -> void:
	cast_button.pressed.connect(_on_cast_pressed)
	play_again_button.pressed.connect(_on_play_again_pressed)

	GameManager.score_changed.connect(_on_score_changed)
	GameManager.time_changed.connect(_on_time_changed)
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.game_over.connect(_on_game_over)

	game_over_panel.hide()
	bite_alert.hide()
	_set_score(0)
	_set_timer(GameManager.game_duration)

# ── Signal handlers ───────────────────────────────────────────────────────────

func _on_cast_pressed() -> void:
	cast_pressed.emit()

func _on_play_again_pressed() -> void:
	play_again_pressed.emit()

func _on_score_changed(new_score: int) -> void:
	_set_score(new_score)

func _on_time_changed(t: float) -> void:
	_set_timer(t)

func _on_state_changed(s: GameManager.GameState) -> void:
	match s:
		GameManager.GameState.IDLE:
			cast_button.show()
			cast_button.text = "CAST"
			status_label.text = "Cast your line!"
			_hide_bite_alert()

		GameManager.GameState.CASTING:
			cast_button.hide()
			status_label.text = "Casting..."
			_hide_bite_alert()

		GameManager.GameState.WAITING:
			cast_button.hide()
			status_label.text = "Waiting for a bite..."
			_hide_bite_alert()

		GameManager.GameState.BITE:
			cast_button.show()
			cast_button.text = "CATCH!"
			status_label.text = ""
			_show_bite_alert()

		GameManager.GameState.REELING:
			cast_button.hide()
			_hide_bite_alert()

		GameManager.GameState.GAME_OVER:
			cast_button.hide()
			_hide_bite_alert()

func _on_game_over(final_score: int) -> void:
	game_over_panel.show()
	final_score_label.text = "Score: %d\n\nBest: %d" % [final_score, GameManager.high_score]

# ── Helpers ───────────────────────────────────────────────────────────────────

func _set_score(value: int) -> void:
	if score_label:
		score_label.text = "Score: %d" % value

func _set_timer(t: float) -> void:
	if timer_label:
		timer_label.text = "Time: %02d" % max(0, int(ceil(t)))

func _show_bite_alert() -> void:
	bite_alert.show()
	bite_alert.scale = Vector2.ONE
	if _bite_tween:
		_bite_tween.kill()
	_bite_tween = create_tween()
	_bite_tween.set_loops()
	_bite_tween.tween_property(bite_alert, "scale", Vector2(1.28, 1.28), 0.20)
	_bite_tween.tween_property(bite_alert, "scale", Vector2(1.00, 1.00), 0.20)

func _hide_bite_alert() -> void:
	if _bite_tween:
		_bite_tween.kill()
		_bite_tween = null
	bite_alert.hide()
	bite_alert.scale = Vector2.ONE

## Call from Main to flash a "+N FishName!" message.
func show_catch_text(p_name: String, points: int) -> void:
	status_label.text = "+%d  %s!" % [points, p_name]
	var tw := create_tween()
	tw.tween_interval(1.9)
	tw.tween_callback(func() -> void:
		if status_label:
			status_label.text = ""
	)
