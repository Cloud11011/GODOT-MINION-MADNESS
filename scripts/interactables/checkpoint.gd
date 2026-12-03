extends Area2D

@onready var respawn_point: Marker2D = $RespawnPoint

var activated := false
var checkpoint_id: String


func _ready() -> void:
	checkpoint_id = str(get_path())
	activated = GameManager.visited_checkpoint_ids.has(checkpoint_id)
	body_entered.connect(_on_body_entered)
	GameManager.checkpoint_changed.connect(_on_checkpoint_changed)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if activated or not GameManager.can_interact(body):
		return
	activated = true
	GameManager.set_checkpoint(respawn_point.global_position, checkpoint_id)
	var audio := AudioStreamPlayer2D.new()
	audio.stream = preload("res://assets/audio/sfx/power_up.wav")
	audio.volume_db = -6.0
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()
	queue_redraw()


func _on_checkpoint_changed(_id: String) -> void:
	queue_redraw()


func _draw() -> void:
	if not activated or respawn_point == null:
		return
	var center := respawn_point.position + Vector2(6, -21)
	var color := Color(0.4, 1.0, 0.45) if GameManager.active_checkpoint_id == checkpoint_id else Color(0.7, 0.7, 0.7)
	draw_circle(center, 3.5, Color(0.08, 0.12, 0.08))
	draw_polyline(PackedVector2Array([center + Vector2(-2, 0), center + Vector2(-0.5, 1.5), center + Vector2(2.5, -1.8)]), color, 1.1)
