class_name ControlsGuide
extends CanvasLayer

## Concise, non-intrusive gameplay controls and spell-pattern guide (VIS-11).
##
## Ownership & boundaries:
##   - Pure HUD readability overlay placed in the unobstructed bottom-left corner
##     of the 1280x720 viewport (layer 12, above GameplayHud layer 10 and below
##     PauseMenu layer 20).
##   - Every Control uses MOUSE_FILTER_IGNORE and FOCUS_NONE so LMB freehand
##     SpellDrawer strokes and keyboard movement/targeting pass cleanly through.
##   - Reflects ONLY implemented gameplay controls:
##       WASD (Move), E (Switch Target), LMB Drag (Draw Spell: horizontal,
##       vertical, 3-segment lightning, heart-shaped love), Esc (Pause).
##   - Does NOT modify HudBinding, EventBus, or gameplay logic.
##
## Public API:
##   - set_expanded(expanded: bool) -> void
##   - is_expanded() -> bool
##   - toggle_expanded() -> void
##   - set_guide_visible(visible_flag: bool) -> void
##   - is_guide_visible() -> bool
##   - highlight_pattern(pattern: StringName, duration: float = 0.55) -> void
##   - get_guide_rect() -> Rect2

signal modal_close_requested()

const PANEL_BG: Color = Color(0.10, 0.13, 0.22, 0.80)
const PANEL_BORDER: Color = Color(0.95, 0.86, 0.64, 0.72)
const BADGE_BG: Color = Color(0.16, 0.20, 0.33, 0.86)
const BADGE_HIGHLIGHT_BG: Color = Color(0.32, 0.26, 0.44, 0.96)
const TEXT_PRIMARY: Color = Color(0.98, 0.97, 0.93, 1.0)
const TEXT_MUTED: Color = Color(0.82, 0.87, 0.95, 0.92)
const KEY_ACCENT: Color = Color(1.0, 0.86, 0.46, 1.0)

const GLYPH_HORIZONTAL: Color = Color(0.95, 0.42, 0.62, 1.0)
const GLYPH_VERTICAL: Color = Color(0.82, 0.94, 0.40, 1.0)
const GLYPH_LIGHTNING: Color = Color(1.0, 0.88, 0.34, 1.0)
const GLYPH_LOVE: Color = Color(0.40, 0.92, 0.56, 1.0)

@export var start_expanded: bool = true
@export var allow_keyboard_toggle: bool = true
var modal_pause: bool = false
@export var bottom_left_margin: Vector2 = Vector2(20.0, 18.0)
@export_range(0, 1000, 1) var basic_hit_charge: int = 0
@export_range(0, 100, 1) var heal_charge_cost: int = 0
## UI-CLEANUP-01: Uses unstyled native Godot PanelContainer/Label controls without
## AI-designed colors, borders, or drawn glyph diagrams until human-authored UI arrives.
@export var use_minimal_placeholder_ui: bool = true

var _root_control: Control = null
var _expanded_panel: PanelContainer = null
var _collapsed_panel: PanelContainer = null
var _pattern_badges: Dictionary = {}
var _highlight_tweens: Dictionary = {}
var _expanded: bool = true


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
	_sync_panel_visibility()


func _exit_tree() -> void:
	var keys: Array = _highlight_tweens.keys()
	for raw_key: Variant in keys:
		var tw: Tween = _highlight_tweens.get(raw_key, null) as Tween
		if tw != null and tw.is_valid():
			tw.kill()
	_highlight_tweens.clear()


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
	if event is InputEventKey and event.pressed and not event.echo and (
		event.keycode == KEY_H or event.physical_keycode == KEY_H
	):
		modal_close_requested.emit()


func set_modal_open(open: bool) -> void:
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


## Optional feedback hook: briefly pulses the matching spell badge in the guide.
## Disabled in minimal native placeholder mode (no AI-designed highlight styling).
func highlight_pattern(pattern: StringName, duration: float = 0.55) -> void:
	if use_minimal_placeholder_ui:
		return
	if not _pattern_badges.has(pattern):
		return
	var panel: PanelContainer = _pattern_badges.get(pattern, null) as PanelContainer
	if panel == null or not is_instance_valid(panel):
		return
	var prev_tw: Tween = _highlight_tweens.get(pattern, null) as Tween
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()

	var base_style: StyleBoxFlat = _make_badge_style(BADGE_BG, Color(0.55, 0.64, 0.82, 0.45))
	var lit_style: StyleBoxFlat = _make_badge_style(BADGE_HIGHLIGHT_BG, KEY_ACCENT)
	panel.add_theme_stylebox_override(&"panel", lit_style)
	panel.modulate = Color(1.18, 1.15, 1.08, 1.0)

	if is_inside_tree():
		var tw: Tween = create_tween()
		tw.tween_property(panel, "modulate", Color.WHITE, maxf(duration, 0.15)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(panel):
				panel.add_theme_stylebox_override(&"panel", base_style)
		)
		_highlight_tweens[pattern] = tw


## Returns the active visible guide panel's global viewport Rect2 (useful for layout checks).
func get_guide_rect() -> Rect2:
	if not visible:
		return Rect2()
	if _expanded and _expanded_panel != null:
		return _expanded_panel.get_global_rect()
	if not _expanded and _collapsed_panel != null:
		return _collapsed_panel.get_global_rect()
	return Rect2()


func _sync_panel_visibility() -> void:
	if _expanded_panel != null:
		_expanded_panel.visible = _expanded
	if _collapsed_panel != null:
		_collapsed_panel.visible = not _expanded


func _build_ui() -> void:
	_root_control = Control.new()
	_root_control.name = "GuideRoot"
	_root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.focus_mode = Control.FOCUS_NONE
	add_child(_root_control)

	_expanded_panel = _build_expanded_panel()
	_root_control.add_child(_expanded_panel)

	_collapsed_panel = _build_collapsed_panel()
	_root_control.add_child(_collapsed_panel)


func _build_expanded_panel() -> PanelContainer:
	if use_minimal_placeholder_ui:
		return _build_minimal_expanded_panel()
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ExpandedGuidePanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.focus_mode = Control.FOCUS_NONE
	panel.anchor_left = 0.0
	panel.anchor_top = 1.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = bottom_left_margin.x
	panel.offset_bottom = -bottom_left_margin.y
	panel.offset_right = bottom_left_margin.x + 296.0
	panel.offset_top = -bottom_left_margin.y - (196.0 if basic_hit_charge > 0 else 178.0)
	panel.add_theme_stylebox_override(&"panel", _make_panel_style())

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 12)
	margin.add_theme_constant_override(&"margin_right", 12)
	margin.add_theme_constant_override(&"margin_top", 9)
	margin.add_theme_constant_override(&"margin_bottom", 9)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override(&"separation", 6)
	margin.add_child(vbox)

	# Header row
	var header: HBoxContainer = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(header)

	var title: Label = _make_label("SPELL & CONTROLS", 13, KEY_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var toggle_hint: Label = _make_label("[H] Resume" if modal_pause else "[H] Hide", 11, TEXT_MUTED)
	header.add_child(toggle_hint)

	# Core controls line (strictly implemented controls only)
	var keys_label: Label = _make_label("WASD Move  •  E Lock Target  •  Esc Pause", 11, TEXT_PRIMARY)
	vbox.add_child(keys_label)

	var draw_hint: Label = _make_label("Hold Left Click + Drag to draw spells:", 11, TEXT_MUTED)
	vbox.add_child(draw_hint)
	if basic_hit_charge > 0:
		var charge_hint: Label = _make_label("Basic hits: +%d POWER each" % basic_hit_charge, 11, KEY_ACCENT)
		vbox.add_child(charge_hint)

	# 2x2 spell pattern visual grid
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	vbox.add_child(grid)

	var heal_role: String = "Heal (%d POWER)" % heal_charge_cost if heal_charge_cost > 0 else "Heal Self"
	grid.add_child(_make_spell_badge(&"horizontal", "Horizontal", "Slash Attack", GLYPH_HORIZONTAL))
	grid.add_child(_make_spell_badge(&"vertical", "Vertical", "Cleave Attack", GLYPH_VERTICAL))
	grid.add_child(_make_spell_badge(&"lightning", "Lightning", "Ult (full POWER)", GLYPH_LIGHTNING))
	grid.add_child(_make_spell_badge(&"love", "Heart Outline", heal_role, GLYPH_LOVE))

	return panel


func _build_collapsed_panel() -> PanelContainer:
	if use_minimal_placeholder_ui:
		return _build_minimal_collapsed_panel()
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CollapsedGuidePill"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.focus_mode = Control.FOCUS_NONE
	panel.anchor_left = 0.0
	panel.anchor_top = 1.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = bottom_left_margin.x
	panel.offset_bottom = -bottom_left_margin.y
	panel.offset_right = bottom_left_margin.x + 136.0
	panel.offset_top = -bottom_left_margin.y - 30.0
	panel.add_theme_stylebox_override(&"panel", _make_panel_style())

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 10)
	margin.add_theme_constant_override(&"margin_right", 10)
	margin.add_theme_constant_override(&"margin_top", 5)
	margin.add_theme_constant_override(&"margin_bottom", 5)
	panel.add_child(margin)

	var label: Label = _make_label("[H] Spell Guide", 12, KEY_ACCENT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	margin.add_child(label)
	return panel


func _build_minimal_expanded_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ExpandedGuidePanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.focus_mode = Control.FOCUS_NONE
	panel.anchor_left = 0.0
	panel.anchor_top = 1.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = bottom_left_margin.x
	panel.offset_bottom = -bottom_left_margin.y
	panel.offset_right = bottom_left_margin.x + 344.0
	panel.offset_top = -bottom_left_margin.y - (204.0 if basic_hit_charge > 0 else 184.0)

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 10)
	margin.add_theme_constant_override(&"margin_right", 10)
	margin.add_theme_constant_override(&"margin_top", 8)
	margin.add_theme_constant_override(&"margin_bottom", 8)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override(&"separation", 3)
	margin.add_child(vbox)

	var heal_text: String = "Heart Outline (top notch): Restore 1 heart (%d POWER)" % heal_charge_cost
	if heal_charge_cost <= 0:
		heal_text = "Heart Outline (top notch): Restore 1 heart"
	var lines: Array[String] = [
		"Controls ([H] Resume)" if modal_pause else "Controls ([H] Hide)",
		"WASD: Move | E: Target | Esc: Pause",
		"LMB Drag — Horizontal: Slash | Vertical: Cleave",
		"Continuous 3-Segment Zigzag (top/bottom): Lightning Ult (full POWER)",
		heal_text,
	]
	if basic_hit_charge > 0:
		lines.append("Basic hits: +%d POWER each" % basic_hit_charge)

	for line_text: String in lines:
		var lbl: Label = Label.new()
		lbl.text = line_text
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.focus_mode = Control.FOCUS_NONE
		lbl.add_theme_font_size_override(&"font_size", 12)
		vbox.add_child(lbl)

	return panel


func _build_minimal_collapsed_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CollapsedGuidePill"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.focus_mode = Control.FOCUS_NONE
	panel.anchor_left = 0.0
	panel.anchor_top = 1.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = bottom_left_margin.x
	panel.offset_bottom = -bottom_left_margin.y
	panel.offset_right = bottom_left_margin.x + 128.0
	panel.offset_top = -bottom_left_margin.y - 30.0

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 8)
	margin.add_theme_constant_override(&"margin_right", 8)
	margin.add_theme_constant_override(&"margin_top", 4)
	margin.add_theme_constant_override(&"margin_bottom", 4)
	panel.add_child(margin)

	var lbl: Label = Label.new()
	lbl.text = "[H] Controls"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.focus_mode = Control.FOCUS_NONE
	lbl.add_theme_font_size_override(&"font_size", 12)
	margin.add_child(lbl)
	return panel


func _make_spell_badge(
	pattern: StringName,
	spell_name: String,
	role_text: String,
	glyph_color: Color
) -> PanelContainer:
	var badge: PanelContainer = PanelContainer.new()
	badge.name = "Badge_%s" % String(pattern)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.focus_mode = Control.FOCUS_NONE
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge.add_theme_stylebox_override(&"panel", _make_badge_style(BADGE_BG, Color(0.55, 0.64, 0.82, 0.45)))

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 6)
	margin.add_theme_constant_override(&"margin_right", 6)
	margin.add_theme_constant_override(&"margin_top", 4)
	margin.add_theme_constant_override(&"margin_bottom", 4)
	badge.add_child(margin)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override(&"separation", 7)
	margin.add_child(hbox)

	var glyph: _GlyphSwatch = _GlyphSwatch.new()
	glyph.pattern = pattern
	glyph.stroke_color = glyph_color
	glyph.custom_minimum_size = Vector2(28.0, 26.0)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(glyph)

	var text_col: VBoxContainer = VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_theme_constant_override(&"separation", 0)
	hbox.add_child(text_col)

	text_col.add_child(_make_label(spell_name, 11, TEXT_PRIMARY))
	text_col.add_child(_make_label(role_text, 10, TEXT_MUTED))

	_pattern_badges[pattern] = badge
	return badge


func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(0.05, 0.07, 0.12, 0.88))
	label.add_theme_constant_override(&"outline_size", 2)
	return label


func _make_panel_style() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PANEL_BG
	box.border_color = PANEL_BORDER
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	return box


func _make_badge_style(bg: Color, border: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	return box


class _GlyphSwatch extends Control:
	var pattern: StringName = &"horizontal"
	var stroke_color: Color = Color.WHITE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var bg: Rect2 = Rect2(Vector2.ZERO, size)
		draw_rect(bg, Color(0.08, 0.10, 0.17, 0.85), true)
		draw_rect(bg, Color(stroke_color.r, stroke_color.g, stroke_color.b, 0.45), false, 1.2)

		match pattern:
			&"horizontal":
				draw_line(Vector2(5.0, h * 0.5), Vector2(w - 5.0, h * 0.5), stroke_color, 3.0, true)
			&"vertical":
				draw_line(Vector2(w * 0.5, 4.0), Vector2(w * 0.5, h - 4.0), stroke_color, 3.0, true)
			&"lightning":
				var pts: PackedVector2Array = PackedVector2Array([
					Vector2(w * 0.62, 4.0),
					Vector2(w * 0.28, h * 0.48),
					Vector2(w * 0.68, h * 0.50),
					Vector2(w * 0.36, h - 4.0),
				])
				draw_polyline(pts, stroke_color, 2.6, true)
			&"love":
				var pts: PackedVector2Array = PackedVector2Array([
					Vector2(w * 0.50, h - 5.0),
					Vector2(w * 0.18, h * 0.44),
					Vector2(w * 0.26, h * 0.22),
					Vector2(w * 0.42, h * 0.22),
					Vector2(w * 0.50, h * 0.36),
					Vector2(w * 0.58, h * 0.22),
					Vector2(w * 0.74, h * 0.22),
					Vector2(w * 0.82, h * 0.44),
					Vector2(w * 0.50, h - 5.0),
				])
				draw_polyline(pts, stroke_color, 2.4, true)
