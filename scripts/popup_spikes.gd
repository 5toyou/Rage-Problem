extends Area2D

@export_category("Grid & Movement")
@export var grid_size: int = 16
@export var move_distance_tiles: Vector2 = Vector2(0, -1) # Moves UP 1 tile

@export_category("Timers")
@export var active_time: float = 1.0
@export var cooldown_time: float = 1.5

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var start_position: Vector2
var move_distance_pixels: Vector2

func _ready() -> void:
	start_position = global_position
	move_distance_pixels = move_distance_tiles * float(grid_size)
	
	# Start with collision disabled while hidden
	collision_shape.disabled = true
	
	body_entered.connect(_on_body_entered)
	_start_popup_loop()

func _start_popup_loop() -> void:
	var tween = create_tween().set_loops()
	
	# Move UP out from behind the tilemap
	tween.tween_callback(func(): collision_shape.disabled = false)
	tween.tween_property(self, "global_position", start_position + move_distance_pixels, 0.2)\
		 .set_trans(Tween.TRANS_LINEAR)
	tween.tween_interval(active_time)
	
	# Move DOWN back behind the tilemap
	tween.tween_property(self, "global_position", start_position, 0.2)\
		 .set_trans(Tween.TRANS_LINEAR)
	tween.tween_callback(func(): collision_shape.disabled = true)
	tween.tween_interval(cooldown_time)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("die"):
		body.die()
