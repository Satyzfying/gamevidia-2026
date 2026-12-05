extends Node
## Registers the approved audio catalog and follows the production session.

const MUSIC_IDS: Array[StringName] = [&"main_menu_bgm", &"gameplay_bgm"]
const MENU_MUSIC_ID: StringName = &"configured_menu_music"
const GAMEPLAY_MUSIC_ID: StringName = &"configured_gameplay_music"
const LIGHTNING_SFX_ID: StringName = &"ultimate_attack"
const LIGHTNING_GAIN_DB: float = 14.0
const EFFECT_IDS: Array[StringName] = [
	&"ui_click", &"spell_cast", &"enemy_hit", &"player_hit", &"heal",
	LIGHTNING_SFX_ID, &"enemy_defeat", &"victory", &"game_over",
	&"invalid_gesture", &"target_switch", &"ult_ready", &"attack_impact",
]

## Leave these slots empty until the team approves the release music.
@export var main_menu_music: AudioStream
@export var gameplay_music: AudioStream

var _state: SessionController.State = SessionController.State.MAIN_MENU
var _activated: bool = false
var _has_menu_music: bool = false
var _has_gameplay_music: bool = false


func _ready() -> void:
	var session: SessionController = get_parent() as SessionController
	session.state_changed.connect(_on_state_changed)
	session.menu_action_taken.connect(_on_menu_action)
	for id: StringName in MUSIC_IDS:
		_register(id, "music")
	for id: StringName in EFFECT_IDS:
		_register(id, "sfx")
	_has_menu_music = AudioManager.register_stream(MENU_MUSIC_ID, main_menu_music)
	_has_gameplay_music = AudioManager.register_stream(GAMEPLAY_MUSIC_ID, gameplay_music)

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
		var sfx_gain_db: float = LIGHTNING_GAIN_DB if id == LIGHTNING_SFX_ID else 0.0
		AudioManager.register_stream(id, ResourceLoader.load(path, "AudioStream") as AudioStream, sfx_gain_db)


func _on_state_changed(state: SessionController.State) -> void:
	_state = state
	if _activated:
		_update_music()
	match state:
		SessionController.State.VICTORY:
			AudioManager.stop_effects(&"enemy_defeat", LIGHTNING_SFX_ID)
			EventBus.play_sfx.emit(&"victory")
		SessionController.State.GAME_OVER:
			AudioManager.stop_effects(&"player_hit")
			EventBus.play_sfx.emit(&"game_over")
		_:
			AudioManager.stop_effects(&"ui_click")


func _update_music() -> void:
	AudioManager.stop_music()
	if _state == SessionController.State.MAIN_MENU and _has_menu_music:
		AudioManager.play_music(MENU_MUSIC_ID, true)
	elif _state == SessionController.State.PLAYING and _has_gameplay_music:
		AudioManager.play_music(GAMEPLAY_MUSIC_ID, true)


func _on_menu_action() -> void:
	EventBus.play_sfx.emit(&"ui_click")
