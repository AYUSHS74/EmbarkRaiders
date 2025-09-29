# gravity_puller.gd
extends Area2D

@export var pull_strength: float = 980.0
@export var effect_duration: float = 4.0 # How many seconds the pull lasts

@onready var lifetime_timer: Timer = $Timer
@onready var gravity_puller: Area2D = $"."

func _ready() -> void:
	# --- Start Countdown to Destruction ---
	gravity_puller.gravity = 100
	lifetime_timer.wait_time = effect_duration
	lifetime_timer.start()


func _on_timer_timeout() -> void:
	# The timer has finished, so we remove the effect from the game.
	queue_free()
