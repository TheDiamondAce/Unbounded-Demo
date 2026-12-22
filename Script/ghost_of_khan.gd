class_name GhostOfKhan extends CharacterBody2D

@onready var animSprite = $KhanAnimations
@onready var animationPlayer = $KhanAnimation
@onready var arrowNode = $"../ArrowNode"
@onready var intro = $"../HUD/Intro"
@onready var youWin = preload("res://Scene/youWin.tscn")
@export var healthBar : HealthBar
@export var walkSFX : AudioStreamPlayer2D
@export var sfx : AudioStreamPlayer2D
@export var min_x : float = -700 # Left arena
@export var max_x : float = 700 # Right arena
var sfx_library = {
	"slash": [
		preload("res://Audio/SFX/Attack_SFX/Slash/slash1.mp3"),
		preload("res://Audio/SFX/Attack_SFX/Slash/slash2.mp3"),
		preload("res://Audio/SFX/Attack_SFX/Slash/slash3.mp3")
	]
}

@export_category("Sound Effect Audio Variables")
var walking = preload("res://Audio/SFX/Movement SFX/horsewalking.mp3")
@export var walkTime : Timer

const SPEED = 900 
const JUMP_VELOCITY = -400.0
var currentHealth
var awaitingForControls = false
var isAttacking = false
signal Attacking
var selfFlip
var flipCountdown = 3
var flipLocked = 0

#Hurtbox for the boss is really big so you can actually hit, make 3 modes where one is easy, one is normal, one is hard, for now its easy for easier understanding.
func _ready() -> void:
	youWin = preload("res://Scene/youWin.tscn")
	if awaitingForControls:
		velocity.x =0
	currentHealth = currentHealth
	animSprite.play("Start")
func _physics_process(delta: float) -> void:
	if awaitingForControls:
		velocity.x =0
		
	
	if flipLocked > 0:
		flipLocked -= delta
	if velocity.x < 0:
		animSprite.flip_h = false
	if velocity.x > 0:
		animSprite.flip_h = true
	if randf() < (1.0/300.0) && !awaitingForControls:
		emitFlip()
	if isAttacking && !awaitingForControls:
		if randf() < (1.0/250.0):
			emitFlip()
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta
		
		
	if animSprite.animation == "Dash" or animSprite.animation == "Attack" or animSprite.animation == "Attack_Melee":
	
		
		if walkTime.time_left <=0:
			walkSFX.pitch_scale = randf_range(0.8,1.2)
			walkSFX.play()
			walkTime.start(0.5)

	move_and_slide()
	
	if not awaitingForControls:
		if global_position.x <= min_x:
			global_position.x = min_x
			velocity.x = abs(velocity.x) if velocity.x != 0 else SPEED
			trigger_wall_attack()
		elif global_position.x >= max_x:
			global_position.x = max_x
			velocity.x = -abs(velocity.x) if velocity.x != 0 else -SPEED
			trigger_wall_attack()
			
func trigger_wall_attack() -> void:
	if flipLocked > 0 or isAttacking:
		return
	flipLocked = 2.0
	if getChance():
		choose_attack()
	else:
		animSprite.play("Dash")
func choose_attack() -> void:
	var attacks: Array[Callable] = [
		attack_arrow_rain,
		attack_melee_slash,
		#Later attacks can be added here, make sure to follow thiis for future boss fights
	]
	attacks.pick_random().call()
	
#Add boss phases and also make the animation calling less repetitive and add a function to choose animation unless already added, also make phases unlocked more random attacks
#Or allow for more harsher attacks.
#Make the arrows more faster as the phases of the boss fight continue
#also make it so that there is a arrows flying up animation to have a reaction timer before the barrage swarms in; A telegraph or indicator.
#Put telegraphs for every attack so its seeable instead of too harsh
func attack_arrow_rain() -> void:
	isAttacking = true
	animSprite.play("Attack")
	arrowNode.start_attack()
	await arrowNode.attack_finished
	_finish_attack()	

func attack_melee_slash() -> void:
	#For this attack, i have an attack_melee and attack_wait, so make it so that when the ghost of khan gets close to the player, then it resumes the animation.
	isAttacking = true
	animSprite.play("Attack_Melee")
	await get_tree().create_timer(1.5).timeout
	soundEffects("slash")
	animationPlayer.play("attack_melee")
	await animationPlayer.animation_finished
	_finish_attack()
	
#Add an  attack that spawns in armies troopers of himself, then make it so that the army troopers, if they take damager, inflicts damage upon the ghost of khan too
#Also add in a 1v1 ghost of khan and a transition into phase two, of him getting onto his horse for phase 2 to 3
#Phase 4 is then his horse riding off, you mount onto it, then ghost of khan becomes big and you have to fight him with mutliple attacks upon you while you fight the armies and him
#then he is downed, finish him type sh
	
func _finish_attack() -> void:
	isAttacking = false
	resetAnim()
	animSprite.play("Dash")
	
func emitFlip(prority = false) -> void:
	if flipLocked <= 0:
		velocity.x = -velocity.x
		if prority:
			trigger_wall_attack()
		
		
		

func set_health(amount : int):
	currentHealth = amount
	healthBar.set_health(currentHealth)
	healthBar.on_health_changed(currentHealth)

func take_damage(amount : float):
	#fix the fact that if you get hit spammed, boss gets stun locked and its impossible for him to move
	var lastAnimation
	var lastFrame
	var lastVelocity
	print("OW")
	if animSprite.animation != "Hurt":
		lastAnimation = animSprite.animation
	else: if animSprite.animation == "Hurt":
		lastAnimation = "Dash"
	lastFrame = animSprite.frame
	if velocity.x != 0:
		lastVelocity = velocity.x
	else: if velocity.x == 0:
		if animSprite.flip_h == false:
			lastVelocity = -SPEED
		if animSprite.flip_h == true:
			lastVelocity	= SPEED		
	velocity.x =0
	animationPlayer.play("hurt")
	await animationPlayer.animation_finished
	velocity.x = lastVelocity
	animSprite.play(lastAnimation)
	
	for i in range(randi_range(0,5)):
		
		if animationPlayer.current_animation != "hurt":
			print("Flipped!")
			await get_tree().create_timer(randf_range(0,1.2)).timeout
			emitFlip()
	print("BACK ON!")
	animSprite.frame = lastFrame
	
	currentHealth-=amount
	if currentHealth <=0:
		get_tree().call_deferred("change_scene_to_packed", youWin)
		queue_free()
		
		
		
		
		
	healthBar.on_health_changed(currentHealth)
	
func awaitControls(yes : bool):
	if yes:
		awaitingForControls = true	
		animSprite.play("Start")
	if !yes:
		awaitingForControls =false
		animSprite.play("Dash")
		velocity.x = -SPEED
		


func soundEffects(action : String, soundList = "", db : float = 0) -> void:
	if sfx_library.has(action):
		var sound = sfx_library[action]
		var selected_sound = null
		if sound is Dictionary:
			if sound.has(soundList):
				selected_sound = sound.pick_random()
		elif sound is Array:
			selected_sound = sound.pick_random()
		if selected_sound is AudioStream:
			sfx.stream = selected_sound
			sfx.pitch_scale = randf_range(0.8,1.2)
			sfx.volume_db = db
			sfx.play()
		else:
			print("no audio stream for: ",action + " ", soundList)
	else:
		print("No sound list found for ", action)
	pass


func getChance() -> bool:
	if !isAttacking:
		return randf() < (1.0/2.0)
	return false
		
func resetAnim() ->void:
	animationPlayer.play("RESET")
	
