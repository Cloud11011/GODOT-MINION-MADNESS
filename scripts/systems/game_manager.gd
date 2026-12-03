extends Node

const SAVE_PATH := "user://highscore.save"
const MAX_LIVES := 3
const FIRST_LEVEL := "res://scenes/levels/level_1.tscn"
const GAME_OVER_SCENE := "res://scripts/systems/game_over.tscn"
const WIN_SCENE := "res://scripts/systems/win_screen.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

signal score_changed(new_score: int)
signal lives_changed(new_lives: int)
signal bananas_changed(amount: int)

var score: int = 0
var lives: int = MAX_LIVES
var high_score: int = 0
var bananas: int = 0
# Tests can disable persistent saves to protect existing user://highscore.save.
var persistent_saves_enabled := true
var level_entry_score := 0
var level_entry_bananas := 0
var transition_pending := false
var death_pending := false
var victory_pending := false

func add_bananas(amount: int = 1) -> void:
	if amount <= 0:
		return
	bananas += amount
	bananas_changed.emit(bananas)


func use_banana() -> bool:
	if bananas <= 0:
		return false
	bananas -= 1
	bananas_changed.emit(bananas)
	return true


# Checkpoint
var has_checkpoint: bool = false
var checkpoint_position: Vector2 = Vector2.ZERO
var checkpoint_score: int = 0
var checkpoint_bananas: int = 0
var active_checkpoint_id := ""
var visited_checkpoint_ids: Dictionary = {}
signal checkpoint_changed(checkpoint_id: String)
# A pickup's stable scene path is its identity for the current level.
# Banked bananas are hidden on reload and cannot grant duplicate rewards.
var credited_banana_ids: Dictionary = {}
var checkpoint_credited_banana_ids: Dictionary = {}


func collect_banana(pickup_path: NodePath) -> bool:
	var key := str(pickup_path)
	if credited_banana_ids.has(key):
		return false
	credited_banana_ids[key] = true
	add_score(1)
	add_bananas(1)
	return true


func restore_checkpoint_inventory() -> void:
	score = checkpoint_score if has_checkpoint else level_entry_score
	bananas = checkpoint_bananas if has_checkpoint else level_entry_bananas
	credited_banana_ids = checkpoint_credited_banana_ids.duplicate() if has_checkpoint else {}
	score_changed.emit(score)
	bananas_changed.emit(bananas)


func can_interact(body: Node) -> bool:
	return is_instance_valid(body) and not transition_pending and not death_pending and not victory_pending and body.is_in_group("player") and not bool(body.get("is_dead"))


func begin_death() -> bool:
	if transition_pending or death_pending or victory_pending:
		return false
	death_pending = true
	return true


func begin_victory() -> bool:
	if transition_pending or death_pending or victory_pending:
		return false
	victory_pending = true
	return true


func _transition(path: String) -> void:
	if transition_pending:
		return
	transition_pending = true
	get_tree().paused = false
	_change_scene.call_deferred(path)


func _change_scene(path: String) -> void:
	var tree := get_tree()
	var error := tree.change_scene_to_file(path)
	if error == OK:
		await tree.scene_changed
	else:
		push_error("Could not load scene: " + path)
	transition_pending = false
	death_pending = false
	victory_pending = false


func restart_current_level() -> void:
	if transition_pending or death_pending or victory_pending:
		return
	var path := get_tree().current_scene.scene_file_path
	clear_checkpoint()
	restore_checkpoint_inventory()
	_transition(path)


func _ready() -> void:
	load_high_score()


# SCORING
func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)

	# Best score is banked at checkpoints or level completion, not by temporary
	# pickups that will be rolled back on death.


# LIVES
func lose_life() -> void:
	if transition_pending or victory_pending or lives <= 0:
		return
	death_pending = true
	lives -= 1
	lives_changed.emit(lives)
	restore_checkpoint_inventory()

	if lives <= 0:
		game_over()
	else:
		_transition(get_tree().current_scene.scene_file_path)


# START A NEW GAME
func start_new_game() -> void:
	if transition_pending or death_pending or victory_pending:
		return
	score = 0
	lives = MAX_LIVES
	bananas = 0
	bananas_changed.emit(bananas)
	score_changed.emit(score)
	lives_changed.emit(lives)
	clear_checkpoint()

	level_entry_score = 0
	level_entry_bananas = 0
	_transition(FIRST_LEVEL)


# CHANGE LEVEL
func go_to_level(path: String) -> void:
	if transition_pending or death_pending or victory_pending:
		return
	save_high_score()
	level_entry_score = score
	level_entry_bananas = bananas
	clear_checkpoint()
	_transition(path)


# GAME OVER
func game_over() -> void:
	if transition_pending or victory_pending:
		return
	save_high_score()
	_transition(GAME_OVER_SCENE)


# WIN
func win_game() -> void:
	if transition_pending or death_pending:
		return
	save_high_score()
	_transition(WIN_SCENE)


# RETURN TO MAIN MENU
func back_to_menu() -> void:
	if not transition_pending and not death_pending and not victory_pending:
		_transition(MENU_SCENE)


# CHECKPOINTS
func set_checkpoint(pos: Vector2, checkpoint_id: String = "") -> void:
	if not checkpoint_id.is_empty() and visited_checkpoint_ids.has(checkpoint_id):
		return
	active_checkpoint_id = checkpoint_id
	if not checkpoint_id.is_empty():
		visited_checkpoint_ids[checkpoint_id] = true
	checkpoint_position = pos
	has_checkpoint = true
	checkpoint_score = score
	checkpoint_bananas = bananas
	checkpoint_credited_banana_ids = credited_banana_ids.duplicate()
	save_high_score()
	checkpoint_changed.emit(active_checkpoint_id)


func clear_checkpoint() -> void:
	active_checkpoint_id = ""
	visited_checkpoint_ids.clear()
	has_checkpoint = false
	checkpoint_position = Vector2.ZERO
	checkpoint_score = 0
	checkpoint_bananas = 0
	checkpoint_credited_banana_ids.clear()
	credited_banana_ids.clear()


# SAVE HIGH SCORE
func save_high_score() -> void:
	if not persistent_saves_enabled:
		return
	if score > high_score:
		high_score = score
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)

	if file:
		file.store_32(high_score)


# LOAD HIGH SCORE
func load_high_score() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)

	if file:
		high_score = file.get_32()


# CAMERA SHAKE
func shake_camera(amount: float) -> void:
	var cam := get_viewport().get_camera_2d()

	if cam and cam.has_method("shake"):
		cam.shake(amount)


# HIT STOP
func hit_stop(duration: float = 0.08) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
