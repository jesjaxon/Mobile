extends Node2D

## Main game controller.
## Draws the environment in _draw() — no background sprites needed.
## Replace draw calls with Sprite2D nodes once you add art assets.

const FISH_SCENE := preload("res://scenes/Fish.tscn")

const WATER_Y:      float = 380.0
const SCREEN_W:     float = 390.0
const SCREEN_H:     float = 844.0
const MAX_FISH:     int   = 7
const SPAWN_IVTL:   float = 3.5
const MIN_BITE:     float = 2.5
const MAX_BITE:     float = 9.0
const CATCH_WINDOW: float = 1.8

@onready var fishing_rod:   Node2D      = $FishingRod
@onready var fish_container: Node2D    = $FishContainer
@onready var bite_timer:    Timer       = $BiteTimer
@onready var spawn_timer:   Timer       = $SpawnTimer
@onready var miss_timer:    Timer       = $MissTimer
@onready var ui:            CanvasLayer = $UI

var active_fish:     Array[Node2D] = []
var approaching_fish: Node2D       = null
var biting_fish:     Node2D        = null
var can_catch:       bool          = false
var ripple_t:        float         = 0.0

# ── Lifecycle ─────────────────────────────────────────────────────────────────

func _ready() -> void:
	ui.cast_pressed.connect(_on_cast_pressed)
	ui.play_again_pressed.connect(_on_play_again)

	fishing_rod.hook_cast.connect(_on_hook_cast)
	fishing_rod.hook_retrieved.connect(_on_hook_retrieved)

	bite_timer.one_shot  = true
	miss_timer.one_shot  = true
	spawn_timer.wait_time = SPAWN_IVTL

	bite_timer.timeout.connect(_on_bite_timeout)
	miss_timer.timeout.connect(_on_miss_timeout)
	spawn_timer.timeout.connect(_on_spawn_timeout)

	GameManager.start_game()
	spawn_timer.start()

	for _i in 4:
		_spawn_fish()

func _process(delta: float) -> void:
	ripple_t += delta * 52.0
	queue_redraw()
	active_fish = active_fish.filter(func(f: Node2D) -> bool: return is_instance_valid(f))

# ── Drawing ───────────────────────────────────────────────────────────────────

func _draw() -> void:
	var w := SCREEN_W
	var h := SCREEN_H
	var wy := WATER_Y

	# Sky
	draw_rect(Rect2(0.0, 0.0, w, wy), Color(0.52, 0.80, 0.92))

	# Sun
	draw_circle(Vector2(62.0, 68.0), 36.0, Color(1.00, 0.95, 0.58))
	draw_circle(Vector2(62.0, 68.0), 28.0, Color(1.00, 0.98, 0.72))

	# Clouds
	_draw_cloud(Vector2(165.0, 52.0), 52.0)
	_draw_cloud(Vector2(308.0, 82.0), 38.0)
	_draw_cloud(Vector2(230.0, 38.0), 28.0)

	# Water body
	draw_rect(Rect2(0.0, wy, w, h - wy), Color(0.09, 0.36, 0.60))

	# Shore band
	draw_rect(Rect2(0.0, wy - 12.0, w, 24.0), Color(0.56, 0.45, 0.27))
	draw_rect(Rect2(0.0, wy +  4.0, w,  8.0), Color(0.46, 0.36, 0.20))

	# Animated ripple lines on water surface
	for row in 4:
		var ry    := wy + 20.0 + float(row) * 22.0
		var alpha := 0.36 - float(row) * 0.07
		var col   := Color(0.40, 0.72, 1.00, alpha)
		var x     := 0.0
		while x < w:
			var y1 := ry + sin((x        + ripple_t) * 0.09) * 5.5
			var y2 := ry + sin((x + 15.0 + ripple_t) * 0.09) * 5.5
			draw_line(Vector2(x, y1), Vector2(x + 15.0, y2), col, 1.8)
			x += 15.0

	# Depth darkening strips
	for i in 5:
		var sy := wy + float(i) * (h - wy) / 5.0
		draw_rect(Rect2(0.0, sy, w, (h - wy) / 5.0), Color(0.0, 0.08, 0.22, float(i) * 0.04))

func _draw_cloud(center: Vector2, sz: float) -> void:
	draw_circle(center,                                   sz * 0.56, Color(1, 1, 1, 0.92))
	draw_circle(center + Vector2(-sz * 0.50, sz * 0.10), sz * 0.43, Color(1, 1, 1, 0.88))
	draw_circle(center + Vector2( sz * 0.50, sz * 0.10), sz * 0.38, Color(1, 1, 1, 0.88))
	draw_circle(center + Vector2(-sz * 0.24, sz * 0.26), sz * 0.32, Color(1, 1, 1, 0.85))
	draw_circle(center + Vector2( sz * 0.24, sz * 0.26), sz * 0.30, Color(1, 1, 1, 0.85))

# ── Fish spawning ─────────────────────────────────────────────────────────────

func _spawn_fish() -> void:
	if active_fish.size() >= MAX_FISH:
		return

	var fish: Node2D = FISH_SCENE.instantiate()
	fish_container.add_child(fish)

	var roll := randf()
	var ftype: int
	if   roll < 0.50: ftype = GameManager.FishType.SMALL
	elif roll < 0.78: ftype = GameManager.FishType.MEDIUM
	elif roll < 0.93: ftype = GameManager.FishType.LARGE
	else:             ftype = GameManager.FishType.RARE

	var bounds := Rect2(0.0, WATER_Y + 38.0, SCREEN_W, SCREEN_H - WATER_Y - 58.0)
	fish.setup(ftype, bounds)
	fish.fish_at_hook.connect(_on_fish_at_hook)
	active_fish.append(fish)

# ── Input / game flow ─────────────────────────────────────────────────────────

func _on_cast_pressed() -> void:
	match GameManager.current_state:
		GameManager.GameState.IDLE: _do_cast()
		GameManager.GameState.BITE: _do_catch()

func _do_cast() -> void:
	GameManager.set_state(GameManager.GameState.CASTING)
	fishing_rod.cast_line(WATER_Y, randf_range(90.0, 270.0))

func _on_hook_cast() -> void:
	GameManager.set_state(GameManager.GameState.WAITING)

	# Pick a fish to approach
	var eligible := active_fish.filter(func(f: Node2D) -> bool:
		return is_instance_valid(f) and f.is_available()
	)
	if eligible.size() > 0:
		approaching_fish = eligible[randi() % eligible.size()]
		approaching_fish.start_approaching(fishing_rod.get_hook_global_position())

	bite_timer.wait_time = randf_range(MIN_BITE, MAX_BITE)
	bite_timer.start()

func _on_fish_at_hook(fish: Node2D) -> void:
	# Update which fish is closest to hook (visual feedback)
	if GameManager.current_state == GameManager.GameState.WAITING:
		approaching_fish = fish

func _on_bite_timeout() -> void:
	if GameManager.current_state != GameManager.GameState.WAITING:
		return
	biting_fish = approaching_fish
	can_catch   = true
	GameManager.set_state(GameManager.GameState.BITE)
	miss_timer.wait_time = CATCH_WINDOW
	miss_timer.start()

func _do_catch() -> void:
	if not can_catch:
		return
	can_catch = false
	miss_timer.stop()
	GameManager.set_state(GameManager.GameState.REELING)

	if biting_fish and is_instance_valid(biting_fish):
		var pts  := biting_fish.points_value
		var name := biting_fish.fish_name
		GameManager.add_score(pts)
		ui.show_catch_text(name, pts)
		biting_fish.catch_fish()

		# Fly fish toward rod
		var caught := biting_fish
		var tw := create_tween()
		tw.set_ease(Tween.EASE_IN)
		tw.tween_property(caught, "global_position", fishing_rod.global_position, 0.42)
		tw.tween_callback(func() -> void:
			active_fish.erase(caught)
			if is_instance_valid(caught):
				caught.queue_free()
		)

	biting_fish      = null
	approaching_fish = null

	get_tree().create_timer(0.62).timeout.connect(func() -> void:
		fishing_rod.reel_in()
	)

func _on_miss_timeout() -> void:
	can_catch = false
	if approaching_fish and is_instance_valid(approaching_fish):
		approaching_fish.start_fleeing()
	approaching_fish = null
	biting_fish      = null
	GameManager.set_state(GameManager.GameState.REELING)
	fishing_rod.reel_in()

func _on_hook_retrieved() -> void:
	if GameManager.current_state != GameManager.GameState.GAME_OVER:
		GameManager.set_state(GameManager.GameState.IDLE)

func _on_spawn_timeout() -> void:
	if GameManager.is_active:
		_spawn_fish()

func _on_play_again() -> void:
	get_tree().reload_current_scene()
