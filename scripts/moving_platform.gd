extends Node2D

@export var speed: float = 50.0
@export var wait_time: float = 1.0
@export var start_offset: float = 0.0 # Delay/phase shift in seconds

@onready var platform: AnimatableBody2D = $AnimatableBody2D
@onready var target_marker: Marker2D = $Marker2D

var _start_pos: Vector2
var _target_pos: Vector2
var _cycle_duration: float
var _move_duration: float

func _ready() -> void:
	if target_marker:
		target_marker.visible = false
		
	_start_pos = platform.global_position
	_target_pos = target_marker.global_position
	
	var distance = _start_pos.distance_to(_target_pos)
	_move_duration = distance / speed if speed > 0 else 1.0
	
	# Full cycle = (Move to target) + (Wait) + (Move back) + (Wait)
	_cycle_duration = (_move_duration * 2.0) + (wait_time * 2.0)

func _physics_process(_delta: float) -> void:
	if _cycle_duration <= 0.0:
		return
		
	# Calculate global elapsed physics time deterministically
	var global_time = (Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)) + start_offset
	var time_in_cycle = fmod(global_time, _cycle_duration)
	
	var new_pos: Vector2 = _start_pos
	
	# Phase 1: Moving to target
	if time_in_cycle < _move_duration:
		var weight = time_in_cycle / _move_duration
		new_pos = _start_pos.lerp(_target_pos, weight)
	# Phase 2: Waiting at target
	elif time_in_cycle < (_move_duration + wait_time):
		new_pos = _target_pos
	# Phase 3: Moving back to start
	elif time_in_cycle < (_move_duration * 2.0 + wait_time):
		var weight = (time_in_cycle - _move_duration - wait_time) / _move_duration
		new_pos = _target_pos.lerp(_start_pos, weight)
	# Phase 4: Waiting at start
	else:
		new_pos = _start_pos
		
	platform.global_position = new_pos
