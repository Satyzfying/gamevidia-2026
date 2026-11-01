extends Node

## EventBus.gd - Global Signal Singleton
## Gunakan singleton ini agar Developer 1 dan Developer 2 bisa saling
## mengirim event/data tanpa harus tahu struktur scene masing-masing.

# --- Event Permainan (Game Flow) ---
signal game_started
signal game_paused(is_paused: bool)
signal game_over
signal game_won

# --- Event Player & Gameplay ---
signal player_health_changed(current_hp: int, max_hp: int)
signal player_died
signal score_updated(new_score: int)

# --- Event Level & Transisi ---
signal request_change_scene(scene_path: String)
signal level_completed
