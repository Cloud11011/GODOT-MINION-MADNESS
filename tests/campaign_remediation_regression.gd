extends SceneTree

const LEVEL_1 := "res://scenes/levels/level_1.tscn"
const LEVEL_2 := "res://scenes/levels/level_2.tscn"
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)


func frames(count: int) -> void:
	for i in range(count):
		await physics_frame
	await process_frame


func wait_for_transition() -> void:
	var manager = root.get_node("GameManager")
	for i in range(240):
		await physics_frame
		if not manager.transition_pending and not manager.death_pending:
			break
	await process_frame


func check_signs(level: Node, expected: int, coordinates: Array[Vector2]) -> void:
	var count := 0
	for child in level.get_children():
		if child.name.begins_with("Checkpoint"):
			count += 1
			check(child.has_node("RespawnPoint") and child.has_node("CollisionShape2D"), "checkpoint has trigger and spawn marker")
			check(coordinates.has(child.position), "checkpoint coincides with a sign tile")
			var player_shape := level.get_node("Minions/CollisionShape2D") as CollisionShape2D
			var marker := child.get_node("RespawnPoint") as Marker2D
			var space := marker.get_world_2d().direct_space_state
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape = player_shape.shape
			query.transform = Transform2D(0.0, marker.global_position + player_shape.position)
			query.collision_mask = 1
			check(space.intersect_shape(query, 1).is_empty(), "checkpoint spawn does not intersect terrain")
			var ray := PhysicsRayQueryParameters2D.create(marker.global_position + Vector2(6, -2), marker.global_position + Vector2(6, 16), 1)
			check(not space.intersect_ray(ray).is_empty(), "checkpoint has supporting floor beneath spawn")
	check(count == expected, "every placed sign has one checkpoint")


func check_motion(level: Node, names: Array[String]) -> void:
	var starts: Dictionary = {}
	for name in names:
		var platform = level.get_node(name)
		starts[name] = platform.position
		check(platform.travel_offset.length() > 0, name + " has a nonzero travel path")
		var collision := platform.get_node("CollisionShape2D") as CollisionShape2D
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = collision.shape
		query.collision_mask = 1
		query.exclude = [platform.get_rid()]
		var clear := true
		for step in range(21):
			var sample: Vector2 = platform.start_position + platform.travel_offset * (float(step) / 20.0) + collision.position
			query.transform = Transform2D(0.0, platform.get_parent().to_global(sample))
			if not platform.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
				clear = false
				break
		check(clear, name + " collision shape clears terrain along its path")
	await frames(60)
	for name in names:
		var platform = level.get_node(name)
		check(platform.position.distance_to(starts[name]) > 2.0, name + " moves during physics ticks")


func _run() -> void:
	var manager = root.get_node("GameManager")
	manager.persistent_saves_enabled = false
	manager.start_new_game()
	await wait_for_transition()
	if current_scene == null or current_scene.scene_file_path != LEVEL_1:
		check(false, "Level 1 loads")
		quit(1)
		return
	var level = current_scene
	var player = level.get_node("Minions")
	player.set_physics_process(false)
	var one_signs: Array[Vector2] = [Vector2(-151,185), Vector2(57,153), Vector2(313,105), Vector2(-375,-151), Vector2(41,9), Vector2(-39,-215), Vector2(153,-215)]
	check_signs(level, 7, one_signs)
	check(get_nodes_in_group("enemies").size() == 4, "Level 1 contains four active enemies")
	var one_platforms: Array[String] = ["AnimatableBody2D", "AnimatableBody2D2", "AnimatableBody2D3"]
	await check_motion(level, one_platforms)

	# Actual physics overlap at a sign, with a banked banana.
	var pickup_id: NodePath = level.get_node("banana1").get_path()
	manager.collect_banana(pickup_id)
	var sign_a = level.get_node("Checkpoint1")
	player.global_position = sign_a.get_node("RespawnPoint").global_position
	await frames(5)
	check(manager.has_checkpoint and sign_a.activated, "touching sign activates checkpoint")
	var sign_b = level.get_node("Checkpoint2")
	player.global_position = sign_b.get_node("RespawnPoint").global_position
	await frames(5)
	var saved_id: String = manager.active_checkpoint_id
	var saved_position: Vector2 = manager.checkpoint_position
	var saved_score: int = manager.checkpoint_score
	var saved_ammo: int = manager.checkpoint_bananas
	check(saved_id == str(sign_b.get_path()), "second sign becomes active checkpoint")
	player.global_position = sign_a.get_node("RespawnPoint").global_position
	await frames(5)
	check(manager.active_checkpoint_id == saved_id, "previously visited sign does not overwrite active checkpoint")
	manager.add_score(5)
	manager.add_bananas(5)
	player.health.take_damage(999)
	player.health.take_damage(999)
	check(manager.death_pending and not manager.begin_victory(), "death lock rejects competing victory")
	await wait_for_transition()
	level = current_scene
	player = level.get_node("Minions")
	check(manager.lives == 2, "one death removes exactly one life")
	check(player.global_position.distance_to(saved_position) < 8.0 and player.health.current_health == 100, "checkpoint respawn restores health and position")
	check(manager.score == saved_score and manager.bananas == saved_ammo, "checkpoint restores banked inventory")
	check(not level.has_node("banana1"), "banked banana no longer reappears")
	check(level.get_node("Checkpoint1").activated and level.get_node("Checkpoint2").activated, "visited signs persist after reload")

	# Enter Level 2 with inventory, then fall before reaching any sign.
	manager.score = 11
	manager.bananas = 3
	manager.go_to_level(LEVEL_2)
	await wait_for_transition()
	if current_scene == null or current_scene.scene_file_path != LEVEL_2:
		check(false, "Level 2 loads")
		quit(1)
		return
	level = current_scene
	player = level.get_node("Minions")
	player.set_physics_process(false)
	var two_signs: Array[Vector2] = [Vector2(360,568), Vector2(1000,504), Vector2(456,456), Vector2(680,248)]
	check_signs(level, 4, two_signs)
	check(get_nodes_in_group("enemies").size() == 5, "Level 2 contains five active enemies")
	var two_platforms: Array[String] = ["level2platform", "level2platform2", "level2platform3", "HorizontalBridgeLower", "HorizontalBridgeMiddle", "HorizontalBridgeUpper", "AccessLift"]
	await check_motion(level, two_platforms)
	for name in ["HorizontalBridgeLower", "HorizontalBridgeMiddle", "HorizontalBridgeUpper"]:
		var bridge = level.get_node(name)
		check(bridge.travel_offset.x != 0.0 and is_zero_approx(bridge.travel_offset.y), name + " moves horizontally")
	var access_lift = level.get_node("AccessLift")
	check(is_zero_approx(access_lift.travel_offset.x) and access_lift.travel_offset.y < -100.0, "access lift bridges the lower-to-middle vertical gap")
	var first_lift = level.get_node("level2platform")
	var second_lift = level.get_node("level2platform2")
	var third_lift = level.get_node("level2platform3")
	check(not first_lift.start_at_end and second_lift.start_at_end and not third_lift.start_at_end, "vertical lifts start in alternating phases")
	# Ride the first lift with real collision and normal player physics.
	var lift_collision := first_lift.get_node("CollisionShape2D") as CollisionShape2D
	var lift_shape := lift_collision.shape as RectangleShape2D
	var top_y := lift_collision.global_position.y - lift_shape.size.y * 0.5
	player.global_position = Vector2(lift_collision.global_position.x - 6.0, top_y - 2.0)
	player.velocity = Vector2.ZERO
	player.set_physics_process(true)
	await frames(12)
	var rider_start: Vector2 = player.global_position
	var lift_start: Vector2 = first_lift.global_position
	await frames(20)
	check(player.is_on_floor() and absf((player.global_position.y - rider_start.y) - (first_lift.global_position.y - lift_start.y)) < 8.0, "player rides the moving lift without slipping through")
	player.set_physics_process(false)
	check(level.has_node("FallDeathbox/CollisionShape2D"), "Level 2 contains a physical fall deathbox")
	check(level.has_node("PoisonDeath_63_33/CollisionShape2D"), "poison tile has a deathbox")
	player.global_position = Vector2(600,740)
	await frames(5)
	check(player.is_dead and manager.death_pending, "fall deathbox kills player on actual physics overlap")
	await wait_for_transition()
	check(manager.lives == 1, "fall removes one life")
	check(manager.score == 11 and manager.bananas == 3, "death before checkpoint preserves prior-level inventory")
	check(current_scene.scene_file_path == LEVEL_2, "fall reloads Level 2")
	check(not paused, "respawn never leaves scene paused")
	manager.restart_current_level()
	await wait_for_transition()
	check(manager.lives == 1 and manager.score == 11 and manager.bananas == 3, "restart level preserves remaining lives and entry inventory")
	player = current_scene.get_node("Minions")
	player.health.take_damage(999)
	await wait_for_transition()
	check(manager.lives == 0 and current_scene.scene_file_path == manager.GAME_OVER_SCENE, "last life leads to game over")
	print("Campaign remediation: %d/%d checks passed" % [checks - failures, checks])
	var music = root.get_node_or_null("MainTrack")
	if music:
		music.stop()
	quit(0 if failures == 0 else 1)
