extends AnimatableBody2D
## Configure the travel vector relative to the placed position. A zero vector
## keeps the scene static. Movement runs on physics ticks to carry riders.

@export var travel_offset := Vector2.ZERO
@export_range(1.0, 300.0, 1.0) var travel_speed := 60.0
@export_range(0.0, 3.0, 0.05) var endpoint_wait := 0.15

var start_position: Vector2
var toward_end := true
var wait_remaining := 0.0


func _ready() -> void:
	start_position = position
	sync_to_physics = true
	set_physics_process(not travel_offset.is_zero_approx())


func _physics_process(delta: float) -> void:
	if wait_remaining > 0.0:
		wait_remaining = maxf(0.0, wait_remaining - delta)
		return
	var target := start_position + travel_offset if toward_end else start_position
	position = position.move_toward(target, travel_speed * delta)
	if position.is_equal_approx(target):
		toward_end = not toward_end
		wait_remaining = endpoint_wait
