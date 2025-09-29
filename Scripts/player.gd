extends CharacterBody2D

@export_group("Player Physics")
@export var speed = 130.0
@export var base_jump_velocity = -370.0
@export var base_float_gravity: float = 980.0
@export var base_default_gravity: float = 980.0

@export_group("Time Effects")
@export var effect_duration_minutes: float = 7.0
@export var min_gravity_multiplier: float = 0.2
@export var min_jump_multiplier: float = 0.65

@export_group("Grapple")
@export var grapple_speed: float = 450.0
@export var grapple_max_distance: float = 600.0 # Max length of the rope
@export var grapple_acceleration: float = 1200.0 # How quickly the rope pulls you

# --- MODIFIED: Health Group ---
@export_group("Health")
@export var max_health = 250
# --- NEW: This value can now be changed in the Inspector ---
@export var med_heal_amount: int = 50
@onready var current_health: int = max_health
signal healthChanged
signal scraps_updated(new_amount) # A signal to update the in-game UI
signal meds_updated(new_amount)

# --- Sound Effects ---
@export_group("Sounds")
@export var land_sounds: Array[AudioStream]
@export var grapple_fire_sound: AudioStream
@export var gun_fire_sound: AudioStream
@export var interact_sound: AudioStream

# --- Private State Variables ---
var _is_grappling: bool = false
var _grapple_target: Vector2 = Vector2.ZERO
var _is_grapple_aiming: bool = false
var _can_fire_grapple: bool = false
var _grapple_hit_normal: Vector2 = Vector2.ZERO
var _active_gravity_areas: Array[Area2D] = []
var is_dead: bool = false
var _was_on_floor: bool = false
var _current_jump_velocity: float
var _current_default_gravity: float
var _current_float_gravity: float
var _time_elapsed: float = 0.0

# --- In-Level Currency ---
var scraps_in_level: int = 0
var meds_in_level: int = 0

# --- Node References ---
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var line_2d: Line2D = $Line2D
@onready var scrap_label: Label = $"../CanvasLayer/Label"
@onready var meds_label: Label = $"../CanvasLayer/MedsLabel"
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sfx_player: AudioStreamPlayer2D = $WalkSoundPlayer
@onready var grapple_sound_player: AudioStreamPlayer2D = $Grappling
@onready var gun_sound_player: AudioStreamPlayer2D = $GunSoundPlayer
@onready var interact_sound_player: AudioStreamPlayer2D = $InteractSoundPlayer
@onready var wait_timer: Timer = $WaitTimer

var direc: int = 1

func _ready() -> void:
	scraps_in_level = 0
	meds_in_level = 0
	if is_instance_valid(scrap_label): scrap_label.text = str(scraps_in_level)
	if is_instance_valid(meds_label): meds_label.text = str(meds_in_level)
	
	if is_instance_valid(line_2d):
		line_2d.width = 2.0
		line_2d.add_point(Vector2.ZERO)
		line_2d.add_point(Vector2.ZERO)
		line_2d.visible = false
	
	_current_jump_velocity = base_jump_velocity
	_current_default_gravity = base_default_gravity
	_current_float_gravity = base_float_gravity

func _physics_process(delta: float) -> void:
	if is_dead: return
	update_physics_over_time(delta)
	
	if Input.is_action_just_pressed("InteractLoot"):
		if interact_sound: interact_sound_player.stream = interact_sound; interact_sound_player.play()
	if Input.is_action_just_pressed("use_med"): use_med()

	if Input.is_action_just_pressed("grapple"):
		_is_grapple_aiming = not _is_grapple_aiming
		if not _is_grapple_aiming and is_instance_valid(line_2d): line_2d.visible = false

	if Input.is_action_just_pressed("Fire"):
		if _is_grapple_aiming and _can_fire_grapple:
			_grapple_target += _grapple_hit_normal * 2.0
			_is_grappling = true
			_is_grapple_aiming = false
			if grapple_fire_sound: grapple_sound_player.stream = grapple_fire_sound; grapple_sound_player.play()
		elif not _is_grapple_aiming and not _is_grappling:
			if gun_fire_sound: gun_sound_player.stream = gun_fire_sound; gun_sound_player.play()

	if _is_grapple_aiming: handle_grapple_aiming()

	if _is_grappling:
		if Input.is_action_just_pressed("ui_accept"):
			_is_grappling = false
			if is_instance_valid(line_2d): line_2d.visible = false
			velocity.y = _current_jump_velocity
			grapple_sound_player.stop()
		else:
			var direction_to_target = global_position.direction_to(_grapple_target)
			velocity = direction_to_target * grapple_speed
			if is_instance_valid(line_2d):
				line_2d.visible = true
				line_2d.set_point_position(0, Vector2.ZERO)
				line_2d.set_point_position(1, to_local(_grapple_target))
			if global_position.distance_to(_grapple_target) < 20.0:
				_is_grappling = false
				velocity = Vector2.ZERO
				if is_instance_valid(line_2d): line_2d.visible = false
				grapple_sound_player.stop()
			move_and_slide()
			_was_on_floor = is_on_floor()
			return

	if not is_on_floor():
		velocity.y += (_current_float_gravity if velocity.y < 0 else _current_default_gravity) * delta
	
	if not _active_gravity_areas.is_empty():
		for area in _active_gravity_areas:
			if is_instance_valid(area):
				var pull_direction = (area.global_position - global_position).normalized()
				var pull_strength = area.get("pull_strength") if area.has_method("get") else 0
				velocity += pull_direction * pull_strength * delta
			else: _active_gravity_areas.erase(area)

	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = _current_jump_velocity

	var direction := Input.get_axis("MoveBack", "MoveFront")
	if direction: velocity.x = direction * speed
	else: velocity.x = move_toward(velocity.x, 0, speed)
	
	_update_animation()
	move_and_slide()

	if not _was_on_floor and is_on_floor():
		if not land_sounds.is_empty():
			sfx_player.stream = land_sounds.pick_random()
			sfx_player.play()
	_was_on_floor = is_on_floor()

func _update_animation():
	var new_animation = "idle"
	if not is_on_floor(): new_animation = "jump"
	elif abs(velocity.x) > 5: new_animation = "walk"
	if animated_sprite_2d.animation != new_animation: animated_sprite_2d.play(new_animation)
	animated_sprite_2d.flip_h = get_global_mouse_position().x < global_position.x
	direc = -1 if animated_sprite_2d.flip_h else 1

func update_physics_over_time(delta: float):
	_time_elapsed += delta
	var effect_duration_seconds = effect_duration_minutes * 60.0
	var progress = clamp(_time_elapsed / effect_duration_seconds, 0.0, 1.0)
	var target_jump_velocity = base_jump_velocity * min_jump_multiplier
	_current_jump_velocity = lerp(base_jump_velocity, target_jump_velocity, progress)
	var target_default_gravity = base_default_gravity * min_gravity_multiplier
	_current_default_gravity = lerp(base_default_gravity, target_default_gravity, progress)
	var target_float_gravity = base_float_gravity * min_gravity_multiplier
	_current_float_gravity = lerp(base_float_gravity, target_float_gravity, progress)

func handle_grapple_aiming():
	if not is_instance_valid(line_2d): return
	line_2d.visible = true
	var mouse_pos = get_global_mouse_position()
	var player_pos = global_position
	var space_state = get_world_2d().direct_space_state
	var ray_end = player_pos + player_pos.direction_to(mouse_pos) * grapple_max_distance
	var query = PhysicsRayQueryParameters2D.create(player_pos, ray_end)
	query.exclude = [self]
	var result = space_state.intersect_ray(query)
	line_2d.set_point_position(0, Vector2.ZERO)
	if result:
		_can_fire_grapple = true
		_grapple_target = result.position
		_grapple_hit_normal = result.normal
		line_2d.default_color = Color.WHITE
		line_2d.set_point_position(1, to_local(result.position))
	else:
		_can_fire_grapple = false
		line_2d.default_color = Color.RED
		line_2d.set_point_position(1, to_local(ray_end))

func take_damage_player(amount: int):
	if is_dead: return
	current_health -= amount
	healthChanged.emit()
	if current_health <= 0: die()

func die():
	is_dead = true
	animated_sprite_2d.play("death")
	collision_shape.call_deferred("set_disabled", true)
	sfx_player.stop(); grapple_sound_player.stop(); gun_sound_player.stop(); interact_sound_player.stop()
	wait_timer.start()

func _on_effect_detector_area_entered(area: Area2D):
	if area.has_method("get") and area.get("pull_strength") and not area in _active_gravity_areas:
		_active_gravity_areas.append(area)

func _on_effect_detector_area_exited(area: Area2D):
	if area in _active_gravity_areas: _active_gravity_areas.erase(area)

func is_grappling() -> bool: return _is_grappling

func collect_scraps(amount: int):
	scraps_in_level += amount
	if is_instance_valid(scrap_label): scrap_label.text = str(scraps_in_level)
	scraps_updated.emit(scraps_in_level)

func spend_scraps(amount: int) -> bool:
	if scraps_in_level >= amount:
		scraps_in_level -= amount
		if is_instance_valid(scrap_label): scrap_label.text = str(scraps_in_level)
		scraps_updated.emit(scraps_in_level)
		return true
	else:
		return false

func collect_meds(amount: int):
	meds_in_level += amount
	if is_instance_valid(meds_label): meds_label.text = str(meds_in_level)
	meds_updated.emit(meds_in_level)

# --- MODIFIED: This function now uses the 'med_heal_amount' variable ---
func use_med():
	if meds_in_level > 0 and current_health < max_health:
		meds_in_level -= 1
		current_health = min(current_health + med_heal_amount, max_health)
		if is_instance_valid(meds_label): meds_label.text = str(meds_in_level)
		healthChanged.emit()
		meds_updated.emit(meds_in_level)
	else:
		pass

func get_scraps_in_level() -> int: return scraps_in_level

func _on_wait_timer_timeout() -> void:
	get_tree().change_scene_to_file("res://Scenes/return_scene.tscn")
