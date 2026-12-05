extends Node
## Registers the approved audio catalog and follows the production session.

const MUSIC_IDS: Array[StringName] = [&"main_menu_bgm", &"gameplay_bgm"]
const EFFECT_IDS: Array[StringName] = [
	&"ui_click", &"spell_cast", &"enemy_hit", &"player_hit", &"heal",
	&"ultimate_attack", &"enemy_defeat", &"victory", &"game_over",
	&"invalid_gesture", &"target_switch", &"ult_ready", &"attack_impact",
]

var _state: SessionController.State = SessionController.State.MAIN_MENU
var _activated: bool = false


func _ready() -> void:
	var session: SessionController = get_parent() as SessionController
	session.state_changed.connect(_on_state_changed)
	session.menu_action_taken.connect(_on_menu_action)
	for id: StringName in MUSIC_IDS:
		_register(id, "music")
	for id: StringName in EFFECT_IDS:
		_register(id, "sfx")

	AudioManager.process_mode = Node.PROCESS_MODE_ALWAYS
	AudioManager.set_volume(&"Music", 0.42)
	AudioManager.set_volume(&"SFX", 0.66)
	_activated = not OS.has_feature("web")
	set_process_input(not _activated)


## The browser unlocks its audio context only after genuine player input.
func _input(event: InputEvent) -> void:
	var activation: bool = (
		(event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
		or (event is InputEventScreenTouch and event.pressed)
		or (event is InputEventKey and event.pressed and not event.echo)
	)
	if activation:
		AudioManager.enable_audio()
		_activated = true
		set_process_input(false)
		_update_music()


func _exit_tree() -> void:
	AudioManager.stop_music()
	AudioManager.stop_effects()


func _register(id: StringName, category: String) -> void:
	var path: String = "res://assets/audio/%s/%s.ogg" % [category, id]
	if ResourceLoader.exists(path, "AudioStream"):
		AudioManager.register_stream(id, ResourceLoader.load(path, "AudioStream") as AudioStream)


func _on_state_changed(state: SessionController.State) -> void:
	_state = state
	if _activated:
		_update_music()


func _update_music() -> void:
	AudioManager.stop_music()
	match _state:
		SessionController.State.MAIN_MENU:
			AudioManager.play_music(&"main_menu_bgm", true)
		SessionController.State.PLAYING:
			AudioManager.play_music(&"gameplay_bgm", true)
		SessionController.State.VICTORY:
			AudioManager.play_music(&"victory")
		SessionController.State.GAME_OVER:
			AudioManager.play_music(&"game_over")


func _on_menu_action() -> void:
	EventBus.play_sfx.emit(&"ui_click")
