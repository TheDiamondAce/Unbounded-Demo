class_name Player extends CharacterBody2D

@onready var animSprite = $Rai_Animation 
@onready var animationPlayer =$VisualRoot/FightingFrameData
@onready var visualRoot = $VisualRoot
@onready var myHitbox =$Rai_Animation/MyHitbox
@onready var myHurtBox = $MyHurtBox
@onready var hurtArea = $MyHurtBox/hurtArea


@export_category("Dash Variables")
var is_backdashing: bool = false
@export var fox_buffer_duration: float = 0.16
@export var air_momentum_retention: float = 0.65
@export var air_decelration: float = 1800.0

var fox_buffer_timer: float = 0

@export var invincibility_duration: float = 0.16
@export var impVelocity : float
@export var dashTime = .3
@export var cooldownDuration : float
var invincibility_timer: float = 0.0

@export_category("Stats Variables")

@export var youLoseScene : PackedScene

@export_category("Action Variables")
@export var isWeaving = false
@export var comboDuration : float
@export var attackArea : Area2D
@export var maxComboLength : int
@export var hurtBoxLayer : Area2D

@export_category("Attack Timing")
@export var punch_duration: float = 0.18
@export var hook_duration: float = 0.28
@export var kick_duration: float = 0.32

var attack_timer: float = 0.0

	

@export_category("Sound Variables")
@export var sfx : AudioStreamPlayer2D

@export_category("Arena Boundaries")
@export var arena_left_x: float = -470.0
@export var arena_right_x: float = 470.0

#@onready var straightPunch = preload("res://FrameDataSystemV1/Rai/straight_punch.tscn")
#@export var hitbox_shape : CollisionShape2D
#@export var stats : Stats
 
const SPEED = 300.0
const JUMP_VELOCITY = -400.0

var dash_duration = 0
var cooldown = 0
var isdashing = false
var isAttacking = false
var isDodging = false
var flipped = 1	
var isDucking = false
var isInAir = false
var isIdle = false
var canAirDash = true
var inputSequence = []	
var comboTimer = 0.0
var direction
var direction_offset = 7
var currentHealth: int
var max_health: int
var comboList: Array[Dictionary] = [
	{
		"name": "corkscrew",
		"inputs": ["left", "right", "left", "right"],
		"airborne": true,
		"duration": 0.5,
		"play_sprite": false
	},
	{
		"name": "corkscrew",
		"inputs": ["right", "left", "right", "left"],
		"airborne": true,
		"duration": 0.5,
		"play_sprite": false	
	}
]
var currentCombo: Dictionary = {}
var isInCombo: bool = false	
var awaitingForControls = false
var sfxPlaying = false	
var sfx_library = { 
	#punch sound effects
	"punch": [
		preload("res://Audio/SFX/Attack_SFX/Punches/punch_sfx1.mp3"),
		preload("res://Audio/SFX/Attack_SFX/Punches/punch_sfx2.mp3"),
		preload("res://Audio/SFX/Attack_SFX/Punches/punch_sfx3.mp3")
	],
	#dash sound effects
	"dash": [
		preload("res://Audio/SFX/Movement SFX/Dash/dash2.mp3"),
		preload("res://Audio/SFX/Movement SFX/Dash/dash3.mp3"),
	],
	"corkscrew": [ preload("res://Audio/SFX/Attack_SFX/Combos/Corkscrew/corkscrew1.mp3")],
	
	"hit": {
		
		"light": preload("res://Audio/SFX/Attack_SFX/Hits/hit1_light.mp3"),
		"medium": preload("res://Audio/SFX/Attack_SFX/Hits/hit1_medium.mp3"),
		"hard": preload("res://Audio/SFX/Attack_SFX/Hits/hit1_hard.mp3")
		
	}	
}

func _ready() -> void:
	Events.player_hp_changed.emit(currentHealth, max_health)
	
func _physics_process(delta: float) -> void:
	invincibility_timer = maxf(invincibility_timer-delta, 0.0)
	if isAttacking:
		attack_timer -= delta
		if attack_timer <= 0.0:
			finish_attack()
			

	
	combo_excecute()
	input()
	#fix this ungodly hitbox thingy whatever ts is and make it more better. This is just to fix the fact that hitbox doesnt flip properly.
	if animSprite.flip_h == true:
		myHitbox.scale.x = -1
		myHurtBox.scale.x = -1
	if animSprite.flip_h == false:
		myHitbox.scale.x = 1
		myHurtBox.scale.x = 1
	if direction == -1:
		direction_offset = direction*7 - 9
	if direction == 1:
		direction_offset = direction*7
			
	#TEMP TEMP TEMP REMOVE LATER
	if Input.is_action_just_pressed("restart"):
		get_tree().change_scene_to_file("res://Scene/Ghost_Of_Khan.tscn")
		
	if comboTimer >0:
		comboTimer -= delta
	animation()
	
	direction = Input.get_axis("left", "right")
		
	if isdashing:
		velocity.x = flipped *impVelocity
		
	elif isAttacking and is_on_floor():
		velocity.x = 0.0
		
	elif fox_buffer_timer > 0.0 and not is_on_floor():
		fox_buffer_timer = maxf(fox_buffer_timer - delta, 0.0)
		
		var target_speed: float = direction * SPEED
		
		velocity.x = move_toward(
			velocity.x,
			target_speed,
			air_decelration * delta
		)
	elif direction and not isDodging:
		velocity.x = direction * SPEED
		animSprite.flip_h = direction < 0
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		
	move_and_slide()
	enforce_area_bounds()
	
	# Add the gravity.
	if not is_on_floor():
		if fox_buffer_timer > 0.0:
			velocity += get_gravity() * delta * 0.25
		else:
			velocity += get_gravity() * delta
		isInAir = true	
	else:
		canAirDash = true
		isInAir = false
		fox_buffer_timer = 0.0
		
	if cooldown > 0:
		cooldown -=delta	
	
	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor() and not isAttacking and not isdashing:
		velocity.y = JUMP_VELOCITY
	if !isdashing and direction !=0:
		flipped = sign(direction)
	if Input.is_action_just_pressed("dash") and cooldown <= 0 and canAirDash and not isAttacking:
		start_dash()
		if !is_on_floor():
			canAirDash = false
	if isdashing:
		dash_duration -= delta
		velocity.x = flipped * impVelocity
		velocity.y = 0
		
	if dash_duration <0 && isdashing == true:
		end_dash()
		
		

		
func start_dash() -> void:
	var dash_input := Input.get_axis("left", "right")
	var facing := -1 if animSprite.flip_h else 1
	
	is_backdashing = dash_input == 0 and is_on_floor()
	
	if is_backdashing:
		flipped = -facing
		animSprite.play("hop")
		animationPlayer.play("hop")
	else:
		flipped = signf(dash_input) if dash_input != 0 else facing
		animSprite.flip_h = flipped < 0
		
		animSprite.play("dash")
		animationPlayer.play("dash")
	isdashing =true
	dash_duration = dashTime
	cooldown = cooldownDuration
		
	invincibility_timer = invincibility_duration
	velocity.y = 0
	
	
func is_invincible() -> bool:
	return invincibility_timer > 0
	

	
func end_dash() -> void:
	isdashing = false
	is_backdashing = false
	
	if is_on_floor():
		velocity.x = Input.get_axis("left", "right") * SPEED
		fox_buffer_timer= 0.0
	else:
		velocity.x *= air_momentum_retention
		fox_buffer_timer = fox_buffer_duration
		
	resetAnim()
	
func start_attack(attack_name: StringName, duration: float, play_sprite: bool = true) -> void:
	if isAttacking or isdashing:
		return
	isAttacking = true
	attack_timer = duration
	
	if is_on_floor():
		velocity.x = 0.0
		
	hurtBoxLayer.changeLayer(5,5)
	animSprite.z_index = 1
	
	animationPlayer.play(attack_name)
	
	if play_sprite:
		animSprite.play(attack_name)
		
func finish_attack() -> void:
	isAttacking = false
	attack_timer  = 0.0
	
	isInCombo = false
	currentCombo = {}
	resetAnim()
	animationPlayer.advance(0.0)
	
	
	
	

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.

func animation() -> void:
	if isdashing or isAttacking:
		return
	if isInCombo and not currentCombo.is_empty():
		start_attack(currentCombo["name"], currentCombo["duration"], currentCombo["play_sprite"])
		return
	if Input.is_action_just_pressed("attack") and is_on_floor():
		if Input.is_action_pressed("weave"):
			start_attack("kick", kick_duration)
		elif Input.is_action_pressed("duck"):
			start_attack("hook", hook_duration)
		else:
			start_attack("punch", punch_duration)
		return
			
			
	if !isInCombo:
	
			
		if Input.get_axis("left", "right") != 0 and is_on_floor() and not isDodging:
			animSprite.play("walk")
		else: 
			animationPlayer.play("idle")
			hurtBoxLayer.changeLayer(5,5)
			animSprite.z_index = 1
			

		#duck animations
		if Input.is_action_pressed("duck"):
			animationPlayer.play("duck")
			if Input.is_action_pressed("dodge_left") and !isAttacking:
				animSprite.play("duck_left")
				hurtBoxLayer.changeLayer(4,4)
				animSprite.z_index =0
			else: if Input.is_action_pressed("dodge_right") and !isAttacking:
				animSprite.play("duck_right")
				hurtBoxLayer.changeLayer(6,6)
				animSprite.z_index=2
			else:
				hurtBoxLayer.changeLayer(5,5)
				animSprite.z_index=1
				animSprite.play("duck")
		
		
		#weave animations		
		if Input.is_action_pressed("weave"):
			animationPlayer.play("weave")
			isWeaving = true	
			if Input.is_action_pressed("dodge_left") and !isAttacking:
				animSprite.play("weave_left")
				hurtBoxLayer.changeLayer(4,4)
				animSprite.z_index = 0
			else: if Input.is_action_pressed("dodge_right") and !isAttacking:
				animSprite.play("weave_right")
				hurtBoxLayer.changeLayer(6,6)
				animSprite.z_index = 2
				
			else:
				animSprite.play("weave")
				hurtBoxLayer.changeLayer(5,5)
				animSprite.z_index = 1
				
		if Input.is_action_pressed("weave") || Input.is_action_pressed("duck"):
			isDodging = true	
		else: if !Input.is_action_pressed("weave") || !Input.is_action_pressed("duck"):
			isDodging = false
		
		# idle animations
		if (
			Input.get_axis("left", "right") == 0
			and is_on_floor()
			and not isAttacking
			and not isDodging
		):
			animSprite.play("idle")
			animationPlayer.play("idle")
		
		if velocity.y < 0 and not is_on_floor() and !isdashing:
			animSprite.play("jumping")
		if velocity.y > 0 and not is_on_floor() and !isdashing:
			animSprite.play("falling")

func soundEffects(action : String, soundList = "", db : float = 0) -> void:
	if sfx_library.has(action):
		var sound = sfx_library[action]
		var selected_sound = null
		if sound is Dictionary:
			if sound.has(soundList):
				selected_sound = sound[soundList]
		elif sound is Array:
			selected_sound = sound.pick_random()
		
		if selected_sound is AudioStream:
			sfx.stream = selected_sound
			sfx.pitch_scale = randf_range(0.8,1.2)
			sfx.volume_db = db
			sfx.play()		
		else:
			print("No audio stream for: ",action + " ", soundList)	
	else:
		print("No sound list found for ", action)

		pass
func set_health(amount : float):
	max_health = int(amount)
	currentHealth = max_health
	
func take_damage(amount: float):
	if currentHealth <= 0:
		return
	if is_invincible():
		print("Dodged!")
		return
	
	currentHealth = maxi(0,currentHealth-roundi(amount))
	
	Events.player_hp_changed.emit(currentHealth, max_health)
	
	if amount > 0 and amount <=30:
		soundEffects("hit", "light")
	elif amount > 30 and amount <= 70:
		soundEffects("hit", "medium")
	elif amount > 70:
		soundEffects("hit", "hard", 10)
	if currentHealth <= 0:
		Events.fight_ended.emit(false)
		get_tree().call_deferred("change_scene_to_packed", youLoseScene)
		
		
func input() -> void:
	if Input.is_action_just_pressed("left"):
		record_input("left")
	if Input.is_action_just_pressed("right"):
		record_input("right")
	"""if Input.is_action_just_pressed("jump"):
		record_input("jump")"""
	if Input.is_action_just_pressed("dash"):
		record_input("dash")
	if Input.is_action_just_pressed("attack"):
			record_input("punch")

	#duck animations
	if Input.is_action_pressed("duck"):
		if Input.is_action_just_pressed("attack"):
			record_input("hook")
		else: if Input.is_action_just_pressed("dodge_left"):
			record_input("duck_left")
		else: if Input.is_action_just_pressed("dodge_right"):
			record_input("duck_right")
		else: if Input.is_action_just_pressed("duck"):
			record_input("duck")
		
	#weave animations		
	if Input.is_action_pressed("weave"):
		if Input.is_action_just_pressed("attack"):
			record_input("kick")
		else: if Input.is_action_just_pressed("dodge_left"):
			record_input("weave_left")
		else: if Input.is_action_just_pressed("dodge_right"):
			record_input("weave_right")
		else: if Input.is_action_just_pressed("weave"):
			record_input("weave")
		pass


func start_combo_timer():
	comboTimer = comboDuration	

func check_combos() -> void:
	if isAttacking or isdashing:
		return
	for combo in comboList:
		var airborne: bool = combo["airborne"]
		
		if airborne == is_on_floor():
			continue
		var required_inputs: Array = combo["inputs"]
		
		if inputSequence == required_inputs:
			currentCombo = combo
			isInCombo = true
			
			comboTimer = 0.0
			inputSequence.clear()
			return
	if inputSequence.size() >= maxComboLength:
		inputSequence.clear()
func combo_excecute() -> void:
	pass
	
func record_input(action):
	if comboTimer <= 0:
		inputSequence = []
		start_combo_timer()
		inputSequence.append(action)
		print(action)
		print(inputSequence)
		check_combos()
	else: if comboTimer > 0:
		inputSequence.append(action)
		print(action)
		print(inputSequence)
		comboTimer = comboDuration
		check_combos()	
		
func awaitControls(yes : bool):
	if yes:
		self.set_physics_process(false)
		awaitingForControls = true
		animSprite.play("idle")
		velocity = Vector2.ZERO
	if !yes:
		self.set_physics_process(true)
		awaitingForControls = false
			
func resetAnim() -> void:
	animationPlayer.play("RESET")
	
func enforce_area_bounds() -> void:
	global_position.x = clampf(
		global_position.x, arena_left_x, arena_right_x
	)
