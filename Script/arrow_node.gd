class_name ArrowRain
extends Node2D

signal attack_finished

@export_category("Arrow Settings")
@export var arrow_scene: PackedScene
@export_range(30,40) var amountOfArrows: int = 35

@export_category("Spawn Settings")
@export var min_spawn_x : float = -500
@export var max_spawn_x = 500
@export var spawn_y: float = -100

@export_category("References")
@export var ghost_of_khan: GhostOfKhan

const SPAWN_INTERVAL := 0.2

var is_spawning: bool = false
var arrows_remaining: int = 0
var spawn_timer: float = 0.0


func start_attack():
	if is_spawning:
		return
		
	is_spawning = true
	arrows_remaining = clampi(amountOfArrows, 30,40)
	spawn_timer = 0.0

func _physics_process(delta: float) -> void:
	if not is_spawning:
		return
	if ghost_of_khan.awaitingForControls:
		return
	
	spawn_timer += delta
	
	while spawn_timer >= SPAWN_INTERVAL and arrows_remaining > 0:
		spawn_timer -= SPAWN_INTERVAL
		_spawn_arrow()
		arrows_remaining -= 1
		
	if arrows_remaining <= 0:
		is_spawning = false
		attack_finished.emit()

#Abruptly ends the attack if the ghost of khan is downed.
func _cancel_attack() -> void:
	is_spawning= false
	arrows_remaining = 0
	spawn_timer = 0
	
	
func _spawn_arrow() -> void:
	var arrow = arrow_scene.instantiate()
	
	arrow.ghost_of_khan = ghost_of_khan
	
	var random_x = randf_range(min_spawn_x,max_spawn_x)
	
	get_tree().current_scene.add_child(arrow)
	
	arrow.global_position = Vector2(random_x, spawn_y)
				
		
