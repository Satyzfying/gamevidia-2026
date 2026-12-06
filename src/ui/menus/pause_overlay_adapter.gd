extends Node

signal resume_requested()
signal main_menu_requested()


func _ready() -> void:
	var view: PauseMenu = PauseMenu.new()
	view.pause_layer = 25
	view.set_pause_button_visible(false)
	view.resume_requested.connect(_request_resume)
	view.quit_requested.connect(_request_main_menu)
	add_child(view)
	view.process_mode = Node.PROCESS_MODE_INHERIT
	view.open_pause()


func _request_resume() -> void:
	resume_requested.emit()


func _request_main_menu() -> void:
	main_menu_requested.emit()
