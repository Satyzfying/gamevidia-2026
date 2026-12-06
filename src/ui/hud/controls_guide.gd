class_name ControlsGuide
extends CanvasLayer

## Artist-authored Moveset Button and Expanded Moveset Banner (FINAL-PRESENTATION-01).
##
## Visual target: Figma `Game Design` (1wdxDVaUARFfnFLKqxwKqh), Stage UI `29:9`:
##   - Collapsed Moveset Button (`73:3` -> `190:1856`, circular paintbrush icon left of Pause).
##   - Expanded Moveset Button (`190:1888` -> `190:1906`, circular collapse chevron).
##   - Expanded Moveset Banner (`190:1888` -> `190:1912`, white painterly pill with `#EA9621`
##     border, `#AD312D` Kavoon titles, and Quinta's 4 human-authored spell diagrams).
##
## Ownership & boundaries:
##   - Pure HUD readability overlay on layer 12 (above GameplayHud layer 10 and below
##     PauseMenu layer 20).
##   - Every non-interactive Control uses MOUSE_FILTER_IGNORE and FOCUS_NONE so LMB freehand
##     SpellDrawer strokes and keyboard movement/targeting pass cleanly through.
##   - Only MovesetButton uses MOUSE_FILTER_STOP so clicking it opens/closes the guide
##     without leaking clicks into SpellDrawer.
##   - Does NOT modify HudBinding, EventBus, or gameplay logic.

signal modal_close_requested()
signal toggle_requested()

const MOVESET_OPEN_TEXTURE: Texture2D = preload("res://assets/sprites/ui/hud/moveset_button_open.png")
const MOVESET_CLOSE_TEXTURE: Texture2D = preload("res://assets/sprites/ui/hud/moveset_button_close.png")
const DIAGRAM_HORIZONTAL_TEXTURE: Texture2D = preload("res://assets/sprites/ui/spells/spell_diagram_horizontal.png")
const DIAGRAM_VERTICAL_TEXTURE: Texture2D = preload("res://assets/sprites/ui/spells/spell_diagram_vertical.png")
const DIAGRAM_LIGHTNING_TEXTURE: Texture2D = preload("res://assets/sprites/ui/spells/spell_diagram_lightning.png")
const DIAGRAM_HEART_TEXTURE: Texture2D = preload("res://assets/sprites/ui/spells/spell_diagram_heart.png")
const KAVOON_FONT: Font = preload("res://assets/fonts/Kavoon-Regular.ttf")
const LEXEND_FONT: Font = preload("res://assets/fonts/Lexend-SemiBold.ttf")

const BANNER_BG: Color = Color(1.0, 1.0, 1.0, 0.88)
const BANNER_BORDER: Color = Color(0.9176, 0.5882, 0.1294, 1.0)
const TITLE_COLOR: Color = Color(0.6784, 0.1922, 0.1765, 1.0)
const SUBTEXT_COLOR: Color = Color(0.3608, 0.1647, 0.0784, 0.96)
const KEYCAP_BG: Color = Color(0.24, 0.14, 0.10, 0.78)
const KEYCAP_TEXT: Color = Color(1.0, 0.96, 0.86, 1.0)

const BUTTON_SIZE: Vector2 = Vector2(75.0, 75.0)
const BUTTON_TOP_RIGHT_OFFSET: Vector2 = Vector2(-190.0, 100.0)
const BANNER_WIDTH: float = 540.0
const BANNER_HEIGHT: float = 118.0
const DIAGRAM_ICON_SIZE: Vector2 = Vector2(40.0, 40.0)

@export var start_expanded: bool = true
@export var allow_keyboard_toggle: bool = true
var modal_pause: bool = false
@export var bottom_left_margin: Vector2 = Vector2(20.0, 18.0)
@export_range(0, 1000, 1) var basic_hit_charge: int = 0
@export_range(0, 100, 1) var heal_charge_cost: int = 0
@export var use_minimal_placeholder_ui: bool = false

var _root_control: Control = null
var _expanded_panel: PanelContainer = null
var _toggle_button: TextureButton = null
var _key_hint_pill: PanelContainer = null
var _basic_title_label: Label = null
var _heal_title_label: Label = null
var _ult_title_label: Label = null
var _controls_footer_label: Label = null
var _pattern_badges: Dictionary = {}
var _highlight_tweens: Dictionary = {}
var _expanded: bool = true
var _modal_close_armed: bool = false


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_INHERIT
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(allow_keyboard_toggle)

	_expanded = start_expanded
	_build_ui()
	_refresh_localized_text()
	_sync_panel_visibility()


func _exit_tree() -> void:
	var keys: Array = _highlight_tweens.keys()
	for raw_key: Variant in keys:
		var tw: Tween = _highlight_tweens.get(raw_key, null) as Tween
		if tw != null and tw.is_valid():
			tw.kill()
	_highlight_tweens.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_localized_text()


func _unhandled_key_input(event: InputEvent) -> void:
	if not allow_keyboard_toggle or not visible:
		return
	if get_tree() != null and get_tree().paused:
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and (key_event.keycode == KEY_H or key_event.keycode == KEY_F1):
			toggle_expanded()
			get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and (
			key_event.keycode == KEY_H or key_event.physical_keycode == KEY_H
		):
			_modal_close_armed = false
			modal_close_requested.emit()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and _toggle_button != null and _toggle_button.visible:
			var over_btn: bool = _toggle_button.get_global_rect().has_point(mb.position)
			if mb.pressed:
				_modal_close_armed = over_btn
			elif _modal_close_armed:
				_modal_close_armed = false
				if over_btn:
					modal_close_requested.emit()


func set_modal_open(open: bool) -> void:
	_modal_close_armed = false
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED if open else Node.PROCESS_MODE_INHERIT
	set_process_input(open)
	set_expanded(open)


func set_expanded(expanded: bool) -> void:
	_expanded = expanded
	_sync_panel_visibility()


func is_expanded() -> bool:
	return _expanded


func toggle_expanded() -> void:
	set_expanded(not _expanded)


func set_guide_visible(visible_flag: bool) -> void:
	visible = visible_flag


func is_guide_visible() -> bool:
	return visible


func get_toggle_button() -> TextureButton:
	return _toggle_button


## Optional feedback hook: briefly pulses the matching spell diagram in the guide.
func highlight_pattern(pattern: StringName, duration: float = 0.55) -> void:
	if not _pattern_badges.has(pattern):
		return
	var icon_node: Control = _pattern_badges.get(pattern, null) as Control
	if icon_node == null or not is_instance_valid(icon_node):
		return
	var prev_tw: Tween = _highlight_tweens.get(pattern, null) as Tween
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()

	icon_node.modulate = Color(1.25, 1.15, 0.92, 1.0)
	if is_inside_tree():
		var tw: Tween = create_tween()
		tw.tween_property(icon_node, "modulate", Color.WHITE, maxf(duration, 0.15)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_highlight_tweens[pattern] = tw


## Returns the active visible guide panel's global viewport Rect2 (useful for layout checks).
func get_guide_rect() -> Rect2:
	if not visible:
		return Rect2()
	if _expanded and _expanded_panel != null:
		return _expanded_panel.get_global_rect()
	if not _expanded and _toggle_button != null:
		return _toggle_button.get_global_rect()
	return Rect2()


func _sync_panel_visibility() -> void:
	if _expanded_panel != null:
		_expanded_panel.visible = _expanded
	if _toggle_button != null:
		_toggle_button.texture_normal = MOVESET_CLOSE_TEXTURE if _expanded else MOVESET_OPEN_TEXTURE
		_toggle_button.tooltip_text = tr("Close Moveset Guide (H)") if _expanded else tr("Moveset Guide (H)")
	if _key_hint_pill != null:
		_key_hint_pill.visible = not _expanded


func _on_toggle_button_pressed() -> void:
	if not visible:
		return
	if get_tree() != null and get_tree().paused and not _expanded:
		return
	if modal_pause:
		toggle_requested.emit()
	else:
		toggle_expanded()


func _refresh_localized_text() -> void:
	if _basic_title_label != null:
		_basic_title_label.text = tr("Basic attack")
	if _heal_title_label != null:
		if heal_charge_cost > 0:
			_heal_title_label.text = "%s (%d)" % [tr("Heal"), heal_charge_cost]
		else:
			_heal_title_label.text = tr("Heal")
	if _ult_title_label != null:
		_ult_title_label.text = tr("Ultimate")
	if _controls_footer_label != null:
		var base_line: String = tr("WASD Move  •  E Target  •  LMB Draw  •  Esc Pause  •  [H] Resume") if modal_pause else tr("WASD Move  •  E Target  •  LMB Draw  •  Esc Pause  •  [H] Hide")
		_controls_footer_label.text = base_line
	if _toggle_button != null:
		_toggle_button.tooltip_text = tr("Close Moveset Guide (H)") if _expanded else tr("Moveset Guide (H)")


func _build_ui() -> void:
	_root_control = Control.new()
	_root_control.name = "GuideRoot"
	_root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.focus_mode = Control.FOCUS_NONE
	add_child(_root_control)

	_expanded_panel = _build_artist_expanded_banner()
	_root_control.add_child(_expanded_panel)

	_toggle_button = _build_moveset_button()
	_root_control.add_child(_toggle_button)

	_key_hint_pill = _build_key_hint_pill()
	_root_control.add_child(_key_hint_pill)


func _build_moveset_button() -> TextureButton:
	var btn: TextureButton = TextureButton.new()
	btn.name = "MovesetButton"
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 0.0
	btn.anchor_bottom = 0.0
	btn.offset_left = BUTTON_TOP_RIGHT_OFFSET.x
	btn.offset_top = BUTTON_TOP_RIGHT_OFFSET.y
	btn.offset_right = BUTTON_TOP_RIGHT_OFFSET.x + BUTTON_SIZE.x
	btn.offset_bottom = BUTTON_TOP_RIGHT_OFFSET.y + BUTTON_SIZE.y
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.texture_normal = MOVESET_OPEN_TEXTURE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.focus_mode = Control.FOCUS_NONE
	btn.button_mask = MOUSE_BUTTON_MASK_LEFT
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(_on_toggle_button_pressed)
	btn.mouse_entered.connect(_on_toggle_button_hover.bind(true))
	btn.mouse_exited.connect(_on_toggle_button_hover.bind(false))
	return btn


func _on_toggle_button_hover(hovered: bool) -> void:
	if _toggle_button != null:
		_toggle_button.modulate = Color(1.07, 1.04, 1.0, 1.0) if hovered else Color.WHITE


func _build_key_hint_pill() -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	pill.name = "MovesetKeyHint"
	pill.anchor_left = 1.0
	pill.anchor_right = 1.0
	pill.anchor_top = 0.0
	pill.anchor_bottom = 0.0
	pill.offset_left = BUTTON_TOP_RIGHT_OFFSET.x + 16.0
	pill.offset_top = BUTTON_TOP_RIGHT_OFFSET.y + BUTTON_SIZE.y + 2.0
	pill.offset_right = BUTTON_TOP_RIGHT_OFFSET.x + BUTTON_SIZE.x - 16.0
	pill.offset_bottom = BUTTON_TOP_RIGHT_OFFSET.y + BUTTON_SIZE.y + 22.0
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.focus_mode = Control.FOCUS_NONE

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = KEYCAP_BG
	style.border_color = BANNER_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	pill.add_theme_stylebox_override(&"panel", style)

	var lbl: Label = Label.new()
	lbl.text = "[H]"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.focus_mode = Control.FOCUS_NONE
	lbl.add_theme_font_override(&"font", LEXEND_FONT)
	lbl.add_theme_font_size_override(&"font_size", 11)
	lbl.add_theme_color_override(&"font_color", KEYCAP_TEXT)
	pill.add_child(lbl)
	return pill


func _build_artist_expanded_banner() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ExpandedGuidePanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.focus_mode = Control.FOCUS_NONE
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	var right_x: float = BUTTON_TOP_RIGHT_OFFSET.x - 12.0
	panel.offset_right = right_x
	panel.offset_left = right_x - BANNER_WIDTH
	panel.offset_top = BUTTON_TOP_RIGHT_OFFSET.y
	panel.offset_bottom = BUTTON_TOP_RIGHT_OFFSET.y + BANNER_HEIGHT
	panel.add_theme_stylebox_override(&"panel", _make_artist_banner_style())

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.focus_mode = Control.FOCUS_NONE
	margin.add_theme_constant_override(&"margin_left", 18)
	margin.add_theme_constant_override(&"margin_right", 18)
	margin.add_theme_constant_override(&"margin_top", 8)
	margin.add_theme_constant_override(&"margin_bottom", 8)
	panel.add_child(margin)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_vbox.focus_mode = Control.FOCUS_NONE
	outer_vbox.add_theme_constant_override(&"separation", 6)
	margin.add_child(outer_vbox)

	var sections_row: HBoxContainer = HBoxContainer.new()
	sections_row.name = "MovesetSectionsRow"
	sections_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sections_row.focus_mode = Control.FOCUS_NONE
	sections_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sections_row.add_theme_constant_override(&"separation", 14)
	outer_vbox.add_child(sections_row)

	# Section 1: Basic attack (Vertical + Horizontal spell diagrams)
	var basic_col: VBoxContainer = _make_section_column("BasicSection")
	_basic_title_label = _make_section_title("Basic attack")
	basic_col.add_child(_basic_title_label)
	var basic_icons: HBoxContainer = HBoxContainer.new()
	basic_icons.alignment = BoxContainer.ALIGNMENT_CENTER
	basic_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	basic_icons.focus_mode = Control.FOCUS_NONE
	basic_icons.add_theme_constant_override(&"separation", 10)
	basic_icons.add_child(_make_diagram_icon(&"vertical", DIAGRAM_VERTICAL_TEXTURE))
	basic_icons.add_child(_make_diagram_icon(&"horizontal", DIAGRAM_HORIZONTAL_TEXTURE))
	basic_col.add_child(basic_icons)
	sections_row.add_child(basic_col)

	sections_row.add_child(_make_vertical_divider())

	# Section 2: Heal (Heart spell diagram)
	var heal_col: VBoxContainer = _make_section_column("HealSection")
	_heal_title_label = _make_section_title("Heal")
	heal_col.add_child(_heal_title_label)
	heal_col.add_child(_make_diagram_icon(&"love", DIAGRAM_HEART_TEXTURE))
	sections_row.add_child(heal_col)

	sections_row.add_child(_make_vertical_divider())

	# Section 3: Ultimate (Lightning spell diagram)
	var ult_col: VBoxContainer = _make_section_column("UltimateSection")
	_ult_title_label = _make_section_title("Ultimate")
	ult_col.add_child(_ult_title_label)
	ult_col.add_child(_make_diagram_icon(&"lightning", DIAGRAM_LIGHTNING_TEXTURE))
	sections_row.add_child(ult_col)

	# Compact bottom controls line
	_controls_footer_label = Label.new()
	_controls_footer_label.name = "ControlsFooterLabel"
	_controls_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_footer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_footer_label.focus_mode = Control.FOCUS_NONE
	_controls_footer_label.add_theme_font_override(&"font", LEXEND_FONT)
	_controls_footer_label.add_theme_font_size_override(&"font_size", 11)
	_controls_footer_label.add_theme_color_override(&"font_color", SUBTEXT_COLOR)
	outer_vbox.add_child(_controls_footer_label)

	return panel


func _make_section_column(node_name: String) -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.name = node_name
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.focus_mode = Control.FOCUS_NONE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 4)
	return col


func _make_section_title(text_value: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text_value
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.focus_mode = Control.FOCUS_NONE
	lbl.add_theme_font_override(&"font", KAVOON_FONT)
	lbl.add_theme_font_size_override(&"font_size", 16)
	lbl.add_theme_color_override(&"font_color", TITLE_COLOR)
	return lbl


func _make_diagram_icon(pattern: StringName, tex: Texture2D) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.name = "Diagram_%s" % String(pattern)
	rect.texture = tex
	rect.custom_minimum_size = DIAGRAM_ICON_SIZE
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.focus_mode = Control.FOCUS_NONE
	_pattern_badges[pattern] = rect
	return rect


func _make_vertical_divider() -> ColorRect:
	var divider: ColorRect = ColorRect.new()
	divider.custom_minimum_size = Vector2(2.0, 56.0)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	divider.color = BANNER_BORDER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.focus_mode = Control.FOCUS_NONE
	return divider


func _make_artist_banner_style() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = BANNER_BG
	box.border_color = BANNER_BORDER
	box.set_border_width_all(4)
	box.set_corner_radius_all(30)
	box.shadow_color = Color(0.24, 0.13, 0.08, 0.22)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0.0, 3.0)
	return box
