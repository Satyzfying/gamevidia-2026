class_name PauseMenu
extends CanvasLayer

## Artist-aligned Pause button and Pause overlay presentation layer (VIS-08).
##
## Visual target: Figma `Game Design` (1wdxDVaUARFfnFLKqxwKqh), Stage UI `29:9`,
## frame `82:330` (`Paused`), Pause Button (`82:258`), Overlay (`82:350`), and
## painterly brush highlight (`82:359`).
##
## Ownership & boundaries:
##   - Pure presentation component: emits explicit action signals (`pause_requested`,
##     `resume_requested`, `options_requested`, `art_gallery_requested`,
##     `ai_gallery_requested`, `quit_requested`) and does NOT mutate `SceneTree.paused`,
##     manage scenes, or introduce a global pause manager / competing SessionController.
##   - Runs with `PROCESS_MODE_ALWAYS` on `layer = 20` (above GameplayHud layer 10)
##     so Resume / Quit / Escape / keyboard & mouse inputs stay fully responsive while
##     Codex's pause coordinator sets `get_tree().paused = true`.
##   - Input isolation: when closed, root uses `MOUSE_FILTER_IGNORE` while `PauseButton`
##     uses `MOUSE_FILTER_STOP` (and `FOCUS_NONE`) so clicking Pause never leaks through
##     to `SpellDrawer._unhandled_input()`. When open, the full-screen `BackdropScrim`
##     uses `MOUSE_FILTER_STOP` to block all pointer clicks/drags from reaching gameplay.
##   - Unavailable destinations (`Options`, `Art Gallery`, `AI Gallery`) are disabled,
##     non-focusable, and non-clickable by default (or hidden via `hide_unavailable_buttons`)
##     so no misleading dead buttons can be activated.

signal pause_requested()
signal resume_requested()
signal options_requested()
signal art_gallery_requested()
signal ai_gallery_requested()
signal quit_requested()

const DEFAULT_PAUSE_BUTTON_TEXTURE: Texture2D = preload("res://assets/sprites/ui/pause/pause_button.png")
const DEFAULT_HIGHLIGHT_TEXTURE: Texture2D = preload("res://assets/sprites/ui/pause/pause_menu_highlight.png")

const PAUSE_BUTTON_DISPLAY_SIZE: Vector2 = Vector2(75.0, 75.0)
const HIGHLIGHT_DISPLAY_SIZE: Vector2 = Vector2(576.0, 64.0)

const COLOR_SCRIM: Color = Color(0.04, 0.06, 0.10, 0.54)
const COLOR_TEXT_ENABLED: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_TEXT_FOCUSED: Color = Color(1.0, 0.99, 0.94, 1.0)
const COLOR_TEXT_DISABLED: Color = Color(0.92, 0.94, 0.98, 0.36)
const COLOR_TEXT_OUTLINE: Color = Color(0.10, 0.11, 0.16, 0.78)
const COLOR_HINT: Color = Color(0.92, 0.94, 0.98, 0.74)

## CanvasLayer rendering order. Above GameplayHud (10) and gameplay (0).
@export var pause_layer: int = 20

## Anchored offset from top-right corner for PauseButton at 1280x720.
## Default (-100, 100) places the 75x75 button cleanly beneath GameplayHud's TargetPanel
## (x=1028..1256, y=20..88) with zero overlap; set (-116, 45) for raw Figma 82:258 placement
## if TargetPanel is relocated during wrapper assembly.
@export var pause_button_top_right_offset: Vector2 = Vector2(-100.0, 100.0):
	set(value):
		pause_button_top_right_offset = value
		_apply_pause_button_layout()

## Shows the corner Pause button while unpaused.
@export var show_pause_button: bool = true:
	set(value):
		show_pause_button = value
		_sync_visibility()

## Allows Escape key to emit pause_requested (when closed) and resume_requested (when open).
@export var handle_escape_key: bool = true

@export_group("Destination Availability")
## Enables the Options button (currently unavailable — Settings Figma page 29:10 is empty).
@export var options_available: bool = false:
	set(value):
		options_available = value
		_refresh_destination_states()

## Enables the Art Gallery button (currently unavailable — Art Gallery Figma page 29:11 is empty).
@export var art_gallery_available: bool = false:
	set(value):
		art_gallery_available = value
		_refresh_destination_states()

## Enables the AI Gallery button (currently unavailable — AI Gallery Figma page 29:12 is empty).
@export var ai_gallery_available: bool = false:
	set(value):
		ai_gallery_available = value
		_refresh_destination_states()

## When true (MVP default), hides unavailable destination buttons completely instead of showing
## them dimmed & disabled. Set false to display disabled non-focusable placeholders matching Figma 82:350.
@export var hide_unavailable_buttons: bool = true:
	set(value):
		hide_unavailable_buttons = value
		_refresh_destination_states()

@export_group("Artist Assets (Akbar)")
@export var pause_button_texture: Texture2D = DEFAULT_PAUSE_BUTTON_TEXTURE
@export var highlight_banner_texture: Texture2D = DEFAULT_HIGHLIGHT_TEXTURE

var _root_control: Control = null
var _pause_button: TextureButton = null
var _overlay_root: Control = null
var _scrim: ColorRect = null
var _title_label: Label = null
var _highlight_rect: TextureRect = null
var _menu_vbox: VBoxContainer = null
var _resume_button: Button = null
var _options_button: Button = null
var _art_gallery_button: Button = null
var _ai_gallery_button: Button = null
var _quit_button: Button = null
var _hint_label: Label = null

var _is_open: bool = false
var _highlight_tween: Tween = null


func _ready() -> void:
	layer = pause_layer
	follow_viewport_enabled = false
	process_mode = Node.PROCESS_MODE_ALWAYS

	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_key_input(false)
	set_process_unhandled_input(true)

	_build_pause_ui()
	_refresh_destination_states()
	_sync_visibility()


func _exit_tree() -> void:
	if _highlight_tween != null and _highlight_tween.is_valid():
		_highlight_tween.kill()
	_highlight_tween = null


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if handle_escape_key and key_event.keycode == KEY_ESCAPE:
		if _is_open:
			get_viewport().set_input_as_handled()
			resume_requested.emit()
		elif show_pause_button and _pause_button != null and _pause_button.visible:
			get_viewport().set_input_as_handled()
			pause_requested.emit()
		return

	if not _is_open:
		return

	# Lost-focus keyboard recovery while pause overlay is open (never triggers activation).
	if (
		key_event.keycode == KEY_UP
		or key_event.keycode == KEY_DOWN
		or key_event.keycode == KEY_TAB
	):
		var owner_ctrl: Control = get_viewport().gui_get_focus_owner()
		if owner_ctrl == null or not _is_managed_menu_button(owner_ctrl):
			var first_btn: Button = _get_first_enabled_button()
			if first_btn != null:
				first_btn.grab_focus()
				get_viewport().set_input_as_handled()


## Opens or closes the Pause overlay presentation without directly mutating SceneTree.paused.
func set_pause_open(open: bool) -> void:
	_is_open = open
	_sync_visibility()
	if _is_open:
		_focus_initial_button()
	else:
		var owner_ctrl: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if owner_ctrl != null and _is_managed_menu_button(owner_ctrl):
			owner_ctrl.release_focus()


func open_pause() -> void:
	set_pause_open(true)


func close_pause() -> void:
	set_pause_open(false)


func is_pause_open() -> bool:
	return _is_open


func set_pause_button_visible(visible_flag: bool) -> void:
	show_pause_button = visible_flag


## Dynamically enables/disables an optional destination (&"options", &"art_gallery", &"ai_gallery").
func set_destination_available(destination: StringName, available: bool) -> void:
	match destination:
		&"options":
			options_available = available
		&"art_gallery":
			art_gallery_available = available
		&"ai_gallery":
			ai_gallery_available = available


func get_pause_button() -> TextureButton:
	return _pause_button


func get_menu_button(destination: StringName) -> Button:
	match destination:
		&"resume":
			return _resume_button
		&"options":
			return _options_button
		&"art_gallery":
			return _art_gallery_button
		&"ai_gallery":
			return _ai_gallery_button
		&"quit":
			return _quit_button
		_:
			return null


func _build_pause_ui() -> void:
	_root_control = Control.new()
	_root_control.name = "PauseRoot"
	_root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.focus_mode = Control.FOCUS_NONE
	add_child(_root_control)

	# --- Corner Pause Button (Figma 82:258 -> 1280x720 top-right 1164, 45, 75x75) ---
	_pause_button = TextureButton.new()
	_pause_button.name = "PauseButton"
	_pause_button.anchor_left = 1.0
	_pause_button.anchor_right = 1.0
	_pause_button.anchor_top = 0.0
	_pause_button.anchor_bottom = 0.0
	_pause_button.ignore_texture_size = true
	_pause_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_pause_button.texture_normal = pause_button_texture
	_pause_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.tooltip_text = "Pause (Esc)"
	_pause_button.pressed.connect(_on_pause_button_pressed)
	_pause_button.mouse_entered.connect(_on_pause_button_hover.bind(true))
	_pause_button.mouse_exited.connect(_on_pause_button_hover.bind(false))
	_root_control.add_child(_pause_button)
	_apply_pause_button_layout()

	# --- Full-Screen Pause Overlay (Figma 82:350) ---
	_overlay_root = Control.new()
	_overlay_root.name = "PauseOverlay"
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.focus_mode = Control.FOCUS_NONE
	_overlay_root.visible = false
	_root_control.add_child(_overlay_root)

	_scrim = ColorRect.new()
	_scrim.name = "BackdropScrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = COLOR_SCRIM
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.focus_mode = Control.FOCUS_NONE
	_overlay_root.add_child(_scrim)

	# Painterly brushstroke highlight behind the currently focused menu button (Figma 82:359)
	_highlight_rect = TextureRect.new()
	_highlight_rect.name = "HighlightBanner"
	_highlight_rect.anchor_left = 0.5
	_highlight_rect.anchor_right = 0.5
	_highlight_rect.anchor_top = 0.0
	_highlight_rect.anchor_bottom = 0.0
	_highlight_rect.offset_left = -HIGHLIGHT_DISPLAY_SIZE.x * 0.5 + 14.0
	_highlight_rect.offset_right = HIGHLIGHT_DISPLAY_SIZE.x * 0.5 + 14.0
	_highlight_rect.offset_top = 304.0
	_highlight_rect.offset_bottom = 304.0 + HIGHLIGHT_DISPLAY_SIZE.y
	_highlight_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_highlight_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_highlight_rect.texture = highlight_banner_texture
	_highlight_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_rect.focus_mode = Control.FOCUS_NONE
	_overlay_root.add_child(_highlight_rect)

	# Bold centered "PAUSE" display header (Figma 82:360 -> 1280x720 top ~126)
	_title_label = Label.new()
	_title_label.name = "PauseTitleLabel"
	_title_label.text = "PAUSE"
	_title_label.anchor_left = 0.5
	_title_label.anchor_right = 0.5
	_title_label.anchor_top = 0.0
	_title_label.anchor_bottom = 0.0
	_title_label.offset_left = -320.0
	_title_label.offset_right = 320.0
	_title_label.offset_top = 112.0
	_title_label.offset_bottom = 266.0
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.focus_mode = Control.FOCUS_NONE
	_title_label.add_theme_font_size_override(&"font_size", 112)
	_title_label.add_theme_color_override(&"font_color", COLOR_TEXT_ENABLED)
	_title_label.add_theme_color_override(&"font_outline_color", COLOR_TEXT_OUTLINE)
	_title_label.add_theme_constant_override(&"outline_size", 8)
	_overlay_root.add_child(_title_label)

	# Centered vertical menu stack (Figma 93:373 -> 1280x720 top ~310, gap 16)
	_menu_vbox = VBoxContainer.new()
	_menu_vbox.name = "MenuVBox"
	_menu_vbox.anchor_left = 0.5
	_menu_vbox.anchor_right = 0.5
	_menu_vbox.anchor_top = 0.0
	_menu_vbox.anchor_bottom = 0.0
	_menu_vbox.offset_left = -180.0
	_menu_vbox.offset_right = 180.0
	_menu_vbox.offset_top = 310.0
	_menu_vbox.offset_bottom = 630.0
	_menu_vbox.add_theme_constant_override(&"separation", 12)
	_menu_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(_menu_vbox)

	_resume_button = _create_menu_button("ResumeButton", "Resume", _on_resume_pressed)
	_options_button = _create_menu_button("OptionsButton", "Options", _on_options_pressed)
	_art_gallery_button = _create_menu_button("ArtGalleryButton", "Art Gallery", _on_art_gallery_pressed)
	_ai_gallery_button = _create_menu_button("AiGalleryButton", "AI Gallery", _on_ai_gallery_pressed)
	_quit_button = _create_menu_button("QuitButton", "Main Menu", _on_quit_pressed)

	_hint_label = Label.new()
	_hint_label.name = "PauseHintLabel"
	_hint_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	_hint_label.text = "Up/Down or Mouse · Enter/Space Select · Esc Resume"
	_hint_label.anchor_left = 0.5
	_hint_label.anchor_right = 0.5
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_left = -360.0
	_hint_label.offset_right = 360.0
	_hint_label.offset_top = -46.0
	_hint_label.offset_bottom = -20.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.focus_mode = Control.FOCUS_NONE
	_hint_label.add_theme_font_size_override(&"font_size", 15)
	_hint_label.add_theme_color_override(&"font_color", COLOR_HINT)
	_hint_label.add_theme_color_override(&"font_outline_color", COLOR_TEXT_OUTLINE)
	_hint_label.add_theme_constant_override(&"outline_size", 3)
	_overlay_root.add_child(_hint_label)


func _create_menu_button(node_name: String, label_text: String, handler: Callable) -> Button:
	var btn: Button = Button.new()
	btn.name = node_name
	btn.text = label_text
	btn.flat = true
	btn.custom_minimum_size = Vector2(320.0, 48.0)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override(&"font_size", 32)
	btn.add_theme_color_override(&"font_color", COLOR_TEXT_ENABLED)
	btn.add_theme_color_override(&"font_hover_color", COLOR_TEXT_FOCUSED)
	btn.add_theme_color_override(&"font_focus_color", COLOR_TEXT_FOCUSED)
	btn.add_theme_color_override(&"font_pressed_color", COLOR_TEXT_FOCUSED)
	btn.add_theme_color_override(&"font_disabled_color", COLOR_TEXT_DISABLED)
	btn.add_theme_color_override(&"font_outline_color", COLOR_TEXT_OUTLINE)
	btn.add_theme_constant_override(&"outline_size", 5)

	var empty_style: StyleBoxEmpty = StyleBoxEmpty.new()
	btn.add_theme_stylebox_override(&"normal", empty_style)
	btn.add_theme_stylebox_override(&"hover", empty_style)
	btn.add_theme_stylebox_override(&"pressed", empty_style)
	btn.add_theme_stylebox_override(&"disabled", empty_style)
	btn.add_theme_stylebox_override(&"focus", empty_style)

	btn.pressed.connect(handler)
	btn.focus_entered.connect(_on_menu_button_focused.bind(btn))
	btn.mouse_entered.connect(_on_menu_button_hovered.bind(btn))
	_menu_vbox.add_child(btn)
	return btn


func _apply_pause_button_layout() -> void:
	if _pause_button == null:
		return
	_pause_button.offset_left = pause_button_top_right_offset.x
	_pause_button.offset_right = pause_button_top_right_offset.x + PAUSE_BUTTON_DISPLAY_SIZE.x
	_pause_button.offset_top = pause_button_top_right_offset.y
	_pause_button.offset_bottom = pause_button_top_right_offset.y + PAUSE_BUTTON_DISPLAY_SIZE.y


func _refresh_destination_states() -> void:
	if _resume_button == null:
		return
	_apply_button_availability(_options_button, options_available)
	_apply_button_availability(_art_gallery_button, art_gallery_available)
	_apply_button_availability(_ai_gallery_button, ai_gallery_available)
	_rewire_focus_neighbors()
	if _is_open:
		_align_highlight_to_focused(true)


func _apply_button_availability(btn: Button, available: bool) -> void:
	if btn == null:
		return
	btn.disabled = not available
	btn.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP if available else Control.MOUSE_FILTER_IGNORE
	btn.visible = true if available else (not hide_unavailable_buttons)
	btn.tooltip_text = "" if available else "Unavailable in current MVP"


func _rewire_focus_neighbors() -> void:
	var active: Array[Button] = _get_enabled_buttons()
	var count: int = active.size()
	for idx: int in range(count):
		var btn: Button = active[idx]
		var prev_btn: Button = active[(idx - 1 + count) % count]
		var next_btn: Button = active[(idx + 1) % count]
		var prev_path: NodePath = btn.get_path_to(prev_btn)
		var next_path: NodePath = btn.get_path_to(next_btn)
		btn.focus_neighbor_top = prev_path
		btn.focus_previous = prev_path
		btn.focus_neighbor_bottom = next_path
		btn.focus_next = next_path


func _sync_visibility() -> void:
	if _overlay_root != null:
		_overlay_root.visible = _is_open
	if _pause_button != null:
		_pause_button.visible = show_pause_button and not _is_open
		_pause_button.modulate = Color.WHITE


func _focus_initial_button() -> void:
	var first_btn: Button = _get_first_enabled_button()
	if first_btn != null and is_inside_tree():
		first_btn.grab_focus()
		_move_highlight_to_button.call_deferred(first_btn, true)


func _get_all_menu_buttons() -> Array[Button]:
	var list: Array[Button] = []
	for btn: Button in [_resume_button, _options_button, _art_gallery_button, _ai_gallery_button, _quit_button]:
		if btn != null:
			list.append(btn)
	return list


func _get_enabled_buttons() -> Array[Button]:
	var enabled: Array[Button] = []
	for btn: Button in _get_all_menu_buttons():
		if btn.visible and not btn.disabled:
			enabled.append(btn)
	return enabled


func _get_first_enabled_button() -> Button:
	var enabled: Array[Button] = _get_enabled_buttons()
	if enabled.is_empty():
		return null
	return enabled[0]


func _is_managed_menu_button(ctrl: Control) -> bool:
	for btn: Button in _get_all_menu_buttons():
		if btn == ctrl:
			return true
	return false


func _align_highlight_to_focused(instant: bool) -> void:
	if not is_inside_tree():
		return
	var owner_ctrl: Control = get_viewport().gui_get_focus_owner()
	if owner_ctrl is Button and _is_managed_menu_button(owner_ctrl):
		_move_highlight_to_button(owner_ctrl as Button, instant)
	else:
		var first_btn: Button = _get_first_enabled_button()
		if first_btn != null:
			_move_highlight_to_button(first_btn, instant)


func _move_highlight_to_button(btn: Button, instant: bool) -> void:
	if _highlight_rect == null or btn == null or not btn.is_inside_tree():
		return
	var btn_rect: Rect2 = btn.get_global_rect()
	var center_y: float = btn_rect.position.y + btn_rect.size.y * 0.5
	if btn_rect.size.y <= 0.0:
		# Pre-layout fallback based on menu container offset + row index
		var row_idx: int = maxi(btn.get_index(), 0)
		center_y = _menu_vbox.offset_top + float(row_idx) * 60.0 + 24.0
	var target_top: float = center_y - HIGHLIGHT_DISPLAY_SIZE.y * 0.5
	var target_bottom: float = target_top + HIGHLIGHT_DISPLAY_SIZE.y

	if _highlight_tween != null and _highlight_tween.is_valid():
		_highlight_tween.kill()
	_highlight_tween = null

	if instant or not is_inside_tree():
		_highlight_rect.offset_top = target_top
		_highlight_rect.offset_bottom = target_bottom
		return

	_highlight_tween = create_tween()
	_highlight_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_highlight_tween.set_parallel(true)
	_highlight_tween.tween_property(_highlight_rect, "offset_top", target_top, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_highlight_tween.tween_property(_highlight_rect, "offset_bottom", target_bottom, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_pause_button_hover(hovered: bool) -> void:
	if _pause_button != null:
		_pause_button.modulate = Color(1.08, 1.06, 1.0, 1.0) if hovered else Color.WHITE


func _on_pause_button_pressed() -> void:
	if not _is_open and show_pause_button:
		pause_requested.emit()


func _on_menu_button_focused(btn: Button) -> void:
	if _is_open and not btn.disabled:
		_move_highlight_to_button(btn, false)


func _on_menu_button_hovered(btn: Button) -> void:
	if _is_open and not btn.disabled and btn.visible:
		btn.grab_focus()


func _on_resume_pressed() -> void:
	if _is_open:
		resume_requested.emit()


func _on_options_pressed() -> void:
	if _is_open and options_available:
		options_requested.emit()


func _on_art_gallery_pressed() -> void:
	if _is_open and art_gallery_available:
		art_gallery_requested.emit()


func _on_ai_gallery_pressed() -> void:
	if _is_open and ai_gallery_available:
		ai_gallery_requested.emit()


func _on_quit_pressed() -> void:
	if _is_open:
		quit_requested.emit()
