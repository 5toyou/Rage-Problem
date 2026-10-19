extends CanvasLayer

@export var transition_sound: AudioStream
@export var hold_duration: float = 0.5

var is_transitioning: bool = false

@onready var color_rect: ColorRect = $ColorRect
@onready var audio_player: AudioStreamPlayer2D = $AudioStreamPlayer2D

func _ready() -> void:
	layer = 100
	color_rect.color.a = 0.0

func change_scene(target_path: String) -> void:
	is_transitioning = true

	# Force mouse cursor hidden and locked immediately
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# 1. Lock active player controls
	_set_player_state(false)

	# 2. Play transition SFX
	if transition_sound and audio_player:
		audio_player.stream = transition_sound
		audio_player.play()

	# 3. Fade screen to black
	var fade_out = create_tween()
	fade_out.tween_property(color_rect, "color:a", 1.0, 0.4)
	await fade_out.finished

	# 4. Swap to new level scene
	get_tree().change_scene_to_file(target_path)
	await get_tree().process_frame

	# Ensure mouse remains hidden after new scene loads
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# 5. Lock new player instance
	_set_player_state(false)

	# 6. Wait on full black screen
	await get_tree().create_timer(hold_duration).timeout

	# 7. Fade screen back to normal
	var fade_in = create_tween()
	fade_in.tween_property(color_rect, "color:a", 0.0, 0.4)
	await fade_in.finished

	# 8. Restore player movement, re-confirm hidden cursor, and reset flag
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_set_player_state(true)
	is_transitioning = false

func _set_player_state(active: bool) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("set_active"):
		player.set_active(active)
