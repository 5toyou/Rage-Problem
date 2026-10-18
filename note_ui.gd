extends CanvasLayer

@onready var text_label: RichTextLabel = $PanelContainer/RichTextLabel # Adjust node path if needed

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

func open_note(text_content: String) -> void:
	if text_label:
		text_label.text = text_content
	
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

func close_note() -> void:
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().paused = false

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("escape"):
		get_viewport().set_input_as_handled()
		close_note()
