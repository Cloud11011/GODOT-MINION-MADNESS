extends AnimatableBody2D
## Configure the travel vector relative to the placed position. A zero vector
## keeps the scene static. Movement runs on physics ticks to carry riders.

@export var travel_offset := Vector2.ZERO
@export var start_at_end := false
@export_range(1.0, 300.0, 1.0) var travel_speed := 60.0
@export_range(0.0, 3.0, 0.05) var endpoint_wait := 0.15

var start_position: Vector2
var toward_end := true
var wait_remaining := 0.0
# Advance an independent path position; AnimatableBody2D can defer syncing
# its visible transform until the physics server has accepted the move.
var path_position: Vector2


func _ready() -> void:
	sync_to_physics = false
	start_position = position
	path_position = start_position
	if start_at_end:
		path_position += travel_offset
		position = path_position
		toward_end = false
	wait_remaining = endpoint_wait
	sync_to_physics = true
	process_physics_priority = -10
	set_physics_process(not travel_offset.is_zero_approx())


func _physics_process(delta: float) -> void:
	if wait_remaining > 0.0:
		wait_remaining = maxf(0.0, wait_remaining - delta)
		return
	var target := start_position + travel_offset if toward_end else start_position
	path_position = path_position.move_toward(target, travel_speed * delta)
	position = path_position
	if path_position.is_equal_approx(target):
		toward_end = not toward_end
		wait_remaining = endpoint_wait
