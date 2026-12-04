class_name MainMenu
extends Control

## Standalone Main Menu presentation layer for the one-stage MVP.
## Emits a single local play_requested signal per accepted Play activation.
## Navigation and session state are owned externally by the session controller.

signal play_requested()

const GAME_TITLE: String = "I Was Teleported Into an AI Generated World as An Artist"
const SUBTITLE_TEXT: String = "Arkavidia 11.0 • Back to Basics"
const PLAY_BUTTON_TEXT: String = "Play"
const HINT_TEXT: String = "Press Enter / Space or Click Play"

const COLOR_BACKGROUND: Color = Color(0.09, 0.11, 0.15, 1.0)
const COLOR_PANEL_BG: Color = Color(0.13, 0.16, 0.22, 0.96)
const COLOR_PANEL_BORDER: Color = Color(0.28, 0.34, 0.45, 1.0)
const COLOR_TITLE: Color = Color(0.96, 0.97, 0.99, 1.0)
const COLOR_SUBTITLE: Color = Color(0.25, 0.88, 0.62, 1.0)
const COLOR_HINT: Color = Color(0.72, 0.76, 0.84, 1.0)

const COLOR_PRIMARY_BG: Color = Color(0.16, 0.47, 0.40, 1.0)
const COLOR_PRIMARY_BORDER: Color = Color(0.30, 0.78, 0.64, 1.0)
const COLOR_PRIMARY_HOVER_BG: Color = Color(0.21, 0.57, 0.48, 1.0)
const COLOR_PRIMARY_HOVER_BORDER: Color = Color(0.45, 0.91, 0.77, 1.0)
const COLOR_PRIMARY_PRESSED_BG: Color = Color(0.12, 0.36, 0.31, 1.0)
const COLOR_DISABLED_BG: Color = Color(0.20, 0.23, 0.28, 0.85)
const COLOR_DISABLED_BORDER: Color = Color(0.30, 0.34, 0.40, 0.85)
const COLOR_FOCUS_RING: Color = Color(0.98, 0.82, 0.30, 1.0)
const COLOR_BUTTON_TEXT: Color = Color(0.98, 0.99, 1.0, 1.0)
const COLOR_BUTTON_DISABLED_TEXT: Color = Color(0.62, 0.66, 0.72, 1.0)

const FOCUS_RECOVERY_ACTIONS: Array[StringName] = [
	&"ui_up",
	&"ui_down",
	&"ui_left",
	&"ui_right",
	&"ui_focus_next",
	&"ui_focus_prev",
]

## Applies built-in StyleBoxFlat placeholder visuals when no Theme resource is assigned.
## Set to false once final UI theme / art assets are applied.
@export var apply_placeholder_theme: bool = true

@export_group("Optional Node Overrides")
@export var background_rect: ColorRect = null
@export var content_panel: PanelContainer = null
@export var subtitle_label: Label = null
@export var title_label: Label = null
@export var play_button: Button = null
@export var hint_label: Label = null

var _background_rect: ColorRect = null
var _content_panel: PanelContainer = null
var _subtitle_label: Label = null
var _title_label: Label = null
var _play_button: Button = null
var _hint_label: Label = null


func _ready() -> void:
	_resolve_nodes()
	_configure_controls()
	if apply_placeholder_theme and theme == null:
		_apply_placeholder_styling()
	_connect_signals()
	_focus_default_control()
	call_deferred(&"_ensure_focus_if_unowned")


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_node_ready() and is_inside_tree() and is_visible_in_tree():
			call_deferred(&"_focus_default_control")


func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	if event.is_echo():
		return
	if _play_button == null or _play_button.disabled:
		return

	var viewport: Viewport = get_viewport()
	if viewport == null or viewport.gui_get_focus_owner() != null:
		return

	for action_name: StringName in FOCUS_RECOVERY_ACTIONS:
		if event.is_action_pressed(action_name):
			_focus_default_control()
			viewport.set_input_as_handled()
			return


func _resolve_nodes() -> void:
	_background_rect = _resolve_color_rect(background_rect, "Background")
	_content_panel = _resolve_panel_container(content_panel, "ContentPanel")
	_subtitle_label = _resolve_label(subtitle_label, "SubtitleLabel")
	_title_label = _resolve_label(title_label, "TitleLabel")
	_play_button = _resolve_button(play_button, "PlayButton")
	_hint_label = _resolve_label(hint_label, "HintLabel")

	if _title_label == null:
		push_error("MainMenu: Missing required Label node named 'TitleLabel' (or assign title_label).")
	if _play_button == null:
		push_error("MainMenu: Missing required Button node named 'PlayButton' (or assign play_button).")


func _configure_controls() -> void:
	if _title_label != null and _title_label.text.strip_edges().is_empty():
		_title_label.text = GAME_TITLE
	if _subtitle_label != null and _subtitle_label.text.strip_edges().is_empty():
		_subtitle_label.text = SUBTITLE_TEXT
	if _hint_label != null and _hint_label.text.strip_edges().is_empty():
		_hint_label.text = HINT_TEXT

	if _play_button != null:
		if _play_button.text.strip_edges().is_empty():
			_play_button.text = PLAY_BUTTON_TEXT
		_play_button.focus_mode = Control.FOCUS_ALL
		_play_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var self_path: NodePath = NodePath(".")
		_play_button.focus_neighbor_top = self_path
		_play_button.focus_neighbor_bottom = self_path
		_play_button.focus_neighbor_left = self_path
		_play_button.focus_neighbor_right = self_path
		_play_button.focus_previous = self_path
		_play_button.focus_next = self_path


func _connect_signals() -> void:
	if _play_button != null and not _play_button.pressed.is_connected(_on_play_button_pressed):
		_play_button.pressed.connect(_on_play_button_pressed)


func _apply_placeholder_styling() -> void:
	if _background_rect != null:
		_background_rect.color = COLOR_BACKGROUND

	if _content_panel != null:
		var panel_style: StyleBoxFlat = _make_style_box(
			COLOR_PANEL_BG,
			COLOR_PANEL_BORDER,
			2,
			12,
			0
		)
		_content_panel.add_theme_stylebox_override(&"panel", panel_style)

	if _subtitle_label != null:
		_subtitle_label.add_theme_color_override(&"font_color", COLOR_SUBTITLE)

	if _title_label != null:
		_title_label.add_theme_color_override(&"font_color", COLOR_TITLE)

	if _hint_label != null:
		_hint_label.add_theme_color_override(&"font_color", COLOR_HINT)

	if _play_button != null:
		_apply_button_styles(
			_play_button,
			COLOR_PRIMARY_BG,
			COLOR_PRIMARY_BORDER,
			COLOR_PRIMARY_HOVER_BG,
			COLOR_PRIMARY_HOVER_BORDER,
			COLOR_PRIMARY_PRESSED_BG
		)


func _apply_button_styles(
	button: Button,
	normal_bg: Color,
	normal_border: Color,
	hover_bg: Color,
	hover_border: Color,
	pressed_bg: Color
) -> void:
	button.add_theme_stylebox_override(
		&"normal",
		_make_style_box(normal_bg, normal_border, 2, 8, 0)
	)
	button.add_theme_stylebox_override(
		&"hover",
		_make_style_box(hover_bg, hover_border, 2, 8, 0)
	)
	button.add_theme_stylebox_override(
		&"pressed",
		_make_style_box(pressed_bg, normal_border, 2, 8, 0)
	)
	button.add_theme_stylebox_override(
		&"disabled",
		_make_style_box(COLOR_DISABLED_BG, COLOR_DISABLED_BORDER, 2, 8, 0)
	)

	var focus_style: StyleBoxFlat = _make_style_box(
		Color(0.0, 0.0, 0.0, 0.0),
		COLOR_FOCUS_RING,
		3,
		10,
		4
	)
	focus_style.draw_center = false
	button.add_theme_stylebox_override(&"focus", focus_style)

	button.add_theme_color_override(&"font_color", COLOR_BUTTON_TEXT)
	button.add_theme_color_override(&"font_hover_color", COLOR_BUTTON_TEXT)
	button.add_theme_color_override(&"font_focus_color", COLOR_BUTTON_TEXT)
	button.add_theme_color_override(&"font_pressed_color", COLOR_BUTTON_TEXT)
	button.add_theme_color_override(&"font_disabled_color", COLOR_BUTTON_DISABLED_TEXT)


func _make_style_box(
	bg_color: Color,
	border_color: Color,
	border_width: int,
	corner_radius: int,
	expand_margin: int
) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	if expand_margin > 0:
		style.set_expand_margin_all(float(expand_margin))
	return style


func _focus_default_control() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	if _play_button != null and not _play_button.disabled and _play_button.is_visible_in_tree():
		_play_button.grab_focus()


func _ensure_focus_if_unowned() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	if viewport.gui_get_focus_owner() == null:
		_focus_default_control()


func _on_play_button_pressed() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	if _play_button == null or _play_button.disabled:
		return
	play_requested.emit()


func _resolve_button(explicit_node: Button, node_name: String) -> Button:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is Button:
		return found as Button
	return null


func _resolve_label(explicit_node: Label, node_name: String) -> Label:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is Label:
		return found as Label
	return null


func _resolve_color_rect(explicit_node: ColorRect, node_name: String) -> ColorRect:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is ColorRect:
		return found as ColorRect
	return null


func _resolve_panel_container(explicit_node: PanelContainer, node_name: String) -> PanelContainer:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is PanelContainer:
		return found as PanelContainer
	return null
