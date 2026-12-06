class_name GameplayHud
extends CanvasLayer

## Artist gameplay HUD presentation layer for the one-stage MVP (VIS-03B / VIS-06).
## Pure view layer aligned with Codex's SYS-03 HudBinding contract:
##   - Connects to a child HudBinding node's state_changed() signal in _ready().
##   - Reads read-only presentation fields (current_hp, max_hp, current_ult_points,
##     max_ult_points, phase, target, target_current_hp, target_max_hp) without owning
##     combat state or duplicating EventBus listeners.
##   - Renders Akbar's approved top-left HP hearts, bottom-center Ultimate brush gauge + ready emblem,
##     and non-overlapping target indicator (legacy phase badge retained as opt-in, hidden by default
##     for real-time phase-based combat).
##   - All visual Controls use MOUSE_FILTER_IGNORE and FOCUS_NONE so gameplay input is never blocked.

const PHASE_UNKNOWN: int = 0
const PHASE_PLAYER: int = 1
const PHASE_ENEMY: int = 2

const SPELL_FEEDBACK_DURATION: float = 1.6

const DEFAULT_HEART_FULL_TEXTURE: Texture2D = preload("res://assets/sprites/ui/hud/heart_full.png")
const DEFAULT_HEART_EMPTY_TEXTURE: Texture2D = preload("res://assets/sprites/ui/hud/heart_empty.png")
const DEFAULT_ULT_GAUGE_BG_TEXTURE: Texture2D = preload("res://assets/sprites/ui/hud/ult_gauge_bg.png")
const DEFAULT_ULT_GAUGE_FILL_TEXTURE: Texture2D = preload("res://assets/sprites/ui/hud/ult_gauge_fill.png")
const DEFAULT_ULT_READY_ICON_TEXTURE: Texture2D = preload("res://assets/sprites/ui/hud/ult_ready_icon.png")

const HEART_DISPLAY_SIZE: Vector2 = Vector2(74.0, 62.0)
const ULT_GAUGE_DISPLAY_SIZE: Vector2 = Vector2(458.0, 81.0)
const ULT_READY_ICON_DISPLAY_SIZE: Vector2 = Vector2(76.0, 114.0)
const ULT_READY_ICON_OFFSET: Vector2 = Vector2(394.0, 2.0)

const COLOR_CARD_BG: Color = Color(0.08, 0.11, 0.17, 0.84)
const COLOR_CARD_BORDER: Color = Color(0.32, 0.40, 0.56, 0.90)
const COLOR_LABEL_MUTED: Color = Color(0.76, 0.82, 0.92, 1.0)
const COLOR_LABEL_BRIGHT: Color = Color(0.98, 0.99, 1.0, 1.0)
const COLOR_TEXT_OUTLINE: Color = Color(0.11, 0.14, 0.22, 0.92)

const COLOR_BAR_BG: Color = Color(0.14, 0.18, 0.26, 0.86)
const COLOR_HP_HEALTHY: Color = Color(0.24, 0.82, 0.56, 1.0)
const COLOR_HP_LOW: Color = Color(0.92, 0.34, 0.36, 1.0)
const COLOR_HP_UNAVAILABLE: Color = Color(0.36, 0.40, 0.48, 0.70)
const COLOR_ULT_CHARGING: Color = Color(0.32, 0.62, 0.96, 1.0)
const COLOR_ULT_READY: Color = Color(0.98, 0.80, 0.28, 1.0)
const COLOR_ULT_UNAVAILABLE: Color = Color(0.36, 0.40, 0.48, 0.70)

const COLOR_HEART_ACTIVE: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_HEART_UNAVAILABLE: Color = Color(1.0, 1.0, 1.0, 0.45)
const COLOR_ULT_GAUGE_ACTIVE: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_ULT_GAUGE_UNAVAILABLE: Color = Color(1.0, 1.0, 1.0, 0.52)

const COLOR_PHASE_UNKNOWN_BG: Color = Color(0.16, 0.20, 0.28, 0.86)
const COLOR_PHASE_UNKNOWN_BORDER: Color = Color(0.46, 0.52, 0.64, 0.95)
const COLOR_PHASE_PLAYER_BG: Color = Color(0.11, 0.34, 0.29, 0.90)
const COLOR_PHASE_PLAYER_BORDER: Color = Color(0.25, 0.88, 0.62, 1.0)
const COLOR_PHASE_ENEMY_BG: Color = Color(0.38, 0.14, 0.17, 0.90)
const COLOR_PHASE_ENEMY_BORDER: Color = Color(0.94, 0.40, 0.42, 1.0)

const COLOR_SPELL_OK: Color = Color(0.98, 0.92, 0.52, 1.0)
const COLOR_SPELL_CANCELED: Color = Color(0.98, 0.48, 0.48, 1.0)

## CanvasLayer rendering order. Positive layer keeps HUD above gameplay (0) and background (-100).
@export var hud_layer: int = 10

## Applies built-in high-contrast styling when no Theme is assigned on HudRoot.
@export var apply_placeholder_theme: bool = true

## UI-CLEANUP-01: Applies AI-designed dark navy StyleBoxFlat styling to TargetPanel.
## Disabled by default so TargetPanel uses bare native Godot default PanelContainer styling
## until Akbar provides a human-authored target indicator design.
@export var style_target_panel: bool = false

## UI-CLEANUP-01: Displays the decorative procedural GradientTexture2D radial halo behind
## Akbar's UltReadyIcon. Disabled by default so only Akbar's artist-authored emblem renders.
@export var show_ult_ready_glow: bool = false

## QA-18: Hides the redundant upper-right TargetPanel now that individual enemies display
## reactive overhead HP bars and the active target renders orange corner-bracket lock-on.
## Preserves HudBinding, E target switching, and dedicated Boss HP visibility.
@export var show_target_panel: bool = false:
	set(value):
		show_target_panel = value
		_apply_target_panel_visibility()

## Hides the Target card when target is null/unavailable instead of showing "None".
@export var hide_target_when_none: bool = false

## Displays the legacy numeric HP label and secondary HP ProgressBar under the five hearts.
## Disabled by default to match Akbar's final Stage UI (73:3 / 82:224) showing five hearts only.
@export var show_legacy_hp_readout: bool = false:
	set(value):
		show_legacy_hp_readout = value
		_apply_hp_readout_visibility()

## QA-21: Displays the numeric current/max POWER text above the artist gauge when true.
## Disabled by default so the gauge shows no numeric POWER readout while charging,
## showing only the localized READY!/SIAP! indicator when Ultimate is full.
@export var show_numeric_power_value: bool = false:
	set(value):
		show_numeric_power_value = value
		if is_node_ready() and _has_ult_state:
			set_ult_display(_last_ult_current, _last_ult_max)

## Displays the optional legacy phase indicator when true.
## Disabled by default because combat is real-time phase-based rather than turn-based.
@export var show_phase_indicator: bool = false:
	set(value):
		show_phase_indicator = value
		_apply_phase_visibility()

## Visual heart slot count for presentation mapping. Independent of gameplay max_hp authority:
##   - max_hp <= 0: unavailable (all hearts dimmed empty)
##   - current_hp <= 0: 0 filled hearts
##   - current_hp > 0: clampi(ceil(current_hp / max_hp * display_heart_count), 1, display_heart_count)
## Maps 1:1 when gameplay max_hp == 5 and scales proportionally for any higher max_hp (e.g. 100 or 120).
@export_range(1, 10, 1) var display_heart_count: int = 5

## Ratio threshold at or below which low-HP warning styling activates.
@export_range(0.05, 0.5, 0.05) var low_hp_ratio_threshold: float = 0.25

## Displays isolated preview values ONLY when no HudBinding controller is attached (for F6 visual QA).
@export var use_preview_values_when_unbound: bool = true
@export var preview_current_hp: int = 80
@export var preview_max_hp: int = 100
@export var preview_current_ult: int = 65
@export var preview_max_ult: int = 100
@export_enum("Unknown:0", "Player:1", "Enemy:2") var preview_phase: int = PHASE_PLAYER
@export var preview_target_name: String = "None"

@export_group("Artist Assets (Akbar)")
@export var heart_full_texture: Texture2D = DEFAULT_HEART_FULL_TEXTURE
@export var heart_empty_texture: Texture2D = DEFAULT_HEART_EMPTY_TEXTURE
@export var ult_gauge_bg_texture: Texture2D = DEFAULT_ULT_GAUGE_BG_TEXTURE
@export var ult_gauge_fill_texture: Texture2D = DEFAULT_ULT_GAUGE_FILL_TEXTURE
@export var ult_ready_icon_texture: Texture2D = DEFAULT_ULT_READY_ICON_TEXTURE

@export_group("Optional Node Overrides")
@export var binding_node: Node = null
@export var hud_root: Control = null
@export var hearts_row: HBoxContainer = null
@export var hp_bar: ProgressBar = null
@export var hp_value_label: Label = null
@export var ult_gauge_bar: TextureProgressBar = null
@export var ult_ready_icon: TextureRect = null
@export var ult_bar: ProgressBar = null
@export var ult_value_label: Label = null
@export var phase_panel: PanelContainer = null
@export var phase_label: Label = null
@export var target_panel: PanelContainer = null
@export var target_value_label: Label = null
@export var target_hp_label: Label = null
@export var spell_feedback_label: Label = null

var _binding: Node = null
var _hud_root: Control = null
var _hearts_row: HBoxContainer = null
var _hp_meta_row: Control = null
var _heart_rects: Array[TextureRect] = []
var _hp_bar: ProgressBar = null
var _hp_value_label: Label = null
var _ult_ready_glow: TextureRect = null
var _ult_gauge_bar: TextureProgressBar = null
var _ult_ready_icon: TextureRect = null
var _ult_bar: ProgressBar = null
var _ult_value_label: Label = null
var _phase_panel: PanelContainer = null
var _phase_label: Label = null
var _target_panel: PanelContainer = null
var _target_title_label: Label = null
var _target_value_label: Label = null
var _target_hp_label: Label = null
var _spell_feedback_label: Label = null
var _feedback_tween: Tween = null
var _filled_heart_count: int = 0
var _is_ult_ready: bool = false
var _last_ult_current: int = 0
var _last_ult_max: int = 0
var _has_ult_state: bool = false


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
	_sync_artist_textures()
	_apply_hp_readout_visibility()
	_apply_target_panel_visibility()
	_apply_phase_visibility()
	_enforce_non_blocking_controls(_hud_root)
	if apply_placeholder_theme and (_hud_root == null or _hud_root.theme == null):
		_apply_hud_styling()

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


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and _has_ult_state:
		set_ult_display(_last_ult_current, _last_ult_max)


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


## Pure presentation helper mapping arbitrary gameplay HP values onto visual heart slots.
func compute_filled_heart_count(current_hp: int, max_hp: int) -> int:
	var slots: int = maxi(display_heart_count, 1)
	if max_hp <= 0:
		return 0
	var clamped: int = clampi(current_hp, 0, max_hp)
	if clamped <= 0:
		return 0
	var scaled: float = (float(clamped) / float(max_hp)) * float(slots)
	return clampi(int(ceil(scaled)), 1, slots)


func get_filled_heart_count() -> int:
	return _filled_heart_count


func is_ult_ready() -> bool:
	return _is_ult_ready


## Pure presentation update helper for isolated tests or manual refresh.
func apply_presentation_state(
	current_hp: int,
	max_hp: int,
	current_ult: int,
	max_ult: int,
	phase_value: int,
	target_node: Node2D,
	target_current_hp: int = 0,
	target_max_hp: int = 0
) -> void:
	set_hp_display(current_hp, max_hp)
	set_ult_display(current_ult, max_ult)
	set_phase_display(phase_value)
	set_target_display(target_node, target_current_hp, target_max_hp)


func hide_hp_meter() -> void:
	if _hp_value_label != null:
		_hp_value_label.hide()
	if _hp_bar != null:
		_hp_bar.hide()


func set_hp_display(current_hp: int, max_hp: int) -> void:
	if _hp_value_label == null:
		return

	if max_hp <= 0:
		_filled_heart_count = 0
		_update_heart_icons(0, true)
		if _hp_bar != null:
			_hp_bar.min_value = 0.0
			_hp_bar.max_value = 1.0
			_hp_bar.value = 0.0
			_set_bar_fill_color(_hp_bar, COLOR_HP_UNAVAILABLE)
		_hp_value_label.text = "-- / --"
		_set_label_color(_hp_value_label, COLOR_LABEL_MUTED)
		return

	var clamped: int = clampi(current_hp, 0, max_hp)
	_filled_heart_count = compute_filled_heart_count(clamped, max_hp)
	_update_heart_icons(_filled_heart_count, false)

	var ratio: float = float(clamped) / float(max_hp)
	var is_low: bool = ratio <= low_hp_ratio_threshold
	var fill_color: Color = COLOR_HP_LOW if is_low else COLOR_HP_HEALTHY

	if _hp_bar != null:
		_hp_bar.min_value = 0.0
		_hp_bar.max_value = float(max_hp)
		_hp_bar.value = float(clamped)
		_set_bar_fill_color(_hp_bar, fill_color)

	_hp_value_label.text = "%d / %d" % [clamped, max_hp]
	_set_label_color(_hp_value_label, COLOR_HP_LOW if is_low else COLOR_LABEL_BRIGHT)


func set_ult_display(current_ult: int, max_ult: int) -> void:
	_last_ult_current = current_ult
	_last_ult_max = max_ult
	_has_ult_state = true
	if _ult_value_label == null:
		return

	if max_ult <= 0:
		_is_ult_ready = false
		if _ult_gauge_bar != null:
			_ult_gauge_bar.min_value = 0.0
			_ult_gauge_bar.max_value = 1.0
			_ult_gauge_bar.value = 0.0
			_ult_gauge_bar.modulate = COLOR_ULT_GAUGE_UNAVAILABLE
		if _ult_ready_icon != null:
			_ult_ready_icon.visible = false
		if _ult_ready_glow != null:
			_ult_ready_glow.visible = false
		if _ult_bar != null:
			_ult_bar.min_value = 0.0
			_ult_bar.max_value = 1.0
			_ult_bar.value = 0.0
			_set_bar_fill_color(_ult_bar, COLOR_ULT_UNAVAILABLE)
		_ult_value_label.text = "-- / --"
		_ult_value_label.visible = show_numeric_power_value
		_set_label_color(_ult_value_label, COLOR_LABEL_MUTED)
		return

	var clamped: int = clampi(current_ult, 0, max_ult)
	var ready: bool = clamped >= max_ult
	_is_ult_ready = ready

	if _ult_gauge_bar != null:
		_ult_gauge_bar.min_value = 0.0
		_ult_gauge_bar.max_value = float(max_ult)
		_ult_gauge_bar.value = float(clamped)
		_ult_gauge_bar.modulate = COLOR_ULT_GAUGE_ACTIVE

	if _ult_ready_icon != null:
		_ult_ready_icon.visible = ready
	if _ult_ready_glow != null:
		_ult_ready_glow.visible = ready and show_ult_ready_glow

	if _ult_bar != null:
		_ult_bar.min_value = 0.0
		_ult_bar.max_value = float(max_ult)
		_ult_bar.value = float(clamped)
		_set_bar_fill_color(_ult_bar, COLOR_ULT_READY if ready else COLOR_ULT_CHARGING)

	if ready:
		_ult_value_label.text = (tr("%d / %d READY!") % [clamped, max_ult]) if show_numeric_power_value else tr("READY!")
		_ult_value_label.visible = true
		_set_label_color(_ult_value_label, COLOR_ULT_READY)
	else:
		_ult_value_label.text = "%d / %d" % [clamped, max_ult]
		_ult_value_label.visible = show_numeric_power_value
		_set_label_color(_ult_value_label, COLOR_LABEL_BRIGHT)


func set_phase_indicator_visible(enabled: bool) -> void:
	show_phase_indicator = enabled


func set_phase_display(phase_value: int) -> void:
	_apply_phase_visibility()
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
			_make_style_box(bg_color, border_color, 2, 12)
		)


func set_target_display(target_node: Node2D, target_current_hp: int = 0, target_max_hp: int = 0) -> void:
	if target_node != null and is_instance_valid(target_node) and target_node.is_inside_tree():
		_set_target_text(String(target_node.name), target_current_hp, target_max_hp)
	else:
		_set_target_text("", 0, 0)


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
	var target_hp_val: int = _read_int_field(_binding, &"target_current_hp", 0)
	var target_max_hp_val: int = _read_int_field(_binding, &"target_max_hp", 0)

	apply_presentation_state(hp, max_hp_val, ult, max_ult_val, phase_val, target_val, target_hp_val, target_max_hp_val)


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


func _set_target_text(raw_name: String, target_current_hp: int = 0, target_max_hp: int = 0) -> void:
	var cleaned: String = raw_name.strip_edges()
	var has_target: bool = not cleaned.is_empty() and cleaned.to_lower() != "none"

	if _target_value_label != null:
		_target_value_label.text = cleaned if has_target else "None"

	if _target_hp_label != null:
		var show_hp: bool = has_target and target_max_hp > 0
		_target_hp_label.visible = show_hp
		if show_hp:
			var clamped_hp: int = clampi(target_current_hp, 0, target_max_hp)
			_target_hp_label.text = "HP %d / %d" % [clamped_hp, target_max_hp]
		else:
			_target_hp_label.text = ""

	if _target_panel != null:
		_target_panel.visible = show_target_panel and (true if not hide_target_when_none else has_target)


func _resolve_or_create_nodes() -> void:
	_hud_root = _resolve_control(hud_root, "HudRoot")
	if _hud_root == null:
		_hud_root = Control.new()
		_hud_root.name = "HudRoot"
		_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_hud_root)

	_hearts_row = _resolve_hbox(hearts_row, "HeartsRow")
	_hp_meta_row = _resolve_control(null, "HpMetaRow")
	_hp_bar = _resolve_progress_bar(hp_bar, "HpBar")
	_hp_value_label = _resolve_label(hp_value_label, "HpValueLabel")
	_ult_ready_glow = _resolve_texture_rect(null, "UltReadyGlow")
	_ult_gauge_bar = _resolve_texture_progress_bar(ult_gauge_bar, "UltGaugeBar")
	_ult_ready_icon = _resolve_texture_rect(ult_ready_icon, "UltReadyIcon")
	_ult_bar = _resolve_progress_bar(ult_bar, "UltBar")
	_ult_value_label = _resolve_label(ult_value_label, "UltValueLabel")
	_phase_panel = _resolve_panel(phase_panel, "PhasePanel")
	_phase_label = _resolve_label(phase_label, "PhaseLabel")
	_target_panel = _resolve_panel(target_panel, "TargetPanel")
	_target_title_label = _resolve_label(null, "TargetTitleLabel")
	_target_value_label = _resolve_label(target_value_label, "TargetValueLabel")
	_target_hp_label = _resolve_label(target_hp_label, "TargetHpLabel")
	_spell_feedback_label = _resolve_label(spell_feedback_label, "SpellFeedbackLabel")

	if _hp_value_label == null or _ult_value_label == null or _phase_label == null:
		_build_artist_hud_layout()
	else:
		_collect_existing_hearts()


func _build_artist_hud_layout() -> void:
	# --- Top-Left: Akbar HP Hearts (Figma Stage UI 82:232 -> 1280x720: x=58..428, y=52..114) ---
	var hp_vbox: VBoxContainer = VBoxContainer.new()
	hp_vbox.name = "HpContainer"
	hp_vbox.anchor_left = 0.0
	hp_vbox.anchor_top = 0.0
	hp_vbox.anchor_right = 0.0
	hp_vbox.anchor_bottom = 0.0
	hp_vbox.offset_left = 58.0
	hp_vbox.offset_top = 52.0
	hp_vbox.offset_right = 430.0
	hp_vbox.offset_bottom = 148.0
	hp_vbox.add_theme_constant_override(&"separation", 4)
	_hud_root.add_child(hp_vbox)

	_hearts_row = HBoxContainer.new()
	_hearts_row.name = "HeartsRow"
	_hearts_row.add_theme_constant_override(&"separation", 0)
	hp_vbox.add_child(_hearts_row)

	_heart_rects.clear()
	var slots: int = maxi(display_heart_count, 1)
	for index: int in range(slots):
		var heart: TextureRect = TextureRect.new()
		heart.name = "Heart%d" % (index + 1)
		heart.custom_minimum_size = HEART_DISPLAY_SIZE
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.texture = heart_empty_texture
		_hearts_row.add_child(heart)
		_heart_rects.append(heart)

	var hp_meta_row: HBoxContainer = HBoxContainer.new()
	hp_meta_row.name = "HpMetaRow"
	hp_meta_row.add_theme_constant_override(&"separation", 10)
	hp_meta_row.visible = show_legacy_hp_readout
	hp_vbox.add_child(hp_meta_row)
	_hp_meta_row = hp_meta_row

	_hp_value_label = Label.new()
	_hp_value_label.name = "HpValueLabel"
	_hp_value_label.text = "-- / --"
	_hp_value_label.custom_minimum_size = Vector2(78.0, 22.0)
	_hp_value_label.add_theme_font_size_override(&"font_size", 15)
	hp_meta_row.add_child(_hp_value_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.name = "HpBar"
	_hp_bar.custom_minimum_size = Vector2(132.0, 8.0)
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_bar.show_percentage = false
	hp_meta_row.add_child(_hp_bar)

	# --- Top-Center: Functional Phase Turn Pill & Optional Spell Toast ---
	var center_vbox: VBoxContainer = VBoxContainer.new()
	center_vbox.name = "CenterColumn"
	center_vbox.anchor_left = 0.5
	center_vbox.anchor_right = 0.5
	center_vbox.anchor_top = 0.0
	center_vbox.anchor_bottom = 0.0
	center_vbox.offset_left = -150.0
	center_vbox.offset_right = 150.0
	center_vbox.offset_top = 20.0
	center_vbox.offset_bottom = 116.0
	center_vbox.add_theme_constant_override(&"separation", 6)
	_hud_root.add_child(center_vbox)

	_phase_panel = PanelContainer.new()
	_phase_panel.name = "PhasePanel"
	_phase_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_phase_panel.visible = show_phase_indicator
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
	_phase_label.add_theme_font_size_override(&"font_size", 19)
	phase_margin.add_child(_phase_label)

	_spell_feedback_label = Label.new()
	_spell_feedback_label.name = "SpellFeedbackLabel"
	_spell_feedback_label.text = ""
	_spell_feedback_label.visible = false
	_spell_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spell_feedback_label.add_theme_font_size_override(&"font_size", 16)
	center_vbox.add_child(_spell_feedback_label)

	# --- Top-Right: Functional Current Target Card (Pause intentionally deferred) ---
	_target_panel = PanelContainer.new()
	_target_panel.name = "TargetPanel"
	_target_panel.anchor_left = 1.0
	_target_panel.anchor_right = 1.0
	_target_panel.anchor_top = 0.0
	_target_panel.anchor_bottom = 0.0
	_target_panel.offset_left = -252.0
	_target_panel.offset_right = -24.0
	_target_panel.offset_top = 14.0
	_target_panel.offset_bottom = 86.0
	_hud_root.add_child(_target_panel)

	var target_margin: MarginContainer = MarginContainer.new()
	target_margin.name = "TargetMargin"
	target_margin.add_theme_constant_override(&"margin_left", 14)
	target_margin.add_theme_constant_override(&"margin_top", 6)
	target_margin.add_theme_constant_override(&"margin_right", 14)
	target_margin.add_theme_constant_override(&"margin_bottom", 6)
	_target_panel.add_child(target_margin)

	var target_vbox: VBoxContainer = VBoxContainer.new()
	target_vbox.name = "TargetVBox"
	target_vbox.add_theme_constant_override(&"separation", 1)
	target_margin.add_child(target_vbox)

	_target_title_label = Label.new()
	_target_title_label.name = "TargetTitleLabel"
	_target_title_label.text = "TARGET"
	_target_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_target_title_label.add_theme_font_size_override(&"font_size", 12)
	target_vbox.add_child(_target_title_label)

	_target_value_label = Label.new()
	_target_value_label.name = "TargetValueLabel"
	_target_value_label.text = "None"
	_target_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_target_value_label.add_theme_font_size_override(&"font_size", 18)
	target_vbox.add_child(_target_value_label)

	_target_hp_label = Label.new()
	_target_hp_label.name = "TargetHpLabel"
	_target_hp_label.text = ""
	_target_hp_label.visible = false
	_target_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_target_hp_label.add_theme_font_size_override(&"font_size", 14)
	target_vbox.add_child(_target_hp_label)

	# --- Bottom-Center: Akbar Ultimate Brush Gauge + Full-Gauge Heart Emblem ---
	# Figma 82:229 -> 1280x720: gauge (409, 580, 458x81), ready icon (771, 563, 121x115).
	var ult_container: Control = Control.new()
	ult_container.name = "UltContainer"
	ult_container.anchor_left = 0.5
	ult_container.anchor_right = 0.5
	ult_container.anchor_top = 1.0
	ult_container.anchor_bottom = 1.0
	ult_container.offset_left = -231.0
	ult_container.offset_right = 252.0
	ult_container.offset_top = -170.0
	ult_container.offset_bottom = -36.0
	_hud_root.add_child(ult_container)

	# Soft radial warm glow behind the gauge & emblem visible ONLY when Ultimate is full.
	_ult_ready_glow = TextureRect.new()
	_ult_ready_glow.name = "UltReadyGlow"
	_ult_ready_glow.position = Vector2(-26.0, 2.0)
	_ult_ready_glow.size = Vector2(534.0, 134.0)
	_ult_ready_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ult_ready_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_ult_ready_glow.texture = _create_ult_ready_glow_texture()
	_ult_ready_glow.visible = false
	ult_container.add_child(_ult_ready_glow)

	_ult_gauge_bar = TextureProgressBar.new()
	_ult_gauge_bar.name = "UltGaugeBar"
	_ult_gauge_bar.position = Vector2(0.0, 30.0)
	_ult_gauge_bar.size = ULT_GAUGE_DISPLAY_SIZE
	_ult_gauge_bar.nine_patch_stretch = true
	_ult_gauge_bar.fill_mode = TextureProgressBar.FILL_LEFT_TO_RIGHT
	_ult_gauge_bar.texture_under = ult_gauge_bg_texture
	_ult_gauge_bar.texture_progress = ult_gauge_fill_texture
	ult_container.add_child(_ult_gauge_bar)

	_ult_ready_icon = TextureRect.new()
	_ult_ready_icon.name = "UltReadyIcon"
	_ult_ready_icon.position = ULT_READY_ICON_OFFSET
	_ult_ready_icon.size = ULT_READY_ICON_DISPLAY_SIZE
	_ult_ready_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ult_ready_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ult_ready_icon.texture = ult_ready_icon_texture
	_ult_ready_icon.visible = false
	ult_container.add_child(_ult_ready_icon)

	_ult_value_label = Label.new()
	_ult_value_label.name = "UltValueLabel"
	_ult_value_label.text = "-- / --"
	_ult_value_label.position = Vector2(109.0, 4.0)
	_ult_value_label.size = Vector2(240.0, 24.0)
	_ult_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ult_value_label.add_theme_font_size_override(&"font_size", 15)
	ult_container.add_child(_ult_value_label)


func _collect_existing_hearts() -> void:
	_heart_rects.clear()
	if _hearts_row == null:
		return
	for child: Node in _hearts_row.get_children():
		if child is TextureRect:
			_heart_rects.append(child as TextureRect)


func _sync_artist_textures() -> void:
	if _ult_gauge_bar != null:
		if _ult_gauge_bar.texture_under == null and ult_gauge_bg_texture != null:
			_ult_gauge_bar.texture_under = ult_gauge_bg_texture
		if _ult_gauge_bar.texture_progress == null and ult_gauge_fill_texture != null:
			_ult_gauge_bar.texture_progress = ult_gauge_fill_texture
	if _ult_ready_icon != null:
		if _ult_ready_icon.texture == null and ult_ready_icon_texture != null:
			_ult_ready_icon.texture = ult_ready_icon_texture
		_ult_ready_icon.position = ULT_READY_ICON_OFFSET
		_ult_ready_icon.size = ULT_READY_ICON_DISPLAY_SIZE


func _update_heart_icons(filled_count: int, is_unavailable: bool) -> void:
	var heart_tint: Color = COLOR_HEART_UNAVAILABLE if is_unavailable else COLOR_HEART_ACTIVE
	for index: int in range(_heart_rects.size()):
		var rect: TextureRect = _heart_rects[index]
		if rect == null:
			continue
		var is_filled: bool = not is_unavailable and index < filled_count
		rect.texture = heart_full_texture if is_filled else heart_empty_texture
		rect.modulate = heart_tint


func _create_ult_ready_glow_texture() -> GradientTexture2D:
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	grad.colors = PackedColorArray([
		Color(0.96, 0.62, 0.24, 0.56),
		Color(0.93, 0.66, 0.41, 0.24),
		Color(0.93, 0.66, 0.41, 0.0),
	])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.54, 0.52)
	tex.fill_to = Vector2(1.0, 0.52)
	tex.width = 128
	tex.height = 64
	tex.gradient = grad
	return tex


func _apply_hp_readout_visibility() -> void:
	if _hp_meta_row != null:
		_hp_meta_row.visible = show_legacy_hp_readout
	if _hp_bar != null:
		_hp_bar.visible = show_legacy_hp_readout
	if _hp_value_label != null:
		_hp_value_label.visible = show_legacy_hp_readout


func _apply_target_panel_visibility() -> void:
	if _target_panel != null:
		_target_panel.visible = show_target_panel


func _apply_phase_visibility() -> void:
	if _phase_panel != null:
		_phase_panel.visible = show_phase_indicator


func _enforce_non_blocking_controls(node: Node) -> void:
	if node == null:
		return
	if node is Control:
		var ctrl: Control = node as Control
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl.focus_mode = Control.FOCUS_NONE
	for child: Node in node.get_children():
		_enforce_non_blocking_controls(child)


func _apply_hud_styling() -> void:
	if style_target_panel and _target_panel != null:
		var card_style: StyleBoxFlat = _make_style_box(COLOR_CARD_BG, COLOR_CARD_BORDER, 2, 10)
		_target_panel.add_theme_stylebox_override(&"panel", card_style)

	_apply_readable_outline(_hp_value_label, COLOR_LABEL_BRIGHT)
	_apply_readable_outline(_ult_value_label, COLOR_LABEL_BRIGHT)
	_apply_readable_outline(_spell_feedback_label, COLOR_SPELL_OK)

	if _phase_label != null:
		_phase_label.add_theme_color_override(&"font_color", COLOR_LABEL_BRIGHT)
	if style_target_panel:
		if _target_title_label != null:
			_target_title_label.add_theme_color_override(&"font_color", COLOR_LABEL_MUTED)
		if _target_value_label != null:
			_target_value_label.add_theme_color_override(&"font_color", COLOR_LABEL_BRIGHT)
		if _target_hp_label != null:
			_target_hp_label.add_theme_color_override(&"font_color", COLOR_LABEL_MUTED)

	if _hp_bar != null:
		_hp_bar.add_theme_stylebox_override(&"background", _make_style_box(COLOR_BAR_BG, COLOR_CARD_BORDER, 1, 4))
		_set_bar_fill_color(_hp_bar, COLOR_HP_HEALTHY)
	if _ult_bar != null:
		_ult_bar.add_theme_stylebox_override(&"background", _make_style_box(COLOR_BAR_BG, COLOR_CARD_BORDER, 1, 4))
		_set_bar_fill_color(_ult_bar, COLOR_ULT_CHARGING)


func _apply_readable_outline(label: Label, font_color: Color) -> void:
	if label == null:
		return
	label.add_theme_color_override(&"font_color", font_color)
	label.add_theme_color_override(&"font_outline_color", COLOR_TEXT_OUTLINE)
	label.add_theme_constant_override(&"outline_size", 4)


func _set_label_color(label: Label, font_color: Color) -> void:
	if label == null or not apply_placeholder_theme or (_hud_root != null and _hud_root.theme != null):
		return
	label.add_theme_color_override(&"font_color", font_color)


func _set_bar_fill_color(bar: ProgressBar, fill_color: Color) -> void:
	if not apply_placeholder_theme or (_hud_root != null and _hud_root.theme != null):
		return
	bar.add_theme_stylebox_override(&"fill", _make_style_box(fill_color, fill_color, 0, 4))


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


func _resolve_hbox(explicit_node: HBoxContainer, node_name: String) -> HBoxContainer:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is HBoxContainer:
		return found as HBoxContainer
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


func _resolve_texture_progress_bar(explicit_node: TextureProgressBar, node_name: String) -> TextureProgressBar:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is TextureProgressBar:
		return found as TextureProgressBar
	return null


func _resolve_texture_rect(explicit_node: TextureRect, node_name: String) -> TextureRect:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is TextureRect:
		return found as TextureRect
	return null


func _resolve_label(explicit_node: Label, node_name: String) -> Label:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is Label:
		return found as Label
	return null
