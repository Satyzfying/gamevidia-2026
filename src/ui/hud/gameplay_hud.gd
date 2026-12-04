class_name GameplayHud
extends CanvasLayer

## Minimal functional gameplay HUD presentation layer for the one-stage MVP.
## Pure view layer aligned with Codex's SYS-03 HudBinding contract:
##   - Connects to a child HudBinding node's state_changed() signal in _ready().
##   - Reads read-only presentation fields (current_hp, max_hp, current_ult_points,
##     max_ult_points, phase, target) without owning combat state or duplicating EventBus listeners.
##   - All visual Controls use MOUSE_FILTER_IGNORE and FOCUS_NONE so gameplay input is never blocked.

const PHASE_UNKNOWN: int = 0
const PHASE_PLAYER: int = 1
const PHASE_ENEMY: int = 2

const SPELL_FEEDBACK_DURATION: float = 1.6

const COLOR_CARD_BG: Color = Color(0.08, 0.11, 0.17, 0.86)
const COLOR_CARD_BORDER: Color = Color(0.32, 0.40, 0.56, 0.90)
const COLOR_LABEL_MUTED: Color = Color(0.76, 0.82, 0.92, 1.0)
const COLOR_LABEL_BRIGHT: Color = Color(0.97, 0.98, 1.0, 1.0)

const COLOR_BAR_BG: Color = Color(0.14, 0.18, 0.26, 0.95)
const COLOR_HP_HEALTHY: Color = Color(0.24, 0.82, 0.56, 1.0)
const COLOR_HP_LOW: Color = Color(0.92, 0.34, 0.36, 1.0)
const COLOR_HP_UNAVAILABLE: Color = Color(0.36, 0.40, 0.48, 0.70)
const COLOR_ULT_CHARGING: Color = Color(0.32, 0.62, 0.96, 1.0)
const COLOR_ULT_READY: Color = Color(0.98, 0.80, 0.28, 1.0)
const COLOR_ULT_UNAVAILABLE: Color = Color(0.36, 0.40, 0.48, 0.70)

const COLOR_PHASE_UNKNOWN_BG: Color = Color(0.16, 0.20, 0.28, 0.88)
const COLOR_PHASE_UNKNOWN_BORDER: Color = Color(0.46, 0.52, 0.64, 0.95)
const COLOR_PHASE_PLAYER_BG: Color = Color(0.11, 0.34, 0.29, 0.92)
const COLOR_PHASE_PLAYER_BORDER: Color = Color(0.25, 0.88, 0.62, 1.0)
const COLOR_PHASE_ENEMY_BG: Color = Color(0.38, 0.14, 0.17, 0.92)
const COLOR_PHASE_ENEMY_BORDER: Color = Color(0.94, 0.40, 0.42, 1.0)

const COLOR_SPELL_OK: Color = Color(0.98, 0.92, 0.52, 1.0)
const COLOR_SPELL_CANCELED: Color = Color(0.98, 0.48, 0.48, 1.0)

## CanvasLayer rendering order. Positive layer keeps HUD above gameplay (0) and background (-100).
@export var hud_layer: int = 10

## Applies built-in high-contrast StyleBoxFlat styling when no Theme is assigned on HudRoot.
@export var apply_placeholder_theme: bool = true

## Hides the Target card when target is null/unavailable instead of showing "None".
@export var hide_target_when_none: bool = false

## Displays isolated preview values ONLY when no HudBinding controller is attached (for F6 visual QA).
@export var use_preview_values_when_unbound: bool = true
@export var preview_current_hp: int = 80
@export var preview_max_hp: int = 100
@export var preview_current_ult: int = 65
@export var preview_max_ult: int = 100
@export_enum("Unknown:0", "Player:1", "Enemy:2") var preview_phase: int = PHASE_PLAYER
@export var preview_target_name: String = "None"

@export_group("Optional Node Overrides")
@export var binding_node: Node = null
@export var hud_root: Control = null
@export var hp_bar: ProgressBar = null
@export var hp_value_label: Label = null
@export var ult_bar: ProgressBar = null
@export var ult_value_label: Label = null
@export var phase_panel: PanelContainer = null
@export var phase_label: Label = null
@export var target_panel: PanelContainer = null
@export var target_value_label: Label = null
@export var spell_feedback_label: Label = null

var _binding: Node = null
var _hud_root: Control = null
var _status_panel: PanelContainer = null
var _hp_title_label: Label = null
var _hp_bar: ProgressBar = null
var _hp_value_label: Label = null
var _ult_title_label: Label = null
var _ult_bar: ProgressBar = null
var _ult_value_label: Label = null
var _phase_panel: PanelContainer = null
var _phase_label: Label = null
var _target_panel: PanelContainer = null
var _target_title_label: Label = null
var _target_value_label: Label = null
var _spell_feedback_label: Label = null
var _feedback_tween: Tween = null


func _ready() -> void:
	layer = hud_layer
	follow_viewport_enabled = false

	# Purely non-interactive display: never consume gameplay input or physics ticks.
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)

	_resolve_or_create_nodes()
	_enforce_non_blocking_controls(_hud_root)
	if apply_placeholder_theme and (_hud_root == null or _hud_root.theme == null):
		_apply_placeholder_styling()

	var discovered_binding: Node = _find_binding_node()
	if discovered_binding != null:
		bind_to_controller(discovered_binding)
	elif use_preview_values_when_unbound:
		set_hp_display(preview_current_hp, preview_max_hp)
		set_ult_display(preview_current_ult, preview_max_ult)
		set_phase_display(preview_phase)
		_set_target_text(preview_target_name)
	else:
		apply_presentation_state(0, 0, 0, 0, PHASE_UNKNOWN, null)


func _exit_tree() -> void:
	_disconnect_binding()
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = null


## Connects to a SYS-03 HudBinding node (or compatible controller exposing state_changed())
## and renders its cached values immediately.
func bind_to_controller(controller: Node) -> bool:
	if controller == null or not controller.has_signal(&"state_changed"):
		return false

	_disconnect_binding()
	_binding = controller
	var state_sig: Signal = Signal(_binding, &"state_changed")
	if not state_sig.is_connected(_on_binding_state_changed):
		state_sig.connect(_on_binding_state_changed)

	if is_node_ready():
		_on_binding_state_changed()
	return true


func is_bound_to_controller() -> bool:
	return _binding != null and is_instance_valid(_binding)


## Pure presentation update helper for isolated tests or manual refresh.
func apply_presentation_state(
	current_hp: int,
	max_hp: int,
	current_ult: int,
	max_ult: int,
	phase_value: int,
	target_node: Node2D
) -> void:
	set_hp_display(current_hp, max_hp)
	set_ult_display(current_ult, max_ult)
	set_phase_display(phase_value)
	set_target_display(target_node)


func set_hp_display(current_hp: int, max_hp: int) -> void:
	if _hp_bar == null or _hp_value_label == null:
		return

	if max_hp <= 0:
		_hp_bar.min_value = 0.0
		_hp_bar.max_value = 1.0
		_hp_bar.value = 0.0
		_hp_value_label.text = "-- / --"
		_set_bar_fill_color(_hp_bar, COLOR_HP_UNAVAILABLE)
		return

	var clamped: int = clampi(current_hp, 0, max_hp)
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = float(max_hp)
	_hp_bar.value = float(clamped)
	_hp_value_label.text = "%d / %d" % [clamped, max_hp]

	var ratio: float = float(clamped) / float(max_hp)
	var fill_color: Color = COLOR_HP_LOW if ratio <= 0.25 else COLOR_HP_HEALTHY
	_set_bar_fill_color(_hp_bar, fill_color)


func set_ult_display(current_ult: int, max_ult: int) -> void:
	if _ult_bar == null or _ult_value_label == null:
		return

	if max_ult <= 0:
		_ult_bar.min_value = 0.0
		_ult_bar.max_value = 1.0
		_ult_bar.value = 0.0
		_ult_value_label.text = "-- / --"
		_set_bar_fill_color(_ult_bar, COLOR_ULT_UNAVAILABLE)
		return

	var clamped: int = clampi(current_ult, 0, max_ult)
	_ult_bar.min_value = 0.0
	_ult_bar.max_value = float(max_ult)
	_ult_bar.value = float(clamped)

	var is_ready: bool = clamped >= max_ult
	if is_ready:
		_ult_value_label.text = "%d / %d READY!" % [clamped, max_ult]
		_set_bar_fill_color(_ult_bar, COLOR_ULT_READY)
	else:
		_ult_value_label.text = "%d / %d" % [clamped, max_ult]
		_set_bar_fill_color(_ult_bar, COLOR_ULT_CHARGING)


func set_phase_display(phase_value: int) -> void:
	if _phase_label == null:
		return

	var label_text: String = "STANDBY"
	var bg_color: Color = COLOR_PHASE_UNKNOWN_BG
	var border_color: Color = COLOR_PHASE_UNKNOWN_BORDER

	match phase_value:
		PHASE_PLAYER:
			label_text = "PLAYER TURN"
			bg_color = COLOR_PHASE_PLAYER_BG
			border_color = COLOR_PHASE_PLAYER_BORDER
		PHASE_ENEMY:
			label_text = "ENEMY TURN"
			bg_color = COLOR_PHASE_ENEMY_BG
			border_color = COLOR_PHASE_ENEMY_BORDER
		_:
			label_text = "STANDBY"

	_phase_label.text = label_text
	if _phase_panel != null and apply_placeholder_theme and (_hud_root == null or _hud_root.theme == null):
		_phase_panel.add_theme_stylebox_override(
			&"panel",
			_make_style_box(bg_color, border_color, 2, 10)
		)


func set_target_display(target_node: Node2D) -> void:
	if target_node != null and is_instance_valid(target_node) and target_node.is_inside_tree():
		_set_target_text(String(target_node.name))
	else:
		_set_target_text("")


func show_spell_feedback(spell_type: StringName, was_canceled: bool = false) -> void:
	if _spell_feedback_label == null:
		return

	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()

	if was_canceled:
		_spell_feedback_label.text = "SPELL CANCELED!"
		_spell_feedback_label.add_theme_color_override(&"font_color", COLOR_SPELL_CANCELED)
	else:
		var spell_name: String = String(spell_type).to_upper()
		if spell_name.is_empty():
			clear_spell_feedback()
			return
		_spell_feedback_label.text = "CAST: %s" % spell_name
		_spell_feedback_label.add_theme_color_override(&"font_color", COLOR_SPELL_OK)

	_spell_feedback_label.visible = true
	_spell_feedback_label.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if is_inside_tree():
		_feedback_tween = create_tween()
		_feedback_tween.tween_interval(SPELL_FEEDBACK_DURATION * 0.65)
		_feedback_tween.tween_property(_spell_feedback_label, "modulate:a", 0.0, SPELL_FEEDBACK_DURATION * 0.35)
		_feedback_tween.tween_callback(clear_spell_feedback)


func clear_spell_feedback() -> void:
	if _spell_feedback_label == null:
		return
	_spell_feedback_label.text = ""
	_spell_feedback_label.visible = false
	_spell_feedback_label.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _on_binding_state_changed() -> void:
	if _binding == null or not is_instance_valid(_binding):
		return

	var hp: int = _read_int_field(_binding, &"current_hp", 0)
	var max_hp_val: int = _read_int_field(_binding, &"max_hp", 0)
	var ult: int = _read_int_field(_binding, &"current_ult_points", 0)
	var max_ult_val: int = _read_int_field(_binding, &"max_ult_points", 0)
	var phase_val: int = _read_int_field(_binding, &"phase", PHASE_UNKNOWN)
	var target_val: Node2D = _read_target_field(_binding, &"target")

	apply_presentation_state(hp, max_hp_val, ult, max_ult_val, phase_val, target_val)


func _disconnect_binding() -> void:
	if _binding != null and is_instance_valid(_binding) and _binding.has_signal(&"state_changed"):
		var state_sig: Signal = Signal(_binding, &"state_changed")
		if state_sig.is_connected(_on_binding_state_changed):
			state_sig.disconnect(_on_binding_state_changed)
	_binding = null


func _find_binding_node() -> Node:
	if binding_node != null and binding_node.has_signal(&"state_changed"):
		return binding_node
	var named_child: Node = find_child("HudBinding", true, false)
	if named_child != null and named_child.has_signal(&"state_changed"):
		return named_child
	for child: Node in get_children():
		if child.has_signal(&"state_changed"):
			return child
	return null


func _set_target_text(raw_name: String) -> void:
	var cleaned: String = raw_name.strip_edges()
	var has_target: bool = not cleaned.is_empty() and cleaned.to_lower() != "none"

	if _target_value_label != null:
		_target_value_label.text = cleaned if has_target else "None"

	if _target_panel != null:
		_target_panel.visible = true if not hide_target_when_none else has_target


func _resolve_or_create_nodes() -> void:
	_hud_root = _resolve_control(hud_root, "HudRoot")
	if _hud_root == null:
		_hud_root = Control.new()
		_hud_root.name = "HudRoot"
		_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_hud_root)

	_status_panel = _resolve_panel(null, "StatusPanel")
	_hp_title_label = _resolve_label(null, "HpTitleLabel")
	_hp_bar = _resolve_progress_bar(hp_bar, "HpBar")
	_hp_value_label = _resolve_label(hp_value_label, "HpValueLabel")
	_ult_title_label = _resolve_label(null, "UltTitleLabel")
	_ult_bar = _resolve_progress_bar(ult_bar, "UltBar")
	_ult_value_label = _resolve_label(ult_value_label, "UltValueLabel")
	_phase_panel = _resolve_panel(phase_panel, "PhasePanel")
	_phase_label = _resolve_label(phase_label, "PhaseLabel")
	_target_panel = _resolve_panel(target_panel, "TargetPanel")
	_target_title_label = _resolve_label(null, "TargetTitleLabel")
	_target_value_label = _resolve_label(target_value_label, "TargetValueLabel")
	_spell_feedback_label = _resolve_label(spell_feedback_label, "SpellFeedbackLabel")

	if _hp_bar == null or _ult_bar == null or _phase_label == null:
		_build_default_hud_layout()


func _build_default_hud_layout() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "SafeAreaMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override(&"margin_left", 24)
	margin.add_theme_constant_override(&"margin_top", 18)
	margin.add_theme_constant_override(&"margin_right", 24)
	margin.add_theme_constant_override(&"margin_bottom", 18)
	_hud_root.add_child(margin)

	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.name = "TopBar"
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.add_theme_constant_override(&"separation", 16)
	margin.add_child(top_bar)

	# --- Left: Player HP & Ultimate Card ---
	_status_panel = PanelContainer.new()
	_status_panel.name = "StatusPanel"
	_status_panel.custom_minimum_size = Vector2(320.0, 0.0)
	_status_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.add_child(_status_panel)

	var status_margin: MarginContainer = MarginContainer.new()
	status_margin.name = "StatusMargin"
	status_margin.add_theme_constant_override(&"margin_left", 14)
	status_margin.add_theme_constant_override(&"margin_top", 10)
	status_margin.add_theme_constant_override(&"margin_right", 14)
	status_margin.add_theme_constant_override(&"margin_bottom", 10)
	_status_panel.add_child(status_margin)

	var status_vbox: VBoxContainer = VBoxContainer.new()
	status_vbox.name = "StatusVBox"
	status_vbox.add_theme_constant_override(&"separation", 6)
	status_margin.add_child(status_vbox)

	var hp_header: HBoxContainer = HBoxContainer.new()
	hp_header.name = "HpHeader"
	status_vbox.add_child(hp_header)

	_hp_title_label = Label.new()
	_hp_title_label.name = "HpTitleLabel"
	_hp_title_label.text = "HP"
	_hp_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_title_label.add_theme_font_size_override(&"font_size", 15)
	hp_header.add_child(_hp_title_label)

	_hp_value_label = Label.new()
	_hp_value_label.name = "HpValueLabel"
	_hp_value_label.text = "-- / --"
	_hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_value_label.add_theme_font_size_override(&"font_size", 15)
	hp_header.add_child(_hp_value_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.name = "HpBar"
	_hp_bar.custom_minimum_size = Vector2(0.0, 18.0)
	_hp_bar.show_percentage = false
	status_vbox.add_child(_hp_bar)

	var ult_header: HBoxContainer = HBoxContainer.new()
	ult_header.name = "UltHeader"
	status_vbox.add_child(ult_header)

	_ult_title_label = Label.new()
	_ult_title_label.name = "UltTitleLabel"
	_ult_title_label.text = "ULTIMATE"
	_ult_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ult_title_label.add_theme_font_size_override(&"font_size", 14)
	ult_header.add_child(_ult_title_label)

	_ult_value_label = Label.new()
	_ult_value_label.name = "UltValueLabel"
	_ult_value_label.text = "-- / --"
	_ult_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ult_value_label.add_theme_font_size_override(&"font_size", 14)
	ult_header.add_child(_ult_value_label)

	_ult_bar = ProgressBar.new()
	_ult_bar.name = "UltBar"
	_ult_bar.custom_minimum_size = Vector2(0.0, 14.0)
	_ult_bar.show_percentage = false
	status_vbox.add_child(_ult_bar)

	# --- Center: Phase Turn Indicator & Optional Spell Toast ---
	var center_vbox: VBoxContainer = VBoxContainer.new()
	center_vbox.name = "CenterColumn"
	center_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_vbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	center_vbox.add_theme_constant_override(&"separation", 6)
	top_bar.add_child(center_vbox)

	_phase_panel = PanelContainer.new()
	_phase_panel.name = "PhasePanel"
	_phase_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center_vbox.add_child(_phase_panel)

	var phase_margin: MarginContainer = MarginContainer.new()
	phase_margin.name = "PhaseMargin"
	phase_margin.add_theme_constant_override(&"margin_left", 22)
	phase_margin.add_theme_constant_override(&"margin_top", 8)
	phase_margin.add_theme_constant_override(&"margin_right", 22)
	phase_margin.add_theme_constant_override(&"margin_bottom", 8)
	_phase_panel.add_child(phase_margin)

	_phase_label = Label.new()
	_phase_label.name = "PhaseLabel"
	_phase_label.text = "STANDBY"
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.add_theme_font_size_override(&"font_size", 20)
	phase_margin.add_child(_phase_label)

	_spell_feedback_label = Label.new()
	_spell_feedback_label.name = "SpellFeedbackLabel"
	_spell_feedback_label.text = ""
	_spell_feedback_label.visible = false
	_spell_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spell_feedback_label.add_theme_font_size_override(&"font_size", 16)
	center_vbox.add_child(_spell_feedback_label)

	# --- Right: Current Target Card ---
	_target_panel = PanelContainer.new()
	_target_panel.name = "TargetPanel"
	_target_panel.custom_minimum_size = Vector2(240.0, 0.0)
	_target_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.add_child(_target_panel)

	var target_margin: MarginContainer = MarginContainer.new()
	target_margin.name = "TargetMargin"
	target_margin.add_theme_constant_override(&"margin_left", 14)
	target_margin.add_theme_constant_override(&"margin_top", 10)
	target_margin.add_theme_constant_override(&"margin_right", 14)
	target_margin.add_theme_constant_override(&"margin_bottom", 10)
	_target_panel.add_child(target_margin)

	var target_vbox: VBoxContainer = VBoxContainer.new()
	target_vbox.name = "TargetVBox"
	target_vbox.add_theme_constant_override(&"separation", 4)
	target_margin.add_child(target_vbox)

	_target_title_label = Label.new()
	_target_title_label.name = "TargetTitleLabel"
	_target_title_label.text = "TARGET"
	_target_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_target_title_label.add_theme_font_size_override(&"font_size", 13)
	target_vbox.add_child(_target_title_label)

	_target_value_label = Label.new()
	_target_value_label.name = "TargetValueLabel"
	_target_value_label.text = "None"
	_target_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_target_value_label.add_theme_font_size_override(&"font_size", 18)
	target_vbox.add_child(_target_value_label)


func _enforce_non_blocking_controls(node: Node) -> void:
	if node == null:
		return
	if node is Control:
		var ctrl: Control = node as Control
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl.focus_mode = Control.FOCUS_NONE
	for child: Node in node.get_children():
		_enforce_non_blocking_controls(child)


func _apply_placeholder_styling() -> void:
	var card_style: StyleBoxFlat = _make_style_box(COLOR_CARD_BG, COLOR_CARD_BORDER, 2, 10)
	if _status_panel != null:
		_status_panel.add_theme_stylebox_override(&"panel", card_style)
	if _target_panel != null:
		_target_panel.add_theme_stylebox_override(&"panel", card_style.duplicate() as StyleBoxFlat)

	if _hp_title_label != null:
		_hp_title_label.add_theme_color_override(&"font_color", COLOR_LABEL_MUTED)
	if _hp_value_label != null:
		_hp_value_label.add_theme_color_override(&"font_color", COLOR_LABEL_BRIGHT)
	if _ult_title_label != null:
		_ult_title_label.add_theme_color_override(&"font_color", COLOR_LABEL_MUTED)
	if _ult_value_label != null:
		_ult_value_label.add_theme_color_override(&"font_color", COLOR_LABEL_BRIGHT)
	if _phase_label != null:
		_phase_label.add_theme_color_override(&"font_color", COLOR_LABEL_BRIGHT)
	if _target_title_label != null:
		_target_title_label.add_theme_color_override(&"font_color", COLOR_LABEL_MUTED)
	if _target_value_label != null:
		_target_value_label.add_theme_color_override(&"font_color", COLOR_LABEL_BRIGHT)

	if _hp_bar != null:
		_hp_bar.add_theme_stylebox_override(&"background", _make_style_box(COLOR_BAR_BG, COLOR_CARD_BORDER, 1, 6))
		_set_bar_fill_color(_hp_bar, COLOR_HP_HEALTHY)
	if _ult_bar != null:
		_ult_bar.add_theme_stylebox_override(&"background", _make_style_box(COLOR_BAR_BG, COLOR_CARD_BORDER, 1, 5))
		_set_bar_fill_color(_ult_bar, COLOR_ULT_CHARGING)


func _set_bar_fill_color(bar: ProgressBar, fill_color: Color) -> void:
	if not apply_placeholder_theme or (_hud_root != null and _hud_root.theme != null):
		return
	bar.add_theme_stylebox_override(&"fill", _make_style_box(fill_color, fill_color, 0, 5))


func _make_style_box(bg_color: Color, border_color: Color, border_width: int, corner_radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	return style


# Variant is required here because Node.get() returns Variant and keeps GameplayHud
# decoupled from Codex's unmerged HudBinding script before integration.
func _read_int_field(source: Node, property_name: StringName, fallback: int) -> int:
	var raw: Variant = source.get(property_name)
	if raw is int:
		return raw as int
	if raw is float:
		return int(raw as float)
	return fallback


func _read_target_field(source: Node, property_name: StringName) -> Node2D:
	var raw: Variant = source.get(property_name)
	if is_instance_valid(raw) and raw is Node2D:
		return raw as Node2D
	return null


func _resolve_control(explicit_node: Control, node_name: String) -> Control:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is Control:
		return found as Control
	return null


func _resolve_panel(explicit_node: PanelContainer, node_name: String) -> PanelContainer:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is PanelContainer:
		return found as PanelContainer
	return null


func _resolve_progress_bar(explicit_node: ProgressBar, node_name: String) -> ProgressBar:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is ProgressBar:
		return found as ProgressBar
	return null


func _resolve_label(explicit_node: Label, node_name: String) -> Label:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is Label:
		return found as Label
	return null
