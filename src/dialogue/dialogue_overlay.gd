class_name DialogueOverlay
extends CanvasLayer
## View for a DialogueSequence.
##
## Uses Akbar's artist-authored Opening/Closing UI (Figma Stage UI -> Dialogue -
## Opening 150:2 and Dialogue - Closing 160:1417) when presenting Opening
## (`reveal_backdrop != null`), Ending (`name == &"EndingDialogue"`), or explicit
## `use_artist_dialogue_ui = true`, and Akbar's compact speech-bubble Tutorial UI
## (Figma Stage UI -> Dialogue - Tutorial 150:487) when
## `use_tutorial_dialogue_ui = true`.

signal dismiss_requested()
signal tutorial_bubble_resized(bottom_y: float)

const MODAL_LAYER: int = 30
const CAPTION_LAYER: int = 15

const CLOUDS_TEXTURE: Texture2D = preload("res://assets/sprites/backgrounds/daytime_clouds.png")
const BOX_BORDER_TEXTURE: Texture2D = preload("res://assets/sprites/ui/dialogue/dialogue_box_border.png")
const NAMEPLATE_TEXTURE: Texture2D = preload("res://assets/sprites/ui/dialogue/dialogue_nameplate_bg.png")
const SKIP_BUTTON_TEXTURE: Texture2D = preload("res://assets/sprites/ui/dialogue/dialogue_skip_button.png")
const ADVANCE_ARROW_TEXTURE: Texture2D = preload("res://assets/sprites/ui/dialogue/dialogue_advance_arrow.png")
const TUTORIAL_BUBBLE_BORDER_TEXTURE: Texture2D = preload("res://assets/sprites/ui/dialogue/tutorial_bubble_border.png")
const TUTORIAL_BUBBLE_TAIL_TEXTURE: Texture2D = preload("res://assets/sprites/ui/dialogue/tutorial_bubble_tail.png")
const MASCOT_IDLE_PORTRAIT: Texture2D = preload("res://assets/sprites/ui/dialogue/dialogue_mascot_idle.png")
const MASCOT_HAPPY_PORTRAIT: Texture2D = preload("res://assets/sprites/ui/outcome_mascot_victory.png")
const OKAYO_SURPRISED_PORTRAIT: Texture2D = preload("res://assets/sprites/ui/dialogue/dialogue_okayo_surprised.png")
const BODY_FONT: Font = preload("res://assets/fonts/Lexend-SemiBold.ttf")
const SPEAKER_FONT: Font = preload("res://assets/fonts/Kavoon-Regular.ttf")

const DARK_BOX_FILL: Color = Color(1.0, 1.0, 1.0, 0.11)
const BRIGHT_BOX_FILL: Color = Color(7.0 / 255.0, 6.0 / 255.0, 7.0 / 255.0, 0.78)
const SPEAKER_TEXT_COLOR: Color = Color(116.0 / 255.0, 32.0 / 255.0, 32.0 / 255.0, 1.0)
const TUTORIAL_SPEAKER_KURONEKO_COLOR: Color = Color(234.0 / 255.0, 162.0 / 255.0, 115.0 / 255.0, 1.0)
const TUTORIAL_SPEAKER_OKAYO_COLOR: Color = Color(189.0 / 255.0, 240.0 / 255.0, 68.0 / 255.0, 1.0)
const CONTROLS_TEXT_COLOR: Color = Color(1.0, 1.0, 1.0, 0.72)

const TUTORIAL_MODAL_WIDTH: float = 500.0
const TUTORIAL_MODAL_MIN_HEIGHT: float = 114.0
const TUTORIAL_MODAL_LEFT: float = 230.0
const TUTORIAL_MODAL_TOP: float = 148.0
const TUTORIAL_CAPTION_WIDTH: float = 520.0
const TUTORIAL_CAPTION_TOP: float = 140.0
const TUTORIAL_TAIL_KURONEKO_X: float = 120.0
const TUTORIAL_TAIL_OKAYO_X: float = 56.0

# Figma 1920x1080 -> 1280x720 (x 2/3) brushstroke nameplate slots (Opening 150:2 & Closing 160:1417).
const NAMEPLATE_LEFT_OFFSET_LEFT: float = -509.0
const NAMEPLATE_LEFT_OFFSET_RIGHT: float = -235.0
const NAMEPLATE_LEFT_OFFSET_TOP: float = -242.0
const NAMEPLATE_LEFT_OFFSET_BOTTOM: float = -188.0
const NAMEPLATE_LEFT_ROTATION_DEG: float = -3.6
const NAMEPLATE_LEFT_SPEAKER_POS: Vector2 = Vector2(36.0, 8.0)

const NAMEPLATE_RIGHT_OFFSET_LEFT: float = 266.0
const NAMEPLATE_RIGHT_OFFSET_RIGHT: float = 540.0
const NAMEPLATE_RIGHT_OFFSET_TOP: float = -236.0
const NAMEPLATE_RIGHT_OFFSET_BOTTOM: float = -182.0
const NAMEPLATE_RIGHT_ROTATION_DEG: float = 6.5
const NAMEPLATE_RIGHT_SPEAKER_POS: Vector2 = Vector2(44.0, 8.0)

# Exact Figma 1920x1080 -> 1280x720 (x 2/3) portrait staging rects from Opening 4/5/6-8.
const KURONEKO_CENTER_IDLE_RECT: Rect2 = Rect2(339.8, 68.9, 627.2, 627.2)
const KURONEKO_CENTER_HAPPY_RECT: Rect2 = Rect2(352.2, 80.3, 602.5, 602.5)
const KURONEKO_LEFT_RECT: Rect2 = Rect2(107.1, 102.8, 326.2, 326.2)
const OKAYO_ENTRY_RECT: Rect2 = Rect2(1045.0, 145.0, 770.0, 875.3)
const OKAYO_RIGHT_RECT: Rect2 = Rect2(538.0, 96.7, 770.0, 875.3)

# Finalized 7-line Figma Opening storyboard (Opening - 2..8):
#   0-1: dark screen; 2 (Opening - 4): centered idle Kuroneko;
#   3 (Opening - 5): centered happy Kuroneko; 4-6 (Opening - 6..8): dual portraits.
const OPENING_HAPPY_LINE_INDEX: int = 3
const OPENING_DUAL_PORTRAIT_LINE_INDEX: int = 4
const PORTRAIT_TRANSITION_DURATION: float = 0.28
const ARROW_BOB_OFFSET_Y: float = 3.0
const ARROW_BOB_HALF_DURATION: float = 0.65

@export var blocks_input: bool = true:
	set(value):
		blocks_input = value
		layer = MODAL_LAYER if value else CAPTION_LAYER
		if _controls != null:
			_controls.visible = value
			_layout_controls()
@export var use_artist_dialogue_ui: bool = false
@export var use_tutorial_dialogue_ui: bool = false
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
var _clouds_backdrop: TextureRect
var _portrait_layer: Control
var _kuroneko_portrait: TextureRect
var _okayo_portrait: TextureRect
var _skip_button: TextureRect
var _dialogue_box: Control
var _dialogue_fill: Panel
var _dialogue_fill_style: StyleBoxFlat
var _dialogue_frame: TextureRect
var _tutorial_bubble: PanelContainer
var _tutorial_frame: NinePatchRect
var _tutorial_tail: TextureRect
var _tutorial_footer: HBoxContainer
var _nameplate: Control
var _advance_indicator: TextureRect
var _artist_ui_active: bool = false
var _tutorial_ui_active: bool = false
var _portrait_stage: int = 0
var _portrait_tween: Tween
var _arrow_tween: Tween
var _line: DialogueLine
var _mouse_armed: bool = false
var _skip_button_armed: bool = false
var _skip_button_hovered: bool = false
var _space_armed: bool = false
var _skip_armed: bool = false


func _ready() -> void:
	layer = MODAL_LAYER if blocks_input else CAPTION_LAYER
	_tutorial_ui_active = use_tutorial_dialogue_ui and reveal_backdrop == null and not use_artist_dialogue_ui
	_artist_ui_active = not _tutorial_ui_active and (
		use_artist_dialogue_ui or reveal_backdrop != null or name == &"EndingDialogue"
	)
	_preference = get_node("/root/Localization") as LanguagePreference
	_preference.language_changed.connect(_on_language_changed)
	sequence.line_changed.connect(_show_line)
	sequence.sequence_completed.connect(_on_completed)
	if reveal_backdrop != null:
		_build_backdrop()
	if _tutorial_ui_active:
		_build_tutorial_controls()
	elif _artist_ui_active:
		if reveal_backdrop != null:
			_build_opening_portraits()
		_build_artist_controls()
	else:
		_build_native_controls()
	hide()


func _exit_tree() -> void:
	_kill_tweens()
	if _preference != null and _preference.language_changed.is_connected(_on_language_changed):
		_preference.language_changed.disconnect(_on_language_changed)


func start(lines: Array[DialogueLine]) -> void:
	if sequence.is_active():
		return
	_mouse_armed = false
	_skip_button_armed = false
	_skip_button_hovered = false
	_space_armed = false
	_skip_armed = false
	_portrait_stage = 0
	_update_skip_button_visual()
	show()
	_start_arrow_bob()
	sequence.start(lines)


func _input(event: InputEvent) -> void:
	if not blocks_input or not sequence.is_active():
		return
	if event is InputEventMouse or event is InputEventKey or event is InputEventAction:
		get_viewport().set_input_as_handled()

	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_set_skip_button_hovered(_is_point_in_skip_button(motion.position))
		return

	# Require a press and release observed by this overlay. A release from
	# Start, a combat drag or the animation skip cannot advance a new overlay.
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			var over_skip: bool = _is_point_in_skip_button(mouse_event.position)
			_set_skip_button_hovered(over_skip)
			if mouse_event.pressed:
				if over_skip:
					_skip_button_armed = true
					_mouse_armed = false
					_update_skip_button_visual()
				elif not mouse_event.double_click:
					_skip_button_armed = false
					_mouse_armed = true
					_update_skip_button_visual()
			else:
				if _skip_button_armed:
					_skip_button_armed = false
					_update_skip_button_visual()
					if over_skip:
						sequence.skip()
				elif _mouse_armed:
					_mouse_armed = false
					sequence.advance()
	elif event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.echo:
			return
		var code: Key = key_event.keycode if key_event.keycode != KEY_NONE else key_event.physical_keycode
		if code != KEY_NONE and code == dismiss_key and key_event.pressed:
			dismiss_requested.emit()
			return
		match code:
			KEY_SPACE:
				if not key_event.pressed and _space_armed:
					_space_armed = false
					sequence.advance()
				else:
					_space_armed = key_event.pressed
			KEY_ESCAPE:
				if not key_event.pressed and _skip_armed:
					_skip_armed = false
					sequence.skip()
				else:
					_skip_armed = key_event.pressed


func _build_backdrop() -> void:
	var darkness: ColorRect = ColorRect.new()
	darkness.name = &"Darkness"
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

	_clouds_backdrop = TextureRect.new()
	_clouds_backdrop.name = &"PaintedClouds"
	_clouds_backdrop.texture = CLOUDS_TEXTURE
	_clouds_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_clouds_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_clouds_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clouds_backdrop.anchor_left = 0.0
	_clouds_backdrop.anchor_right = 1.0
	_clouds_backdrop.anchor_top = 0.0
	_clouds_backdrop.anchor_bottom = 0.0
	_clouds_backdrop.offset_left = 0.0
	_clouds_backdrop.offset_right = 0.0
	_clouds_backdrop.offset_top = 0.0
	_clouds_backdrop.offset_bottom = 440.0
	_clouds_backdrop.hide()
	add_child(_clouds_backdrop)


func _build_opening_portraits() -> void:
	_portrait_layer = Control.new()
	_portrait_layer.name = &"PortraitLayer"
	_portrait_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_layer.focus_mode = Control.FOCUS_NONE
	_portrait_layer.clip_contents = true
	add_child(_portrait_layer)
	_portrait_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_okayo_portrait = TextureRect.new()
	_okayo_portrait.name = &"OkayoPortrait"
	_okayo_portrait.texture = OKAYO_SURPRISED_PORTRAIT
	_okayo_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_okayo_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_okayo_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_okayo_portrait.focus_mode = Control.FOCUS_NONE
	_okayo_portrait.position = OKAYO_ENTRY_RECT.position
	_okayo_portrait.size = OKAYO_ENTRY_RECT.size
	_okayo_portrait.hide()
	_portrait_layer.add_child(_okayo_portrait)

	_kuroneko_portrait = TextureRect.new()
	_kuroneko_portrait.name = &"KuronekoPortrait"
	_kuroneko_portrait.texture = MASCOT_IDLE_PORTRAIT
	_kuroneko_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_kuroneko_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_kuroneko_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kuroneko_portrait.focus_mode = Control.FOCUS_NONE
	_kuroneko_portrait.position = KURONEKO_CENTER_IDLE_RECT.position
	_kuroneko_portrait.size = KURONEKO_CENTER_IDLE_RECT.size
	_kuroneko_portrait.hide()
	_portrait_layer.add_child(_kuroneko_portrait)


func _build_artist_controls() -> void:
	_build_skip_button()
	_build_artist_dialogue_box()
	_build_artist_nameplate()
	_layout_controls()


func _build_tutorial_controls() -> void:
	_build_skip_button()
	if _skip_button != null:
		# Place SkipButton left of PauseButton (x=1180..1252, y=100..172) and below
		# TargetPanel (y=14..91) matching Akbar's Tutorial top-right layout without overlap.
		_skip_button.offset_left = -174.0
		_skip_button.offset_right = -110.0
		_skip_button.offset_top = 104.0
		_skip_button.offset_bottom = 168.0

	_dialogue_fill_style = StyleBoxFlat.new()
	_dialogue_fill_style.bg_color = BRIGHT_BOX_FILL
	_dialogue_fill_style.set_corner_radius_all(13)
	_dialogue_fill_style.content_margin_left = 0.0
	_dialogue_fill_style.content_margin_right = 0.0
	_dialogue_fill_style.content_margin_top = 0.0
	_dialogue_fill_style.content_margin_bottom = 0.0

	_tutorial_bubble = PanelContainer.new()
	_tutorial_bubble.name = &"DialogueBox"
	_tutorial_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_bubble.focus_mode = Control.FOCUS_NONE
	_tutorial_bubble.add_theme_stylebox_override(&"panel", _dialogue_fill_style)
	add_child(_tutorial_bubble)
	_dialogue_box = _tutorial_bubble

	var padding: MarginContainer = MarginContainer.new()
	padding.name = &"DialogueContent"
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padding.focus_mode = Control.FOCUS_NONE
	padding.add_theme_constant_override(&"margin_left", 24)
	padding.add_theme_constant_override(&"margin_right", 24)
	padding.add_theme_constant_override(&"margin_top", 14)
	padding.add_theme_constant_override(&"margin_bottom", 14)
	_tutorial_bubble.add_child(padding)

	var content_vbox: VBoxContainer = VBoxContainer.new()
	content_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_vbox.focus_mode = Control.FOCUS_NONE
	content_vbox.add_theme_constant_override(&"separation", 5)
	padding.add_child(content_vbox)

	_speaker = Label.new()
	_speaker.name = &"Speaker"
	_speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker.focus_mode = Control.FOCUS_NONE
	_speaker.add_theme_font_override(&"font", BODY_FONT)
	_speaker.add_theme_font_size_override(&"font_size", 13)
	_speaker.add_theme_color_override(&"font_color", TUTORIAL_SPEAKER_KURONEKO_COLOR)
	content_vbox.add_child(_speaker)

	_body = Label.new()
	_body.name = &"DialogueText"
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.focus_mode = Control.FOCUS_NONE
	_body.add_theme_font_override(&"font", BODY_FONT)
	_body.add_theme_font_size_override(&"font_size", 16)
	_body.add_theme_color_override(&"font_color", Color.WHITE)
	content_vbox.add_child(_body)

	_tutorial_footer = HBoxContainer.new()
	_tutorial_footer.name = &"DialogueFooter"
	_tutorial_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_footer.focus_mode = Control.FOCUS_NONE
	_tutorial_footer.alignment = BoxContainer.ALIGNMENT_END
	_tutorial_footer.add_theme_constant_override(&"separation", 10)
	content_vbox.add_child(_tutorial_footer)

	_controls = Label.new()
	_controls.name = &"DialogueControls"
	_controls.text = "Left Click / Space   ·   Esc to skip"
	if dismiss_key == KEY_T:
		_controls.text += "   ·   T dismisses tutorial"
	_controls.visible = blocks_input
	_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls.focus_mode = Control.FOCUS_NONE
	_controls.add_theme_font_override(&"font", BODY_FONT)
	_controls.add_theme_font_size_override(&"font_size", 11)
	_controls.add_theme_color_override(&"font_color", CONTROLS_TEXT_COLOR)
	_tutorial_footer.add_child(_controls)

	_advance_indicator = TextureRect.new()
	_advance_indicator.name = &"AdvanceIndicator"
	_advance_indicator.texture = ADVANCE_ARROW_TEXTURE
	_advance_indicator.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_advance_indicator.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_advance_indicator.custom_minimum_size = Vector2(20.0, 17.0)
	_advance_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_advance_indicator.focus_mode = Control.FOCUS_NONE
	_advance_indicator.offset_transform_enabled = true
	_advance_indicator.visible = blocks_input
	_tutorial_footer.add_child(_advance_indicator)

	# Non-container chrome layer positioned over _tutorial_bubble so PanelContainer
	# auto-height never fights the rough-brush NinePatchRect frame or speech tail.
	var chrome: Control = Control.new()
	chrome.name = &"TutorialBubbleChrome"
	chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome.focus_mode = Control.FOCUS_NONE
	chrome.top_level = false
	_tutorial_bubble.add_child(chrome)
	chrome.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_tutorial_frame = NinePatchRect.new()
	_tutorial_frame.name = &"DialogueFrame"
	_tutorial_frame.texture = TUTORIAL_BUBBLE_BORDER_TEXTURE
	_tutorial_frame.patch_margin_left = 26
	_tutorial_frame.patch_margin_right = 26
	_tutorial_frame.patch_margin_top = 24
	_tutorial_frame.patch_margin_bottom = 24
	_tutorial_frame.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	_tutorial_frame.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	_tutorial_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_frame.focus_mode = Control.FOCUS_NONE
	chrome.add_child(_tutorial_frame)
	_tutorial_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tutorial_frame.offset_left = -5.0
	_tutorial_frame.offset_top = -5.0
	_tutorial_frame.offset_right = 5.0
	_tutorial_frame.offset_bottom = 5.0

	_tutorial_tail = TextureRect.new()
	_tutorial_tail.name = &"DialogueTail"
	_tutorial_tail.texture = TUTORIAL_BUBBLE_TAIL_TEXTURE
	_tutorial_tail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tutorial_tail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tutorial_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_tail.focus_mode = Control.FOCUS_NONE
	_tutorial_tail.anchor_left = 0.0
	_tutorial_tail.anchor_right = 0.0
	_tutorial_tail.anchor_top = 1.0
	_tutorial_tail.anchor_bottom = 1.0
	_tutorial_tail.offset_left = TUTORIAL_TAIL_KURONEKO_X
	_tutorial_tail.offset_right = TUTORIAL_TAIL_KURONEKO_X + 36.0
	_tutorial_tail.offset_top = -3.0
	_tutorial_tail.offset_bottom = 26.0
	chrome.add_child(_tutorial_tail)

	_layout_controls()


func _build_skip_button() -> void:
	_skip_button = TextureRect.new()
	_skip_button.name = &"SkipButton"
	_skip_button.texture = SKIP_BUTTON_TEXTURE
	_skip_button.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_skip_button.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_skip_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_button.focus_mode = Control.FOCUS_NONE
	_skip_button.anchor_left = 1.0
	_skip_button.anchor_right = 1.0
	_skip_button.anchor_top = 0.0
	_skip_button.anchor_bottom = 0.0
	# Matches Akbar's 112x112 top-right action slot at 1920x1080 -> 75x75 at 1280x720.
	# Pause Button is intentionally omitted during Opening/Ending because neither is pausable.
	_skip_button.offset_left = -116.0
	_skip_button.offset_right = -41.0
	_skip_button.offset_top = 45.0
	_skip_button.offset_bottom = 120.0
	_skip_button.pivot_offset_ratio = Vector2(0.5, 0.5)
	_skip_button.visible = blocks_input
	add_child(_skip_button)


func _build_artist_dialogue_box() -> void:
	_dialogue_box = Control.new()
	_dialogue_box.name = &"DialogueBox"
	_dialogue_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_box.focus_mode = Control.FOCUS_NONE
	add_child(_dialogue_box)

	_dialogue_fill_style = StyleBoxFlat.new()
	_dialogue_fill_style.bg_color = DARK_BOX_FILL
	_dialogue_fill_style.set_corner_radius_all(13)

	_dialogue_fill = Panel.new()
	_dialogue_fill.name = &"DialogueFill"
	_dialogue_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_fill.focus_mode = Control.FOCUS_NONE
	_dialogue_fill.add_theme_stylebox_override(&"panel", _dialogue_fill_style)
	_dialogue_box.add_child(_dialogue_fill)
	_dialogue_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialogue_fill.offset_left = 4.0
	_dialogue_fill.offset_top = 4.0
	_dialogue_fill.offset_right = -4.0
	_dialogue_fill.offset_bottom = -4.0

	_dialogue_frame = TextureRect.new()
	_dialogue_frame.name = &"DialogueFrame"
	_dialogue_frame.texture = BOX_BORDER_TEXTURE
	_dialogue_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dialogue_frame.stretch_mode = TextureRect.STRETCH_SCALE
	_dialogue_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_frame.focus_mode = Control.FOCUS_NONE
	_dialogue_box.add_child(_dialogue_frame)
	_dialogue_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialogue_frame.offset_left = -5.0
	_dialogue_frame.offset_top = -5.0
	_dialogue_frame.offset_right = 5.0
	_dialogue_frame.offset_bottom = 5.0

	var padding: MarginContainer = MarginContainer.new()
	padding.name = &"DialogueContent"
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padding.add_theme_constant_override(&"margin_left", 28)
	padding.add_theme_constant_override(&"margin_right", 28)
	padding.add_theme_constant_override(&"margin_top", 30)
	padding.add_theme_constant_override(&"margin_bottom", 18)
	_dialogue_box.add_child(padding)
	padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var content_vbox: VBoxContainer = VBoxContainer.new()
	content_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_vbox.add_theme_constant_override(&"separation", 8)
	padding.add_child(content_vbox)

	_body = Label.new()
	_body.name = &"DialogueText"
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.focus_mode = Control.FOCUS_NONE
	_body.add_theme_font_override(&"font", BODY_FONT)
	_body.add_theme_font_size_override(&"font_size", 18)
	_body.add_theme_color_override(&"font_color", Color.WHITE)
	content_vbox.add_child(_body)

	var footer_row: HBoxContainer = HBoxContainer.new()
	footer_row.name = &"DialogueFooter"
	footer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_row.alignment = BoxContainer.ALIGNMENT_END
	footer_row.add_theme_constant_override(&"separation", 12)
	content_vbox.add_child(footer_row)

	_controls = Label.new()
	_controls.name = &"DialogueControls"
	_controls.text = "Left Click / Space   ·   Esc to skip"
	if dismiss_key == KEY_T:
		_controls.text += "   ·   T dismisses tutorial"
	_controls.visible = blocks_input
	_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls.focus_mode = Control.FOCUS_NONE
	_controls.add_theme_font_override(&"font", BODY_FONT)
	_controls.add_theme_font_size_override(&"font_size", 12)
	_controls.add_theme_color_override(&"font_color", CONTROLS_TEXT_COLOR)
	footer_row.add_child(_controls)

	_advance_indicator = TextureRect.new()
	_advance_indicator.name = &"AdvanceIndicator"
	_advance_indicator.texture = ADVANCE_ARROW_TEXTURE
	_advance_indicator.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_advance_indicator.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_advance_indicator.custom_minimum_size = Vector2(23.0, 19.0)
	_advance_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_advance_indicator.focus_mode = Control.FOCUS_NONE
	_advance_indicator.offset_transform_enabled = true
	_advance_indicator.visible = blocks_input
	footer_row.add_child(_advance_indicator)


func _build_artist_nameplate() -> void:
	_nameplate = Control.new()
	_nameplate.name = &"Nameplate"
	_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nameplate.focus_mode = Control.FOCUS_NONE
	_nameplate.pivot_offset_ratio = Vector2(0.5, 0.5)
	add_child(_nameplate)

	var brush: TextureRect = TextureRect.new()
	brush.name = &"NameplateBrush"
	brush.texture = NAMEPLATE_TEXTURE
	brush.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brush.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brush.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brush.focus_mode = Control.FOCUS_NONE
	brush.pivot_offset_ratio = Vector2(0.5, 0.5)
	_nameplate.add_child(brush)
	brush.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_speaker = Label.new()
	_speaker.name = &"Speaker"
	_speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker.focus_mode = Control.FOCUS_NONE
	_speaker.position = NAMEPLATE_LEFT_SPEAKER_POS
	_speaker.size = Vector2(214.0, 38.0)
	_speaker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speaker.add_theme_font_override(&"font", SPEAKER_FONT)
	_speaker.add_theme_font_size_override(&"font_size", 24)
	_speaker.add_theme_color_override(&"font_color", SPEAKER_TEXT_COLOR)
	_nameplate.add_child(_speaker)


func _build_native_controls() -> void:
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
	if _tutorial_ui_active:
		if _skip_button != null:
			_skip_button.visible = blocks_input
		if _tutorial_footer != null:
			_tutorial_footer.visible = blocks_input
		if _advance_indicator != null:
			_advance_indicator.visible = blocks_input
		if _tutorial_tail != null:
			_tutorial_tail.visible = blocks_input
		if _body != null:
			_body.add_theme_font_size_override(&"font_size", 16 if blocks_input else 15)
		if _tutorial_bubble != null:
			if blocks_input:
				# RA-04 fix: Floating speech bubble above Okayo & Kuroneko spawn, leaving
				# bottom POWER gauge (y=550..684), [H] Controls, and all top HUD unobstructed.
				_tutorial_bubble.anchor_left = 0.0
				_tutorial_bubble.anchor_right = 0.0
				_tutorial_bubble.anchor_top = 0.0
				_tutorial_bubble.anchor_bottom = 0.0
				_tutorial_bubble.grow_horizontal = Control.GROW_DIRECTION_END
				_tutorial_bubble.grow_vertical = Control.GROW_DIRECTION_END
				_tutorial_bubble.custom_minimum_size = Vector2(TUTORIAL_MODAL_WIDTH, TUTORIAL_MODAL_MIN_HEIGHT)
				_tutorial_bubble.offset_left = TUTORIAL_MODAL_LEFT
				_tutorial_bubble.offset_right = TUTORIAL_MODAL_LEFT + TUTORIAL_MODAL_WIDTH
				_tutorial_bubble.offset_top = TUTORIAL_MODAL_TOP
				_tutorial_bubble.offset_bottom = TUTORIAL_MODAL_TOP + TUTORIAL_MODAL_MIN_HEIGHT
			else:
				# RA-03 fix: Compact centered combat caption strictly below Hearts (y<=114),
				# HP bar (y<=135), EncounterNotice, SpellNotice, and TutorialHint (y<=128).
				var half_w: float = TUTORIAL_CAPTION_WIDTH * 0.5
				_tutorial_bubble.anchor_left = 0.5
				_tutorial_bubble.anchor_right = 0.5
				_tutorial_bubble.anchor_top = 0.0
				_tutorial_bubble.anchor_bottom = 0.0
				_tutorial_bubble.grow_horizontal = Control.GROW_DIRECTION_BOTH
				_tutorial_bubble.grow_vertical = Control.GROW_DIRECTION_END
				_tutorial_bubble.custom_minimum_size = Vector2(TUTORIAL_CAPTION_WIDTH, 0.0)
				_tutorial_bubble.offset_left = -half_w
				_tutorial_bubble.offset_right = half_w
				_tutorial_bubble.offset_top = TUTORIAL_CAPTION_TOP
				_tutorial_bubble.offset_bottom = TUTORIAL_CAPTION_TOP
			_sync_tutorial_bubble_size()
		return

	if _artist_ui_active:
		if _skip_button != null:
			_skip_button.visible = blocks_input
		if _advance_indicator != null:
			_advance_indicator.visible = blocks_input
		if _dialogue_box != null:
			# Figma 1920x1080 Frame 4 (255, 774, 1410x236) -> 1280x720 (170, 516, 940x158).
			_dialogue_box.anchor_left = 0.5
			_dialogue_box.anchor_right = 0.5
			_dialogue_box.anchor_top = 1.0
			_dialogue_box.anchor_bottom = 1.0
			_dialogue_box.offset_left = -470.0
			_dialogue_box.offset_right = 470.0
			_dialogue_box.offset_top = -204.0
			_dialogue_box.offset_bottom = -46.0
		if _nameplate != null:
			_update_artist_nameplate_side(_line.speaker if _line != null else "")
		return

	if _margins == null:
		return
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
	var painted_revealed: bool = index >= reveal_line_index
	if _backdrop != null:
		_backdrop.visible = painted_revealed
	if _clouds_backdrop != null:
		_clouds_backdrop.visible = painted_revealed
	if _artist_ui_active:
		_update_artist_box_theme(painted_revealed)
		if _portrait_layer != null:
			_update_opening_portraits(index, painted_revealed)
	_line = line
	_on_language_changed(_preference.get_language())


func _update_artist_box_theme(painted_revealed: bool) -> void:
	if _dialogue_fill_style == null:
		return
	_dialogue_fill_style.bg_color = BRIGHT_BOX_FILL if painted_revealed else DARK_BOX_FILL


func _update_opening_portraits(index: int, painted_revealed: bool) -> void:
	if _kuroneko_portrait == null or _okayo_portrait == null:
		return
	var target_stage: int = 0
	if painted_revealed:
		if index >= OPENING_DUAL_PORTRAIT_LINE_INDEX:
			target_stage = 3
		elif index >= OPENING_HAPPY_LINE_INDEX:
			target_stage = 2
		else:
			target_stage = 1
	if target_stage == _portrait_stage:
		return
	var previous_stage: int = _portrait_stage
	_portrait_stage = target_stage
	_kill_portrait_tween()

	match target_stage:
		0:
			_kuroneko_portrait.hide()
			_okayo_portrait.hide()
		1:
			_okayo_portrait.hide()
			_kuroneko_portrait.texture = MASCOT_IDLE_PORTRAIT
			_kuroneko_portrait.position = KURONEKO_CENTER_IDLE_RECT.position
			_kuroneko_portrait.size = KURONEKO_CENTER_IDLE_RECT.size
			_kuroneko_portrait.show()
			if is_inside_tree() and previous_stage == 0:
				_kuroneko_portrait.modulate.a = 0.0
				_portrait_tween = create_tween()
				_portrait_tween.tween_property(_kuroneko_portrait, "modulate:a", 1.0, PORTRAIT_TRANSITION_DURATION) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			else:
				_kuroneko_portrait.modulate.a = 1.0
		2:
			_okayo_portrait.hide()
			_kuroneko_portrait.texture = MASCOT_HAPPY_PORTRAIT
			_kuroneko_portrait.modulate.a = 1.0
			_kuroneko_portrait.show()
			if is_inside_tree() and previous_stage == 1:
				_portrait_tween = create_tween().set_parallel(true)
				_portrait_tween.tween_property(_kuroneko_portrait, "position", KURONEKO_CENTER_HAPPY_RECT.position, 0.22) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				_portrait_tween.tween_property(_kuroneko_portrait, "size", KURONEKO_CENTER_HAPPY_RECT.size, 0.22) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			else:
				_kuroneko_portrait.position = KURONEKO_CENTER_HAPPY_RECT.position
				_kuroneko_portrait.size = KURONEKO_CENTER_HAPPY_RECT.size
		3:
			_kuroneko_portrait.texture = MASCOT_HAPPY_PORTRAIT
			_kuroneko_portrait.modulate.a = 1.0
			_kuroneko_portrait.show()
			_okayo_portrait.show()
			if is_inside_tree() and previous_stage > 0 and previous_stage < 3:
				_okayo_portrait.position = OKAYO_ENTRY_RECT.position
				_okayo_portrait.size = OKAYO_ENTRY_RECT.size
				_okayo_portrait.modulate.a = 0.0
				_portrait_tween = create_tween().set_parallel(true)
				_portrait_tween.tween_property(_kuroneko_portrait, "position", KURONEKO_LEFT_RECT.position, PORTRAIT_TRANSITION_DURATION) \
					.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				_portrait_tween.tween_property(_kuroneko_portrait, "size", KURONEKO_LEFT_RECT.size, PORTRAIT_TRANSITION_DURATION) \
					.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				_portrait_tween.tween_property(_okayo_portrait, "position", OKAYO_RIGHT_RECT.position, PORTRAIT_TRANSITION_DURATION) \
					.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				_portrait_tween.tween_property(_okayo_portrait, "size", OKAYO_RIGHT_RECT.size, PORTRAIT_TRANSITION_DURATION) \
					.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				_portrait_tween.tween_property(_okayo_portrait, "modulate:a", 1.0, PORTRAIT_TRANSITION_DURATION * 0.75) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			else:
				_kuroneko_portrait.position = KURONEKO_LEFT_RECT.position
				_kuroneko_portrait.size = KURONEKO_LEFT_RECT.size
				_okayo_portrait.position = OKAYO_RIGHT_RECT.position
				_okayo_portrait.size = OKAYO_RIGHT_RECT.size
				_okayo_portrait.modulate.a = 1.0


func _start_arrow_bob() -> void:
	_kill_arrow_tween()
	if _advance_indicator == null or not _advance_indicator.visible or not is_inside_tree():
		return
	_advance_indicator.offset_transform_position = Vector2.ZERO
	_arrow_tween = create_tween().set_loops()
	_arrow_tween.tween_property(
		_advance_indicator,
		"offset_transform_position:y",
		ARROW_BOB_OFFSET_Y,
		ARROW_BOB_HALF_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_arrow_tween.tween_property(
		_advance_indicator,
		"offset_transform_position:y",
		0.0,
		ARROW_BOB_HALF_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _kill_portrait_tween() -> void:
	if _portrait_tween != null and _portrait_tween.is_valid():
		_portrait_tween.kill()
	_portrait_tween = null


func _kill_arrow_tween() -> void:
	if _arrow_tween != null and _arrow_tween.is_valid():
		_arrow_tween.kill()
	_arrow_tween = null
	if _advance_indicator != null and is_instance_valid(_advance_indicator):
		_advance_indicator.offset_transform_position = Vector2.ZERO


func _kill_tweens() -> void:
	_kill_portrait_tween()
	_kill_arrow_tween()


func _is_point_in_skip_button(viewport_pos: Vector2) -> bool:
	if _skip_button == null or not _skip_button.is_visible_in_tree():
		return false
	return _skip_button.get_global_rect().has_point(viewport_pos)


func _set_skip_button_hovered(hovered: bool) -> void:
	if _skip_button_hovered == hovered:
		return
	_skip_button_hovered = hovered
	_update_skip_button_visual()


func _update_skip_button_visual() -> void:
	if _skip_button == null or not is_instance_valid(_skip_button):
		return
	if _skip_button_armed:
		_skip_button.scale = Vector2(0.94, 0.94)
		_skip_button.modulate = Color(0.92, 0.92, 0.92, 1.0)
	elif _skip_button_hovered:
		_skip_button.scale = Vector2(1.06, 1.06)
		_skip_button.modulate = Color(1.08, 1.08, 1.08, 1.0)
	else:
		_skip_button.scale = Vector2.ONE
		_skip_button.modulate = Color.WHITE


func _on_language_changed(_language: StringName) -> void:
	if _line != null:
		_speaker.text = _line.speaker
		_body.text = _line.localized_text(_preference)
		if _tutorial_ui_active:
			_update_tutorial_speaker_visual(_line.speaker)
			_sync_tutorial_bubble_size()
		elif _artist_ui_active:
			_update_artist_nameplate_side(_line.speaker)


func _is_protagonist_speaker(speaker_name: String) -> bool:
	return speaker_name == "Felice" or speaker_name == "Okayo"


func _update_artist_nameplate_side(speaker_name: String) -> void:
	if _nameplate == null or _speaker == null:
		return
	var use_right_side: bool = _is_protagonist_speaker(speaker_name)
	_nameplate.anchor_left = 0.5
	_nameplate.anchor_right = 0.5
	_nameplate.anchor_top = 1.0
	_nameplate.anchor_bottom = 1.0
	if use_right_side:
		_nameplate.offset_left = NAMEPLATE_RIGHT_OFFSET_LEFT
		_nameplate.offset_right = NAMEPLATE_RIGHT_OFFSET_RIGHT
		_nameplate.offset_top = NAMEPLATE_RIGHT_OFFSET_TOP
		_nameplate.offset_bottom = NAMEPLATE_RIGHT_OFFSET_BOTTOM
		_nameplate.rotation_degrees = NAMEPLATE_RIGHT_ROTATION_DEG
		_speaker.position = NAMEPLATE_RIGHT_SPEAKER_POS
	else:
		_nameplate.offset_left = NAMEPLATE_LEFT_OFFSET_LEFT
		_nameplate.offset_right = NAMEPLATE_LEFT_OFFSET_RIGHT
		_nameplate.offset_top = NAMEPLATE_LEFT_OFFSET_TOP
		_nameplate.offset_bottom = NAMEPLATE_LEFT_OFFSET_BOTTOM
		_nameplate.rotation_degrees = NAMEPLATE_LEFT_ROTATION_DEG
		_speaker.position = NAMEPLATE_LEFT_SPEAKER_POS


func _update_tutorial_speaker_visual(speaker_name: String) -> void:
	var is_okayo: bool = _is_protagonist_speaker(speaker_name)
	if _speaker != null:
		_speaker.add_theme_color_override(
			&"font_color",
			TUTORIAL_SPEAKER_OKAYO_COLOR if is_okayo else TUTORIAL_SPEAKER_KURONEKO_COLOR
		)
	if _tutorial_tail != null:
		var tail_x: float = TUTORIAL_TAIL_OKAYO_X if is_okayo else TUTORIAL_TAIL_KURONEKO_X
		_tutorial_tail.offset_left = tail_x
		_tutorial_tail.offset_right = tail_x + 36.0


func _sync_tutorial_bubble_size() -> void:
	if _tutorial_bubble == null:
		return
	var target_w: float = TUTORIAL_MODAL_WIDTH if blocks_input else TUTORIAL_CAPTION_WIDTH
	var min_h: float = TUTORIAL_MODAL_MIN_HEIGHT if blocks_input else 0.0
	_tutorial_bubble.custom_minimum_size = Vector2(target_w, min_h)
	_tutorial_bubble.size = Vector2(target_w, min_h)
	call_deferred(&"_deferred_fit_tutorial_bubble")


## Returns the bottom viewport Y coordinate of the active tutorial speech bubble,
## or 0.0 when no tutorial speech bubble is visible.
func get_tutorial_bubble_bottom_y() -> float:
	if _tutorial_bubble == null or not _tutorial_bubble.visible:
		return 0.0
	return _tutorial_bubble.get_global_rect().end.y


func _deferred_fit_tutorial_bubble() -> void:
	if _tutorial_bubble == null or not is_instance_valid(_tutorial_bubble):
		return
	var target_w: float = TUTORIAL_MODAL_WIDTH if blocks_input else TUTORIAL_CAPTION_WIDTH
	var min_sz: Vector2 = _tutorial_bubble.get_combined_minimum_size()
	var target_h: float = maxf(min_sz.y, TUTORIAL_MODAL_MIN_HEIGHT if blocks_input else 0.0)
	_tutorial_bubble.size = Vector2(target_w, target_h)
	if blocks_input:
		_tutorial_bubble.offset_left = TUTORIAL_MODAL_LEFT
		_tutorial_bubble.offset_right = TUTORIAL_MODAL_LEFT + target_w
		_tutorial_bubble.offset_top = TUTORIAL_MODAL_TOP
		_tutorial_bubble.offset_bottom = TUTORIAL_MODAL_TOP + target_h
	else:
		var half_w: float = target_w * 0.5
		_tutorial_bubble.offset_left = -half_w
		_tutorial_bubble.offset_right = half_w
		_tutorial_bubble.offset_top = TUTORIAL_CAPTION_TOP
		_tutorial_bubble.offset_bottom = TUTORIAL_CAPTION_TOP + target_h
	tutorial_bubble_resized.emit(_tutorial_bubble.offset_bottom)


func _on_completed(_skipped: bool) -> void:
	_kill_tweens()
	_line = null
	_mouse_armed = false
	_skip_button_armed = false
	_skip_button_hovered = false
	_space_armed = false
	_skip_armed = false
	hide()
