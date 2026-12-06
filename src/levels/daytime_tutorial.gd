class_name DaytimeTutorial
extends Node
## Stage-local onboarding. The stage owns enemies and applies its usual attack slots.

signal safety_changed()

enum Step { INACTIVE, INTRO, BASICS, ADVANCED }

const MOVE_DISTANCE: float = 24.0
const MOVE_HINT: String = "Move with WASD.  •  T skips the tutorial."
const TARGET_HINT: String = "Press E to switch targets.  •  T skips."
const FIND_HINT: String = "Move near an enemy or wait for the next wave.  •  T skips."
const HORIZONTAL_HINT: String = "Hold Left Click and draw a horizontal line to hit.  •  T skips."
const VERTICAL_HINT: String = "Hold Left Click and draw a vertical line to hit.  •  T skips."

var player: Player
var drawer: SpellDrawer
var selector: TargetSelector
var combat: SpellCombat
var hint: Label

var _step: Step = Step.INACTIVE
var _previous_position: Vector2
var _distance: float = 0.0
var _switched: bool = false
var _horizontal_hit: bool = false
var _vertical_hit: bool = false
var _lightning_prompted: bool = false
var _showing_lightning_prompt: bool = false
var _lightning_resolved: bool = false
var _reaction_shown: bool = false
var _heal_prompted: bool = false
var _heal_caption_pending: bool = false
var _heal_caption_shown: bool = false
var _overlay: DialogueOverlay
var _caption_timer: Timer


func _ready() -> void:
	_caption_timer = Timer.new()
	_caption_timer.one_shot = true
	add_child(_caption_timer)
	_overlay = DialogueOverlay.new()
	_overlay.name = &"TutorialDialogue"
	_overlay.use_tutorial_dialogue_ui = true
	_overlay.dismiss_key = KEY_T
	_overlay.dismiss_requested.connect(dismiss)
	add_child(_overlay)
	_overlay.sequence.sequence_completed.connect(_on_dialogue_completed)
	_overlay.sequence.line_changed.connect(_on_dialogue_line_changed)
	_caption_timer.timeout.connect(_overlay.sequence.advance)
	selector.target_cycled.connect(_on_target_cycled)
	_step = Step.INTRO
	_set_gameplay_input(false)
	_overlay.start(DaytimeStory.tutorial_intro())


func blocks_aggression() -> bool:
	return _step == Step.INTRO or _step == Step.BASICS


func blocks_spell_input() -> bool:
	return _step == Step.INTRO


func set_guide_open(open: bool) -> void:
	if _step == Step.ADVANCED:
		_overlay.visible = not open and _overlay.sequence.is_active()
		_caption_timer.paused = open


func _unhandled_key_input(event: InputEvent) -> void:
	if _step != Step.INACTIVE and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T or event.physical_keycode == KEY_T:
			get_viewport().set_input_as_handled()
			dismiss()


func _physics_process(_delta: float) -> void:
	if _step != Step.BASICS or _distance >= MOVE_DISTANCE:
		return
	var displacement: Vector2 = player.position - _previous_position
	_previous_position = player.position
	_distance += maxf(0.0, displacement.dot(player.read_input_direction()))
	if _distance >= MOVE_DISTANCE:
		refresh_targets()


func refresh_targets() -> void:
	if _step != Step.BASICS:
		return
	if _distance < MOVE_DISTANCE:
		hint.text = MOVE_HINT
		return

	var available: int = selector.get_candidates().size()
	if available == 1:
		_switched = true
	if not _switched and available > 1:
		hint.text = TARGET_HINT
	elif _horizontal_hit and _vertical_hit and _switched:
		_finish_basics()
	elif available == 0:
		hint.text = FIND_HINT
	elif not _horizontal_hit:
		hint.text = HORIZONTAL_HINT
	else:
		hint.text = VERTICAL_HINT


func observe_action(spell: StringName) -> void:
	if _step == Step.BASICS:
		match spell:
			EventBus.SPELL_HORIZONTAL:
				_horizontal_hit = true
			EventBus.SPELL_VERTICAL:
				_vertical_hit = true
		refresh_targets()
	if _step != Step.INACTIVE and spell == EventBus.SPELL_LIGHTNING:
		_lightning_resolved = true
		if _showing_lightning_prompt:
			_overlay.sequence.advance()
		else:
			refresh_power()


func observe_damage(amount: int) -> void:
	if _step != Step.ADVANCED or amount <= 0 or _heal_prompted:
		return
	if player == null or not player.is_alive():
		return
	_heal_prompted = true
	_heal_caption_pending = true
	refresh_power()


func refresh_power() -> void:
	if _step != Step.ADVANCED:
		return
	var full: bool = player.ultimate_points >= player.max_ultimate
	if full and not _lightning_resolved:
		if _heal_prompted:
			hint.text = GameplayTranslation.TUTORIAL_LIGHTNING_HINT % [combat.basic_hit_charge, combat.heal_cost]
		else:
			hint.text = GameplayTranslation.TUTORIAL_LIGHTNING_ONLY_HINT % [combat.basic_hit_charge]
	elif _heal_prompted:
		hint.text = GameplayTranslation.TUTORIAL_HEAL_HINT % [combat.basic_hit_charge, combat.heal_cost]
	else:
		hint.text = GameplayTranslation.TUTORIAL_POWER_HINT % [combat.basic_hit_charge, player.max_ultimate]
	if not full and _showing_lightning_prompt:
		_overlay.sequence.advance()
		return
	if _overlay.sequence.is_active():
		return
	if _lightning_resolved and not _reaction_shown:
		_reaction_shown = true
		_overlay.start(DaytimeStory.tutorial_lightning_reaction())
	elif full and not _lightning_prompted and not _lightning_resolved:
		_lightning_prompted = true
		_showing_lightning_prompt = true
		_overlay.start(DaytimeStory.tutorial_lightning())
	elif _heal_caption_pending and not _heal_caption_shown:
		_heal_caption_pending = false
		_heal_caption_shown = true
		_overlay.start(DaytimeStory.tutorial_heal(combat.heal_cost))


func dismiss() -> void:
	if _step == Step.INACTIVE:
		return
	_step = Step.INACTIVE
	_heal_caption_pending = false
	_caption_timer.paused = false
	_caption_timer.stop()
	hint.hide()
	_overlay.sequence.skip()
	_set_gameplay_input(true)
	safety_changed.emit()


func finish_first_wave_practice() -> void:
	# Clearing the practice wave also finishes the safe portion of onboarding.
	if _step == Step.BASICS:
		_finish_basics()


func _finish_basics() -> void:
	_step = Step.ADVANCED
	safety_changed.emit()
	_overlay.blocks_input = false
	_overlay.start(DaytimeStory.tutorial_power())
	refresh_power()


func _on_dialogue_completed(_skipped: bool) -> void:
	if _step == Step.INTRO:
		_step = Step.BASICS
		_set_gameplay_input(true)
		_previous_position = player.position
		hint.show()
		refresh_targets()
	elif _step == Step.ADVANCED:
		_showing_lightning_prompt = false
		_caption_timer.stop()
		refresh_power()


func _on_dialogue_line_changed(line: DialogueLine, _index: int) -> void:
	if _step == Step.ADVANCED:
		var display_length: int = maxi(line.text_id.length(), line.text_en.length())
		_caption_timer.start(clampf(float(display_length) / 20.0, 2.5, 8.0))


func _on_target_cycled() -> void:
	if _step == Step.BASICS:
		_switched = true
		refresh_targets()


func _set_gameplay_input(enabled: bool) -> void:
	drawer.cancel_current_stroke()
	drawer.input_enabled = enabled
	player.input_enabled = enabled and player.is_alive()
	selector.input_enabled = enabled
