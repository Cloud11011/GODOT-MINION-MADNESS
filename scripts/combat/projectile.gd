extends Node2D

@export var damage: int = 20
@export var targets_player := false
@export var lifetime := 2.0
# Only campaign throws opt into the wider sweep. Boss projectiles keep the
# original ray collision behavior.
@export var campaign_hit_radius := 0.0

var velocity := Vector2.ZERO
var spent := false
var shockwave_shape: CircleShape2D


func _ready() -> void:
	add_to_group("combat_projectiles")
	var notifier := get_node_or_null("VisibleOnScreenNotifier2D") as VisibleOnScreenNotifier2D
	if notifier != null:
		notifier.screen_exited.connect(_on_screen_exited)
	if targets_player:
		add_to_group("boss_projectiles")
		shockwave_shape = CircleShape2D.new()
		shockwave_shape.radius = 16.0
	else:
		add_to_group("banana_projectiles")


func _physics_process(delta: float) -> void:
	if spent:
		return
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	var next_position := global_position + velocity * delta
	if targets_player:
		# Match the visible wave's width; a thin ray misses glancing impacts.
		var shape_query := PhysicsShapeQueryParameters2D.new()
		shape_query.shape = shockwave_shape
		shape_query.transform = Transform2D(0.0, next_position)
		shape_query.collision_mask = 2
		for collision in get_world_2d().direct_space_state.intersect_shape(shape_query, 4):
			var body: Object = collision["collider"]
			if body.has_method("receive_enemy_hit"):
				body.receive_enemy_hit(global_position, damage)
				spent = true
				queue_free()
				return
		global_position = next_position
		return
	# Sweep the entire movement so fast bananas cannot skip through the boss.
	var hit := _sweep_banana(next_position)
	if not hit.is_empty():
		var target: Object = hit["collider"]
		if target.has_method("receive_banana_hit"):
			target.receive_banana_hit(damage)
		elif target is Node and target.is_in_group("enemies"):
			var health := target.get_node_or_null("Health") as Health
			if health != null and not health.is_dead:
				health.take_damage(damage)
		spent = true
		queue_free()
		return
	global_position = next_position
	if not targets_player:
		$Sprite2D.rotation += delta * 12.0 * signf(velocity.x)

	

# Sample the visible banana's central width across the whole movement step.
# The closest wall/body wins, so a wider hit cannot pass through terrain.
func _sweep_banana(next_position: Vector2) -> Dictionary:
	var space := get_world_2d().direct_space_state
	var motion := next_position - global_position
	var normal := motion.normalized().orthogonal()
	var best: Dictionary = {}
	var best_distance := INF
	var offsets := PackedFloat32Array([0.0])
	if campaign_hit_radius > 0.0:
		offsets = PackedFloat32Array([0.0, -0.5, 0.5, -1.0, 1.0])
	for factor in offsets:
		var offset := normal * campaign_hit_radius * factor
		var origin := global_position + offset
		var query := PhysicsRayQueryParameters2D.create(origin, next_position + offset, 5)
		query.hit_from_inside = true
		var result := space.intersect_ray(query)
		if result.is_empty():
			continue
		var hit_position: Vector2 = result["position"]
		var distance := origin.distance_squared_to(hit_position)
		if distance < best_distance:
			best_distance = distance
			best = result
	return best


func _on_screen_exited() -> void:
	# Emits only after having been visible; lifetime remains a fallback for
	# projectiles launched outside the camera.
	if is_inside_tree() and not spent:
		spent = true
		queue_free()


func _draw() -> void:
	if not targets_player:
		return
	draw_circle(Vector2.ZERO, 19.0, Color(1.0, 0.15, 0.02, 0.24))
	draw_arc(Vector2.ZERO, 15.0, PI, TAU, 16, Color(1.0, 0.38, 0.06), 6.0, true)
	draw_arc(Vector2.ZERO, 8.0, PI, TAU, 12, Color(1.0, 0.88, 0.3), 4.0, true)
