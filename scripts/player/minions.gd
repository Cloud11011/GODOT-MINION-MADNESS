extends "res://scripts/player/player.gd"

signal out_of_bananas

const BananaProjectile := preload("res://scenes/projectiles/banana_projectile.tscn")
const MeleeComponent := preload("res://scenes/combat/melee_hitbox.tscn")

@export var ranged_attack_enabled := true
@export var unlimited_bananas := false
@export var throw_cooldown := 0.35
@export var throw_origin := Vector2(10.0, -12.0)

var throw_cooldown_left := 0.0
var melee_component: Node
var attack_tween: Tween

# Collaborators can connect to the melee component's attack_started,
# attack_window_opened and attack_finished signals when animations are ready.
func _ready() -> void:
	super._ready()
	melee_component = MeleeComponent.instantiate() as Area2D
	add_child(melee_component)
	melee_component.connect("attack_started", _animate_melee)
	# The arena minion is larger than the campaign minion.
	if unlimited_bananas:
		melee_component.set("reach", 32.0)

func _init() -> void:
	speed = 100.0


func _physics_process(delta: float) -> void:
	throw_cooldown_left = maxf(throw_cooldown_left - delta, 0.0)
	super._physics_process(delta)
	if Input.is_action_just_pressed("attack") and not is_dead and not get_tree().paused:
		melee_component.call("request_attack", -1.0 if animated_sprite.flip_h else 1.0)
	if ranged_attack_enabled and Input.is_action_just_pressed("throw_banana") and not get_tree().paused:
		throw_banana()


func throw_banana() -> bool:
	if not ranged_attack_enabled or not GameManager.can_interact(self) or throw_cooldown_left > 0.0:
		return false
	if not unlimited_bananas and not GameManager.use_banana():
		throw_cooldown_left = throw_cooldown
		out_of_bananas.emit()
		return false
	throw_cooldown_left = throw_cooldown
	var facing := -1.0 if animated_sprite.flip_h else 1.0
	var banana = BananaProjectile.instantiate()
	if playable_bounds.has_area():
		banana.set("campaign_hit_radius", 6.0)
	# Campaign sprite/body are offset six pixels from the root. The boss
	# variant is centered and keeps its current projectile origin unchanged.
	var origin_offset := Vector2(6, 0) if playable_bounds.has_area() else Vector2.ZERO
	banana.position = get_tree().current_scene.to_local(
		global_position + origin_offset + Vector2(throw_origin.x * facing, throw_origin.y)
	)
	banana.velocity = Vector2(facing * 650.0, 0.0)
	get_tree().current_scene.add_child(banana)
	return true


# The supplied Minion sprite sheet has idle frames only. A short lunge provides
# attack feedback without inventing or replacing the character art.
func _animate_melee() -> void:
	if attack_tween and attack_tween.is_valid():
		attack_tween.kill()
	animated_sprite.rotation = 0.0
	attack_tween = create_tween()
	var tilt := -0.18 if animated_sprite.flip_h else 0.18
	attack_tween.tween_property(animated_sprite, "rotation", tilt, 0.06)
	attack_tween.tween_property(animated_sprite, "rotation", 0.0, 0.14)
