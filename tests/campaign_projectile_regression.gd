extends SceneTree

# Run from a fresh project process. Test real projectile physics rather than
# calling Health.take_damage directly.
var failures := 0
var checks := 0
const BANANA := preload("res://scenes/projectiles/banana_projectile.tscn")


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, description: String) -> void:
	checks += 1
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)


func frames(count: int) -> void:
	for i in range(count):
		await physics_frame
	await process_frame


func shoot(enemy: Node2D, direction: float, vertical_offset: float = 0.0) -> void:
	var shot = BANANA.instantiate()
	var center := enemy.get_node("CollisionShape2D") as CollisionShape2D
	shot.campaign_hit_radius = 6.0
	shot.position = current_scene.to_local(center.global_position + Vector2(-30.0 * direction, vertical_offset))
	shot.velocity = Vector2(650.0 * direction, 0.0)
	current_scene.add_child(shot)
	await frames(8)


func _run() -> void:
	var manager = root.get_node("GameManager")
	manager.persistent_saves_enabled = false
	var error := change_scene_to_file("res://scenes/levels/level_1.tscn")
	if error != OK:
		quit(1)
		return
	await scene_changed
	await frames(3)
	var player = current_scene.get_node("Minions")
	player.set_physics_process(false)
	var vector = current_scene.get_node("vector")
	vector.set_physics_process(false)
	var hp := vector.get_node("Health") as Health
	check(hp.max_health == 50 and hp.current_health == 50, "original upper Vector has normal enemy health")
	await shoot(vector, 1.0)
	check(hp.current_health == 30, "real banana collision damages upper Vector from left")
	await shoot(vector, -1.0)
	check(hp.current_health == 10, "real banana collision damages upper Vector from right")
	await shoot(vector, 1.0)
	check(not is_instance_valid(vector) or hp.is_dead, "third 20-damage banana defeats Vector")
	await frames(24)

	# In an isolated test arena, verify that the wide sweep does not hit
	# enemies through walls, including the campaign-only glancing-hit path.
	var arena := Node2D.new()
	var old_scene := current_scene
	root.add_child(arena)
	current_scene = arena
	old_scene.queue_free()
	await process_frame
	var enemy = load("res://scenes/enemies/node_2d.tscn").instantiate()
	arena.add_child(enemy)
	enemy.global_position = Vector2(100, 100)
	enemy.set_physics_process(false)
	var wall := StaticBody2D.new()
	wall.position = Vector2(82, 90)
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(4, 40)
	collision.shape = rectangle
	wall.add_child(collision)
	arena.add_child(wall)
	await frames(3)
	hp = enemy.get_node("Health") as Health
	await shoot(enemy, 1.0)
	check(hp.current_health == 50, "solid wall blocks projectile before enemy")
	wall.queue_free()
	await frames(2)
	await shoot(enemy, 1.0, -12.0)
	check(hp.current_health == 30, "wide sweep hits a glancing banana")
	print("Campaign projectile regression: %d/%d checks passed" % [checks - failures, checks])
	quit(0 if failures == 0 else 1)
