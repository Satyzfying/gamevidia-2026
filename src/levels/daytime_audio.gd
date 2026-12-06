extends Node
## Registers the approved audio catalog and orchestrates BGM/SFX across the production session.
##
## Approved music direction (BATCH-BGM-01):
##   - Main Menu / Opening / Initial Safe Tutorial: Adventure (main_menu_bgm)
##   - Live Combat (all waves & boss, and direct-combat Restart): River Dance (gameplay_bgm)
##   - Victory Celebration: fade out battle BGM cleanly for existing Victory SFX
##   - Ending Dialogue: Adventure at gentle underscore volume (-4.0 dB)
##   - Defeat: fade out battle BGM cleanly for existing Defeat SFX

const MUSIC_IDS: Array[StringName] = [&"main_menu_bgm", &"gameplay_bgm"]
const MENU_MUSIC_ID: StringName = &"configured_menu_music"
const GAMEPLAY_MUSIC_ID: StringName = &"configured_gameplay_music"
const LIGHTNING_SFX_ID: StringName = &"ultimate_attack"
const LIGHTNING_GAIN_DB: float = 14.0
const MENU_FADE_IN_SECONDS: float = 0.35
const COMBAT_CROSSFADE_OUT_SECONDS: float = 0.45
const COMBAT_CROSSFADE_IN_SECONDS: float = 0.45
const OUTCOME_FADE_OUT_SECONDS: float = 0.35
const ENDING_FADE_IN_SECONDS: float = 0.60
const ENDING_MUSIC_GAIN_DB: float = -4.0
const EFFECT_IDS: Array[StringName] = [
	&"ui_click", &"spell_cast", &"enemy_hit", &"player_hit", &"heal",
	LIGHTNING_SFX_ID, &"enemy_defeat", &"victory", &"game_over",
	&"invalid_gesture", &"target_switch", &"ult_ready", &"attack_impact",
]

## Optional Inspector / test overrides; default to the approved catalog BGM tracks when empty.
@export var main_menu_music: AudioStream
@export var gameplay_music: AudioStream

var _session: SessionController
var _state: SessionController.State = SessionController.State.MAIN_MENU
var _activated: bool = false
var _has_menu_music: bool = false
var _has_gameplay_music: bool = false
var _observed_stage: Node
var _observed_tutorial: Node
var _observed_outcome: Node
var _ending_dialogue_started: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_session = get_parent() as SessionController
	_session.state_changed.connect(_on_state_changed)
	_session.menu_action_taken.connect(_on_menu_action)
	for id: StringName in MUSIC_IDS:
		_register(id, "music")
	for id: StringName in EFFECT_IDS:
		_register(id, "sfx")
	var resolved_menu: AudioStream = main_menu_music if main_menu_music != null else AudioManager.get_stream(&"main_menu_bgm")
	var resolved_gameplay: AudioStream = gameplay_music if gameplay_music != null else AudioManager.get_stream(&"gameplay_bgm")
	_has_menu_music = AudioManager.register_stream(MENU_MUSIC_ID, resolved_menu)
	_has_gameplay_music = AudioManager.register_stream(GAMEPLAY_MUSIC_ID, resolved_gameplay)

	AudioManager.process_mode = Node.PROCESS_MODE_ALWAYS
	AudioManager.set_volume(&"Music", 0.42)
	AudioManager.set_volume(&"SFX", 0.66)
	# BATCH-SETTINGS-01: the player's saved Settings mix overrides the approved defaults.
	AudioManager.load_volume_preferences()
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
	_disconnect_observed_nodes()
	AudioManager.stop_music()
	AudioManager.stop_effects()


func _register(id: StringName, category: String) -> void:
	var path: String = "res://assets/audio/%s/%s.ogg" % [category, id]
	if ResourceLoader.exists(path, "AudioStream"):
		var sfx_gain_db: float = LIGHTNING_GAIN_DB if id == LIGHTNING_SFX_ID else 0.0
		AudioManager.register_stream(id, ResourceLoader.load(path, "AudioStream") as AudioStream, sfx_gain_db)


func _on_state_changed(state: SessionController.State) -> void:
	_state = state
	_ending_dialogue_started = false
	_disconnect_observed_nodes()
	_attach_state_observers()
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


func _attach_state_observers() -> void:
	var active_scene: Node = _get_active_session_scene()
	if active_scene == null:
		return
	if _state == SessionController.State.PLAYING:
		_observed_stage = active_scene
		var tutorial: Node = active_scene.get_node_or_null(^"Tutorial")
		if tutorial != null and tutorial.has_signal(&"safety_changed"):
			_observed_tutorial = tutorial
			Signal(_observed_tutorial, &"safety_changed").connect(_on_tutorial_safety_changed)
	elif _state == SessionController.State.VICTORY:
		_observed_outcome = active_scene
		if active_scene.get_node_or_null(^"EndingDialogue") != null:
			_ending_dialogue_started = true
		elif not active_scene.child_entered_tree.is_connected(_on_outcome_child_entered_tree):
			active_scene.child_entered_tree.connect(_on_outcome_child_entered_tree)


func _disconnect_observed_nodes() -> void:
	if is_instance_valid(_observed_tutorial) and _observed_tutorial.has_signal(&"safety_changed"):
		var safety_signal: Signal = Signal(_observed_tutorial, &"safety_changed")
		if safety_signal.is_connected(_on_tutorial_safety_changed):
			safety_signal.disconnect(_on_tutorial_safety_changed)
	if is_instance_valid(_observed_outcome) and _observed_outcome.child_entered_tree.is_connected(_on_outcome_child_entered_tree):
		_observed_outcome.child_entered_tree.disconnect(_on_outcome_child_entered_tree)
	_observed_stage = null
	_observed_tutorial = null
	_observed_outcome = null


func _get_active_session_scene() -> Node:
	if not is_instance_valid(_session):
		return null
	var active: Variant = _session.get(&"_active_scene")
	if active is Node and is_instance_valid(active):
		return active as Node
	return null


func _is_in_safe_tutorial() -> bool:
	if _state != SessionController.State.PLAYING or not is_instance_valid(_observed_tutorial):
		return false
	if not _observed_tutorial.has_method(&"blocks_aggression"):
		return false
	return bool(_observed_tutorial.call(&"blocks_aggression"))


func _on_tutorial_safety_changed() -> void:
	if _state != SessionController.State.PLAYING or not is_instance_valid(_observed_stage):
		return
	if bool(_observed_stage.get(&"_stage_ended")) or bool(_observed_stage.get(&"_result_pending")):
		return
	if _activated:
		_update_music()


func _on_outcome_child_entered_tree(node: Node) -> void:
	if _state != SessionController.State.VICTORY or node == null or node.name != &"EndingDialogue":
		return
	_ending_dialogue_started = true
	if _activated:
		_update_music()


func _update_music() -> void:
	if not _activated:
		return
	match _state:
		SessionController.State.MAIN_MENU, SessionController.State.OPENING:
			if _has_menu_music:
				AudioManager.transition_music(
					MENU_MUSIC_ID,
					true,
					COMBAT_CROSSFADE_OUT_SECONDS,
					MENU_FADE_IN_SECONDS,
					0.0
				)
			else:
				AudioManager.fade_out_music(OUTCOME_FADE_OUT_SECONDS)
		SessionController.State.PLAYING:
			if _is_in_safe_tutorial():
				if _has_menu_music:
					AudioManager.transition_music(
						MENU_MUSIC_ID,
						true,
						COMBAT_CROSSFADE_OUT_SECONDS,
						MENU_FADE_IN_SECONDS,
						0.0
					)
				else:
					AudioManager.fade_out_music(OUTCOME_FADE_OUT_SECONDS)
			elif _has_gameplay_music:
				AudioManager.transition_music(
					GAMEPLAY_MUSIC_ID,
					true,
					COMBAT_CROSSFADE_OUT_SECONDS,
					COMBAT_CROSSFADE_IN_SECONDS,
					0.0
				)
			else:
				AudioManager.fade_out_music(OUTCOME_FADE_OUT_SECONDS)
		SessionController.State.VICTORY:
			if _ending_dialogue_started:
				if _has_menu_music:
					AudioManager.transition_music(
						MENU_MUSIC_ID,
						true,
						OUTCOME_FADE_OUT_SECONDS,
						ENDING_FADE_IN_SECONDS,
						ENDING_MUSIC_GAIN_DB
					)
			else:
				AudioManager.fade_out_music(OUTCOME_FADE_OUT_SECONDS)
		SessionController.State.GAME_OVER:
			AudioManager.fade_out_music(OUTCOME_FADE_OUT_SECONDS)


func _on_menu_action() -> void:
	EventBus.play_sfx.emit(&"ui_click")
