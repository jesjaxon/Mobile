extends Node2D

## Individual fish entity.
## Draws itself via _draw(); no sprite assets required.
## Replace draw calls with Sprite2D once you add art assets.

enum FishState { SWIMMING, APPROACHING, BITING, FLEEING, CAUGHT }

const FISH_DATA: Dictionary = {
	GameManager.FishType.SMALL:  { "points": 10,  "speed": 110.0, "size": Vector2(38, 18), "color": Color(0.20, 0.85, 0.45), "label": "Minnow"    },
	GameManager.FishType.MEDIUM: { "points": 25,  "speed":  75.0, "size": Vector2(58, 26), "color": Color(1.00, 0.55, 0.10), "label": "Bass"       },
	GameManager.FishType.LARGE:  { "points": 50,  "speed":  45.0, "size": Vector2(88, 36), "color": Color(0.50, 0.30, 0.75), "label": "Carp"       },
	GameManager.FishType.RARE:   { "points": 100, "speed": 140.0, "size": Vector2(48, 20), "color": Color(1.00, 0.88, 0.10), "label": "Golden Fish" },
}

var fish_type: int = GameManager.FishType.SMALL
var fish_state: FishState = FishState.SWIMMING
var swim_speed: float = 80.0
var swim_direction: float = 1.0
var swim_time: float = 0.0
var swim_amplitude: float = 28.0
var swim_frequency: float = 1.4
var home_y: float = 500.0
var hook_target: Vector2 = Vector2.ZERO
var approach_speed: float = 60.0
var flee_speed: float = 180.0
var fish_color: Color = Color.CYAN
var fish_size: Vector2 = Vector2(60.0, 28.0)
var points_value: int = 25
var fish_name: String = "Fish"

signal fish_at_hook(fish: Node2D)

# ── Setup ──────────────────────────────────────────────────────────────────────

func setup(type: int, water_bounds: Rect2) -> void:
	fish_type      = type
	var data       = FISH_DATA[type]
	swim_speed     = data["speed"]
	fish_color     = data["color"]
	fish_size      = data["size"]
	points_value   = data["points"]
	fish_name      = data["label"]
	approach_speed = swim_speed * 0.75

	home_y = water_bounds.position.y + randf_range(50.0, water_bounds.size.y - 60.0)
	global_position = Vector2(
		randf_range(water_bounds.position.x + 60.0, water_bounds.position.x + water_bounds.size.x - 60.0),
		home_y
	)
	swim_direction = 1.0 if randf() > 0.5 else -1.0
	swim_time = randf() * TAU

# ── Behaviour ─────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	match fish_state:
		FishState.SWIMMING:   _swim(delta)
		FishState.APPROACHING: _approach(delta)
		FishState.FLEEING:    _flee(delta)
	queue_redraw()

func _swim(delta: float) -> void:
	swim_time += delta
	global_position.x += swim_speed * swim_direction * delta
	global_position.y  = home_y + sin(swim_time * swim_frequency) * swim_amplitude
	var vw: float = get_viewport().get_visible_rect().size.x
	if global_position.x > vw - 30.0:
		swim_direction = -1.0
	elif global_position.x < 30.0:
		swim_direction = 1.0

func _approach(delta: float) -> void:
	swim_time += delta
	var diff: Vector2 = hook_target - global_position
	if diff.length() < approach_speed * delta + 8.0:
		global_position = hook_target
		fish_state = FishState.BITING
		fish_at_hook.emit(self)
	else:
		var dir := diff.normalized()
		if dir.x != 0.0:
			swim_direction = sign(dir.x)
		global_position += dir * approach_speed * delta

func _flee(delta: float) -> void:
	swim_time += delta
	global_position.x += flee_speed * swim_direction * delta
	global_position.y  = home_y + sin(swim_time * swim_frequency * 2.0) * swim_amplitude * 0.4

# ── Public API ────────────────────────────────────────────────────────────────

func start_approaching(target: Vector2) -> void:
	hook_target = target
	fish_state  = FishState.APPROACHING

func start_fleeing() -> void:
	if fish_state == FishState.CAUGHT:
		return
	swim_direction = -swim_direction
	fish_state = FishState.FLEEING

func catch_fish() -> void:
	fish_state = FishState.CAUGHT

func is_available() -> bool:
	return fish_state == FishState.SWIMMING

# ── Drawing ───────────────────────────────────────────────────────────────────

func _draw() -> void:
	var hw := fish_size.x * 0.5
	var hh := fish_size.y * 0.5
	var d  := swim_direction

	# Body ellipse (polygon approximation)
	var body_pts := PackedVector2Array()
	for i in 16:
		var a := float(i) / 16.0 * TAU
		body_pts.append(Vector2(cos(a) * hw, sin(a) * hh))
	draw_colored_polygon(body_pts, fish_color)

	# Dorsal fin
	var fin_pts := PackedVector2Array([
		Vector2(hw * 0.1 * d,  -hh),
		Vector2(hw * 0.4 * d,  -hh * 1.75),
		Vector2(hw * 0.72 * d, -hh * 1.45),
		Vector2(hw * 0.72 * d, -hh),
	])
	draw_colored_polygon(fin_pts, fish_color.darkened(0.18))

	# Tail
	var tx := -hw * d
	var tail_pts := PackedVector2Array([
		Vector2(tx,             0.0),
		Vector2(tx - 16.0 * d, -hh * 0.78),
		Vector2(tx - 16.0 * d,  hh * 0.78),
	])
	draw_colored_polygon(tail_pts, fish_color.darkened(0.28))

	# Eye
	var eye := Vector2(hw * 0.55 * d, -hh * 0.18)
	draw_circle(eye, 3.5, Color.WHITE)
	draw_circle(eye + Vector2(0.9 * d, 0.0), 1.9, Color.BLACK)

	# Name tag when approaching / biting
	if fish_state == FishState.APPROACHING or fish_state == FishState.BITING:
		draw_string(
			ThemeDB.fallback_font,
			Vector2(-hw, -hh - 20.0),
			fish_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(1.0, 1.0, 0.9, 0.95)
		)
