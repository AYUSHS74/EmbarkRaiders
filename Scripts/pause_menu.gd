extends Control

@onready var panel_container_2: PanelContainer = $PanelContainer2
@onready var panel_container: PanelContainer = $PanelContainer
@onready var label: Label = $Label

func _ready() -> void:
	visible = false

func resume():
	get_tree().paused = false
	
func pause():
	get_tree().paused = true
	
func testEsc():
	if Input.is_action_just_pressed("pauseMenu") && get_tree().paused == false:
		visible = true
		pause()
	elif Input.is_action_just_pressed("pauseMenu") && get_tree().paused == true:
		visible = false
		resume()

func _on_resume_pressed() -> void:
	visible = false
	resume()

func _on_settings_pressed() -> void:
	pass # Replace with function body.

func _on_exit_pressed() -> void:
	label.visible = true
	panel_container.visible = false
	panel_container_2.visible = true

func _process(delta: float) -> void:
	testEsc()


func _on_back_pressed() -> void:
	label.visible = false
	panel_container.visible = true
	panel_container_2.visible = false


func _on_ok_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/return_scene.tscn")
