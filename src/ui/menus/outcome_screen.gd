class_name OutcomeScreen
extends Control

## Reusable Outcome Screen presentation layer for both Victory and Defeat (ASSET-12).
## Reproduces Akbar's Figma storyboard (`Stage UI 29:9` -> `Result 125:7`):
##   - Victory: 125:33 -> 125:97 -> 128:173 -> 129:217 (with Quinta joyful portrait
##     105:26, laughing mascot 56:8, and sequential "VICTORY!" bounce-in arc).
##   - Defeat:  125:133 -> 125:153 -> 129:245 (reuses existing `player_idle.png` with a
##     brief, configurable, gentle opacity flicker during collapse, black inner vignette,
##     and background zoom per Quinta's final character expression direction).
##
## Asset & Policy Guardrails:
##   - Uses Quinta's original human-authored easel/canvas artwork (`outcome_easel.png`,
##     from `Untitled88_20261205223204.png`) via the replaceable `outcome_panel_texture` slot
##     for both Victory and Defeat; Figma's temporary wooden easel placeholder (`57945.png`)
##     is strictly excluded.
##   - Retains configurable panel rect, title positioning, button positioning, and animation
##     transform exports; clearing `outcome_panel_texture` to null restores Godot's temporary
##     native `PanelContainer` for development fallback.
##   - Does NOT fabricate gameplay HUD values (no fake HP hearts or Ult gauge proxies).
##   - Preserves `restart_requested()`, `main_menu_requested()`, `set_outcome(is_victory)`,
##     and all existing scene node and audio contracts.

signal restart_requested()
signal main_menu_requested()
signal intro_completed()

const DEFAULT_VICTORY_BADGE: String = "STAGE CLEARED"
const DEFAULT_VICTORY_TITLE: String = "Victory"
const DEFAULT_VICTORY_MESSAGE: String = "You completed the stage. Play again or return to the main menu."

const DEFAULT_DEFEAT_BADGE: String = "DEFEATED"
## Final artist-approved outcome label per Figma 129:265 & ASSET-13.
const DEFAULT_DEFEAT_TITLE: String = "Defeat"
const EASEL_DEFEAT_TITLE: String = "Defeat"
const DEFAULT_DEFEAT_MESSAGE: String = "You fell in battle. Try again or return to the main menu."

const NEXT_STAGE_BUTTON_TEXT: String = "Next Stage"
const RESTART_BUTTON_TEXT: String = "Restart"
const MAIN_MENU_BUTTON_TEXT: String = "Main Menu"
const HINT_TEXT: String = "Up / Down or Tab to Navigate • Enter / Space to Select"

const FIGMA_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const VICTORY_HERO_CELEBRATE_FIGMA_POS: Vector2 = Vector2(591.0, 348.0)
const VICTORY_HERO_CELEBRATE_FIGMA_SIZE: Vector2 = Vector2(717.0, 1043.0)
const VICTORY_MASCOT_CELEBRATE_FIGMA_POS: Vector2 = Vector2(312.0, 36.0)
const VICTORY_MASCOT_CELEBRATE_FIGMA_SIZE: Vector2 = Vector2(602.0, 602.0)
# Akbar's Figma Dialogue - Closing (160:1417 -> Closing - 2..4) dual-stage character framing.
const VICTORY_HERO_CLOSING_FIGMA_POS: Vector2 = Vector2(986.0, 155.0)
const VICTORY_HERO_CLOSING_FIGMA_SIZE: Vector2 = Vector2(820.0, 1193.0)
const VICTORY_MASCOT_CLOSING_FIGMA_POS: Vector2 = Vector2(100.0, 124.0)
const VICTORY_MASCOT_CLOSING_FIGMA_SIZE: Vector2 = Vector2(568.0, 568.0)
const CLOSING_WARM_EXPRESSION_LINE_INDEX: int = 2
const CLOSING_STAGE_TRANSITION_DURATION: float = 0.32
const VICTORY_HERO_EXIT_FIGMA_POS: Vector2 = Vector2(2069.0, 348.0)
## Clears the full 1920px Figma right edge (MT-02; legacy 1790.0 left Kuroneko clipped 86.7px at 1280x720).
const VICTORY_MASCOT_EXIT_FIGMA_POS: Vector2 = Vector2(2020.0, 36.0)

# Official open-source Google Fonts bundled with license files under assets/fonts/.
const FONT_PERMANENT_MARKER: FontFile = preload("res://assets/fonts/PermanentMarker-Regular.ttf")
const FONT_KAVOON: FontFile = preload("res://assets/fonts/Kavoon-Regular.ttf")

# Verified human-authored artist textures (zero AI-generated media; placeholder easel excluded).
const DEFAULT_BACKDROP_TEXTURE: Texture2D = preload("res://assets/sprites/backgrounds/daytime_bg.png")
const DEFAULT_CLOUDS_TEXTURE: Texture2D = preload("res://assets/sprites/backgrounds/daytime_clouds.png")
const DEFAULT_VICTORY_PLAYER_TEXTURE: Texture2D = preload("res://assets/sprites/ui/outcome_player_victory.png")
const DEFAULT_VICTORY_MASCOT_TEXTURE: Texture2D = preload("res://assets/sprites/ui/outcome_mascot_victory.png")
## Warm Closing dialogue expressions matching Akbar's Figma Closing - 2..4 (160:1648..160:1725).
const DEFAULT_CLOSING_PLAYER_TEXTURE: Texture2D = preload("res://assets/sprites/ui/main_menu_character.png")
const DEFAULT_CLOSING_MASCOT_TEXTURE: Texture2D = preload("res://assets/sprites/ui/dialogue/dialogue_mascot_idle.png")
## Reuses existing human-authored Player idle sprite (Quinta 82:222) paired with a gentle Defeat opacity flicker.
const DEFAULT_DEFEAT_PLAYER_TEXTURE: Texture2D = preload("res://assets/sprites/player/player_idle.png")
const DEFAULT_DEFEAT_MASCOT_TEXTURE: Texture2D = preload("res://assets/sprites/mascot/mascot_idle.png")
const DEFAULT_VICTORY_EMBLEM_TEXTURE: Texture2D = preload("res://assets/sprites/mascot/mascot_ult_ready.png")
const DEFAULT_DEFEAT_EMBLEM_TEXTURE: Texture2D = preload("res://assets/sprites/mascot/mascot_idle.png")
const DEFAULT_HIGHLIGHT_TEXTURE: Texture2D = preload("res://assets/sprites/ui/pause/pause_menu_highlight.png")
## Quinta's original human-authored easel/canvas artwork (ASSET-13; replaces Figma wooden easel placeholder).
const DEFAULT_OUTCOME_PANEL_TEXTURE: Texture2D = preload("res://assets/sprites/ui/outcome_easel.png")

# Akbar's verified Figma Result (125:7) typography & highlight colors (used with final outcome panel art).
const COLOR_FIGMA_VICTORY_TITLE: Color = Color(0.9333, 0.4627, 0.3333, 1.0) # #EE7655
const COLOR_FIGMA_DEFEAT_TITLE: Color = Color(0.6588, 0.0392, 0.0392, 1.0) # #A80A0A
const COLOR_FIGMA_BUTTON_TEXT: Color = Color(0.4549, 0.1255, 0.1255, 1.0) # #742020
const COLOR_FIGMA_BUTTON_ACTIVE: Color = Color(0.32, 0.06, 0.06, 1.0)

const COLOR_BACKGROUND: Color = Color(0.09, 0.11, 0.15, 1.0)
const COLOR_NEUTRAL_SCRIM: Color = Color(0.04, 0.06, 0.10, 0.36)
const COLOR_TRANSPARENT: Color = Color(0.0, 0.0, 0.0, 0.0)

# Verified Figma 125:97 Victory - 2 curved "VICTORY!" arc coordinates (1920x1080 centers & degrees).
# Designer annotation on 125:117 ("V"): "Bounce In untuk tiap huruf satu2".
const VICTORY_ARC_LETTERS: Array[Dictionary] = [
	{"char": "V", "center": Vector2(943.5, 245.7), "deg": -5.64},
	{"char": "I", "center": Vector2(1001.3, 257.7), "deg": 14.98},
	{"char": "C", "center": Vector2(1077.4, 283.5), "deg": 20.86},
	{"char": "T", "center": Vector2(1147.6, 323.2), "deg": 34.38},
	{"char": "O", "center": Vector2(1211.3, 375.8), "deg": 0.81},
	{"char": "R", "center": Vector2(1257.1, 457.7), "deg": 26.31},
	{"char": "Y", "center": Vector2(1302.0, 542.8), "deg": 38.46},
	{"char": "!", "center": Vector2(1337.8, 605.1), "deg": 60.82},
]

const VICTORY_GRADIENT_SHADER_CODE: String = """
shader_type canvas_item;
uniform vec4 top_color : source_color = vec4(0.9412, 0.3882, 0.4549, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.9137, 0.6039, 0.1020, 1.0);
uniform float glyph_height = 100.0;
varying float v_local_y;
void vertex() {
	v_local_y = VERTEX.y;
}
void fragment() {
	vec4 grad = mix(top_color, bottom_color, clamp(v_local_y / max(glyph_height, 1.0), 0.0, 1.0));
	COLOR = vec4(grad.rgb, COLOR.a);
}
"""

const DEFEAT_VIGNETTE_SHADER_CODE: String = """
shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 edge_px = min(UV, 1.0 - UV) * vec2(1920.0, 1080.0);
	float fx = 1.0 - smoothstep(0.0, 96.0, edge_px.x);
	float fy = 1.0 - smoothstep(0.0, 96.0, edge_px.y);
	float edge_dark = clamp(1.0 - (1.0 - fx * fx) * (1.0 - fy * fy), 0.0, 1.0);
	COLOR = vec4(0.0, 0.0, 0.0, edge_dark * 0.88 * strength);
}
"""

const FOCUS_RECOVERY_ACTIONS: Array[StringName] = [
	&"ui_up",
	&"ui_down",
	&"ui_left",
	&"ui_right",
	&"ui_focus_next",
	&"ui_focus_prev",
]

## Default state used when running the scene standalone without calling set_outcome().
@export var default_is_victory: bool = true

## Preserved from UI-CLEANUP-01: legacy AI-designed StyleBoxFlat theme remains disabled.
@export var apply_placeholder_theme: bool = false

## Preserved from VIS-12 for backward compatibility with tests and callers (0.0 disables legacy fade).
@export_range(0.0, 0.6, 0.02, "suffix:s") var entry_fade_duration: float = 0.0

## Hides Next Stage in the 1-stage MVP (no dead button).
@export var show_next_stage_button: bool = false

@export_group("Outcome Animation Timing (Akbar Preview Reference)")
## Enables the native Victory / Defeat storyboard intro sequence.
@export var play_intro_animation: bool = true
## Allows a fresh Escape press to skip the animation.
@export var allow_skip_intro: bool = true

## Victory (6.30s active; matches Akbar preview 2.30-8.60s excluding initial static delay):
##   Beat 1 (1.00s): Hero & Mascot enlarge + sequential "VICTORY!" bounce-in (finishes ~1.00s)
##   Beat 2 (3.00s): Celebration hold (3.30-6.30s)
##   Beat 3 (1.00s): Hero & Mascot exit right + lettering fades (6.30-7.30s)
##   Beat 4 (1.30s): Easel / result panel rises & settles (7.30-8.60s)
@export_range(0.05, 3.0, 0.05, "suffix:s") var victory_zoom_duration: float = 1.00
@export_range(0.0, 1.5, 0.02, "suffix:s") var victory_letter_delay: float = 0.12
@export_range(0.01, 0.3, 0.005, "suffix:s") var victory_letter_stagger: float = 0.075
@export_range(0.05, 1.0, 0.02, "suffix:s") var victory_letter_bounce_duration: float = 0.35
@export_range(0.0, 6.0, 0.05, "suffix:s") var victory_hold_duration: float = 3.00
@export_range(0.05, 3.0, 0.05, "suffix:s") var victory_exit_duration: float = 1.00
@export_range(0.05, 3.0, 0.05, "suffix:s") var victory_panel_rise_duration: float = 1.30

## Defeat (3.20s active; matches Akbar preview 14.50-17.70s excluding initial static delay):
##   Beat 1 (1.90s = 1.75s collapse + 0.15s beat settle): Hero collapse (-72.31 deg) & Mascot descent
##   Beat 2 (1.30s): Vignette onset (~0.25s), 1.17x backdrop zoom, actor exit & result panel settle
@export_range(0.05, 3.5, 0.05, "suffix:s") var defeat_collapse_duration: float = 1.75
@export_range(0.0, 4.0, 0.05, "suffix:s") var defeat_hold_duration: float = 0.15
@export_range(0.05, 3.0, 0.05, "suffix:s") var defeat_settle_duration: float = 1.30
@export_range(0.05, 1.5, 0.05, "suffix:s") var defeat_vignette_duration: float = 0.25

## Brief, gentle opacity flicker on the MC during Defeat collapse (Quinta's final direction).
## Default 3 pulses x 0.36s (~2.78 Hz, alpha 1.0 -> 0.35 -> 1.0) avoids rapid high-contrast flashing.
@export var defeat_flicker_enabled: bool = true
@export_range(1, 6, 1) var defeat_flicker_pulses: int = 3
@export_range(0.10, 0.80, 0.02, "suffix:s") var defeat_flicker_pulse_duration: float = 0.36
@export_range(0.15, 0.85, 0.05) var defeat_flicker_min_alpha: float = 0.35

@export_group("Artist Assets & Replaceable Outcome Panel Slot")
@export var use_artist_backdrop: bool = true
@export var show_character_accent: bool = true
@export var backdrop_texture: Texture2D = DEFAULT_BACKDROP_TEXTURE
@export var clouds_texture: Texture2D = DEFAULT_CLOUDS_TEXTURE
@export var victory_player_texture: Texture2D = DEFAULT_VICTORY_PLAYER_TEXTURE
@export var victory_mascot_texture: Texture2D = DEFAULT_VICTORY_MASCOT_TEXTURE
@export var closing_player_texture: Texture2D = DEFAULT_CLOSING_PLAYER_TEXTURE
@export var closing_mascot_texture: Texture2D = DEFAULT_CLOSING_MASCOT_TEXTURE
## Reuses existing Player idle sprite (Quinta 82:222) per Quinta's final Defeat direction.
@export var defeat_player_texture: Texture2D = DEFAULT_DEFEAT_PLAYER_TEXTURE
@export var defeat_mascot_texture: Texture2D = DEFAULT_DEFEAT_MASCOT_TEXTURE
@export var victory_emblem_texture: Texture2D = DEFAULT_VICTORY_EMBLEM_TEXTURE
@export var defeat_emblem_texture: Texture2D = DEFAULT_DEFEAT_EMBLEM_TEXTURE
@export var highlight_banner_texture: Texture2D = DEFAULT_HIGHLIGHT_TEXTURE
## Original human-authored outcome panel artwork (Quinta ASSET-13); replaceable drop-in slot.
## Setting to null falls back to Godot's temporary native PanelContainer (wooden easel placeholder excluded).
@export var outcome_panel_texture: Texture2D = DEFAULT_OUTCOME_PANEL_TEXTURE

@export_group("Replaceable Outcome Panel Layout & Transforms")
## 1920x1080 Figma-space placement rect for outcome_panel_texture on Victory / Defeat.
## Matches Quinta's trimmed 768x1436 easel aspect ratio (0.5348) with painted canvas centered on screen.
@export var outcome_panel_rect_victory: Rect2 = Rect2(577.0, 16.0, 766.0, 1432.0)
@export var outcome_panel_rect_defeat: Rect2 = Rect2(577.0, -18.0, 766.0, 1432.0)
## 1920x1080 Figma-space size for the active button highlight banner when outcome_panel_texture is assigned.
@export var outcome_panel_highlight_size: Vector2 = Vector2(440.0, 56.0)
## Per-outcome content alignment offsets inside Quinta's painted canvas (1280x720 design pixels).
@export var outcome_easel_content_offset_victory: Vector2 = Vector2(0.0, -24.0)
@export var outcome_easel_content_offset_defeat: Vector2 = Vector2(0.0, -46.0)
## Configurable additive pixel offsets for overall content, title, and button group.
@export var outcome_content_offset: Vector2 = Vector2.ZERO
@export var outcome_title_offset: Vector2 = Vector2.ZERO
@export var outcome_button_group_offset: Vector2 = Vector2.ZERO
@export_range(0, 96, 1, "suffix:px") var outcome_section_separation: int = 52
@export_range(0, 64, 1, "suffix:px") var outcome_button_separation: int = 26
@export_range(24, 120, 1, "suffix:px") var outcome_title_font_size: int = 76
@export_range(16, 64, 1, "suffix:px") var outcome_button_font_size: int = 32
## Configurable panel animation start & resting transforms for final artwork alignment.
@export_range(-0.5, 2.0, 0.02) var victory_panel_start_offset_y_ratio: float = 0.92
@export_range(0.1, 2.5, 0.005) var victory_panel_start_scale: float = 0.585
@export_range(-0.5, 2.0, 0.02) var defeat_panel_start_offset_y_ratio: float = 0.96
@export_range(0.1, 2.5, 0.01) var defeat_panel_start_scale: float = 1.43
@export var panel_resting_offset: Vector2 = Vector2.ZERO
@export_range(0.5, 1.5, 0.01) var panel_resting_scale: float = 1.0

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
var _intro_playing: bool = false
var _intro_escape_held: bool = false
var _intro_mouse_held: bool = false
var _intro_completed: bool = false
var _split_victory_mode: bool = false
var _split_victory_pending: bool = false
var _ending_dialogue_active: bool = false
var _closing_actors_staged: bool = false
var _ending_dialogue_line_index: int = -1
var _outro_playing: bool = false
var _outro_completed: bool = false
var _outro_escape_held: bool = false
var _outro_mouse_held: bool = false
var _navigation_blocked: bool = false
var _navigation_emitted: bool = false

var _background_rect: ColorRect = null
var _safe_area_margin: MarginContainer = null
var _content_panel: PanelContainer = null
var _content_vbox: VBoxContainer = null
var _title_offset_margin: MarginContainer = null
var _button_offset_margin: MarginContainer = null
var _button_group: VBoxContainer = null
var _status_badge_label: Label = null
var _outcome_title_label: Label = null
var _outcome_message_label: Label = null
var _next_stage_button: Button = null
var _restart_button: Button = null
var _main_menu_button: Button = null
var _hint_label: Label = null

var _backdrop_stage: Control = null
var _backdrop_rect: TextureRect = null
var _clouds_rect: TextureRect = null
var _actor_stage: Control = null
var _hero_actor: TextureRect = null
var _mascot_actor: TextureRect = null
var _victory_arc_layer: Control = null
var _arc_labels: Array[Label] = []
var _defeat_vignette: ColorRect = null
var _vignette_material: ShaderMaterial = null
var _panel_stage: Control = null
var _easel_layer: Control = null
var _easel_rect: TextureRect = null
var _easel_highlight_rect: TextureRect = null
var _emblem_rect: TextureRect = null

var _active_tweens: Array[Tween] = []
var _closing_stage_tween: Tween = null
var _highlight_tween: Tween = null
var _highlight_layout_sync_queued: bool = false


func set_outcome(is_victory: bool) -> void:
	_is_victory = is_victory
	_outcome_set_explicitly = true
	_navigation_emitted = false
	if is_node_ready():
		_refresh_outcome_display()
		_start_or_snap_intro()


func is_intro_playing() -> bool:
	return _intro_playing


func is_post_ending_playing() -> bool:
	return _outro_playing


func is_animating() -> bool:
	return _intro_playing or _outro_playing


func is_navigation_ready() -> bool:
	return _intro_completed and not _navigation_blocked and not _outro_playing and not _split_victory_pending


func get_victory_celebration_duration() -> float:
	var letter_count: int = VICTORY_ARC_LETTERS.size()
	var entrance_end: float = maxf(
		victory_zoom_duration,
		victory_letter_delay + float(maxi(letter_count - 1, 0)) * victory_letter_stagger + victory_letter_bounce_duration
	)
	return entrance_end + victory_hold_duration


func get_victory_post_ending_duration() -> float:
	return victory_exit_duration + victory_panel_rise_duration


func get_victory_intro_duration() -> float:
	return get_victory_celebration_duration() + get_victory_post_ending_duration()


func get_defeat_intro_duration() -> float:
	return defeat_collapse_duration + defeat_hold_duration + defeat_settle_duration


func apply_panel_layout() -> void:
	if not is_node_ready():
		return
	_refresh_outcome_display()
	_layout_easel_rect(_is_victory)
	_apply_configurable_panel_layout()
	if is_navigation_ready():
		_apply_final_resting_state()
		_update_easel_highlight(false)


func skip_intro_animation() -> void:
	if not is_node_ready():
		return
	if _intro_playing or not _intro_completed:
		_kill_animation_tweens()
		_on_intro_finished()
	elif _outro_playing:
		skip_post_ending_animation()


func skip_post_ending_animation() -> void:
	if not is_node_ready() or not _outro_playing:
		return
	_kill_animation_tweens()
	_on_outro_finished()


## Keeps the authored celebration intact around Ending dialogue (MOTION-FIX-01 Option B).
## While blocked, Beats 1-2 hold joyful actors visible and keep the easel hidden; unblocking
## once triggers Beat 3 character exit and Beat 4 easel rise before enabling navigation.
func set_navigation_blocked(blocked: bool) -> void:
	_navigation_blocked = blocked
	if not is_node_ready():
		return
	if not blocked and _intro_completed and _split_victory_pending:
		_start_victory_post_ending()
		return
	if _intro_completed and not _outro_playing:
		_update_final_navigation()


func _ready() -> void:
	if not _outcome_set_explicitly:
		_is_victory = default_is_victory
	_navigation_emitted = false

	_resolve_nodes()
	_build_animation_layers()
	_configure_controls()
	_connect_signals()
	_refresh_outcome_display()
	_start_or_snap_intro()


func _exit_tree() -> void:
	_kill_animation_tweens()
	_kill_highlight_tween()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_node_ready() and is_inside_tree() and is_visible_in_tree() and is_navigation_ready():
			call_deferred(&"_focus_default_control")
	elif what == NOTIFICATION_RESIZED:
		if not is_node_ready() or is_animating():
			return
		if _ending_dialogue_active or (_split_victory_pending and _navigation_blocked and _closing_actors_staged):
			_kill_closing_stage_tween()
			_apply_victory_closing_stage_state()
		elif _split_victory_pending and _navigation_blocked:
			_apply_victory_dialogue_hold_state()
		elif is_navigation_ready():
			_apply_final_resting_state()
			call_deferred(&"_update_easel_highlight", false)


func _input(event: InputEvent) -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var animating: bool = is_animating()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if animating:
			if _intro_playing:
				_intro_mouse_held = event.pressed
			if _outro_playing:
				_outro_mouse_held = event.pressed
		elif _intro_mouse_held or _outro_mouse_held:
			_intro_mouse_held = false
			_outro_mouse_held = false
			if not event.pressed:
				get_viewport().set_input_as_handled()
	if not animating:
		return

	# Input that arrives during intro or post-ending choreography cannot reach GUI buttons.
	get_viewport().set_input_as_handled()
	if event is InputEventKey and not event.echo:
		if event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE:
			if _intro_playing:
				if not event.pressed:
					_intro_escape_held = false
				elif allow_skip_intro and not _intro_escape_held:
					skip_intro_animation()
			elif _outro_playing:
				if not event.pressed:
					_outro_escape_held = false
				elif allow_skip_intro and not _outro_escape_held:
					skip_post_ending_animation()


func _unhandled_input(event: InputEvent) -> void:
	if not is_navigation_ready():
		return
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
	_safe_area_margin = find_child("SafeAreaMargin", true, false) as MarginContainer
	_content_panel = _resolve_panel_container(content_panel, "ContentPanel")
	_content_vbox = find_child("ContentVBox", true, false) as VBoxContainer
	_button_group = find_child("ButtonGroup", true, false) as VBoxContainer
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


func _build_animation_layers() -> void:
	# 1. Backdrop stage (Ivy daytime sky + clouds, zoomable on Defeat)
	if _backdrop_stage == null:
		_backdrop_stage = Control.new()
		_backdrop_stage.name = "BackdropStage"
		_backdrop_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
		_backdrop_stage.clip_contents = true
		_backdrop_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop_stage.focus_mode = Control.FOCUS_NONE
		add_child(_backdrop_stage)
		move_child(_backdrop_stage, 0)

		_backdrop_rect = TextureRect.new()
		_backdrop_rect.name = "ArtistBackdrop"
		_backdrop_rect.texture = backdrop_texture
		_backdrop_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_backdrop_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop_rect.focus_mode = Control.FOCUS_NONE
		_backdrop_stage.add_child(_backdrop_rect)

		_clouds_rect = TextureRect.new()
		_clouds_rect.name = "CloudsLayer"
		_clouds_rect.texture = clouds_texture
		_clouds_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_clouds_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_clouds_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clouds_rect.focus_mode = Control.FOCUS_NONE
		_backdrop_stage.add_child(_clouds_rect)

	# 2. Actor celebration / collapse stage (above Background scrim, below panel)
	var insert_idx: int = _safe_area_margin.get_index() if _safe_area_margin != null else get_child_count()
	if _actor_stage == null:
		_actor_stage = Control.new()
		_actor_stage.name = "ActorStage"
		_actor_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
		_actor_stage.clip_contents = true
		_actor_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_actor_stage.focus_mode = Control.FOCUS_NONE
		add_child(_actor_stage)
		move_child(_actor_stage, insert_idx)
		insert_idx += 1

		_mascot_actor = TextureRect.new()
		_mascot_actor.name = "OutcomeMascotActor"
		_mascot_actor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_mascot_actor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_mascot_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mascot_actor.focus_mode = Control.FOCUS_NONE
		_actor_stage.add_child(_mascot_actor)

		_hero_actor = TextureRect.new()
		_hero_actor.name = "OutcomeHeroActor"
		_hero_actor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_hero_actor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_hero_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hero_actor.focus_mode = Control.FOCUS_NONE
		_actor_stage.add_child(_hero_actor)

	# 3. Curved "VICTORY!" bounce-in letter layer (Figma 125:97)
	if _victory_arc_layer == null:
		_victory_arc_layer = Control.new()
		_victory_arc_layer.name = "VictoryArcLayer"
		_victory_arc_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_victory_arc_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_victory_arc_layer.focus_mode = Control.FOCUS_NONE
		add_child(_victory_arc_layer)
		move_child(_victory_arc_layer, insert_idx)
		insert_idx += 1

		var grad_shader: Shader = Shader.new()
		grad_shader.code = VICTORY_GRADIENT_SHADER_CODE
		_arc_labels.clear()
		for spec: Dictionary in VICTORY_ARC_LETTERS:
			var ch: String = str(spec["char"])
			var lbl: Label = Label.new()
			lbl.name = "VictoryLetter_%s" % ("Bang" if ch == "!" else ch)
			lbl.text = ch
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lbl.focus_mode = Control.FOCUS_NONE
			lbl.add_theme_font_override(&"font", FONT_PERMANENT_MARKER)
			lbl.add_theme_font_size_override(&"font_size", 85)
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = grad_shader
			mat.set_shader_parameter(&"glyph_height", 108.0)
			lbl.material = mat
			_victory_arc_layer.add_child(lbl)
			_arc_labels.append(lbl)

	# 4. Defeat inner black vignette (Figma 125:153 & 129:245)
	if _defeat_vignette == null:
		_defeat_vignette = ColorRect.new()
		_defeat_vignette.name = "DefeatVignette"
		_defeat_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
		_defeat_vignette.color = Color.WHITE
		_defeat_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_defeat_vignette.focus_mode = Control.FOCUS_NONE
		var vig_shader: Shader = Shader.new()
		vig_shader.code = DEFEAT_VIGNETTE_SHADER_CODE
		_vignette_material = ShaderMaterial.new()
		_vignette_material.shader = vig_shader
		_vignette_material.set_shader_parameter(&"strength", 0.0)
		_defeat_vignette.material = _vignette_material
		add_child(_defeat_vignette)
		move_child(_defeat_vignette, insert_idx)
		insert_idx += 1

	# 5. Non-anchored PanelStage wrapper (holds EaselLayer + SafeAreaMargin so scaling/sliding
	# never fights MarginContainer anchors or stretches CenterContainer height).
	if _panel_stage == null:
		var vp: Vector2 = _viewport_dim()
		_panel_stage = Control.new()
		_panel_stage.name = "PanelStage"
		_panel_stage.position = Vector2.ZERO
		_panel_stage.size = vp
		_panel_stage.pivot_offset = vp * 0.5
		_panel_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel_stage.focus_mode = Control.FOCUS_NONE
		add_child(_panel_stage)
		move_child(_panel_stage, insert_idx)

		_easel_layer = Control.new()
		_easel_layer.name = "EaselLayer"
		_easel_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_easel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_easel_layer.focus_mode = Control.FOCUS_NONE
		_easel_layer.visible = false
		_panel_stage.add_child(_easel_layer)

		_easel_rect = TextureRect.new()
		_easel_rect.name = "OutcomeEaselTexture"
		_easel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_easel_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_easel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_easel_rect.focus_mode = Control.FOCUS_NONE
		_easel_layer.add_child(_easel_rect)

		_easel_highlight_rect = TextureRect.new()
		_easel_highlight_rect.name = "OutcomeButtonHighlight"
		_easel_highlight_rect.texture = highlight_banner_texture
		_easel_highlight_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_easel_highlight_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_easel_highlight_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_easel_highlight_rect.focus_mode = Control.FOCUS_NONE
		_easel_highlight_rect.visible = false
		_easel_layer.add_child(_easel_highlight_rect)

		if _safe_area_margin != null and _safe_area_margin.get_parent() == self:
			remove_child(_safe_area_margin)
			_panel_stage.add_child(_safe_area_margin)
			_safe_area_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Keep Mascot in front of Hero's upright paintbrush handle during Victory celebration.
	if _actor_stage != null and _mascot_actor != null:
		_actor_stage.move_child(_mascot_actor, _actor_stage.get_child_count() - 1)

	# 6. Preserved OutcomeEmblem inside ContentVBox (shown on temporary native panel)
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

	# 7. Hidden NextStageButton slot (hidden by default in 1-stage MVP)
	if _next_stage_button == null and _button_group != null:
		_next_stage_button = Button.new()
		_next_stage_button.name = "NextStageButton"
		_next_stage_button.text = NEXT_STAGE_BUTTON_TEXT
		_next_stage_button.disabled = true
		_next_stage_button.focus_mode = Control.FOCUS_NONE
		_next_stage_button.visible = false
		_button_group.add_child(_next_stage_button)
		_button_group.move_child(_next_stage_button, 0)

	# 8. Non-invasive MarginContainer wrappers for configurable Title & ButtonGroup positioning
	if _title_offset_margin == null and _outcome_title_label != null and _content_vbox != null and _outcome_title_label.get_parent() == _content_vbox:
		var title_idx: int = _outcome_title_label.get_index()
		_title_offset_margin = MarginContainer.new()
		_title_offset_margin.name = "OutcomeTitleOffset"
		_title_offset_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_content_vbox.remove_child(_outcome_title_label)
		_title_offset_margin.add_child(_outcome_title_label)
		_content_vbox.add_child(_title_offset_margin)
		_content_vbox.move_child(_title_offset_margin, title_idx)

	if _button_offset_margin == null and _button_group != null and _content_vbox != null and _button_group.get_parent() == _content_vbox:
		var btn_idx: int = _button_group.get_index()
		_button_offset_margin = MarginContainer.new()
		_button_offset_margin.name = "OutcomeButtonGroupOffset"
		_button_offset_margin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_button_offset_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_content_vbox.remove_child(_button_group)
		_button_offset_margin.add_child(_button_group)
		_content_vbox.add_child(_button_offset_margin)
		_content_vbox.move_child(_button_offset_margin, btn_idx)


func _configure_controls() -> void:
	if _outcome_title_label != null:
		_outcome_title_label.add_theme_font_override(&"font", FONT_PERMANENT_MARKER)
		_outcome_title_label.add_theme_font_size_override(&"font_size", outcome_title_font_size)

	if _hint_label != null and _hint_label.text.strip_edges().is_empty():
		_hint_label.text = HINT_TEXT

	if _next_stage_button != null:
		_next_stage_button.add_theme_font_override(&"font", FONT_KAVOON)
		_next_stage_button.add_theme_font_size_override(&"font_size", outcome_button_font_size)
		_next_stage_button.visible = show_next_stage_button and _is_victory
		_next_stage_button.disabled = true
		_next_stage_button.focus_mode = Control.FOCUS_NONE

	if _restart_button != null:
		_restart_button.text = RESTART_BUTTON_TEXT
		_restart_button.add_theme_font_override(&"font", FONT_KAVOON)
		_restart_button.add_theme_font_size_override(&"font_size", outcome_button_font_size)
		_restart_button.focus_mode = Control.FOCUS_ALL
		_restart_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	if _main_menu_button != null:
		_main_menu_button.text = MAIN_MENU_BUTTON_TEXT
		_main_menu_button.add_theme_font_override(&"font", FONT_KAVOON)
		_main_menu_button.add_theme_font_size_override(&"font_size", outcome_button_font_size)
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

	_apply_configurable_panel_layout()


func _apply_configurable_panel_layout() -> void:
	var has_panel_art: bool = outcome_panel_texture != null
	var base_content_offset: Vector2 = Vector2.ZERO
	if has_panel_art:
		base_content_offset = outcome_easel_content_offset_victory if _is_victory else outcome_easel_content_offset_defeat
	var total_content_offset: Vector2 = base_content_offset + outcome_content_offset
	if _safe_area_margin != null:
		_safe_area_margin.add_theme_constant_override(&"margin_left", int(round(48.0 + total_content_offset.x)))
		_safe_area_margin.add_theme_constant_override(&"margin_right", int(round(48.0 - total_content_offset.x)))
		_safe_area_margin.add_theme_constant_override(&"margin_top", int(round(48.0 + total_content_offset.y)))
		_safe_area_margin.add_theme_constant_override(&"margin_bottom", int(round(48.0 - total_content_offset.y)))
	if _title_offset_margin != null:
		_title_offset_margin.add_theme_constant_override(&"margin_left", int(round(outcome_title_offset.x)))
		_title_offset_margin.add_theme_constant_override(&"margin_right", int(round(-outcome_title_offset.x)))
		_title_offset_margin.add_theme_constant_override(&"margin_top", int(round(outcome_title_offset.y)))
		_title_offset_margin.add_theme_constant_override(&"margin_bottom", int(round(-outcome_title_offset.y)))
	if _button_offset_margin != null:
		_button_offset_margin.add_theme_constant_override(&"margin_left", int(round(outcome_button_group_offset.x)))
		_button_offset_margin.add_theme_constant_override(&"margin_right", int(round(-outcome_button_group_offset.x)))
		_button_offset_margin.add_theme_constant_override(&"margin_top", int(round(outcome_button_group_offset.y)))
		_button_offset_margin.add_theme_constant_override(&"margin_bottom", int(round(-outcome_button_group_offset.y)))
	if _content_vbox != null:
		_content_vbox.add_theme_constant_override(&"separation", outcome_section_separation if has_panel_art else 20)
	if _button_group != null:
		_button_group.add_theme_constant_override(&"separation", outcome_button_separation if has_panel_art else 14)
	if _outcome_title_label != null:
		_outcome_title_label.add_theme_font_size_override(&"font_size", outcome_title_font_size)
	for btn: Button in [_next_stage_button, _restart_button, _main_menu_button]:
		if btn != null:
			btn.add_theme_font_size_override(&"font_size", outcome_button_font_size)


func _connect_signals() -> void:
	if _restart_button != null:
		if not _restart_button.pressed.is_connected(_on_restart_button_pressed):
			_restart_button.pressed.connect(_on_restart_button_pressed)
		if not _restart_button.focus_entered.is_connected(_on_button_highlight_changed):
			_restart_button.focus_entered.connect(_on_button_highlight_changed)
		if not _restart_button.mouse_entered.is_connected(_on_button_mouse_entered.bind(_restart_button)):
			_restart_button.mouse_entered.connect(_on_button_mouse_entered.bind(_restart_button))
	if _main_menu_button != null:
		if not _main_menu_button.pressed.is_connected(_on_main_menu_button_pressed):
			_main_menu_button.pressed.connect(_on_main_menu_button_pressed)
		if not _main_menu_button.focus_entered.is_connected(_on_button_highlight_changed):
			_main_menu_button.focus_entered.connect(_on_button_highlight_changed)
		if not _main_menu_button.mouse_entered.is_connected(_on_button_mouse_entered.bind(_main_menu_button)):
			_main_menu_button.mouse_entered.connect(_on_button_mouse_entered.bind(_main_menu_button))
	if not child_entered_tree.is_connected(_on_child_entered_tree):
		child_entered_tree.connect(_on_child_entered_tree)
	for btn: Button in [_restart_button, _main_menu_button]:
		if btn != null and not btn.item_rect_changed.is_connected(_on_panel_layout_changed):
			btn.item_rect_changed.connect(_on_panel_layout_changed)
	var ancestor: Node = _button_group
	while ancestor != null and ancestor != _panel_stage:
		if ancestor is Control:
			var ctrl: Control = ancestor as Control
			if not ctrl.item_rect_changed.is_connected(_on_panel_layout_changed):
				ctrl.item_rect_changed.connect(_on_panel_layout_changed)
		if ancestor is Container:
			var cont: Container = ancestor as Container
			if not cont.sort_children.is_connected(_on_panel_layout_changed):
				cont.sort_children.connect(_on_panel_layout_changed)
		ancestor = ancestor.get_parent()


func _refresh_outcome_display() -> void:
	var has_approved_easel: bool = outcome_panel_texture != null
	var badge_text: String = victory_badge_text if _is_victory else defeat_badge_text
	var resolved_defeat_title: String = EASEL_DEFEAT_TITLE if has_approved_easel else defeat_title_text
	var title_text: String = victory_title_text if _is_victory else resolved_defeat_title
	var message_text: String = victory_message_text if _is_victory else defeat_message_text

	if _status_badge_label != null:
		_status_badge_label.text = badge_text
		_status_badge_label.visible = not has_approved_easel
	if _outcome_title_label != null:
		_outcome_title_label.text = title_text
		if has_approved_easel:
			_outcome_title_label.add_theme_color_override(
				&"font_color",
				COLOR_FIGMA_VICTORY_TITLE if _is_victory else COLOR_FIGMA_DEFEAT_TITLE
			)
		elif _outcome_title_label.has_theme_color_override(&"font_color"):
			_outcome_title_label.remove_theme_color_override(&"font_color")
	if _outcome_message_label != null:
		_outcome_message_label.text = message_text
		_outcome_message_label.visible = not has_approved_easel
	if _hint_label != null:
		_hint_label.visible = not has_approved_easel
	if _next_stage_button != null:
		_next_stage_button.visible = show_next_stage_button and _is_victory

	if _backdrop_rect != null:
		_backdrop_rect.visible = use_artist_backdrop and backdrop_texture != null
		_backdrop_rect.texture = backdrop_texture
	if _clouds_rect != null:
		_clouds_rect.visible = use_artist_backdrop and clouds_texture != null
		_clouds_rect.texture = clouds_texture

	if _hero_actor != null:
		_hero_actor.texture = victory_player_texture if _is_victory else defeat_player_texture
	if _mascot_actor != null:
		_mascot_actor.texture = victory_mascot_texture if _is_victory else defeat_mascot_texture

	if _emblem_rect != null:
		var emblem_tex: Texture2D = victory_emblem_texture if _is_victory else defeat_emblem_texture
		_emblem_rect.visible = (not has_approved_easel) and show_character_accent and emblem_tex != null
		_emblem_rect.texture = emblem_tex
		_emblem_rect.modulate = Color.WHITE

	if _background_rect != null:
		if use_artist_backdrop and backdrop_texture != null:
			_background_rect.color = COLOR_TRANSPARENT if _is_victory else Color(0.0, 0.0, 0.0, 0.0)
		else:
			_background_rect.color = COLOR_BACKGROUND

	_sync_panel_mode(has_approved_easel)
	_apply_configurable_panel_layout()


func _sync_panel_mode(has_approved_easel: bool) -> void:
	if _easel_layer != null:
		_easel_layer.visible = has_approved_easel
	if _easel_rect != null:
		_easel_rect.texture = outcome_panel_texture

	if _content_panel != null:
		if has_approved_easel:
			var empty_box: StyleBoxEmpty = StyleBoxEmpty.new()
			_content_panel.add_theme_stylebox_override(&"panel", empty_box)
		elif _content_panel.has_theme_stylebox_override(&"panel"):
			_content_panel.remove_theme_stylebox_override(&"panel")

	var action_buttons: Array[Button] = [_restart_button, _main_menu_button]
	for btn: Button in action_buttons:
		if btn == null:
			continue
		if has_approved_easel:
			var empty_btn: StyleBoxEmpty = StyleBoxEmpty.new()
			btn.add_theme_stylebox_override(&"normal", empty_btn)
			btn.add_theme_stylebox_override(&"hover", empty_btn)
			btn.add_theme_stylebox_override(&"pressed", empty_btn)
			btn.add_theme_stylebox_override(&"focus", empty_btn)
			btn.add_theme_color_override(&"font_color", COLOR_FIGMA_BUTTON_TEXT)
			btn.add_theme_color_override(&"font_hover_color", COLOR_FIGMA_BUTTON_ACTIVE)
			btn.add_theme_color_override(&"font_focus_color", COLOR_FIGMA_BUTTON_ACTIVE)
			btn.add_theme_color_override(&"font_pressed_color", COLOR_FIGMA_BUTTON_ACTIVE)
		else:
			for style_key: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
				if btn.has_theme_stylebox_override(style_key):
					btn.remove_theme_stylebox_override(style_key)
			for color_key: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
				if btn.has_theme_color_override(color_key):
					btn.remove_theme_color_override(color_key)


func _start_or_snap_intro() -> void:
	_kill_animation_tweens()
	_kill_highlight_tween()
	_intro_completed = false
	_ending_dialogue_active = false
	_closing_actors_staged = false
	_ending_dialogue_line_index = -1
	_outro_playing = false
	_outro_escape_held = false
	_outro_mouse_held = false
	_split_victory_mode = _is_victory and _navigation_blocked
	_split_victory_pending = _split_victory_mode
	_outro_completed = not _split_victory_mode
	if _easel_highlight_rect != null:
		_easel_highlight_rect.visible = false
	if _panel_stage != null:
		_panel_stage.visible = false
	if not play_intro_animation or not is_inside_tree():
		_on_intro_finished()
		return

	_intro_playing = true
	_intro_escape_held = Input.is_key_pressed(KEY_ESCAPE) or Input.is_physical_key_pressed(KEY_ESCAPE)
	_intro_mouse_held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_set_action_buttons_interactive(false)
	if _is_victory:
		_play_victory_storyboard()
	else:
		_play_defeat_storyboard()


func _viewport_dim() -> Vector2:
	if size.x > 16.0 and size.y > 16.0:
		return size
	var vp: Viewport = get_viewport()
	if vp != null:
		var v_size: Vector2 = vp.get_visible_rect().size
		if v_size.x > 16.0 and v_size.y > 16.0:
			return v_size
	return Vector2(1280.0, 720.0)


func _from_figma_pos(figma_pos: Vector2) -> Vector2:
	var vp: Vector2 = _viewport_dim()
	return Vector2(figma_pos.x * vp.x / FIGMA_SIZE.x, figma_pos.y * vp.y / FIGMA_SIZE.y)


func _from_figma_size(figma_sz: Vector2) -> Vector2:
	var vp: Vector2 = _viewport_dim()
	return Vector2(figma_sz.x * vp.x / FIGMA_SIZE.x, figma_sz.y * vp.y / FIGMA_SIZE.y)


func _layout_backdrop_default() -> void:
	var vp: Vector2 = _viewport_dim()
	if _backdrop_rect != null:
		_backdrop_rect.position = _from_figma_pos(Vector2(-14.0, -7.0))
		_backdrop_rect.size = _from_figma_size(Vector2(2145.0, 1207.0))
	if _clouds_rect != null:
		# daytime_clouds.png is already a full-width feathered 1280x440 sky strip; span full width seamlessly.
		_clouds_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_clouds_rect.position = Vector2(0.0, -vp.y * 0.02)
		_clouds_rect.size = Vector2(vp.x, vp.y * 0.62)


func _layout_backdrop_defeat_zoomed() -> void:
	var vp: Vector2 = _viewport_dim()
	if _backdrop_rect != null:
		_backdrop_rect.position = _from_figma_pos(Vector2(-198.0, 2.0))
		_backdrop_rect.size = _from_figma_size(Vector2(2513.0, 1413.0))
	if _clouds_rect != null:
		_clouds_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_clouds_rect.position = Vector2(-vp.x * 0.085, -vp.y * 0.06)
		_clouds_rect.size = Vector2(vp.x * 1.17, vp.y * 0.725)


func _layout_victory_arc_letters() -> void:
	var vp: Vector2 = _viewport_dim()
	var scale_y: float = vp.y / FIGMA_SIZE.y
	var fsize: int = maxi(int(round(128.0 * scale_y)), 16)
	var box_size: Vector2 = _from_figma_size(Vector2(168.0, 190.0))
	for i: int in range(mini(_arc_labels.size(), VICTORY_ARC_LETTERS.size())):
		var lbl: Label = _arc_labels[i]
		var spec: Dictionary = VICTORY_ARC_LETTERS[i]
		var center_pos: Vector2 = _from_figma_pos(spec["center"] as Vector2)
		lbl.add_theme_font_size_override(&"font_size", fsize)
		lbl.size = box_size
		lbl.pivot_offset = box_size * 0.5
		lbl.position = center_pos - box_size * 0.5
		lbl.rotation_degrees = float(spec["deg"])
		if lbl.material is ShaderMaterial:
			(lbl.material as ShaderMaterial).set_shader_parameter(&"glyph_height", box_size.y)


func _layout_easel_rect(is_victory: bool) -> void:
	if _easel_rect == null:
		return
	var figma_rect: Rect2 = outcome_panel_rect_victory if is_victory else outcome_panel_rect_defeat
	_easel_rect.position = _from_figma_pos(figma_rect.position)
	_easel_rect.size = _from_figma_size(figma_rect.size)


func _get_panel_anim_nodes() -> Array[Control]:
	var nodes: Array[Control] = []
	if _panel_stage != null:
		var vp: Vector2 = _viewport_dim()
		_panel_stage.size = vp
		_panel_stage.pivot_offset = vp * 0.5
		if _safe_area_margin != null:
			_safe_area_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		nodes.append(_panel_stage)
	return nodes


func _play_victory_storyboard() -> void:
	var vp: Vector2 = _viewport_dim()
	_layout_backdrop_default()
	_layout_victory_arc_letters()
	_layout_easel_rect(true)
	_set_vignette_strength(0.0)

	if _actor_stage != null:
		_actor_stage.visible = true
	if _victory_arc_layer != null:
		_victory_arc_layer.visible = true
		_victory_arc_layer.modulate = Color.WHITE

	# Victory - 1 (125:33) starting Hero & Mascot placement
	if _hero_actor != null:
		_hero_actor.visible = true
		_hero_actor.modulate = Color.WHITE
		_hero_actor.rotation_degrees = 0.0
		_hero_actor.scale = Vector2.ONE
		_hero_actor.position = _from_figma_pos(Vector2(802.0, 344.0))
		_hero_actor.size = _from_figma_size(Vector2(315.0, 458.0))
		_hero_actor.pivot_offset = _hero_actor.size * 0.5
	if _mascot_actor != null:
		_mascot_actor.visible = true
		_mascot_actor.modulate = Color.WHITE
		_mascot_actor.rotation_degrees = 0.0
		_mascot_actor.scale = Vector2.ONE
		_mascot_actor.position = _from_figma_pos(Vector2(1035.0, 303.0))
		_mascot_actor.size = _from_figma_size(Vector2(163.0, 163.0))
		_mascot_actor.pivot_offset = _mascot_actor.size * 0.5

	for lbl: Label in _arc_labels:
		lbl.scale = Vector2.ZERO
		lbl.modulate = Color(1.0, 1.0, 1.0, 0.0)

	# Pre-stage Outcome panel below bottom edge (configurable transforms; default 0.92y / 0.585x -> resting)
	var resting_scale_vec: Vector2 = Vector2(panel_resting_scale, panel_resting_scale)
	for panel_node: Control in _get_panel_anim_nodes():
		panel_node.pivot_offset = vp * 0.5
		panel_node.position = panel_resting_offset + Vector2(0.0, vp.y * victory_panel_start_offset_y_ratio)
		panel_node.scale = Vector2(victory_panel_start_scale, victory_panel_start_scale)
		panel_node.modulate = Color(1.0, 1.0, 1.0, 0.0)

	# Beat 1 (125:33 -> 125:97): Hero & Mascot joyful zoom into celebration pose
	var zoom_tween: Tween = _spawn_tween()
	zoom_tween.set_parallel(true)
	if _hero_actor != null:
		zoom_tween.tween_property(_hero_actor, "position", _from_figma_pos(VICTORY_HERO_CELEBRATE_FIGMA_POS), victory_zoom_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		zoom_tween.tween_property(_hero_actor, "size", _from_figma_size(VICTORY_HERO_CELEBRATE_FIGMA_SIZE), victory_zoom_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _mascot_actor != null:
		zoom_tween.tween_property(_mascot_actor, "position", _from_figma_pos(VICTORY_MASCOT_CELEBRATE_FIGMA_POS), victory_zoom_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		zoom_tween.tween_property(_mascot_actor, "size", _from_figma_size(VICTORY_MASCOT_CELEBRATE_FIGMA_SIZE), victory_zoom_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Beat 2 (125:97): Sequential "Bounce In untuk tiap huruf satu2" across V-I-C-T-O-R-Y-!
	for i: int in range(_arc_labels.size()):
		var lbl: Label = _arc_labels[i]
		var lt: Tween = _spawn_tween()
		lt.tween_interval(victory_letter_delay + float(i) * victory_letter_stagger)
		lt.tween_property(lbl, "modulate:a", 1.0, minf(0.10, victory_letter_bounce_duration))
		lt.parallel().tween_property(lbl, "scale", Vector2.ONE, victory_letter_bounce_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var letters_end: float = maxf(
		victory_zoom_duration,
		victory_letter_delay + float(maxi(_arc_labels.size() - 1, 0)) * victory_letter_stagger + victory_letter_bounce_duration
	)
	var celebration_end: float = letters_end + victory_hold_duration

	if _split_victory_mode:
		# MOTION-FIX-01 Option B: Complete Beats 1-2 (4.00s), fade the "VICTORY!" arc softly at
		# the end of the hold, keep Felice & Kuroneko visible during Ending dialogue (MT-03),
		# and defer Beat 3 exit + Beat 4 easel rise until Ending completes/skips (MT-01).
		var arc_fade_dur: float = minf(0.30, maxf(victory_hold_duration * 0.25, 0.01))
		var wait_before_fade: float = maxf(0.0, celebration_end - arc_fade_dur)
		var split_seq: Tween = _spawn_tween()
		if wait_before_fade > 0.0:
			split_seq.tween_interval(wait_before_fade)
		if _victory_arc_layer != null:
			split_seq.tween_property(_victory_arc_layer, "modulate:a", 0.0, arc_fade_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		elif arc_fade_dur > 0.0:
			split_seq.tween_interval(arc_fade_dur)
		split_seq.tween_callback(_on_intro_finished)
		return

	# Standalone OutcomeScreen contract (6.30s): Beats 3 & 4 follow immediately after Beat 2.
	var seq: Tween = _spawn_tween()
	seq.tween_interval(celebration_end)

	# Beat 3 (125:97 -> 128:173): Hero & Mascot exit cleanly past right viewport edge (MT-02 fixed).
	if _hero_actor != null:
		seq.tween_property(_hero_actor, "position", _from_figma_pos(VICTORY_HERO_EXIT_FIGMA_POS), victory_exit_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _mascot_actor != null:
		seq.parallel().tween_property(_mascot_actor, "position", _from_figma_pos(VICTORY_MASCOT_EXIT_FIGMA_POS), victory_exit_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _victory_arc_layer != null:
		seq.parallel().tween_property(_victory_arc_layer, "modulate:a", 0.0, victory_exit_duration * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	seq.tween_callback(_begin_victory_easel_rise)

	# Beat 4 (129:217): Rise & scale panel from off-bottom to resting center (MT-05 highlight stays hidden).
	var first_panel: bool = true
	for panel_node: Control in _get_panel_anim_nodes():
		if first_panel:
			seq.tween_property(panel_node, "position", panel_resting_offset, victory_panel_rise_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			first_panel = false
		else:
			seq.parallel().tween_property(panel_node, "position", panel_resting_offset, victory_panel_rise_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		seq.parallel().tween_property(panel_node, "scale", resting_scale_vec, victory_panel_rise_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		seq.parallel().tween_property(panel_node, "modulate:a", 1.0, minf(0.18, victory_panel_rise_duration * 0.25)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	seq.tween_callback(_on_intro_finished)


func _start_victory_post_ending() -> void:
	if not _split_victory_pending or _outro_playing or _outro_completed:
		return
	_split_victory_pending = false
	_kill_animation_tweens()
	_kill_highlight_tween()
	if _easel_highlight_rect != null:
		_easel_highlight_rect.visible = false
	if not play_intro_animation or not is_inside_tree():
		_on_outro_finished()
		return

	_outro_playing = true
	_outro_escape_held = Input.is_key_pressed(KEY_ESCAPE) or Input.is_physical_key_pressed(KEY_ESCAPE)
	_outro_mouse_held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_set_action_buttons_interactive(false)

	var vp: Vector2 = _viewport_dim()
	_prepare_victory_actors_for_exit()
	_layout_easel_rect(true)

	var resting_scale_vec: Vector2 = Vector2(panel_resting_scale, panel_resting_scale)
	for panel_node: Control in _get_panel_anim_nodes():
		panel_node.visible = false
		panel_node.pivot_offset = vp * 0.5
		panel_node.position = panel_resting_offset + Vector2(0.0, vp.y * victory_panel_start_offset_y_ratio)
		panel_node.scale = Vector2(victory_panel_start_scale, victory_panel_start_scale)
		panel_node.modulate = Color(1.0, 1.0, 1.0, 0.0)

	var hero_exit_target: Vector2 = _from_figma_pos(VICTORY_HERO_EXIT_FIGMA_POS)
	var mascot_exit_target: Vector2 = _from_figma_pos(VICTORY_MASCOT_EXIT_FIGMA_POS)
	if _closing_actors_staged:
		if _hero_actor != null:
			hero_exit_target.y = _hero_actor.position.y
		if _mascot_actor != null:
			mascot_exit_target.y = _mascot_actor.position.y

	var seq: Tween = _spawn_tween()

	# Beat 3 (1.00s): Felice & Kuroneko depart cleanly past right viewport edge (MT-02 fixed).
	var started_exit: bool = false
	if _hero_actor != null:
		seq.tween_property(_hero_actor, "position", hero_exit_target, victory_exit_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		started_exit = true
	if _mascot_actor != null:
		if started_exit:
			seq.parallel().tween_property(_mascot_actor, "position", mascot_exit_target, victory_exit_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		else:
			seq.tween_property(_mascot_actor, "position", mascot_exit_target, victory_exit_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			started_exit = true
	if not started_exit:
		seq.tween_interval(victory_exit_duration)

	seq.tween_callback(_begin_victory_easel_rise)

	# Beat 4 (1.30s): Victory Easel rises & scales into resting center (MT-01 & MT-05 fixed).
	var first_panel: bool = true
	for panel_node: Control in _get_panel_anim_nodes():
		if first_panel:
			seq.tween_property(panel_node, "position", panel_resting_offset, victory_panel_rise_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			first_panel = false
		else:
			seq.parallel().tween_property(panel_node, "position", panel_resting_offset, victory_panel_rise_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		seq.parallel().tween_property(panel_node, "scale", resting_scale_vec, victory_panel_rise_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		seq.parallel().tween_property(panel_node, "modulate:a", 1.0, minf(0.18, victory_panel_rise_duration * 0.25)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	seq.tween_callback(_on_outro_finished)


func _begin_victory_easel_rise() -> void:
	if _actor_stage != null:
		_actor_stage.visible = false
	if _victory_arc_layer != null:
		_victory_arc_layer.visible = false
	if _easel_highlight_rect != null:
		_easel_highlight_rect.visible = false
	if _panel_stage != null:
		_panel_stage.visible = true


func _show_panel_stage_for_rise() -> void:
	if _easel_highlight_rect != null:
		_easel_highlight_rect.visible = false
	if _panel_stage != null:
		_panel_stage.visible = true


func _play_defeat_storyboard() -> void:
	var vp: Vector2 = _viewport_dim()
	_layout_backdrop_default()
	_layout_easel_rect(false)
	_set_vignette_strength(0.0)

	if _victory_arc_layer != null:
		_victory_arc_layer.visible = false
	if _actor_stage != null:
		_actor_stage.visible = true

	# Defeat - 1 (125:133) starting Hero & Mascot positions
	# Reuses existing 1:1 Player idle sprite (256x256) sized to matching 458x458 box
	# centered on Hero's Figma 125:136 center (959.5, 573) so paintbrush stays unclipped.
	var hero_start_sz: Vector2 = _from_figma_size(Vector2(458.0, 458.0))
	var hero_collapse_pos: Vector2 = _from_figma_pos(Vector2(865.0, 1014.6)) - hero_start_sz * 0.5
	var hero_off_pos: Vector2 = _from_figma_pos(Vector2(863.0, 1373.2)) - hero_start_sz * 0.5

	if _hero_actor != null:
		_hero_actor.visible = true
		_hero_actor.modulate = Color.WHITE
		_hero_actor.scale = Vector2.ONE
		_hero_actor.size = hero_start_sz
		_hero_actor.pivot_offset = hero_start_sz * 0.5
		_hero_actor.position = _from_figma_pos(Vector2(959.5, 573.0)) - hero_start_sz * 0.5
		_hero_actor.rotation_degrees = 0.0

	var mascot_start_sz: Vector2 = _from_figma_size(Vector2(163.0, 163.0))
	var mascot_collapse_pos: Vector2 = _from_figma_pos(Vector2(1058.4, 828.4)) - mascot_start_sz * 0.5
	var mascot_off_pos: Vector2 = _from_figma_pos(Vector2(1087.3, 1157.1)) - mascot_start_sz * 0.5

	if _mascot_actor != null:
		_mascot_actor.visible = true
		_mascot_actor.modulate = Color.WHITE
		_mascot_actor.scale = Vector2.ONE
		_mascot_actor.size = mascot_start_sz
		_mascot_actor.pivot_offset = mascot_start_sz * 0.5
		_mascot_actor.position = _from_figma_pos(Vector2(1035.0, 303.0))
		_mascot_actor.rotation_degrees = 0.0

	# Pre-stage Outcome panel below viewport (configurable transforms; default 0.96y / 1.43x -> resting)
	var resting_scale_vec: Vector2 = Vector2(panel_resting_scale, panel_resting_scale)
	for panel_node: Control in _get_panel_anim_nodes():
		panel_node.pivot_offset = vp * 0.5
		panel_node.position = panel_resting_offset + Vector2(0.0, vp.y * defeat_panel_start_offset_y_ratio)
		panel_node.scale = Vector2(defeat_panel_start_scale, defeat_panel_start_scale)
		panel_node.modulate = Color(1.0, 1.0, 1.0, 0.0)

	# Gentle, configurable opacity flicker on MC during Beat 1 collapse (never exceeds collapse window).
	if defeat_flicker_enabled and _hero_actor != null and defeat_flicker_pulses > 0 and defeat_collapse_duration > 0.01:
		var pulse_count: int = maxi(defeat_flicker_pulses, 1)
		var max_total: float = maxf(defeat_collapse_duration, 0.02)
		var pulse_dur: float = minf(maxf(defeat_flicker_pulse_duration, 0.02), max_total / float(pulse_count))
		var half_dur: float = pulse_dur * 0.5
		var min_alpha: float = clampf(defeat_flicker_min_alpha, 0.10, 0.95)
		var flicker_tween: Tween = _spawn_tween()
		for _p: int in range(pulse_count):
			flicker_tween.tween_property(_hero_actor, "modulate:a", min_alpha, half_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			flicker_tween.tween_property(_hero_actor, "modulate:a", 1.0, half_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var seq: Tween = _spawn_tween()

	# Beat 1 (125:133 -> 125:153; matches preview 14.50-16.40s):
	# Smooth ease-out Hero collapse (-72.31 deg) & Mascot descent (+13.58 deg); vignette enters on Beat 2.
	var started_beat1: bool = false
	if _hero_actor != null:
		seq.tween_property(_hero_actor, "position", hero_collapse_pos, defeat_collapse_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		seq.parallel().tween_property(_hero_actor, "rotation_degrees", -72.31, defeat_collapse_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		started_beat1 = true
	if _mascot_actor != null:
		if started_beat1:
			seq.parallel().tween_property(_mascot_actor, "position", mascot_collapse_pos, defeat_collapse_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			seq.tween_property(_mascot_actor, "position", mascot_collapse_pos, defeat_collapse_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			started_beat1 = true
		seq.parallel().tween_property(_mascot_actor, "rotation_degrees", 13.58, defeat_collapse_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not started_beat1:
		seq.tween_interval(defeat_collapse_duration)

	if defeat_hold_duration > 0.0:
		seq.tween_interval(defeat_hold_duration)

	seq.tween_callback(_show_panel_stage_for_rise)

	# Beat 2 (125:153 -> 129:245; matches preview 16.40-17.70s):
	# Black inner vignette fades in briskly at Beat 2 onset while backdrop zooms ~1.17x,
	# actors drop off-bottom, and result panel rises & settles 1.43x -> 1.0x.
	var vig_dur: float = minf(maxf(defeat_vignette_duration, 0.01), maxf(defeat_settle_duration, 0.01))
	seq.tween_method(_set_vignette_strength, 0.0, 1.0, vig_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _backdrop_rect != null:
		seq.parallel().tween_property(_backdrop_rect, "position", _from_figma_pos(Vector2(-198.0, 2.0)), defeat_settle_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		seq.parallel().tween_property(_backdrop_rect, "size", _from_figma_size(Vector2(2513.0, 1413.0)), defeat_settle_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _clouds_rect != null:
		seq.parallel().tween_property(_clouds_rect, "position", Vector2(-vp.x * 0.085, -vp.y * 0.06), defeat_settle_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		seq.parallel().tween_property(_clouds_rect, "size", Vector2(vp.x * 1.17, vp.y * 0.725), defeat_settle_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if _hero_actor != null:
		seq.parallel().tween_property(_hero_actor, "position", hero_off_pos, defeat_settle_duration * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		seq.parallel().tween_property(_hero_actor, "scale", Vector2(1.16, 1.16), defeat_settle_duration * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _mascot_actor != null:
		seq.parallel().tween_property(_mascot_actor, "position", mascot_off_pos, defeat_settle_duration * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		seq.parallel().tween_property(_mascot_actor, "scale", Vector2(1.16, 1.16), defeat_settle_duration * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	for panel_node: Control in _get_panel_anim_nodes():
		seq.parallel().tween_property(panel_node, "position", panel_resting_offset, defeat_settle_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		seq.parallel().tween_property(panel_node, "scale", resting_scale_vec, defeat_settle_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		seq.parallel().tween_property(panel_node, "modulate:a", 1.0, minf(0.18, defeat_settle_duration * 0.25)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	seq.tween_callback(_on_intro_finished)


func _on_intro_finished() -> void:
	if _intro_completed:
		return
	_intro_playing = false
	_intro_completed = true
	if _split_victory_mode and _navigation_blocked:
		_apply_victory_dialogue_hold_state()
		_update_final_navigation()
	else:
		_split_victory_pending = false
		_outro_completed = true
		_apply_final_resting_state()
		_update_final_navigation()
	intro_completed.emit()


func _on_outro_finished() -> void:
	if _outro_completed:
		return
	_outro_playing = false
	_outro_completed = true
	_split_victory_pending = false
	_apply_final_resting_state()
	_update_final_navigation()


func _apply_victory_dialogue_hold_state() -> void:
	_layout_backdrop_default()
	_set_vignette_strength(0.0)
	if _actor_stage != null:
		_actor_stage.visible = true
	if _hero_actor != null:
		_hero_actor.visible = true
		_hero_actor.modulate = Color.WHITE
		_hero_actor.rotation_degrees = 0.0
		_hero_actor.scale = Vector2.ONE
		_hero_actor.position = _from_figma_pos(VICTORY_HERO_CELEBRATE_FIGMA_POS)
		_hero_actor.size = _from_figma_size(VICTORY_HERO_CELEBRATE_FIGMA_SIZE)
		_hero_actor.pivot_offset = _hero_actor.size * 0.5
	if _mascot_actor != null:
		_mascot_actor.visible = true
		_mascot_actor.modulate = Color.WHITE
		_mascot_actor.rotation_degrees = 0.0
		_mascot_actor.scale = Vector2.ONE
		_mascot_actor.position = _from_figma_pos(VICTORY_MASCOT_CELEBRATE_FIGMA_POS)
		_mascot_actor.size = _from_figma_size(VICTORY_MASCOT_CELEBRATE_FIGMA_SIZE)
		_mascot_actor.pivot_offset = _mascot_actor.size * 0.5
	if _victory_arc_layer != null:
		_victory_arc_layer.visible = false
		_victory_arc_layer.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _panel_stage != null:
		_panel_stage.visible = false
	if _easel_highlight_rect != null:
		_easel_highlight_rect.visible = false


func _on_child_entered_tree(node: Node) -> void:
	if not _is_victory or node == null or node.name != &"EndingDialogue":
		return
	if not (node is DialogueOverlay):
		return
	var ending: DialogueOverlay = node as DialogueOverlay
	if ending.sequence == null:
		return
	if not ending.sequence.line_changed.is_connected(_on_ending_dialogue_line_changed):
		ending.sequence.line_changed.connect(_on_ending_dialogue_line_changed)
	if not ending.sequence.sequence_completed.is_connected(_on_ending_dialogue_completed):
		ending.sequence.sequence_completed.connect(_on_ending_dialogue_completed, CONNECT_ONE_SHOT)


func _on_ending_dialogue_line_changed(_line: DialogueLine, index: int) -> void:
	if not _is_victory or not is_node_ready():
		return
	var first_line: bool = not _ending_dialogue_active
	_ending_dialogue_active = true
	_closing_actors_staged = true
	_ending_dialogue_line_index = index
	_apply_closing_actor_expressions(index)
	if first_line:
		_stage_victory_actors_for_closing(play_intro_animation and is_inside_tree())
	elif _closing_stage_tween == null or not _closing_stage_tween.is_valid() or not _closing_stage_tween.is_running():
		_apply_victory_closing_stage_state()


func _on_ending_dialogue_completed(_skipped: bool) -> void:
	_ending_dialogue_active = false
	_kill_closing_stage_tween()


func _apply_closing_actor_expressions(line_index: int) -> void:
	var use_warm_closing: bool = line_index >= CLOSING_WARM_EXPRESSION_LINE_INDEX
	if _hero_actor != null:
		var hero_tex: Texture2D = closing_player_texture if (use_warm_closing and closing_player_texture != null) else victory_player_texture
		_hero_actor.texture = hero_tex
	if _mascot_actor != null:
		var mascot_tex: Texture2D = closing_mascot_texture if (use_warm_closing and closing_mascot_texture != null) else victory_mascot_texture
		_mascot_actor.texture = mascot_tex


func _stage_victory_actors_for_closing(animate: bool) -> void:
	_kill_closing_stage_tween()
	_layout_backdrop_default()
	_set_vignette_strength(0.0)
	if _actor_stage != null:
		_actor_stage.visible = true
	if _victory_arc_layer != null:
		_victory_arc_layer.visible = false
		_victory_arc_layer.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _panel_stage != null:
		_panel_stage.visible = false
	if _easel_highlight_rect != null:
		_easel_highlight_rect.visible = false
	if not animate:
		_apply_victory_closing_stage_state()
		return

	var hero_pos: Vector2 = _from_figma_pos(VICTORY_HERO_CLOSING_FIGMA_POS)
	var hero_size: Vector2 = _from_figma_size(VICTORY_HERO_CLOSING_FIGMA_SIZE)
	var mascot_pos: Vector2 = _from_figma_pos(VICTORY_MASCOT_CLOSING_FIGMA_POS)
	var mascot_size: Vector2 = _from_figma_size(VICTORY_MASCOT_CLOSING_FIGMA_SIZE)
	_closing_stage_tween = create_tween().set_parallel(true)
	if _hero_actor != null:
		_hero_actor.visible = true
		_hero_actor.modulate = Color.WHITE
		_hero_actor.rotation_degrees = 0.0
		_hero_actor.scale = Vector2.ONE
		_closing_stage_tween.tween_property(_hero_actor, "position", hero_pos, CLOSING_STAGE_TRANSITION_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_closing_stage_tween.tween_property(_hero_actor, "size", hero_size, CLOSING_STAGE_TRANSITION_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _mascot_actor != null:
		_mascot_actor.visible = true
		_mascot_actor.modulate = Color.WHITE
		_mascot_actor.rotation_degrees = 0.0
		_mascot_actor.scale = Vector2.ONE
		_closing_stage_tween.tween_property(_mascot_actor, "position", mascot_pos, CLOSING_STAGE_TRANSITION_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_closing_stage_tween.tween_property(_mascot_actor, "size", mascot_size, CLOSING_STAGE_TRANSITION_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply_victory_closing_stage_state() -> void:
	_layout_backdrop_default()
	_set_vignette_strength(0.0)
	if _actor_stage != null:
		_actor_stage.visible = true
	if _hero_actor != null:
		_hero_actor.visible = true
		_hero_actor.modulate = Color.WHITE
		_hero_actor.rotation_degrees = 0.0
		_hero_actor.scale = Vector2.ONE
		_hero_actor.position = _from_figma_pos(VICTORY_HERO_CLOSING_FIGMA_POS)
		_hero_actor.size = _from_figma_size(VICTORY_HERO_CLOSING_FIGMA_SIZE)
		_hero_actor.pivot_offset = _hero_actor.size * 0.5
	if _mascot_actor != null:
		_mascot_actor.visible = true
		_mascot_actor.modulate = Color.WHITE
		_mascot_actor.rotation_degrees = 0.0
		_mascot_actor.scale = Vector2.ONE
		_mascot_actor.position = _from_figma_pos(VICTORY_MASCOT_CLOSING_FIGMA_POS)
		_mascot_actor.size = _from_figma_size(VICTORY_MASCOT_CLOSING_FIGMA_SIZE)
		_mascot_actor.pivot_offset = _mascot_actor.size * 0.5
	if _victory_arc_layer != null:
		_victory_arc_layer.visible = false
		_victory_arc_layer.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _panel_stage != null:
		_panel_stage.visible = false
	if _easel_highlight_rect != null:
		_easel_highlight_rect.visible = false
	if _ending_dialogue_line_index >= 0:
		_apply_closing_actor_expressions(_ending_dialogue_line_index)


func _prepare_victory_actors_for_exit() -> void:
	if not _closing_actors_staged:
		_apply_victory_dialogue_hold_state()
		return
	_layout_backdrop_default()
	_set_vignette_strength(0.0)
	if _actor_stage != null:
		_actor_stage.visible = true
	if _hero_actor != null:
		_hero_actor.visible = true
		_hero_actor.modulate = Color.WHITE
		_hero_actor.rotation_degrees = 0.0
		_hero_actor.scale = Vector2.ONE
		_hero_actor.pivot_offset = _hero_actor.size * 0.5
	if _mascot_actor != null:
		_mascot_actor.visible = true
		_mascot_actor.modulate = Color.WHITE
		_mascot_actor.rotation_degrees = 0.0
		_mascot_actor.scale = Vector2.ONE
		_mascot_actor.pivot_offset = _mascot_actor.size * 0.5
	if _victory_arc_layer != null:
		_victory_arc_layer.visible = false
		_victory_arc_layer.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _panel_stage != null:
		_panel_stage.visible = false
	if _easel_highlight_rect != null:
		_easel_highlight_rect.visible = false


func _update_final_navigation() -> void:
	var ready: bool = is_navigation_ready()
	if _panel_stage != null and not _outro_playing:
		_panel_stage.visible = ready
	_set_action_buttons_interactive(ready)
	if ready:
		_focus_default_control()
		_update_easel_highlight(false)
		call_deferred(&"_update_easel_highlight", false)
	elif _easel_highlight_rect != null:
		_kill_highlight_tween()
		_easel_highlight_rect.visible = false


func _apply_final_resting_state() -> void:
	var vp: Vector2 = _viewport_dim()
	if _is_victory:
		_layout_backdrop_default()
		_set_vignette_strength(0.0)
	else:
		_layout_backdrop_defeat_zoomed()
		_set_vignette_strength(1.0)

	_layout_easel_rect(_is_victory)

	if _actor_stage != null:
		_actor_stage.visible = false
	if _hero_actor != null:
		_hero_actor.modulate = Color.WHITE
	if _mascot_actor != null:
		_mascot_actor.modulate = Color.WHITE
	if _victory_arc_layer != null:
		_victory_arc_layer.visible = false

	var resting_scale_vec: Vector2 = Vector2(panel_resting_scale, panel_resting_scale)
	for panel_node: Control in _get_panel_anim_nodes():
		panel_node.pivot_offset = vp * 0.5
		panel_node.position = panel_resting_offset
		panel_node.scale = resting_scale_vec
		panel_node.modulate = Color.WHITE


func _set_vignette_strength(value: float) -> void:
	if _vignette_material != null:
		_vignette_material.set_shader_parameter(&"strength", clampf(value, 0.0, 1.0))
	if _defeat_vignette != null:
		_defeat_vignette.visible = value > 0.001


func _set_action_buttons_interactive(interactive: bool) -> void:
	# Block pointer hits until the panel is ready for navigation.
	var mode_mouse: Control.MouseFilter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	if _restart_button != null:
		_restart_button.focus_mode = Control.FOCUS_ALL
		_restart_button.mouse_filter = mode_mouse
	if _main_menu_button != null:
		_main_menu_button.focus_mode = Control.FOCUS_ALL
		_main_menu_button.mouse_filter = mode_mouse


func _spawn_tween() -> Tween:
	var tw: Tween = create_tween()
	_active_tweens.append(tw)
	return tw


func _kill_animation_tweens() -> void:
	_kill_closing_stage_tween()
	for tw: Tween in _active_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()
	if _hero_actor != null:
		_hero_actor.modulate = Color.WHITE
	if _mascot_actor != null:
		_mascot_actor.modulate = Color.WHITE


func _kill_closing_stage_tween() -> void:
	if _closing_stage_tween != null and _closing_stage_tween.is_valid():
		_closing_stage_tween.kill()
	_closing_stage_tween = null


func _kill_highlight_tween() -> void:
	if _highlight_tween != null and _highlight_tween.is_valid():
		_highlight_tween.kill()
	_highlight_tween = null


func _on_button_highlight_changed() -> void:
	if not is_navigation_ready():
		return
	_update_easel_highlight(true)


func _on_panel_layout_changed() -> void:
	if not is_navigation_ready():
		return
	if _highlight_tween != null and _highlight_tween.is_valid() and _highlight_tween.is_running():
		return
	if not _highlight_layout_sync_queued:
		_highlight_layout_sync_queued = true
		call_deferred(&"_sync_easel_highlight_after_layout")


func _sync_easel_highlight_after_layout() -> void:
	_highlight_layout_sync_queued = false
	if not is_navigation_ready():
		return
	if _highlight_tween != null and _highlight_tween.is_valid() and _highlight_tween.is_running():
		return
	_update_easel_highlight(false)


func _on_button_mouse_entered(button: Button) -> void:
	if not is_navigation_ready() or button == null or button.disabled or not button.is_visible_in_tree():
		return
	button.grab_focus()
	_update_easel_highlight(true)


func _update_easel_highlight(animate: bool) -> void:
	if _easel_highlight_rect == null:
		return
	if outcome_panel_texture == null or _easel_highlight_rect.texture == null or not is_navigation_ready():
		_kill_highlight_tween()
		_easel_highlight_rect.visible = false
		return

	var target_btn: Button = _restart_button
	if _main_menu_button != null and _main_menu_button.has_focus():
		target_btn = _main_menu_button
	if target_btn == null or not target_btn.is_visible_in_tree():
		_easel_highlight_rect.visible = false
		return

	var btn_rect: Rect2 = target_btn.get_global_rect()
	var local_center: Vector2 = _easel_layer.get_global_transform_with_canvas().affine_inverse() * btn_rect.get_center()
	var hl_size: Vector2 = _from_figma_size(outcome_panel_highlight_size)
	var target_pos: Vector2 = Vector2(
		local_center.x - hl_size.x * 0.5,
		local_center.y - hl_size.y * 0.5
	)
	_easel_highlight_rect.size = hl_size
	_easel_highlight_rect.visible = true

	_kill_highlight_tween()
	if animate and is_inside_tree():
		_highlight_tween = create_tween()
		_highlight_tween.tween_property(_easel_highlight_rect, "position", target_pos, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_easel_highlight_rect.position = target_pos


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
	if _navigation_emitted or not is_navigation_ready():
		return
	if not is_inside_tree() or not is_visible_in_tree():
		return
	if _restart_button == null or _restart_button.disabled:
		return
	_navigation_emitted = true
	restart_requested.emit()


func _on_main_menu_button_pressed() -> void:
	if _navigation_emitted or not is_navigation_ready():
		return
	if not is_inside_tree() or not is_visible_in_tree():
		return
	if _main_menu_button == null or _main_menu_button.disabled:
		return
	_navigation_emitted = true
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
