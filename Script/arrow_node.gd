class_name ArrowRain
extends Node2D

signal attack_finished

@export var arrow_scene: PackedScene
@export var amountOfArrows : int = 40
@export var spawn_interval : float = 0.1
@export var min_spawn_x : float = -500
@export var max_spawn_x = 500
@export var spawn_y: float = -100
@export var ghost_of_khan: GhostOfKhan


var is_spawning: bool = false
func start_attack():
	if is_spawning:
		return
	is_spawning = true
	for i in range(amountOfArrows):
		_spawn_arrow()
		#Waits for the next call, the for loop
		await get_tree().create_timer(spawn_interval).timeout
		
	is_spawning = false
	attack_finished.emit()
	
func _spawn_arrow() -> void:
	var arrow = arrow_scene.instantiate()
	
	arrow.ghost_of_khan = ghost_of_khan
	
	var random_x = randf_range(min_spawn_x,max_spawn_x)
	
	get_tree().current_scene.add_child(arrow)
	
	arrow.global_position = Vector2(random_x, spawn_y)
				
		
