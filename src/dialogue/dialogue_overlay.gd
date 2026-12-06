class_name DialogueOverlay
extends CanvasLayer
## Temporary native view for a DialogueSequence. Replace the view by connecting
## to sequence_started, line_changed and sequence_completed on the same model.

signal dismiss_requested()

const MODAL_LAYER: int = 30
const CAPTION_LAYER: int = 15

@export var blocks_input: bool = true:
	set(value):
		blocks_input = value
		layer = MODAL_LAYER if value else CAPTION_LAYER
		if _controls != null:
			_controls.visible = value
			_layout_controls()
var dismiss_key: Key = KEY_NONE
var reveal_backdrop: Texture2D
var reveal_line_index: int = 0
var sequence: DialogueSequence = DialogueSequence.new()

var _preference: LanguagePreference
var _speaker: Label
var _body: Label
var _controls: Label
var _margins: MarginContainer
var _backdrop: TextureRect
var _line: DialogueLine
var _mouse_armed: bool = false
var _space_armed: bool = false
var _skip_armed: bool = false


func _ready() -> void:
	layer = MODAL_LAYER if blocks_input else CAPTION_LAYER
	_preference = get_node("/root/Localization") as LanguagePreference
	_preference.language_changed.connect(_on_language_changed)
	sequence.line_changed.connect(_show_line)
	sequence.sequence_completed.connect(_on_completed)
	if reveal_backdrop != null:
		_build_backdrop()
	_build_controls()
	hide()


func start(lines: Array[DialogueLine]) -> void:
	if sequence.is_active():
		return
	_mouse_armed = false
	_space_armed = false
	_skip_armed = false
	show()
	sequence.start(lines)


func _input(event: InputEvent) -> void:
	if not blocks_input or not sequence.is_active():
		return
	if event is InputEventMouse or event is InputEventKey or event is InputEventAction:
		get_viewport().set_input_as_handled()

	# Require a press and release observed by this overlay. A release from
	# Start, a combat drag or the animation skip cannot advance a new overlay.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_mouse_armed = not event.double_click
		elif _mouse_armed:
			_mouse_armed = false
			sequence.advance()
	elif event is InputEventKey and not event.echo:
		var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		if code != KEY_NONE and code == dismiss_key and event.pressed:
			dismiss_requested.emit()
			return
		match code:
			KEY_SPACE:
				if not event.pressed and _space_armed:
					_space_armed = false
					sequence.advance()
				else:
					_space_armed = event.pressed
			KEY_ESCAPE:
				if not event.pressed and _skip_armed:
					_skip_armed = false
					sequence.skip()
				else:
					_skip_armed = event.pressed


func _build_backdrop() -> void:
	var darkness: ColorRect = ColorRect.new()
	darkness.color = Color.BLACK
	darkness.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(darkness)
	darkness.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_backdrop = TextureRect.new()
	_backdrop.name = &"PaintedWorld"
	_backdrop.texture = reveal_backdrop
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.hide()
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_controls() -> void:
	_margins = MarginContainer.new()
	add_child(_margins)
	_margins.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margins.add_child(panel)
	var padding: MarginContainer = MarginContainer.new()
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		padding.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(padding)
	var labels: VBoxContainer = VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padding.add_child(labels)
	_speaker = Label.new()
	_speaker.name = &"Speaker"
	labels.add_child(_speaker)
	_body = Label.new()
	_body.name = &"DialogueText"
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	labels.add_child(_body)
	_controls = Label.new()
	_controls.name = &"DialogueControls"
	_controls.text = "Left Click / Space   ·   Esc to skip"
	if dismiss_key == KEY_T:
		_controls.text += "   ·   T dismisses tutorial"
	_controls.visible = blocks_input
	labels.add_child(_controls)
	_layout_controls()


func _layout_controls() -> void:
	if blocks_input:
		_margins.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_margins.offset_left = 32.0
		_margins.offset_right = -32.0
		_margins.offset_top = -210.0
		_margins.offset_bottom = -24.0
	else:
		# Combat captions stay above the arena and leave the POWER gauge visible.
		_margins.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_margins.offset_left = -355.0
		_margins.offset_right = 355.0
		_margins.offset_top = 8.0
		_margins.offset_bottom = 96.0


func _show_line(line: DialogueLine, index: int) -> void:
	if _backdrop != null:
		_backdrop.visible = index >= reveal_line_index
	_line = line
	_on_language_changed(_preference.get_language())


func _on_language_changed(_language: StringName) -> void:
	if _line != null:
		_speaker.text = _line.speaker
		_body.text = _line.localized_text(_preference)


func _on_completed(_skipped: bool) -> void:
	_line = null
	hide()
