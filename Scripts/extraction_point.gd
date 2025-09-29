extends Area2D

# --- States ---
enum State { INACTIVE, PINGING, READY }
var current_state = State.INACTIVE

# --- CONFIGURATION (Set these in the Inspector) ---
@export_group("Extraction Cost")
@export var max_extraction_cost: int = 100
@export var free_extraction_time_minutes: float = 6.0

@export_group("Beacon Properties")
@export var hearing_range: float = 450.0
@export var duration: float = 30.0
@export var ping_interval: float = 1.0
@export var extraction_ready_duration: float = 10.0
@export var extraction_scene_path: String = "res://Scenes/main_menu.tscn"

@export_group("Interaction Prompt")
@export var interaction_prompt_text: String = "[E] Activate Beacon"
@export var ready_text: String = "Extraction Ready!"
@export var extract_prompt_text: String = "[E] Extract Now!"

@export_group("Sound")
@export var active_sound: AudioStream
@export var active_sound_volume_db: float = 0.0

# --- Private State Variables ---
var _player_in_range: bool = false
var _player_ref: CharacterBody2D = null
var _current_cost: int = 0
var _can_afford: bool = false

# --- Node References ---
@onready var duration_timer: Timer = $DurationTimer
@onready var ping_timer: Timer = $PingTimer
@onready var extraction_ready_timer: Timer = $ExtractionReadyTimer
@onready var looping_sound_player: AudioStreamPlayer2D = $LoopingSoundPlayer
@onready var interaction_label: Label = $InteractionLabel
@onready var ready_label: Label = $ReadyLabel
@onready var point_light_2d: PointLight2D = $PointLight2D
@onready var extraction_timer_label: Label = $ExtractionTimerLabel


func _ready() -> void:
	self.body_entered.connect(_on_body_entered)
	self.body_exited.connect(_on_body_exited)
	
	duration_timer.timeout.connect(_on_duration_timer_timeout)
	ping_timer.timeout.connect(_on_ping_timer_timeout)
	extraction_ready_timer.timeout.connect(_on_extraction_ready_timer_timeout)
	
	duration_timer.one_shot = true
	extraction_ready_timer.one_shot = true
	
	interaction_label.text = interaction_prompt_text
	interaction_label.visible = false
	
	ready_label.text = ready_text
	ready_label.visible = false
	point_light_2d.color = Color.RED
	
	if not is_instance_valid(extraction_timer_label):
		print("ERROR (ExtractionPoint): Could not find the 'ExtractionTimerLabel' node.")


func _process(delta: float) -> void:
	# If the player is in range, constantly update the interaction prompt with the current cost.
	if _player_in_range and is_instance_valid(_player_ref):
		update_interaction_prompt()
		
		# Check for player input.
		if Input.is_action_just_pressed("InteractLoot"):
			match current_state:
				State.INACTIVE:
					try_to_activate_beacon()
				State.READY:
					extract_player()
	else:
		# Hide the prompt if the player is not in range.
		interaction_label.visible = false

	# This block handles the countdown display for BOTH timers
	if is_instance_valid(extraction_timer_label):
		var timer_is_active = false
		var time_remaining = 0.0
		if not duration_timer.is_stopped():
			time_remaining = duration_timer.time_left
			timer_is_active = true
			extraction_timer_label.modulate = Color.RED
		elif not extraction_ready_timer.is_stopped():
			time_remaining = extraction_ready_timer.time_left
			timer_is_active = true
			extraction_timer_label.modulate = Color.GREEN
		if timer_is_active:
			extraction_timer_label.visible = true
			var minutes = int(time_remaining / 60)
			var seconds = int(time_remaining) % 60
			var time_string = "%02d:%02d" % [minutes, seconds]
			extraction_timer_label.text = time_string
		else:
			extraction_timer_label.visible = false


# --- NEW: This function handles all UI updates and cost calculations ---
func update_interaction_prompt():
	if current_state == State.INACTIVE:
		# 1. Calculate the current cost based on the global timer.
		var free_time_secs = free_extraction_time_minutes * 60.0
		# This requires the GameManager singleton to be set up and running.
		var time_progress = clamp(GameManager.time_elapsed_seconds / free_time_secs, 0.0, 1.0)
		_current_cost = int(lerp(max_extraction_cost, 0, time_progress))
		
		# 2. Check if the player can afford it.
		_can_afford = _player_ref.scraps_in_level >= _current_cost
		
		# 3. Update the label's text and color.
		interaction_label.visible = true
		if _can_afford:
			interaction_label.text = "[E] Activate (%d Scraps)" % _current_cost
			interaction_label.modulate = Color.WHITE
		else:
			interaction_label.text = "Need %d Scraps" % _current_cost
			interaction_label.modulate = Color.RED
	else:
		interaction_label.visible = false


func try_to_activate_beacon():
	if _can_afford:
		# Ask the player to spend the scraps. If successful, activate.
		if _player_ref.spend_scraps(_current_cost):
			activate_beacon()
		else:
			pass
	else:
		pass


func activate_beacon():
	change_state(State.PINGING)
	
	if active_sound:
		looping_sound_player.stream = active_sound
		looping_sound_player.volume_db = active_sound_volume_db
		looping_sound_player.play()
	
	duration_timer.wait_time = duration
	ping_timer.wait_time = ping_interval
	
	duration_timer.start()
	ping_timer.start()


func deactivate_beacon():
	
	if looping_sound_player.playing:
		looping_sound_player.stop()
	
	ping_timer.stop()


func extract_player():
	
	if is_instance_valid(_player_ref) and _player_ref.has_method("get_scraps_in_level"):
		var scraps_collected = _player_ref.get_scraps_in_level()
		CurrencyManager.add_scraps(scraps_collected)
	
	var error = get_tree().change_scene_to_file(extraction_scene_path)
	if error != OK:
		print("ERROR: Could not load extraction scene at path: ", extraction_scene_path)

func change_state(new_state: State):
	if new_state == current_state: return
	current_state = new_state
	
	match new_state:
		State.INACTIVE:
			ready_label.visible = false
			point_light_2d.color = Color.RED
		State.PINGING:
			point_light_2d.color = Color.RED
		State.READY:
			ready_label.text = ready_text
			ready_label.visible = true
			point_light_2d.color = Color.GREEN


func _on_ping_timer_timeout():
	if current_state != State.PINGING:
		return
	
	var all_enemies = get_tree().get_nodes_in_group("enemy")
	
	for enemy in all_enemies:
		var distance_to_enemy = self.global_position.distance_to(enemy.global_position)
		
		if distance_to_enemy <= hearing_range:
			if enemy.has_method("heard_gunshot"):
				enemy.heard_gunshot(self.global_position)


func _on_duration_timer_timeout():
	deactivate_beacon()
	change_state(State.READY)
	
	extraction_ready_timer.wait_time = extraction_ready_duration
	extraction_ready_timer.start()


func _on_extraction_ready_timer_timeout():
	change_state(State.INACTIVE)


func _on_body_entered(body: Node2D):
	if body.is_in_group("player"):
		_player_in_range = true
		_player_ref = body # Store the player reference
		
		match current_state:
			State.READY:
				ready_label.text = extract_prompt_text
				ready_label.visible = true


func _on_body_exited(body: Node2D):
	if body.is_in_group("player"):
		_player_in_range = false
		_player_ref = null # Clear the reference
		interaction_label.visible = false
		
		if current_state == State.READY:
			ready_label.text = ready_text
