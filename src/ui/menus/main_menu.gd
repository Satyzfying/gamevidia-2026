class_name MainMenu
extends Control

## Standalone Main Menu presentation layer for the one-stage MVP.
## Supports the artist-designed daytime Figma composition (VIS-01B) as well as
## fallback placeholder controls while preserving the exact play_requested() contract.
## Navigation and session state are owned externally by SessionController.

signal play_requested()
signal quit_requested()

const SETTINGS_BUTTON_TEXT: String = "SETTINGS"
const EXIT_BUTTON_TEXT: String = "EXIT"
## Figma Main Menu 29:52 row pitch (START 566, SETTINGS 642, EXIT 718) over the 1080 frame height.
const MENU_ROW_STEP_ANCHOR: float = 76.0 / 1080.0

const GAME_TITLE: String = "I Was Teleported Into an AI Generated World as An Artist"
const SUBTITLE_TEXT: String = "Arkavidia 11.0 â€¢ Back to Basics"
const START_BUTTON_TEXT: String = "START"
const FALLBACK_PLAY_BUTTON_TEXT: String = "Play"
const HINT_TEXT: String = "Press Enter / Space or Click Play"

# Approved Main Menu artwork paths (Phase A / ASSET-12 Figma 29:52).
const DEFAULT_BG_PATH: String = "res://assets/sprites/ui/main_menu_bg.png"
const DEFAULT_CHARACTER_PATH: String = "res://assets/sprites/ui/main_menu_character.png"
const DEFAULT_MASCOT_PATH: String = "res://assets/sprites/mascot/mascot_idle.png"
const DEFAULT_TITLE_LOGO_PATH: String = "res://assets/sprites/ui/title_logo.png"
const DEFAULT_HIGHLIGHT_PATH: String = "res://assets/sprites/ui/menu_button_highlight.png"

# Exact Figma 1920x1080 -> normalized [0..1] viewport rects (updated frame 29:52).
const FIGMA_WIDTH: float = 1920.0
const FIGMA_HEIGHT: float = 1080.0
const CHARACTER_ANCHORS: Rect2 = Rect2(173.0 / FIGMA_WIDTH, 241.0 / FIGMA_HEIGHT, 518.0 / FIGMA_WIDTH, 753.0 / FIGMA_HEIGHT)
const MASCOT_ANCHORS: Rect2 = Rect2(507.0 / FIGMA_WIDTH, 99.0 / FIGMA_HEIGHT, 327.0 / FIGMA_WIDTH, 327.0 / FIGMA_HEIGHT)
const TITLE_ANCHORS: Rect2 = Rect2(831.1 / FIGMA_WIDTH, 206.1 / FIGMA_HEIGHT, 995.759 / FIGMA_WIDTH, 297.8 / FIGMA_HEIGHT)
const PLAY_BUTTON_ANCHORS: Rect2 = Rect2(866.0 / FIGMA_WIDTH, 565.0 / FIGMA_HEIGHT, 924.0 / FIGMA_WIDTH, 66.0 / FIGMA_HEIGHT)
const HIGHLIGHT_ANCHORS: Rect2 = Rect2(976.7 / FIGMA_WIDTH, 504.7 / FIGMA_HEIGHT, 668.6 / FIGMA_WIDTH, 94.6 / FIGMA_HEIGHT)

# Artist Main Menu palette (Figma 29:52).
const COLOR_ARTIST_TEXT: Color = Color(0.302, 0.369, 0.698, 1.0) # #4D5EB2
const COLOR_ARTIST_TEXT_ACTIVE: Color = Color(0.212, 0.275, 0.580, 1.0) # #364694
const COLOR_ARTIST_TEXT_PRESSED: Color = Color(0.165, 0.220, 0.490, 1.0)
const COLOR_ARTIST_TEXT_DISABLED: Color = Color(0.302, 0.369, 0.698, 0.45)
const COLOR_ARTIST_FOCUS_BORDER: Color = Color(0.302, 0.369, 0.698, 0.85)
const COLOR_ARTIST_RIBBON_NORMAL: Color = Color(1.0, 1.0, 1.0, 0.72)
const COLOR_ARTIST_RIBBON_ACTIVE: Color = Color(1.0, 1.0, 1.0, 0.96)
const COLOR_ARTIST_RIBBON_PRESSED: Color = Color(0.88, 0.92, 0.99, 0.95)
const COLOR_ARTIST_RIBBON_DISABLED: Color = Color(1.0, 1.0, 1.0, 0.38)
const ARTIST_BUTTON_FONT_SIZE: int = 22
const ARTIST_HIGHLIGHT_IDLE_ALPHA: float = 0.35
const ARTIST_HIGHLIGHT_ACTIVE_ALPHA: float = 1.0

# Legacy placeholder palette (used only when artist TextureRect nodes are absent).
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

## Applies built-in theme overrides (artist gradient ribbon or placeholder StyleBoxFlat)
## when no custom Theme resource is assigned on the root.
@export var apply_placeholder_theme: bool = true

## Applies exact Figma 29:52 proportional anchors to artist Main Menu nodes at runtime.
@export var apply_figma_proportions: bool = true

@export_group("Optional Node Overrides")
@export var background_texture_rect: TextureRect = null
@export var character_art_rect: TextureRect = null
@export var mascot_art_rect: TextureRect = null
@export var title_logo_rect: TextureRect = null
@export var button_highlight_rect: TextureRect = null
@export var background_rect: ColorRect = null
@export var content_panel: PanelContainer = null
@export var subtitle_label: Label = null
@export var title_label: Label = null
@export var play_button: Button = null
@export var hint_label: Label = null

var _background_texture_rect: TextureRect = null
var _character_art_rect: TextureRect = null
var _mascot_art_rect: TextureRect = null
var _title_logo_rect: TextureRect = null
var _button_highlight_rect: TextureRect = null
var _background_rect: ColorRect = null
var _content_panel: PanelContainer = null
var _subtitle_label: Label = null
var _title_label: Label = null
var _play_button: Button = null
var _hint_label: Label = null
var _is_artist_layout: bool = false
var _is_play_hovered: bool = false
var _settings_button: Button = null
var _exit_button: Button = null
var _settings_screen: SettingsScreen = null


func _ready() -> void:
	_resolve_nodes()
	_configure_controls()
	if apply_placeholder_theme and theme == null:
		if _is_artist_layout:
			_apply_artist_styling()
		else:
			_apply_placeholder_styling()
	_connect_signals()
	_focus_default_control()
	_update_highlight_visual()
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
	_background_texture_rect = _resolve_texture_rect(background_texture_rect, "Background")
	_character_art_rect = _resolve_texture_rect(character_art_rect, "CharacterArt")
	_mascot_art_rect = _resolve_texture_rect(mascot_art_rect, "MascotArt")
	_title_logo_rect = _resolve_texture_rect(title_logo_rect, "TitleLogo")
	_button_highlight_rect = _resolve_texture_rect(button_highlight_rect, "ButtonHighlight")

	_background_rect = _resolve_color_rect(background_rect, "Background")
	_content_panel = _resolve_panel_container(content_panel, "ContentPanel")
	_subtitle_label = _resolve_label(subtitle_label, "SubtitleLabel")
	_title_label = _resolve_label(title_label, "TitleLabel")
	_play_button = _resolve_button(play_button, "PlayButton")
	_hint_label = _resolve_label(hint_label, "HintLabel")

	_is_artist_layout = (
		_background_texture_rect != null
		or _character_art_rect != null
		or _title_logo_rect != null
		or _button_highlight_rect != null
	)

	if not _is_artist_layout and _title_label == null:
		push_error("MainMenu: Missing required Label node named 'TitleLabel' (or assign title_label).")
	if _is_artist_layout and _title_logo_rect == null and _title_label == null:
		push_error("MainMenu: Missing required TextureRect node named 'TitleLogo' (or fallback 'TitleLabel').")
	if _play_button == null:
		push_error("MainMenu: Missing required Button node named 'PlayButton' (or assign play_button).")


func _configure_controls() -> void:
	if _is_artist_layout:
		_configure_artist_layout()
	else:
		if _title_label != null and _title_label.text.strip_edges().is_empty():
			_title_label.text = GAME_TITLE
		if _subtitle_label != null and _subtitle_label.text.strip_edges().is_empty():
			_subtitle_label.text = SUBTITLE_TEXT
		if _hint_label != null and _hint_label.text.strip_edges().is_empty():
			_hint_label.text = HINT_TEXT

	if _play_button != null:
		if _play_button.text.strip_edges().is_empty():
			_play_button.text = START_BUTTON_TEXT if _is_artist_layout else FALLBACK_PLAY_BUTTON_TEXT
		_play_button.focus_mode = Control.FOCUS_ALL
		_play_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var self_path: NodePath = NodePath(".")
		_play_button.focus_neighbor_top = self_path
		_play_button.focus_neighbor_bottom = self_path
		_play_button.focus_neighbor_left = self_path
		_play_button.focus_neighbor_right = self_path
		_play_button.focus_previous = self_path
		_play_button.focus_next = self_path
	_build_extra_menu_buttons()


func _configure_artist_layout() -> void:
	if _background_texture_rect != null:
		_ensure_texture(_background_texture_rect, DEFAULT_BG_PATH)
		_background_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_background_texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_background_texture_rect.mouse_filter = Control.MOUSE_FILTER_STOP
		if apply_figma_proportions:
			_apply_proportional_anchors(_background_texture_rect, Rect2(0.0, 0.0, 1.0, 1.0))

	if _character_art_rect != null:
		_ensure_texture(_character_art_rect, DEFAULT_CHARACTER_PATH)
		_character_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_character_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_character_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if apply_figma_proportions:
			_apply_proportional_anchors(_character_art_rect, CHARACTER_ANCHORS)

	if _mascot_art_rect != null:
		_ensure_texture(_mascot_art_rect, DEFAULT_MASCOT_PATH)
		_mascot_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_mascot_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_mascot_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if apply_figma_proportions:
			_apply_proportional_anchors(_mascot_art_rect, MASCOT_ANCHORS)

	if _title_logo_rect != null:
		_ensure_texture(_title_logo_rect, DEFAULT_TITLE_LOGO_PATH)
		_title_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_title_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_title_logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if apply_figma_proportions:
			_apply_proportional_anchors(_title_logo_rect, TITLE_ANCHORS)
		if _title_label != null and _title_logo_rect.texture != null:
			_title_label.visible = false

	if _button_highlight_rect != null:
		_ensure_texture(_button_highlight_rect, DEFAULT_HIGHLIGHT_PATH)
		_button_highlight_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_button_highlight_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_button_highlight_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if apply_figma_proportions:
			_apply_proportional_anchors(_button_highlight_rect, HIGHLIGHT_ANCHORS)

	if _play_button != null and apply_figma_proportions:
		_apply_proportional_anchors(_play_button, PLAY_BUTTON_ANCHORS)


func _apply_proportional_anchors(control: Control, rect: Rect2) -> void:
	control.anchor_left = rect.position.x
	control.anchor_top = rect.position.y
	control.anchor_right = rect.position.x + rect.size.x
	control.anchor_bottom = rect.position.y + rect.size.y
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH
	control.grow_vertical = Control.GROW_DIRECTION_BOTH


func _ensure_texture(rect: TextureRect, resource_path: String) -> void:
	if rect.texture != null:
		return
	if ResourceLoader.exists(resource_path):
		var loaded: Texture2D = ResourceLoader.load(resource_path) as Texture2D
		if loaded != null:
			rect.texture = loaded


func _connect_signals() -> void:
	if _play_button == null:
		return
	if _settings_button != null and not _settings_button.pressed.is_connected(_open_settings):
		_settings_button.pressed.connect(_open_settings)
	if _exit_button != null and not _exit_button.pressed.is_connected(_on_exit_button_pressed):
		_exit_button.pressed.connect(_on_exit_button_pressed)
	for extra_button: Button in [_settings_button, _exit_button]:
		if extra_button == null:
			continue
		extra_button.focus_entered.connect(_on_play_visual_state_changed)
		extra_button.focus_exited.connect(_on_play_visual_state_changed)
		extra_button.mouse_entered.connect(_on_play_visual_state_changed)
		extra_button.mouse_exited.connect(_on_play_visual_state_changed)
	if not _play_button.pressed.is_connected(_on_play_button_pressed):
		_play_button.pressed.connect(_on_play_button_pressed)
	if not _play_button.focus_entered.is_connected(_on_play_visual_state_changed):
		_play_button.focus_entered.connect(_on_play_visual_state_changed)
	if not _play_button.focus_exited.is_connected(_on_play_visual_state_changed):
		_play_button.focus_exited.connect(_on_play_visual_state_changed)
	if not _play_button.mouse_entered.is_connected(_on_play_mouse_entered):
		_play_button.mouse_entered.connect(_on_play_mouse_entered)
	if not _play_button.mouse_exited.is_connected(_on_play_mouse_exited):
		_play_button.mouse_exited.connect(_on_play_mouse_exited)


func _apply_artist_styling() -> void:
	if _play_button == null:
		return
	for menu_button: Button in _get_menu_buttons():
		_apply_artist_button_styling(menu_button)


func _apply_artist_button_styling(menu_button: Button) -> void:
	menu_button.add_theme_stylebox_override(&"normal", _make_ribbon_style_box(COLOR_ARTIST_RIBBON_NORMAL))
	menu_button.add_theme_stylebox_override(&"hover", _make_ribbon_style_box(COLOR_ARTIST_RIBBON_ACTIVE))
	menu_button.add_theme_stylebox_override(&"pressed", _make_ribbon_style_box(COLOR_ARTIST_RIBBON_PRESSED))
	menu_button.add_theme_stylebox_override(&"disabled", _make_ribbon_style_box(COLOR_ARTIST_RIBBON_DISABLED))

	# Centered soft-indigo pill focus indicator seated inside the bright heart of the white ribbon
	# so keyboard focus remains unmistakable against the pale sky without boxing the faded outer edges.
	var focus_style: StyleBoxFlat = StyleBoxFlat.new()
	focus_style.draw_center = false
	focus_style.border_color = COLOR_ARTIST_FOCUS_BORDER
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(18)
	focus_style.expand_margin_left = -190.0
	focus_style.expand_margin_right = -190.0
	focus_style.expand_margin_top = -3.0
	focus_style.expand_margin_bottom = -3.0
	menu_button.add_theme_stylebox_override(&"focus", focus_style)

	menu_button.add_theme_font_size_override(&"font_size", ARTIST_BUTTON_FONT_SIZE)
	menu_button.add_theme_color_override(&"font_color", COLOR_ARTIST_TEXT)
	menu_button.add_theme_color_override(&"font_hover_color", COLOR_ARTIST_TEXT_ACTIVE)
	menu_button.add_theme_color_override(&"font_focus_color", COLOR_ARTIST_TEXT_ACTIVE)
	menu_button.add_theme_color_override(&"font_pressed_color", COLOR_ARTIST_TEXT_PRESSED)
	menu_button.add_theme_color_override(&"font_disabled_color", COLOR_ARTIST_TEXT_DISABLED)


func _make_ribbon_style_box(center_color: Color) -> StyleBoxTexture:
	var transparent_edge: Color = Color(center_color.r, center_color.g, center_color.b, 0.0)
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.4904, 1.0])
	gradient.colors = PackedColorArray([transparent_edge, center_color, transparent_edge])

	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 8
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)

	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = texture
	return style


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


## Figma Main Menu 29:52 also specifies SETTINGS and EXIT rows beneath START. They are created in code
## (the saved scene is Editor-owned) with the same artist ribbon styling and row pitch. EXIT is omitted
## on Web, where a page cannot be closed by the game.
func _build_extra_menu_buttons() -> void:
	if not _is_artist_layout or _play_button == null:
		return
	_settings_button = _make_menu_button(&"SettingsButton", SETTINGS_BUTTON_TEXT, 1)
	if not OS.has_feature("web"):
		_exit_button = _make_menu_button(&"ExitButton", EXIT_BUTTON_TEXT, 2)
	_wire_menu_focus()


func _make_menu_button(node_name: StringName, text_value: String, row: int) -> Button:
	var menu_button: Button = Button.new()
	menu_button.name = node_name
	menu_button.text = text_value
	menu_button.focus_mode = Control.FOCUS_ALL
	menu_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(menu_button)
	if apply_figma_proportions:
		_apply_proportional_anchors(menu_button, Rect2(
			PLAY_BUTTON_ANCHORS.position.x,
			PLAY_BUTTON_ANCHORS.position.y + float(row) * MENU_ROW_STEP_ANCHOR,
			PLAY_BUTTON_ANCHORS.size.x,
			PLAY_BUTTON_ANCHORS.size.y
		))
	return menu_button


func _wire_menu_focus() -> void:
	var buttons: Array[Button] = _get_menu_buttons()
	for row: int in range(buttons.size()):
		var current: Button = buttons[row]
		var self_path: NodePath = current.get_path()
		current.focus_neighbor_left = self_path
		current.focus_neighbor_right = self_path
		current.focus_neighbor_top = buttons[row - 1].get_path() if row > 0 else self_path
		current.focus_neighbor_bottom = buttons[row + 1].get_path() if row < buttons.size() - 1 else self_path


func _open_settings() -> void:
	if _settings_screen != null or not is_inside_tree():
		return
	_play_ui_click()
	_set_menu_buttons_interactive(false)
	_settings_screen = SettingsScreen.new()
	_settings_screen.name = &"SettingsScreen"
	_settings_screen.closed.connect(_close_settings)
	add_child(_settings_screen)


func _close_settings() -> void:
	if _settings_screen == null:
		return
	var screen: SettingsScreen = _settings_screen
	_settings_screen = null
	remove_child(screen)
	screen.queue_free()
	_set_menu_buttons_interactive(true)
	_play_ui_click()
	if _settings_button != null:
		_settings_button.grab_focus()
	_update_highlight_visual()


func _set_menu_buttons_interactive(interactive: bool) -> void:
	for menu_button: Button in _get_menu_buttons():
		if not interactive:
			menu_button.release_focus()
		menu_button.focus_mode = Control.FOCUS_ALL if interactive else Control.FOCUS_NONE
		menu_button.mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE


func _on_exit_button_pressed() -> void:
	if _settings_screen == null and is_inside_tree() and is_visible_in_tree():
		quit_requested.emit()


func _play_ui_click() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal(&"play_sfx", &"ui_click")


func _focus_default_control() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or _settings_screen != null:
		return
	if _play_button != null and not _play_button.disabled and _play_button.is_visible_in_tree():
		_play_button.grab_focus()
		_update_highlight_visual()


func _ensure_focus_if_unowned() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	if viewport.gui_get_focus_owner() == null:
		_focus_default_control()
	else:
		_update_highlight_visual()


func _on_play_mouse_entered() -> void:
	_is_play_hovered = true
	_update_highlight_visual()


func _on_play_mouse_exited() -> void:
	_is_play_hovered = false
	_update_highlight_visual()


func _on_play_visual_state_changed() -> void:
	_update_highlight_visual()


func _update_highlight_visual() -> void:
	if _button_highlight_rect == null:
		return
	var active_row: int = _get_active_menu_row()
	var alpha: float = ARTIST_HIGHLIGHT_ACTIVE_ALPHA if active_row >= 0 else ARTIST_HIGHLIGHT_IDLE_ALPHA
	_button_highlight_rect.modulate = Color(1.0, 1.0, 1.0, alpha)
	if apply_figma_proportions:
		var row: int = maxi(active_row, 0)
		var shifted: Rect2 = Rect2(
			HIGHLIGHT_ANCHORS.position.x,
			HIGHLIGHT_ANCHORS.position.y + float(row) * MENU_ROW_STEP_ANCHOR,
			HIGHLIGHT_ANCHORS.size.x,
			HIGHLIGHT_ANCHORS.size.y
		)
		_apply_proportional_anchors(_button_highlight_rect, shifted)


## Row index of the hovered (preferred) or focused main-menu button, or -1 when none is active.
func _get_active_menu_row() -> int:
	var buttons: Array[Button] = _get_menu_buttons()
	for row: int in range(buttons.size()):
		if buttons[row].is_hovered():
			return row
	for row: int in range(buttons.size()):
		if buttons[row].has_focus():
			return row
	return -1


func _get_menu_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	if _play_button != null:
		buttons.append(_play_button)
	if _settings_button != null:
		buttons.append(_settings_button)
	if _exit_button != null:
		buttons.append(_exit_button)
	return buttons


func _on_play_button_pressed() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or _settings_screen != null:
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


func _resolve_texture_rect(explicit_node: TextureRect, node_name: String) -> TextureRect:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is TextureRect:
		return found as TextureRect
	return null


func _resolve_panel_container(explicit_node: PanelContainer, node_name: String) -> PanelContainer:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is PanelContainer:
		return found as PanelContainer
	return null
