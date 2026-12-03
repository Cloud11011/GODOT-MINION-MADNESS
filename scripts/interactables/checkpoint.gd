
extends Area2D

@onready var respawn_point: Marker2D = $RespawnPoint

var activated := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if activated:
		return

	if not GameManager.can_interact(body):
		return

	activated = true
	GameManager.set_checkpoint(respawn_point.global_position)

	# The GameManager also snapshots score, ammo, and collected banana identities.
