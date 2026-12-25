class_name GhostOfKhan extends CharacterBody2D

@onready var animSprite = $KhanAnimations
@onready var animationPlayer = $KhanAnimation

@onready var melee_hitbox: MyHitbox = $MyHitbox

@export_category("Attack Systems")
@export var arrowNode: ArrowRain

@onready var youWin = preload("res://Scene/youWin.tscn")
@export var walkSFX : AudioStreamPlayer2D
@export var sfx : AudioStreamPlayer2D

@export_category("Arena Boundaries")
@export var arena_left_x : float = -700.0 # Left arena
@export var arena_right_x : float = 700.0 # Right arena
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

@export_category("Combat Settings")
@export var player: Player
@export var desired_hit_distance: float = 75.0
@export var melee_timeout: float = 2.0
@export var recovery_duration: float = 0.65
@export var windup_speed: float = 1.5
@export var slash_speed: float = 1.0
@export var visible_margin: float = 140.0

@export_category("Stagger Settings")

@export_range(1,5) var staggers_required: int = 2
@export var downed_duration: float = 3.0
@export var downed_damage_multiplier: float = 2.0

var downed_color: Color = Color("FFB347")

var stagger_count: int = 0
var dodge_registered: bool = false
var downed_pending: bool = false
var recovery_direction: float = -1.0



const WAIT_START_FRAME := 17
const SWING_LEAD_TIME := 0.22
const VISUAL_CONTACT_FRAME := 37


const SPEED = 900 
const JUMP_VELOCITY = -400.0
var currentHealth: int
var max_health: int
var awaitingForControls = false
enum State {
	NEUTRAL,
	ARROW_RAIN,
	MELEE_APPROACH,
	MELEE_WINDUP,
	MELEE_HOLD,
	MELEE_SLASH,
	RECOVERY,
	DOWNED
}
var current_state: State = State.NEUTRAL
var state_timer: float = 0.0

var selfFlip
var flipCountdown = 3
var flipLocked = 0
var damage_tween: Tween

#Hurtbox for the boss is really big so you can actually hit, make 3 modes where one is easy, one is normal, one is hard, for now its easy for easier understanding.
func _ready() -> void:
	melee_hitbox.attack_dodged.connect(_on_attack_dodged)
	youWin = preload("res://Scene/youWin.tscn")
	
	if awaitingForControls:
		velocity.x =0
		
	Events.boss_hp_changed.emit(currentHealth, max_health)
	
	animSprite.frame_changed.connect(_on_khan_frame_changed)
	
	arrowNode.attack_finished.connect(_on_arrow_rain_finished)
	
	animSprite.play("Start")

func _on_attack_dodged(defender: Node) -> void:
	if defender == player:
		register_successful_dodge()
func rai_is_ahead() -> bool:
	var facing := 1.0 if animSprite.flip_h else -1.0
	var gap := player.global_position.x - global_position.x
	return gap * facing > 0.0 and velocity.x * facing > 0.0

func _on_khan_frame_changed() -> void:
	if awaitingForControls or currentHealth <= 0:
		return
	if animSprite.animation != "Attack_Melee":
		return
	if current_state == State.MELEE_WINDUP:
		if animSprite.frame >= WAIT_START_FRAME:
			change_state(State.MELEE_HOLD)
	elif current_state == State.MELEE_SLASH:
		if animSprite.frame == VISUAL_CONTACT_FRAME:
			# Keep the accelerated update from skipping the contact pose.
			animSprite.speed_scale = 0.0
			animSprite.set_deferred("speed_scale", slash_speed)
			if rai_is_ahead():
				animationPlayer.play("attack_melee")
				animationPlayer.advance(0.0)
			soundEffects("slash")
	
func change_state(new_state: State) -> void:
	if current_state == new_state:
		return
	if current_state == State.ARROW_RAIN:
		arrowNode._cancel_attack()
	current_state = new_state
	state_timer = 0
	
	var state_name: String = State.keys()[current_state].to_lower()
	
	Events.boss_state_changed.emit(state_name)
	
	print("Khan State: ", state_name)
	
	animSprite.speed_scale = 1.0
	
	match current_state:
		
		State.NEUTRAL:
			resetAnim()
			animSprite.play("Dash")
		State.ARROW_RAIN:
			animSprite.play("Attack")
			arrowNode.start_attack()
		State.MELEE_APPROACH:
			animSprite.play("Dash")
		State.MELEE_WINDUP:
			animSprite.speed_scale = windup_speed
			animSprite.play("Attack_Melee")
			animSprite.set_frame_and_progress(0,0.0)
		State.MELEE_HOLD:
			animSprite.play("Attack_Wait")
			animSprite.set_frame_and_progress(0,0.0)
		State.MELEE_SLASH:
			dodge_registered = false
			var wait_frame: int = animSprite.frame
			var wait_progress: float = animSprite.frame_progress
			
			# Match frame 37 to the remaining travel time at commitment.
			var start_frame := WAIT_START_FRAME + wait_frame + wait_progress
			var gap := absf(player.global_position.x - global_position.x)
			var seconds := (gap - desired_hit_distance) / closing_speed()
			var lead := clampf(seconds, 1.0 / Engine.physics_ticks_per_second, SWING_LEAD_TIME)
			var fps: float = animSprite.sprite_frames.get_animation_speed("Attack_Melee")
			animSprite.speed_scale = (VISUAL_CONTACT_FRAME - start_frame) / (fps * lead)
			animSprite.play("Attack_Melee")
			
			animSprite.set_frame_and_progress(WAIT_START_FRAME + wait_frame, wait_progress)
			
		State.RECOVERY:
			resetAnim()
			animSprite.play("Dash")
			
		State.DOWNED:
			recovery_direction = signf(velocity.x)
			
			if recovery_direction == 0:
				recovery_direction = -1.0
				
			velocity.x = 0
			
			animationPlayer.stop()
			$MyHitbox/attackBox.disabled = true
			walkSFX.stop()
			
			animSprite.play("Hurt")
			animSprite.self_modulate = downed_color


func closing_speed() -> float:
	return maxf(1.0, (velocity.x - player.velocity.x) * signf(velocity.x))

func calculate_strike_distance() -> float:
	return desired_hit_distance + closing_speed() * SWING_LEAD_TIME

func is_khan_visible() -> bool:
	var screen_position := get_global_transform_with_canvas().origin
	var screen_width := get_viewport_rect().size.x
	
	return (
		screen_position.x >= visible_margin and screen_position.x <= screen_width - visible_margin
	)
func register_successful_dodge() -> void:
	if current_state != State.MELEE_SLASH:
		return
	if dodge_registered:
		return
		
	dodge_registered = true
	stagger_count +=1
	
	print("Succesful dodge! Stagger: ", stagger_count, "/", staggers_required)
	
	if stagger_count >= staggers_required:
		stagger_count = 0
		downed_pending = true
		
func update_state(delta: float) -> void:
	state_timer += delta
	
	match current_state:
		
		State.NEUTRAL:
			pass

		State.ARROW_RAIN:
			pass
			
		State.MELEE_APPROACH:
			if is_khan_visible():
				change_state(State.MELEE_WINDUP)
			elif state_timer >= 2.0:
				change_state(State.RECOVERY)
		State.MELEE_WINDUP:
			if state_timer >= 1.0:
				change_state(State.MELEE_HOLD)
			
		State.MELEE_HOLD:
			var distance_x := (
				player.global_position.x - global_position.x
			)
			
			
			if (
				absf(distance_x) <= calculate_strike_distance()
				and rai_is_ahead()
				and is_khan_visible()
			):
				change_state(State.MELEE_SLASH)
			elif state_timer >= melee_timeout:
				change_state(State.RECOVERY)
		State.MELEE_SLASH:
			if not animSprite.is_playing() or state_timer >= 2.5:
				change_state(State.RECOVERY)


		State.RECOVERY:
			if state_timer >= recovery_duration:
				change_state(State.NEUTRAL)
				
		State.DOWNED:
			velocity.x = 0
			
			if state_timer >= downed_duration:
				animSprite.self_modulate = Color.WHITE
				
				velocity.x = recovery_direction * SPEED
				
				flipLocked = 0.5
				
				change_state(State.NEUTRAL)
func _physics_process(delta: float) -> void:
	if awaitingForControls or currentHealth <= 0:
		velocity.x = 0
		return
	if downed_pending:
		downed_pending = false
		change_state(State.DOWNED)
		
	update_state(delta)
	
	if current_state == State.DOWNED:
		return
		
	
	if flipLocked > 0:
		flipLocked -= delta
	if velocity.x < 0:
		animSprite.flip_h = false
	if velocity.x > 0:
		animSprite.flip_h = true

	if not is_on_floor():
		velocity += get_gravity() * delta
		
		
	if animSprite.animation == "Dash" or animSprite.animation == "Attack" or animSprite.animation == "Attack_Melee":
	
		
		if walkTime.time_left <=0:
			walkSFX.pitch_scale = randf_range(0.8,1.2)
			walkSFX.play()
			walkTime.start(0.5)

	move_and_slide()
	# End the active hitbox on the pass, without cutting off the follow-through.
	if animationPlayer.current_animation == &"attack_melee" and not rai_is_ahead():
		animationPlayer.stop()
		$MyHitbox/attackBox.disabled = true
	
	if not awaitingForControls:
		enforce_arena_bounds()
			
func trigger_wall_attack() -> void:
	if flipLocked > 0:
		return
	if current_state != State.NEUTRAL:
		return
	flipLocked = 2.0
	if randf() < 0.65:
		choose_attack()
		
func choose_attack() -> void:
	var attacks: Array[State] = [
		State.ARROW_RAIN,
		State.MELEE_APPROACH
		#Later attacks can be added here, make sure to follow thiis for future boss fights
	]
	change_state(attacks.pick_random())
	
#Add boss phases and also make the animation calling less repetitive and add a function to choose animation unless already added, also make phases unlocked more random attacks
#Or allow for more harsher attacks.
#Make the arrows more faster as the phases of the boss fight continue
#also make it so that there is a arrows flying up animation to have a reaction timer before the barrage swarms in; A telegraph or indicator.
#Put telegraphs for every attack so its seeable instead of too harsh

func _on_arrow_rain_finished() -> void:
	if current_state == State.ARROW_RAIN and currentHealth > 0:
		change_state(State.NEUTRAL)
		
func interrupt_arrow_rain() -> void:
	if current_state != State.ARROW_RAIN:
		return
	if currentHealth <= 0:
		arrowNode._cancel_attack()
		return
	change_state(State.NEUTRAL)
#Add an  attack that spawns in armies troopers of himself, then make it so that the army troopers, if they take damager, inflicts damage upon the ghost of khan too
#Also add in a 1v1 ghost of khan and a transition into phase two, of him getting onto his horse for phase 2 to 3
#Phase 4 is then his horse riding off, you mount onto it, then ghost of khan becomes big and you have to fight him with mutliple attacks upon you while you fight the armies and him
#then he is downed, finish him type sh
	

	


func set_health(amount : int):
	max_health = amount
	currentHealth = max_health

func take_damage(amount : float):
	if currentHealth <= 0 or awaitingForControls:
		return
		
	if current_state == State.DOWNED:
		amount *= downed_damage_multiplier
		
	currentHealth = maxi(0,currentHealth - roundi(amount))
	
	Events.boss_hp_changed.emit(currentHealth,max_health)
	
	if currentHealth <= 0:
		interrupt_arrow_rain()
		Events.fight_ended.emit(true)
		get_tree().call_deferred("change_scene_to_packed", youWin)
		return
		
	damage_flash()
	
func damage_flash() -> void:
	if damage_tween and damage_tween.is_valid():
		damage_tween.kill()
	animSprite.modulate = Color(1.0,0.35,0.35)
	
	damage_tween = create_tween()
	
	damage_tween.tween_property(animSprite, "modulate", Color.WHITE, 0.12)
	
func awaitControls(yes : bool) -> void:
	awaitingForControls = yes
	
	if current_state == State.DOWNED:
		if yes:
			animSprite.pause()
		else:
			animSprite.play()
		return
	
	if yes:
		velocity.x = 0
	else:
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


func resetAnim() ->void:
	animationPlayer.play("RESET")
	
func enforce_arena_bounds() -> void:
	global_position.x = clampf(global_position.x, arena_left_x, arena_right_x)
	
	if global_position.x <= arena_left_x and velocity.x <= 0:
		velocity.x = SPEED
		animSprite.flip_h = true
		trigger_wall_attack()
	elif global_position.x >= arena_right_x and velocity.x >= 0:
		velocity.x = -SPEED
		animSprite.flip_h = false
		trigger_wall_attack()
		
