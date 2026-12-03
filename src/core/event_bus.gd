extends Node

## EventBus.gd - Global Signal Singleton (Autoload)
## Kontrak sinyal bersama agar Dev 1 (Core Gameplay) dan Dev 2 (Systems, UI,
## Parallax BG, Audio, Art Integration) dapat bekerja paralel tanpa konflik scene.

# --- Spell Type Constants ---
const SPELL_HORIZONTAL: StringName = &"horizontal"
const SPELL_VERTICAL: StringName = &"vertical"
const SPELL_LIGHTNING: StringName = &"lightning"
const SPELL_LOVE: StringName = &"love"

# --- Turn-Based Phase & Combat Flow ---
@warning_ignore("unused_signal")
signal phase_changed(is_player_turn: bool)
@warning_ignore("unused_signal")
signal spell_casted(spell_type: StringName) # "horizontal", "vertical", "lightning", "love"
@warning_ignore("unused_signal")
signal spell_canceled_by_boss()
@warning_ignore("unused_signal")
signal target_switched(enemy_node: Node2D)

# --- Player & Enemy State ---
@warning_ignore("unused_signal")
signal player_hp_changed(current_hp: int, max_hp: int)
@warning_ignore("unused_signal")
signal ult_bar_changed(current_points: int, max_points: int)
@warning_ignore("unused_signal")
signal enemy_defeated(enemy_node: Node2D)

# --- Stage & Game Outcome ---
@warning_ignore("unused_signal")
signal stage_cleared()
@warning_ignore("unused_signal")
signal game_over()

# --- Audio ---
@warning_ignore("unused_signal")
signal play_sfx(sfx_name: StringName)
