extends Area2D

# @export_multiline makes this unique and editable for every instance in the Inspector
@export_multiline var note_text: String = "Default note text..."
@export var destroy_on_read: bool = false

var has_triggered: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if has_triggered:
		return

	if body.is_in_group("player"):
		has_triggered = true
		
		var note_ui = get_tree().get_first_node_in_group("note_ui")
		if not note_ui:
			note_ui = get_tree().current_scene.get_node_or_null("noteUI")
			
		if note_ui and note_ui.has_method("open_note"):
			note_ui.open_note(note_text)
			
			if destroy_on_read:
				queue_free()

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		has_triggered = false
