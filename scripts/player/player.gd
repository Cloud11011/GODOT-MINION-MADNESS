extends CharacterBody2D

const SPEED = 130.0
const JUMP_VELOCITY = -300.0
const DamagePopUpScene := preload("res://scenes/ui/damage_pop_up.tscn")

@export var playable_bounds := Rect2()
# Zero keeps the existing movement response for other scenes (including the boss).
@export var ground_acceleration := 0.0
@export var ground_deceleration := 0.0
@export var air_acceleration := 0.0
@export var speed: float = SPEED
@export var jump_velocity: float = JUMP_VELOCITY
@export_range(0.0, 0.25, 0.01) var coyote_time := 0.10
@export_range(0.0, 0.25, 0.01) var jump_buffer_time := 0.10
@export var stomp_bounce_velocity: float = -230.0
@export var knockback_force: float = 220.0
@export var knockback_up: float = -180.0
@export var knockback_time: float = 0.25
@export var knockback_friction: float = 500.0
@export var move_left_action: StringName = &"ui_left"
@export var move_right_action: StringName = &"ui_right"
@export var jump_action: StringName = &"ui_accept"

var is_dead := false
var coyote_left := 0.0
var jump_buffer_left := 0.0
var knockback_left: float = 0.0
var flash_tween: Tween
var original_sprite_modulate: Color

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var health: Health = get_node_or_null("Health") as Health
@onready var hurtbox = get_node_or_null("HurtBox")
@onready var jump_sound_effect: AudioStreamPlayer = get_node_or_null("JumpSoundEffect") as AudioStreamPlayer


func _ready() -> void:
	add_to_group("player")
	original_sprite_modulate = animated_sprite.modulate

	if health:
		health.died.connect(_on_health_died)

	if hurtbox:
		hurtbox.hurt.connect(_on_hurt)

	if GameManager.has_checkpoint:
		global_position = GameManager.checkpoint_position
		velocity = Vector2.ZERO
		if hurtbox:
			hurtbox.grant_invulnerability(1.25)
	if GameManager.has_checkpoint or playable_bounds.has_area():
		var camera := get_node_or_null("Camera2D") as Camera2D
		if camera:
			camera.reset_smoothing.call_deferred()



func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if is_on_floor():
		coyote_left = coyote_time
	else:
		velocity += get_gravity() * delta
		coyote_left = maxf(0.0, coyote_left - delta)
	if Input.is_action_just_pressed(jump_action):
		jump_buffer_left = maxf(jump_buffer_time, delta)
	else:
		jump_buffer_left = maxf(0.0, jump_buffer_left - delta)

	var direction: float = 0.0
	if knockback_left > 0.0:
		knockback_left = maxf(knockback_left - delta, 0.0)
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	else:
		if jump_buffer_left > 0.0 and (is_on_floor() or coyote_left > 0.0):
			if jump_sound_effect:
				jump_sound_effect.play()
			velocity.y = jump_velocity
			coyote_left = 0.0
			jump_buffer_left = 0.0
		direction = Input.get_axis(move_left_action, move_right_action)
		var target_speed := direction * speed
		if ground_acceleration > 0.0:
			var acceleration := air_acceleration if not is_on_floor() else (ground_acceleration if direction != 0.0 else ground_deceleration)
			velocity.x = move_toward(velocity.x, target_speed, maxf(acceleration, 1.0) * delta)
		else:
			velocity.x = target_speed if direction else move_toward(velocity.x, 0.0, speed)

	if direction != 0.0:
		animated_sprite.flip_h = direction < 0.0
	_update_animation(direction)
	move_and_slide()
	if playable_bounds.has_area() and not playable_bounds.has_point(global_position):
		if health and not health.is_dead:
			health.take_damage(health.current_health)


func _update_animation(direction: float) -> void:
	var animation: StringName = &"jump" if not is_on_floor() else (&"idle" if direction == 0.0 else &"run")
	if animated_sprite.sprite_frames.has_animation(animation):
		animated_sprite.play(animation)
	else:
		animated_sprite.play("idle")


func receive_enemy_hit(source_position: Vector2, amount: int) -> bool:
	if is_dead or hurtbox == null or GameManager.transition_pending or GameManager.victory_pending:
		return false
	return hurtbox.take_hit(source_position, amount)


func _on_hurt(source_position: Vector2, amount: int) -> void:
	_on_took_damage(amount)
	if is_dead:
		return
	var push := signf(global_position.x - source_position.x)
	if push == 0.0:
		push = 1.0
	velocity = Vector2(push * knockback_force, knockback_up)
	knockback_left = knockback_time
	coyote_left = 0.0
	jump_buffer_left = 0.0
	_flash()


func bounce_after_stomp() -> void:
	if is_dead:
		return
	knockback_left = 0.0
	velocity.y = stomp_bounce_velocity
	coyote_left = 0.0
	jump_buffer_left = 0.0
	if hurtbox:
		hurtbox.grant_invulnerability(0.15)
	_update_animation(0.0)


func _flash() -> void:
	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()
	animated_sprite.modulate = original_sprite_modulate
	flash_tween = create_tween()
	for _blink in range(5):
		flash_tween.tween_property(animated_sprite, "modulate:a", original_sprite_modulate.a * 0.2, 0.1)
		flash_tween.tween_property(animated_sprite, "modulate:a", original_sprite_modulate.a, 0.1)


func _on_took_damage(amount: int) -> void:
	var popup := DamagePopUpScene.instantiate()
	var scene := get_tree().current_scene as Node2D
	if scene == null:
		popup.free()
		return
	popup.position = scene.to_local(global_position + Vector2(0.0, -30.0))
	popup.setup(amount)
	scene.add_child(popup)


func _on_health_died() -> void:
	if is_dead:
		return

	is_dead = true
	if not GameManager.begin_death():
		return
	knockback_left = 0.0
	velocity = Vector2.ZERO

	if hurtbox:
		hurtbox.set_deferred("monitoring", false)
	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()
	var death_audio := AudioStreamPlayer.new()
	death_audio.stream = preload("res://assets/audio/sfx/minion dead.mp3")
	if playable_bounds.has_area():
		death_audio.bus = &"Sfx Dead"
		death_audio.volume_db = -4.0
	add_child(death_audio)
	death_audio.play()
	var death_tween := create_tween().set_parallel(true)
	death_tween.tween_property(animated_sprite, "modulate:a", 0.0, 0.35)
	death_tween.tween_property(animated_sprite, "rotation", 0.25, 0.35)

	await get_tree().create_timer(0.4, false).timeout

	if not is_inside_tree():
		return

	GameManager.lose_life()
