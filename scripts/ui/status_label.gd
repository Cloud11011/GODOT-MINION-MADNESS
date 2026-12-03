extends Label

@export var health_path: NodePath = NodePath("../../Minions/Health")

var health_component: Health
var ammo_warning_left := 0.0


func _ready() -> void:
	text = ""
	set_process(false)
	anchors_preset = PRESET_TOP_LEFT
	offset_left = 16
	offset_top = 44
	offset_right = 310
	offset_bottom = 68
	health_component = get_node_or_null(health_path) as Health
	if not health_component:
		return
	health_component.health_changed.connect(_on_changed)
	var player := health_component.get_parent()
	if player.has_signal("out_of_bananas"):
		player.connect("out_of_bananas", _on_out_of_bananas)
	_refresh()


func _process(delta: float) -> void:
	if ammo_warning_left > 0.0:
		ammo_warning_left = maxf(0.0, ammo_warning_left - delta)
		if ammo_warning_left == 0.0:
			set_process(false)
			_refresh()


func _on_changed(_current: int, _maximum: int) -> void:
	_refresh()


func _on_out_of_bananas() -> void:
	ammo_warning_left = 1.2
	set_process(true)
	_refresh()


func _refresh() -> void:
	if not health_component or health_component.is_dead or health_component.current_health <= 0:
		text = ""
	elif health_component.current_health * 4 <= health_component.max_health:
		text = "CRITICAL HEALTH"
		modulate = Color.RED
	elif ammo_warning_left > 0.0:
		text = "OUT OF BANANAS"
		modulate = Color(1, 0.75, 0.2)
	else:
		text = ""
