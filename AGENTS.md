# AGENTS.md — I Was Teleported Into an AI Generated World as An Artist

Project root for **Gamevidia 2026** (`I Was Teleported Into an AI Generated World as An Artist`), a 2D game built with **Godot 4.7** (GDScript, `gl_compatibility` renderer) targeting **WebGL (itch.io)** and **Windows**.

## Project & Team Context

- **Engine**: Godot 4.7 (`4.7.2` configured in `.vscode/settings.json`), `gl_compatibility` renderer, `1280x720` viewport (`canvas_items` / `keep`).
- **Main Scene**: `res://src/levels/main.tscn`
- **Global Autoload**: `EventBus` (`res://src/core/event_bus.gd`)
- **Export Targets**: WebGL (itch.io, single-threaded — `variant/thread_support=false`) and Windows Desktop (`export_presets.cfg`).
- **Team Division (Respect Ownership to Avoid Merge Conflicts)**:
  - **Dev 1 (Izzat) — Core Gameplay**: WASD spacewave movement, toggle target (`E`), pattern recognition (`horizontal`, `vertical`, `lightning`, `love`), turn-based phase manager, Mob & Boss logic.
  - **Dev 2 (Satya) — Systems & Presentation**: Systems, UI/HUD, Parallax Background, Audio Manager, Art Integration, and WebGL/Windows Export.

## Strict Godot 4.x Rules (MANDATORY)

### 1. Godot 4 Syntax Only
Always use modern **Godot 4.x GDScript syntax**. Legacy Godot 3.x syntax is strictly forbidden:

| Forbidden (Godot 3.x) | Required (Godot 4.x) |
| --- | --- |
| `export var speed = 200` | `@export var speed: float = 200.0` |
| `onready var sprite = $Sprite` | `@onready var sprite: Sprite2D = $Sprite2D` |
| `yield(get_tree().create_timer(1.0), "timeout")` | `await get_tree().create_timer(1.0).timeout` |
| `obj.connect("sig", self, "_on_sig")` | `obj.sig.connect(_on_sig)` |
| `emit_signal("sig", arg)` | `sig.emit(arg)` |
| `KinematicBody2D`, `Sprite`, `Tween` node | `CharacterBody2D`, `Sprite2D`, `create_tween()` |

- Use `StringName` literals (`&"horizontal"`) when emitting or comparing signal identifiers (`spell_type`, `sfx_name`).
- Use `_physics_process(delta: float) -> void` for physics/movement updates and guard deferred or async `await` continuations if the owning node could be freed.

### 2. Strict Static Typing Everywhere
**Every** variable, constant, function parameter, and function return type in GDScript **MUST** have an explicit static type annotation:

- Variables & constants:
  ```gdscript
  const MAX_ULT_POINTS: int = 100
  @export var move_speed: float = 320.0
  @onready var health_bar: ProgressBar = $HealthBar
  var current_hp: int = 100
  var active_enemies: Array[Node2D] = []
  ```
- Functions (always specify return type, including `-> void`):
  ```gdscript
  func apply_damage(amount: int, target: Node2D) -> void:
      pass

  func is_ult_ready(points: int, max_points: int) -> bool:
      return points >= max_points
  ```
- Loop variables & local variables: always declare explicit types (avoid untyped `var x = ...` or untyped `Array` / `Variant` unless unavoidable and explicitly documented).

### 3. NEVER Edit `.tscn` or `.tres` Files Directly
- **DO NOT** create, modify, or hand-edit `.tscn` (scene) or `.tres` (resource) text files directly.
- All scene hierarchy, node properties, theme resources, and animation tracks must be authored/edited through the **Godot Editor** to avoid corrupting UIDs, sub-resource IDs, or causing scene merge conflicts between Dev 1 and Dev 2.
- Focus code work strictly on **`.gd` scripts** under `src/` and decouple systems through **`EventBus`** (`res://src/core/event_bus.gd`).
- Preserve existing scene paths, resource paths, and tracked `.uid` / `.import` sidecar files.

## Cross-System Communication (`EventBus`)

Systems owned by Dev 1 and Dev 2 must never hard-reference each other's internal scene trees. Communicate exclusively through the `EventBus` autoload contract in `src/core/event_bus.gd`:

- `phase_changed(is_player_turn: bool)`
- `spell_casted(spell_type: StringName)` — values: `&"horizontal"`, `&"vertical"`, `&"lightning"`, `&"love"`
- `spell_canceled_by_boss()`
- `target_switched(enemy_node: Node2D)`
- `player_hp_changed(current_hp: int, max_hp: int)`
- `ult_bar_changed(current_points: int, max_points: int)`
- `enemy_defeated(enemy_node: Node2D)`
- `stage_cleared()`
- `game_over()`
- `play_sfx(sfx_name: StringName)`

Inspect `src/core/event_bus.gd` before proposing any new shared signal; keep component-internal signals local to their owning node/scene.

## Assets, Exports & Verification

- **WebGL Compatibility**: Keep all rendering compatible with `gl_compatibility` and single-threaded Web exports (avoid `Thread`-dependent logic and desktop-only shaders).
- **Binary Assets & Git LFS**: Images (`*.png`, `*.jpg`), audio (`*.wav`, `*.ogg`, `*.mp3`), and fonts (`*.ttf`, `*.otf`) are tracked via Git LFS in `.gitattributes`. Record third-party asset attributions in `CREDITS.md`.
- **Ignored Outputs**: Never commit export artifacts (`build/`, `dist/`) or engine cache (`.godot/`).
- **Debug Scenes & Tooling**: Dev-only sandboxes live in `src/debug/` and are committed so the team can open them directly. They are also generated by the `tools/build_*.gd` scripts — rerun a generator after changing a sandbox, do not hand-edit the output. Both paths are excluded from shipping builds (`exclude_filter="src/debug/*,tools/*"` in `export_presets.cfg`). Shipping scenes MUST NOT reference anything under `src/debug/`.
- **Validation**: After editing `.gd` files, run Godot headlessly (`--headless`) to check script compilation and verify there are no parser/runtime errors before committing.
