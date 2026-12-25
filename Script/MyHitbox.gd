class_name MyHitbox
extends Area2D 

signal attack_dodged(defender: Node)

@export_range (0,32,1) var collisionLayer: int = 0
@export_range(0,32,1) var collisionMask : int = 0

@export var damage : float

func _ready() -> void:
	#Where the hit is from
	if collisionLayer >= 1 and collisionLayer <=32:
		set_collision_layer_value(collisionLayer, true)
	#Where the hit is going to be detected
	if collisionMask >= 1 and collisionMask <= 32:
		set_collision_mask_value(collisionMask, true)
	elif collisionMask > 32:
		print("Invalid collisionMask (>32) on ", get_parent().name, " ->", collisionMask)
