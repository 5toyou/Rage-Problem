extends CanvasLayer

@onready var text_label: RichTextLabel = $PanelContainer/RichTextLabel

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

func open_note(text_content: String) -> void:
	if text_label:
		text_label.text = text_content
	
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	# Freeze player movement inputs while keeping the rest of the world active
	_set_player_movement_enabled(false)

func close_note() -> void:
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	
	# Restore player movement
	_set_player_movement_enabled(true)

func _set_player_movement_enabled(enabled: bool) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if not player:
		player = get_tree().current_scene.get_node_or_null("player")
		
	if player:
		# Correct Godot 4 methods for toggling input & physics loops
		player.set_physics_process(enabled)
		player.set_process_input(enabled)
		player.set_process_unhandled_input(enabled)
		
		# Reset horizontal velocity so the character stops dead in place
		if "velocity" in player and not enabled:
			player.velocity.x = 0.0
			
		# Optional: If your player script uses a custom variable like can_move
		if "can_move" in player:
			player.can_move = enabled

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("escape"):
		get_viewport().set_input_as_handled()
		close_note()
