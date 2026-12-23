extends Node2D

var ghost_of_khan: GhostOfKhan

@export var speed: float = 1500.0

func _process(delta: float) -> void:
	if not is_instance_valid(ghost_of_khan):
		queue_free()
		return
	if ghost_of_khan.awaitingForControls:
		return
		
	position.y += speed * delta

func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	queue_free()
