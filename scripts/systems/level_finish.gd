
extends Area2D

var triggered := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if triggered:
		return

	if not GameManager.can_interact(body):
		return

	triggered = true
	GameManager.win_game()
