class_name DaytimeTutorial
extends Node
## Stage-local onboarding. The stage owns enemies and applies its usual attack slots.

signal safety_changed()

enum Step { INACTIVE, INTRO, BASICS, TRANSITION, ADVANCED }

const MOVE_DISTANCE: float = 24.0
const MOVE_HINT: String = "Move with WASD.  •  T skips the tutorial."
const TARGET_HINT: String = "Press E to switch targets.  •  T skips."
const FIND_HINT: String = "Move near an enemy or wait for the next wave.  •  T skips."
const HORIZONTAL_HINT: String = "Hold Left Click and draw a horizontal line to hit.  •  T skips."
const VERTICAL_HINT: String = "Hold Left Click and draw a vertical line to hit.  •  T skips."
const DEFEAT_HINT: String = "Defeat both training enemies to start!  •  T skips."
const CAPTION_SECONDS: float = 8.0
const LIGHTNING_REACTION_BEAT_SECONDS: float = 2.5

## Quinta's human-authored spell diagrams (Figma 153:222-153:225 / Tutorial 150:487).
const SPELL_DIAGRAM_HORIZONTAL: Texture2D = preload("res://assets/sprites/ui/spells/spell_diagram_horizontal.png")
const SPELL_DIAGRAM_VERTICAL: Texture2D = preload("res://assets/sprites/ui/spells/spell_diagram_vertical.png")
const SPELL_DIAGRAM_LIGHTNING: Texture2D = preload("res://assets/sprites/ui/spells/spell_diagram_lightning.png")
const SPELL_DIAGRAM_HEART: Texture2D = preload("res://assets/sprites/ui/spells/spell_diagram_heart.png")

const DIAGRAM_BASICS_SIZE: float = 128.0
const DIAGRAM_BASICS_TOP: float = 138.0
const DIAGRAM_LIGHTNING_SIZE: float = 128.0
const DIAGRAM_HEART_SIZE: float = 144.0
const DIAGRAM_BUBBLE_GAP: float = 14.0
const DIAGRAM_ADVANCED_MIN_TOP: float = 260.0
const DIAGRAM_ADVANCED_MAX_TOP: float = 392.0
const DIAGRAM_FADE_DURATION: float = 0.18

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
var _showing_heal_prompt: bool = false
var _guide_open: bool = false
var _active_diagram: StringName = &""
var _overlay: DialogueOverlay
var _caption_timer: Timer
var _diagram_layer: CanvasLayer
var _diagram_rect: TextureRect
var _diagram_tween: Tween


func _ready() -> void:
	_caption_timer = Timer.new()
	_caption_timer.one_shot = true
	add_child(_caption_timer)
	_overlay = DialogueOverlay.new()
	_overlay.name = &"TutorialDialogue"
	_overlay.use_tutorial_dialogue_ui = true
	_overlay.dismiss_key = KEY_T
	_overlay.dismiss_requested.connect(dismiss)
	_overlay.tutorial_bubble_resized.connect(_on_tutorial_bubble_resized)
	add_child(_overlay)
	_build_diagram_layer()
	_overlay.sequence.sequence_completed.connect(_on_dialogue_completed)
	_overlay.sequence.line_changed.connect(_on_dialogue_line_changed)
	_caption_timer.timeout.connect(_overlay.sequence.advance)
	selector.target_cycled.connect(_on_target_cycled)
	_step = Step.INTRO
	_set_gameplay_input(false)
	_overlay.start(DaytimeStory.tutorial_intro())


func _exit_tree() -> void:
	_kill_diagram_tween()


func blocks_aggression() -> bool:
	return _step == Step.INTRO or _step == Step.BASICS


func blocks_spell_input() -> bool:
	return _step == Step.INTRO


func set_guide_open(open: bool) -> void:
	_guide_open = open
	if _step == Step.ADVANCED:
		_overlay.visible = not open and _overlay.sequence.is_active()
		_caption_timer.paused = open
	_sync_diagram_visibility()


func get_active_diagram() -> StringName:
	return _active_diagram


func get_diagram_rect() -> Rect2:
	if _diagram_layer == null or not _diagram_layer.visible or _diagram_rect == null:
		return Rect2()
	return _diagram_rect.get_global_rect()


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
		_set_diagram(&"")
		return

	var available: int = selector.get_candidates().size()
	if available == 1:
		_switched = true
	if not _switched and available > 1:
		hint.text = TARGET_HINT
		_set_diagram(&"")
	elif available == 0:
		hint.text = FIND_HINT
		_set_diagram(&"")
	elif not _horizontal_hit:
		hint.text = HORIZONTAL_HINT
		_set_diagram(&"horizontal")
	elif not _vertical_hit:
		hint.text = VERTICAL_HINT
		_set_diagram(&"vertical")
	else:
		# QA-23: Normal Safe Training completion requires both practice enemies to be defeated.
		hint.text = DEFEAT_HINT
		_set_diagram(&"")


func observe_action(spell: StringName) -> void:
	if _step == Step.BASICS:
		match spell:
			EventBus.SPELL_HORIZONTAL:
				_horizontal_hit = true
			EventBus.SPELL_VERTICAL:
				_vertical_hit = true
		refresh_targets()
	if _step != Step.ADVANCED:
		return
	if spell == EventBus.SPELL_LIGHTNING:
		_lightning_resolved = true
		if _showing_lightning_prompt:
			_overlay.sequence.advance()
		else:
			refresh_power()
	elif spell == EventBus.SPELL_LOVE:
		_heal_caption_pending = false
		if _showing_heal_prompt:
			_overlay.sequence.advance()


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
	if _overlay.sequence.is_active():
		return
	if _lightning_resolved and not _reaction_shown:
		_reaction_shown = true
		_showing_lightning_prompt = false
		_showing_heal_prompt = false
		_set_diagram(&"")
		_overlay.start(DaytimeStory.tutorial_lightning_reaction())
	elif full and not _lightning_prompted and not _lightning_resolved:
		_lightning_prompted = true
		_showing_lightning_prompt = true
		_showing_heal_prompt = false
		_overlay.start(DaytimeStory.tutorial_lightning())
		_set_diagram(&"lightning")
	elif _heal_caption_pending and not _heal_caption_shown:
		_heal_caption_pending = false
		_heal_caption_shown = true
		_showing_lightning_prompt = false
		_showing_heal_prompt = true
		_overlay.start(DaytimeStory.tutorial_heal(combat.heal_cost))
		_set_diagram(&"love")


func dismiss() -> void:
	if _step == Step.INACTIVE:
		return
	retire_guidance()
	_set_gameplay_input(true)
	safety_changed.emit()


## Ends guidance without interrupting live combat input at the wave cutoff.
func retire_guidance() -> void:
	if _step == Step.INACTIVE:
		return
	_step = Step.INACTIVE
	_heal_caption_pending = false
	_showing_lightning_prompt = false
	_showing_heal_prompt = false
	_set_diagram(&"")
	_caption_timer.paused = false
	_caption_timer.stop()
	hint.hide()
	hint.text = ""
	_overlay.sequence.skip()


func finish_training_practice() -> void:
	# Clearing the training roster also finishes the safe portion of onboarding.
	if _step == Step.BASICS:
		_finish_basics()


func _finish_basics() -> void:
	_step = Step.TRANSITION
	hint.hide()
	hint.text = ""
	_set_diagram(&"")
	safety_changed.emit()


func begin_combat_guidance() -> void:
	if _step != Step.TRANSITION:
		return
	_step = Step.ADVANCED
	hint.show()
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
		_showing_heal_prompt = false
		_set_diagram(&"")
		_caption_timer.stop()
		refresh_power()


func _on_dialogue_line_changed(_line: DialogueLine, index: int) -> void:
	if _step != Step.ADVANCED:
		return
	var duration: float = CAPTION_SECONDS
	if _reaction_shown and not _showing_lightning_prompt and not _showing_heal_prompt:
		duration = LIGHTNING_REACTION_BEAT_SECONDS if index == 0 else CAPTION_SECONDS - LIGHTNING_REACTION_BEAT_SECONDS
	_caption_timer.start(duration)


func _on_target_cycled() -> void:
	if _step == Step.BASICS:
		_switched = true
		refresh_targets()


func _set_gameplay_input(enabled: bool) -> void:
	drawer.cancel_current_stroke()
	drawer.input_enabled = enabled
	player.input_enabled = enabled and player.is_alive()
	selector.input_enabled = enabled


func _build_diagram_layer() -> void:
	_diagram_layer = CanvasLayer.new()
	_diagram_layer.name = &"TutorialSpellDiagram"
	_diagram_layer.layer = DialogueOverlay.CAPTION_LAYER
	_diagram_layer.visible = false
	add_child(_diagram_layer)

	_diagram_rect = TextureRect.new()
	_diagram_rect.name = &"SpellDiagramArt"
	_diagram_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diagram_rect.focus_mode = Control.FOCUS_NONE
	_diagram_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_diagram_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_diagram_rect.anchor_left = 0.5
	_diagram_rect.anchor_right = 0.5
	_diagram_rect.anchor_top = 0.0
	_diagram_rect.anchor_bottom = 0.0
	_diagram_layer.add_child(_diagram_rect)


func _set_diagram(pattern: StringName) -> void:
	if _diagram_layer == null or _diagram_rect == null:
		return
	var changed: bool = _active_diagram != pattern
	_active_diagram = pattern
	var tex: Texture2D = _diagram_texture_for(pattern)
	if tex == null:
		_kill_diagram_tween()
		_diagram_rect.texture = null
		_diagram_layer.visible = false
		return
	_diagram_rect.texture = tex
	_layout_diagram(_overlay.get_tutorial_bubble_bottom_y())
	_sync_diagram_visibility()
	if changed and _diagram_layer.visible and is_inside_tree():
		_kill_diagram_tween()
		_diagram_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_diagram_tween = create_tween()
		_diagram_tween.tween_property(_diagram_rect, "modulate:a", 1.0, DIAGRAM_FADE_DURATION) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _diagram_texture_for(pattern: StringName) -> Texture2D:
	match pattern:
		&"horizontal":
			return SPELL_DIAGRAM_HORIZONTAL
		&"vertical":
			return SPELL_DIAGRAM_VERTICAL
		&"lightning":
			return SPELL_DIAGRAM_LIGHTNING
		&"love":
			return SPELL_DIAGRAM_HEART
		_:
			return null


func _layout_diagram(bubble_bottom: float) -> void:
	if _diagram_rect == null or _active_diagram.is_empty():
		return
	var side: float = DIAGRAM_BASICS_SIZE
	var top_y: float = DIAGRAM_BASICS_TOP
	if _step == Step.ADVANCED:
		side = DIAGRAM_HEART_SIZE if _active_diagram == &"love" else DIAGRAM_LIGHTNING_SIZE
		if bubble_bottom > 0.0:
			top_y = clampf(bubble_bottom + DIAGRAM_BUBBLE_GAP, DIAGRAM_ADVANCED_MIN_TOP, DIAGRAM_ADVANCED_MAX_TOP)
		else:
			top_y = DIAGRAM_ADVANCED_MIN_TOP
	var half_side: float = side * 0.5
	_diagram_rect.offset_left = -half_side
	_diagram_rect.offset_right = half_side
	_diagram_rect.offset_top = top_y
	_diagram_rect.offset_bottom = top_y + side


func _sync_diagram_visibility() -> void:
	if _diagram_layer == null:
		return
	var has_art: bool = not _active_diagram.is_empty() and _diagram_rect != null and _diagram_rect.texture != null
	var step_allows: bool = _step == Step.BASICS or (
		_step == Step.ADVANCED and (_showing_lightning_prompt or _showing_heal_prompt) and _overlay.sequence.is_active()
	)
	_diagram_layer.visible = has_art and step_allows and not _guide_open


func _on_tutorial_bubble_resized(bottom_y: float) -> void:
	if _step == Step.ADVANCED and not _active_diagram.is_empty():
		_layout_diagram(bottom_y)


func _kill_diagram_tween() -> void:
	if _diagram_tween != null and _diagram_tween.is_valid():
		_diagram_tween.kill()
	_diagram_tween = null
	if _diagram_rect != null and is_instance_valid(_diagram_rect):
		_diagram_rect.modulate = Color.WHITE
