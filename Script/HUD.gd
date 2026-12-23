extends CanvasLayer

@export_category("Health Bars")
@export var player_hp_bar: ProgressBar
@export var boss_hp_bar: ProgressBar

func _ready() -> void:
	Events.player_hp_changed.connect(_update_player_hp)
	Events.boss_hp_changed.connect(_update_boss_hp)
	
func _update_player_hp(current_hp: int, max_hp: int) -> void:
	player_hp_bar.max_value = max_hp
	player_hp_bar.value = current_hp

func _update_boss_hp(current_hp: int, max_hp: int) -> void:
	boss_hp_bar.max_value = max_hp
	boss_hp_bar.value = current_hp
	
	
	
	
