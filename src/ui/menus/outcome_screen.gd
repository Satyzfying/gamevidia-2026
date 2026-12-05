class_name OutcomeScreen
extends Control

## Reusable Outcome Screen presentation layer for both Victory and Game Over.
## Supports calling set_outcome() before or after entering the scene tree.
## Navigation and session state are owned externally by the session controller.

signal restart_requested()
signal main_menu_requested()

const DEFAULT_VICTORY_BADGE: String = "STAGE CLEARED"
const DEFAULT_VICTORY_TITLE: String = "Victory"
const DEFAULT_VICTORY_MESSAGE: String = "You completed the stage. Play again or return to the main menu."

const DEFAULT_DEFEAT_BADGE: String = "DEFEATED"
const DEFAULT_DEFEAT_TITLE: String = "Game Over"
const DEFAULT_DEFEAT_MESSAGE: String = "You fell in battle. Try again or return to the main menu."

const RESTART_BUTTON_TEXT: String = "Restart"
const MAIN_MENU_BUTTON_TEXT: String = "Main Menu"
const HINT_TEXT: String = "Up / Down or Tab to Navigate • Enter / Space to Select"

const COLOR_BACKGROUND: Color = Color(0.09, 0.11, 0.15, 1.0)
## Neutral dark scrim matching PauseMenu (Figma 82:350) when unstyled placeholder controls sit over Ivy's backdrop.
const COLOR_NEUTRAL_SCRIM: Color = Color(0.04, 0.06, 0.10, 0.54)
const COLOR_VICTORY_SCRIM: Color = Color(0.07, 0.13, 0.17, 0.72)
const COLOR_DEFEAT_SCRIM: Color = Color(0.14, 0.08, 0.12, 0.80)
const COLOR_PANEL_BG: Color = Color(0.11, 0.14, 0.21, 0.94)
const COLOR_PANEL_SHADOW: Color = Color(0.03, 0.05, 0.09, 0.56)
const COLOR_VICTORY_ACCENT: Color = Color(0.28, 0.90, 0.64, 1.0)
const COLOR_VICTORY_TITLE: Color = Color(1.0, 0.95, 0.76, 1.0)
const COLOR_DEFEAT_ACCENT: Color = Color(0.94, 0.37, 0.40, 1.0)
const COLOR_DEFEAT_TITLE: Color = Color(0.99, 0.88, 0.88, 1.0)
const COLOR_TITLE: Color = Color(0.96, 0.97, 0.99, 1.0)
const COLOR_MESSAGE: Color = Color(0.86, 0.89, 0.94, 1.0)
const COLOR_HINT: Color = Color(0.74, 0.79, 0.87, 1.0)

const DEFAULT_BACKDROP_TEXTURE: Texture2D = preload("res://assets/sprites/backgrounds/daytime_bg.png")
const DEFAULT_VICTORY_EMBLEM_TEXTURE: Texture2D = preload("res://assets/sprites/mascot/mascot_ult_ready.png")
const DEFAULT_DEFEAT_EMBLEM_TEXTURE: Texture2D = preload("res://assets/sprites/mascot/mascot_idle.png")

const COLOR_PRIMARY_BG: Color = Color(0.16, 0.47, 0.40, 1.0)
const COLOR_PRIMARY_BORDER: Color = Color(0.30, 0.78, 0.64, 1.0)
const COLOR_PRIMARY_HOVER_BG: Color = Color(0.21, 0.57, 0.48, 1.0)
const COLOR_PRIMARY_HOVER_BORDER: Color = Color(0.45, 0.91, 0.77, 1.0)
const COLOR_PRIMARY_PRESSED_BG: Color = Color(0.12, 0.36, 0.31, 1.0)

const COLOR_SECONDARY_BG: Color = Color(0.19, 0.23, 0.31, 1.0)
const COLOR_SECONDARY_BORDER: Color = Color(0.42, 0.49, 0.62, 1.0)
const COLOR_SECONDARY_HOVER_BG: Color = Color(0.25, 0.30, 0.40, 1.0)
const COLOR_SECONDARY_HOVER_BORDER: Color = Color(0.58, 0.67, 0.82, 1.0)
const COLOR_SECONDARY_PRESSED_BG: Color = Color(0.15, 0.18, 0.25, 1.0)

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

## Default state used when running the scene standalone without calling set_outcome().
## Toggle in Inspector to visually QA both Victory (true) and Game Over (false).
@export var default_is_victory: bool = true

## Applies legacy AI-styled StyleBoxFlat placeholder visuals when no Theme resource is assigned.
## Disabled by default under UI-CLEANUP-01 so OutcomeScreen uses pure native Godot default
## controls over Ivy's backdrop and Quinta's mascot art until human-authored UI designs arrive.
@export var apply_placeholder_theme: bool = false

@export_group("Presentation Polish (VIS-12)")
## Shows Ivy's approved daytime backdrop softly dimmed beneath the outcome scrim.
@export var use_artist_backdrop: bool = true
## Shows Quinta's approved mascot emblem inside the outcome card (Victory vs Game Over).
@export var show_character_accent: bool = true
@export var backdrop_texture: Texture2D = DEFAULT_BACKDROP_TEXTURE
@export var victory_emblem_texture: Texture2D = DEFAULT_VICTORY_EMBLEM_TEXTURE
@export var defeat_emblem_texture: Texture2D = DEFAULT_DEFEAT_EMBLEM_TEXTURE
## Brief non-blocking fade-in duration when the outcome screen enters the tree (0.0 disables).
@export_range(0.0, 0.6, 0.02, "suffix:s") var entry_fade_duration: float = 0.0

@export_group("Outcome Copy")
@export var victory_badge_text: String = DEFAULT_VICTORY_BADGE
@export var victory_title_text: String = DEFAULT_VICTORY_TITLE
@export var victory_message_text: String = DEFAULT_VICTORY_MESSAGE
@export var defeat_badge_text: String = DEFAULT_DEFEAT_BADGE
@export var defeat_title_text: String = DEFAULT_DEFEAT_TITLE
@export var defeat_message_text: String = DEFAULT_DEFEAT_MESSAGE

@export_group("Optional Node Overrides")
@export var background_rect: ColorRect = null
@export var content_panel: PanelContainer = null
@export var status_badge_label: Label = null
@export var outcome_title_label: Label = null
@export var outcome_message_label: Label = null
@export var restart_button: Button = null
@export var main_menu_button: Button = null
@export var hint_label: Label = null

var _is_victory: bool = true
var _outcome_set_explicitly: bool = false

var _background_rect: ColorRect = null
var _content_panel: PanelContainer = null
var _status_badge_label: Label = null
var _outcome_title_label: Label = null
var _outcome_message_label: Label = null
var _restart_button: Button = null
var _main_menu_button: Button = null
var _hint_label: Label = null
var _backdrop_rect: TextureRect = null
var _emblem_rect: TextureRect = null
var _entry_tween: Tween = null


func set_outcome(is_victory: bool) -> void:
	_is_victory = is_victory
	_outcome_set_explicitly = true
	if is_node_ready():
		_refresh_outcome_display()


func _ready() -> void:
	if not _outcome_set_explicitly:
		_is_victory = default_is_victory

	_resolve_nodes()
	_setup_presentation_accents()
	_configure_controls()
	if apply_placeholder_theme and theme == null:
		_apply_static_placeholder_styling()
	_refresh_outcome_display()
	_connect_signals()
	_focus_default_control()
	call_deferred(&"_ensure_focus_if_unowned")
	_play_entry_fade()


func _exit_tree() -> void:
	if _entry_tween != null and _entry_tween.is_valid():
		_entry_tween.kill()
	_entry_tween = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_node_ready() and is_inside_tree() and is_visible_in_tree():
			call_deferred(&"_focus_default_control")


func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	if event.is_echo():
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
	_status_badge_label = _resolve_label(status_badge_label, "StatusBadgeLabel")
	_outcome_title_label = _resolve_label(outcome_title_label, "OutcomeTitleLabel")
	_outcome_message_label = _resolve_label(outcome_message_label, "OutcomeMessageLabel")
	_restart_button = _resolve_button(restart_button, "RestartButton")
	_main_menu_button = _resolve_button(main_menu_button, "MainMenuButton")
	_hint_label = _resolve_label(hint_label, "HintLabel")

	if _outcome_title_label == null:
		push_error("OutcomeScreen: Missing required Label node named 'OutcomeTitleLabel' (or assign outcome_title_label).")
	if _restart_button == null:
		push_error("OutcomeScreen: Missing required Button node named 'RestartButton' (or assign restart_button).")
	if _main_menu_button == null:
		push_error("OutcomeScreen: Missing required Button node named 'MainMenuButton' (or assign main_menu_button).")


func _configure_controls() -> void:
	if _hint_label != null and _hint_label.text.strip_edges().is_empty():
		_hint_label.text = HINT_TEXT

	if _restart_button != null:
		if _restart_button.text.strip_edges().is_empty():
			_restart_button.text = RESTART_BUTTON_TEXT
		_restart_button.focus_mode = Control.FOCUS_ALL
		_restart_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	if _main_menu_button != null:
		if _main_menu_button.text.strip_edges().is_empty():
			_main_menu_button.text = MAIN_MENU_BUTTON_TEXT
		_main_menu_button.focus_mode = Control.FOCUS_ALL
		_main_menu_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	if _restart_button != null and _main_menu_button != null:
		var restart_to_menu: NodePath = _restart_button.get_path_to(_main_menu_button)
		var menu_to_restart: NodePath = _main_menu_button.get_path_to(_restart_button)

		_restart_button.focus_neighbor_top = restart_to_menu
		_restart_button.focus_neighbor_bottom = restart_to_menu
		_restart_button.focus_previous = restart_to_menu
		_restart_button.focus_next = restart_to_menu

		_main_menu_button.focus_neighbor_top = menu_to_restart
		_main_menu_button.focus_neighbor_bottom = menu_to_restart
		_main_menu_button.focus_previous = menu_to_restart
		_main_menu_button.focus_next = menu_to_restart


func _connect_signals() -> void:
	if _restart_button != null and not _restart_button.pressed.is_connected(_on_restart_button_pressed):
		_restart_button.pressed.connect(_on_restart_button_pressed)
	if _main_menu_button != null and not _main_menu_button.pressed.is_connected(_on_main_menu_button_pressed):
		_main_menu_button.pressed.connect(_on_main_menu_button_pressed)


func _apply_static_placeholder_styling() -> void:
	if _background_rect != null:
		_background_rect.color = COLOR_BACKGROUND

	if _outcome_title_label != null:
		_outcome_title_label.add_theme_color_override(&"font_color", COLOR_TITLE)

	if _outcome_message_label != null:
		_outcome_message_label.add_theme_color_override(&"font_color", COLOR_MESSAGE)

	if _hint_label != null:
		_hint_label.add_theme_color_override(&"font_color", COLOR_HINT)

	if _restart_button != null:
		_apply_button_styles(
			_restart_button,
			COLOR_PRIMARY_BG,
			COLOR_PRIMARY_BORDER,
			COLOR_PRIMARY_HOVER_BG,
			COLOR_PRIMARY_HOVER_BORDER,
			COLOR_PRIMARY_PRESSED_BG
		)

	if _main_menu_button != null:
		_apply_button_styles(
			_main_menu_button,
			COLOR_SECONDARY_BG,
			COLOR_SECONDARY_BORDER,
			COLOR_SECONDARY_HOVER_BG,
			COLOR_SECONDARY_HOVER_BORDER,
			COLOR_SECONDARY_PRESSED_BG
		)


func _refresh_outcome_display() -> void:
	var badge_text: String = victory_badge_text if _is_victory else defeat_badge_text
	var title_text: String = victory_title_text if _is_victory else defeat_title_text
	var message_text: String = victory_message_text if _is_victory else defeat_message_text

	if _status_badge_label != null:
		_status_badge_label.text = badge_text
	if _outcome_title_label != null:
		_outcome_title_label.text = title_text
	if _outcome_message_label != null:
		_outcome_message_label.text = message_text

	if _backdrop_rect != null:
		_backdrop_rect.visible = use_artist_backdrop and backdrop_texture != null
		_backdrop_rect.texture = backdrop_texture

	if _emblem_rect != null:
		var emblem_tex: Texture2D = victory_emblem_texture if _is_victory else defeat_emblem_texture
		_emblem_rect.visible = show_character_accent and emblem_tex != null
		_emblem_rect.texture = emblem_tex
		_emblem_rect.modulate = Color.WHITE

	if apply_placeholder_theme and theme == null:
		var accent_color: Color = COLOR_VICTORY_ACCENT if _is_victory else COLOR_DEFEAT_ACCENT
		if _background_rect != null:
			if use_artist_backdrop and backdrop_texture != null:
				_background_rect.color = COLOR_VICTORY_SCRIM if _is_victory else COLOR_DEFEAT_SCRIM
			else:
				_background_rect.color = COLOR_BACKGROUND
		if _status_badge_label != null:
			_status_badge_label.add_theme_color_override(&"font_color", accent_color)
		if _outcome_title_label != null:
			_outcome_title_label.add_theme_color_override(
				&"font_color",
				COLOR_VICTORY_TITLE if _is_victory else COLOR_DEFEAT_TITLE
			)
		if _content_panel != null:
			var panel_style: StyleBoxFlat = _make_style_box(
				COLOR_PANEL_BG,
				accent_color,
				2,
				14,
				0
			)
			panel_style.shadow_color = COLOR_PANEL_SHADOW
			panel_style.shadow_size = 18
			panel_style.shadow_offset = Vector2(0.0, 6.0)
			_content_panel.add_theme_stylebox_override(&"panel", panel_style)
	elif _background_rect != null and use_artist_backdrop and backdrop_texture != null:
		_background_rect.color = COLOR_NEUTRAL_SCRIM


func _setup_presentation_accents() -> void:
	if use_artist_backdrop and backdrop_texture != null and _backdrop_rect == null:
		_backdrop_rect = TextureRect.new()
		_backdrop_rect.name = "ArtistBackdrop"
		_backdrop_rect.texture = backdrop_texture
		_backdrop_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_backdrop_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_backdrop_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop_rect.focus_mode = Control.FOCUS_NONE
		add_child(_backdrop_rect)
		move_child(_backdrop_rect, 0)

	if show_character_accent and _emblem_rect == null:
		var vbox: Node = find_child("ContentVBox", true, false)
		if vbox is VBoxContainer:
			_emblem_rect = TextureRect.new()
			_emblem_rect.name = "OutcomeEmblem"
			_emblem_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_emblem_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_emblem_rect.custom_minimum_size = Vector2(76.0, 76.0)
			_emblem_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_emblem_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_emblem_rect.focus_mode = Control.FOCUS_NONE
			vbox.add_child(_emblem_rect)
			vbox.move_child(_emblem_rect, 0)


func _play_entry_fade() -> void:
	if entry_fade_duration <= 0.001 or _content_panel == null or not is_inside_tree():
		return
	if _entry_tween != null and _entry_tween.is_valid():
		_entry_tween.kill()
	_content_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_entry_tween = create_tween()
	_entry_tween.tween_property(
		_content_panel,
		"modulate:a",
		1.0,
		entry_fade_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	if _restart_button != null and not _restart_button.disabled and _restart_button.is_visible_in_tree():
		_restart_button.grab_focus()
		return
	if _main_menu_button != null and not _main_menu_button.disabled and _main_menu_button.is_visible_in_tree():
		_main_menu_button.grab_focus()


func _ensure_focus_if_unowned() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	if viewport.gui_get_focus_owner() == null:
		_focus_default_control()


func _on_restart_button_pressed() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	if _restart_button == null or _restart_button.disabled:
		return
	restart_requested.emit()


func _on_main_menu_button_pressed() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	if _main_menu_button == null or _main_menu_button.disabled:
		return
	main_menu_requested.emit()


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
