# Release Presentation Package — Gamevidia 2026

**Game Title:** *I Was Teleported Into an AI Generated World as An Artist*

**Competition:** Gamevidia 2026 (Arkavidia 11.0)

**Target Platforms:** Windows (x86_64) & WebGL (single-threaded HTML5 on itch.io)

**Design Resolution:** 1280×720 (`canvas_items` / `keep`, GL Compatibility)

**Compliance Statement:** Zero AI-generated visual or audio assets are included in this release package. All shipping and release graphics are strictly human-authored team artwork (non-generative lossless/bicubic framing and scaling only). The human-authored third-party sound effects and background music are licensed as listed in Section 5. Both earlier temporary scripted composites have been resolved: `assets/sprites/ui/game_icon.png` was replaced with Quinta's dedicated human-authored square Kuroneko icon (`RA-01`), and the obsolete `docs/release/assets/main_menu_promo_1280x720.png` composite was removed (`RA-02`).

---

## 1. Release Graphics Inventory

All `.png` files are tracked via Git LFS. `docs/release/.gdignore` keeps promotional itch.io graphics out of exported Godot `.pck` game builds while `assets/sprites/ui/game_icon.png` is imported cleanly by Godot for optional `application/config/icon` assignment.

| Asset | Path | Dimensions | Purpose | Status & Source Team Artwork (Figma `1wdxDVaUARFfnFLKqxwKqh`) |
|---|---|---|---|---|
| itch.io Cover | `docs/release/assets/itch_cover_630x500.png` | 630×500 RGBA | itch.io catalog cover thumbnail | **Final human-authored artwork** (`Additional > Cover` `120:9`, node `120:8` `Untitled87_20261205175833 1`, native `1260×1000` scaled `0.5×` with zero cropping; **individual creator attribution pending owner confirmation**) |
| itch.io Banner | `docs/release/assets/itch_banner_960x240.png` | 960×240 RGBA | itch.io page header banner | **Final human-authored composition** (`Additional > Banner` `118:4`, nodes `118:7` landscape + `120:18` Akbar white-outlined title lockup, native `2472×618` scaled cleanly `4:1` with zero artwork cropping; **individual landscape creator attribution pending owner confirmation**) |
| Standalone Logo | `docs/release/assets/game_logo.png` | 996×298 RGBA | Transparent title logo for press/store overlays | **Final human-authored vector export** — Akbar (`Main Menu` `30:55`, soft-glow variant, exact lossless copy of `title_logo.png`). *(New white-outlined banner title variant `120:18` also exported at `1386×370` RGBA to local `release-assets/itchio/` for manual upload choice.)* |
| Game Icon | `assets/sprites/ui/game_icon.png` | 512×512 RGBA | Windows/Web app icon & favicon (`project.godot` `config/icon`, `html/export_icon=true`) | **Final human-authored artwork — Quinta** (`Moodboard 0:1` → `Additional 118:3` → `Logo 164:233`, node `164:232` `Untitled89_20261206152024 1`, Kuroneko head on transparent background, exact `164:233` `1334×1334` square framing scaled to `512×512` RGBA, preserving `uid://olf54irvxhf4`; resolves `RA-01`) |

---

## 2. Draft itch.io Page Copy

### Short Tagline
> Wield a giant paintbrush, dodge in real time, and draw freehand spells with your mouse to fight back against an AI-generated world!

### Game Description
Trapped inside a synthetic world overrun by corrupted constructs, an artist fights back with the only weapon that matters: real human brushstrokes.

**I Was Teleported Into an AI Generated World as An Artist** is a fast-paced 2D real-time action game built in Godot 4 for **Gamevidia 2026 (Arkavidia 11.0)**. Move freely across a hand-painted battlefield, lock onto nearby threats, and sketch magical spell shapes directly on screen with your mouse while dodging enemy attacks in real time.

### Highlights
- **Freehand Mouse Spell-Drawing Combat:** Sketch horizontal slashes, vertical cleaves, healing heart outlines, and continuous 3-segment lightning ultimates directly on the canvas.
- **Real-Time Arena Movement & Lock-On:** Keep moving and drawing while enemies pursue and telegraph attacks independently.
- **Hand-Painted Team Visuals:** Original character art, daytime painted battlefield, drifting clouds, and brushstroke UI crafted by our team artists.
- **Playable in Browser & Desktop:** Lightweight single-threaded WebGL build plus Windows desktop export.

---

## 3. Controls & Spell Patterns Summary (Accurate to Implemented Mechanics)

| Action | Input | Notes |
|---|---|---|
| Move | `W` `A` `S` `D` | Smooth 8-directional arena movement |
| Switch Lock-On Target | `E` | Cycles locked-on enemy target within range |
| Draw & Cast Spell | Hold **Left Mouse Button** + Drag | Release to classify stroke and cast |
| Open / Close Controls Guide | `H` | Opens or closes the modal Controls Guide (pauses combat while open; collapsed by default) |
| Pause / Resume | `Esc` or Top-Right **Pause** Button | Opens Pause overlay (`Resume` / `Main Menu`; Indonesian: `Lanjutkan` / `Menu Utama`) |
| Advance / Skip Dialogue | `Left Click` / `Space` (advance), `Esc` (skip) | Fresh press and release advances or skips the current dialogue sequence |
| Skip Outcome Intro | `Esc` | Fresh Escape press skips Victory (`6.30s`) or Defeat (`3.20s`) intro animation (Victory still plays Ending dialogue before the final easel) |
| Dismiss Tutorial | `T` | Dismisses the optional first-run onboarding tutorial and releases combat safety immediately |

### Implemented Spell Gestures & Combat Progression
1. **Horizontal Stroke (`—`)** — Horizontal slash attack (`24` damage, awards `+15 POWER` on confirmed hit).
2. **Vertical Stroke (`|`)** — Vertical cleave attack (`30` damage, awards `+15 POWER` on confirmed hit).
3. **Continuous 3-Segment Zigzag (`⚡`)** — One continuous 3-segment zigzag (valid starting top-to-bottom or bottom-to-top) — Lightning ultimate spell (`90` damage, spends full `100 POWER`, grants `0 POWER`).
4. **Heart Outline (`♡`)** — Nearly closed heart outline starting and ending at its upper inward notch — Love healing spell (heals up to `35` HP, spends `25 POWER`, grants `0 POWER`).

The single stage progresses through **3 escalating normal waves** (`2`, `3`, and `4` Robot/Strawberry scouts at `60`, `75`, and `90` HP) followed by the **Final Boss (`Suited`, `180` HP)**. On a fresh Start, the Opening dialogue and a safe interactive onboarding lesson precede live aggression (safe practice also ends automatically if Wave 1 clears early); Restart enters live combat directly. Each confirmed Horizontal or Vertical basic hit that deals positive damage awards **`+15 POWER`** once (including boss hits and lethal hits), up to the `100 POWER` maximum. Kills themselves, Lightning, Love, and rejected casts award `0 POWER`. POWER carries across waves and resets on restart. Horizontal and vertical attacks require no POWER and can finish normal enemies or the boss at `0 POWER`.

---

## 4. Real Gameplay Screenshot Capture Checklist

> **Policy:** Do **NOT** publish mocked, composited, or fake gameplay screenshots. Capture all 5 shots below at native `1280×720` directly from the final integrated playable build once gameplay integration finishes.

- [ ] **Shot 1 — Main Menu (`1280×720`):** Live title screen showing artist background, character key art, title logo, and Start button hover highlight.
- [ ] **Shot 2 — Active Spell Drawing (`1280×720`):** Mid-combat frame showing the player moving, a live mouse spell trail being drawn, HP hearts, Ultimate gauge, Target indicator, and Controls Guide cleanly readable without overlap.
- [ ] **Shot 3 — Combat Impact & Floating Numbers (`1280×720`):** Active spell slash or lightning effect hitting an enemy/boss with hit flash and floating damage number visible.
- [ ] **Shot 4 — Ultimate Ready State (`1280×720`):** Full Ultimate gauge with ready emblem glowing, Player & Mascot in Ultimate Ready poses, and live arena action.
- [ ] **Shot 5 — Pause Overlay or Outcome Screen (`1280×720`):** Clean Pause menu overlay or Victory screen with readable options.

---

## 5. Complete Attribution & License Manifest (Ready for `CREDITS.md` & itch.io)

### A. Original Team Artwork (Gamevidia 2026)
- **Ivy (Environment & Background Art, Original Team Artwork, Figma `1wdxDVaUARFfnFLKqxwKqh`):**
  - `assets/sprites/ui/main_menu_bg.png` — Ivy's final `game menu background (1).png` delivery, scaled to 1280×720. The layered source stays with the artist.
  - `assets/sprites/backgrounds/daytime_bg.png`
  - `assets/sprites/backgrounds/daytime_clouds.png`
- **Akbar (UI, Logo, HUD & Pause Graphics, Original Team Artwork, Figma `1wdxDVaUARFfnFLKqxwKqh`):**
  - `assets/sprites/ui/title_logo.png`
  - `assets/sprites/ui/menu_button_highlight.png`
  - `assets/sprites/ui/hud/heart_full.png`
  - `assets/sprites/ui/hud/heart_empty.png`
  - `assets/sprites/ui/hud/ult_gauge_bg.png`
  - `assets/sprites/ui/hud/ult_gauge_fill.png`
  - `assets/sprites/ui/hud/ult_ready_icon.png` (`Stage UI > Full Gauge` `82:224` → `190:1848`, Lightning emblem)
  - `assets/sprites/ui/hud/moveset_button_open.png`, `assets/sprites/ui/hud/moveset_button_close.png` (`Stage UI > Default` `190:1856`, `Moveset - Expanded` `190:1906` & `190:1912`)
  - `assets/sprites/ui/pause/pause_button.png`
  - `assets/sprites/ui/pause/pause_menu_highlight.png`
  - `assets/sprites/ui/settings/settings_bg.png`, `back_button.png`, `slider_track.png`, `slider_fill.png`, `slider_knob.png`, `dropdown_arrow.png` (`Settings Page 29:10` → `174:1759` / `174:1760`)
- **Quinta (Character, Mascot & Enemy Art, Original Team Artwork, Figma `1wdxDVaUARFfnFLKqxwKqh`):**
  - `assets/sprites/ui/main_menu_character.png`
  - `assets/sprites/player/player_idle.png`
  - `assets/sprites/player/player_attack.png`
  - `assets/sprites/player/player_attack_horizontal.png`
  - `assets/sprites/player/player_attack_lightning.png`
  - `assets/sprites/player/player_ult_ready.png`
  - `assets/sprites/player/player_pose_vertical_clean.png`
  - `assets/sprites/player/player_pose_horizontal_clean.png`
  - `assets/sprites/player/player_pose_lightning_clean.png`
  - `assets/sprites/player/player_pose_joy_clean.png`
  - `assets/sprites/mascot/mascot_idle.png`
  - `assets/sprites/mascot/mascot_ult_ready.png`
  - `assets/sprites/mascot/mascot_canvas_pad.png`
  - `assets/sprites/ui/outcome_player_victory.png` (Figma `105:26`, deterministic high-res crop for Victory outcome animation)
  - `assets/sprites/ui/outcome_mascot_victory.png` (Figma `56:8`, native 1:1 lossless crop for Victory outcome animation)
  - `assets/sprites/ui/outcome_easel.png` (Original human-authored delivery `Untitled88_20261205223204.png`, transparent-margin trimmed & proportionally scaled `768×1436` for Victory & Defeat outcome screens)
  - `assets/sprites/ui/game_icon.png` (Figma `Moodboard 0:1` → `Additional 118:3` → `Logo 164:233`, node `164:232` `Untitled89_20261206152024 1`, Kuroneko head square icon on transparent background, `512×512` RGBA)
  - `assets/sprites/ui/spells/spell_diagram_horizontal.png`, `spell_diagram_vertical.png`, `spell_diagram_lightning.png`, `spell_diagram_heart.png` (Figma `Moodboard 0:1` → `Additional 118:3` `153:224`/`153:223`/`153:225`/`153:222`, mirrored on `Stage UI 29:9` `148:219`/`148:218`/`148:220`/`148:217` and `Dialogue - Tutorial 150:487`, original `2048×2048` transparent ibisPaint brushstrokes downscaled proportionally to `256×256` RGBA)
  - `assets/sprites/enemies/robot_pose_1.png`, `robot_pose_2.png`, `robot_silhouette_1.png`, `robot_silhouette_2.png`
  - `assets/sprites/enemies/strawberry_pose_1.png`, `strawberry_pose_2.png`, `strawberry_silhouette_1.png`, `strawberry_silhouette_2.png`
  - `assets/sprites/enemies/suited_pose_1.png`, `suited_pose_2.png`, `suited_silhouette_1.png`, `suited_silhouette_2.png`

  The enemy poses come from *Mobs Sprite* (`56:11`). [CREDITS.md](../../CREDITS.md) records the node IDs.
- **Final Human-Authored Promotional Assets (`ASSET-10`, Figma `1wdxDVaUARFfnFLKqxwKqh` → `Moodboard 0:1` → `Additional 118:3`):**
  - `docs/release/assets/itch_cover_630x500.png` — Final human-authored cover illustration (`120:8` `Untitled87_20261205175833 1`, native `1260×1000` downscaled `0.5×` with zero cropping). Confirmed human-authored Gamevidia 2026 team artwork; **individual creator attribution remains pending owner confirmation** (do not invent or infer a single name).
  - `docs/release/assets/itch_banner_960x240.png` — Final human-authored banner composition (`118:4`: landscape `118:7` `Untitled84_20261205145846 2` + Akbar white-outlined title lockup `120:18`, native `2472×618` downscaled `4:1` with zero artwork cropping). Title lockup by Akbar; **individual creator attribution for landscape `Untitled84_20261205145846` remains pending owner confirmation**.
  - `docs/release/assets/game_logo.png` — Akbar (`Main Menu` `30:55`, lossless copy of `title_logo.png`). New white-outlined title variant (`120:18`) exported alongside it to local `D:\Project\gamevidia\release-assets\itchio\game_logo_outlined_1386x370.png`.
  - *(Removed obsolete composite `docs/release/assets/main_menu_promo_1280x720.png` to resolve `RA-02`; use real `1280×720` live captures per Section 4 for promotional screenshots.)*

### B. Third-Party Audio Assets (Human-Authored — CC BY 4.0 / CC BY 3.0 BGM & CC0 1.0 SFX)

> Background music uses two human-authored tracks under Creative Commons Attribution licenses (obsolete fallback tracks removed). All 13 sound effects below remain unmodified original `.ogg` Vorbis files under **CC0 1.0 Universal (Public Domain Dedication)** (`https://creativecommons.org/publicdomain/zero/1.0/`).

| Audio ID | Repo Path | Original Asset Title & Source File | Creator | Source URL | License | Modifications |
|---|---|---|---|---|---|---|
| `main_menu_bgm` | `assets/audio/music/main_menu_bgm.ogg` | *Adventure* (`Adventure.mp3`) | Alexander Nakarada (`https://creatorchords.com`) | `https://creatorchords.com/music/adventure/` | CC BY 4.0 (`https://creativecommons.org/licenses/by/4.0/`) | Converted MP3 to Ogg Vorbis (44.1 kHz stereo), trimmed leading/trailing silence with edge fades for looping, uniform `-1.4 dB` loudness leveling (`-18.1 LUFS`) |
| `gameplay_bgm` | `assets/audio/music/gameplay_bgm.ogg` | *River Dance* (`River Dance - Folk Fantasy Music.mp3`) | Keys of Moon (`https://www.youtube.com/c/keysofmoonmusic`) | `https://www.youtube.com/c/keysofmoonmusic` (promoted by BreakingCopyright: `https://breakingcopyright.com`) | CC BY 3.0 (`https://creativecommons.org/licenses/by/3.0/`) | Converted MP3 to Ogg Vorbis (44.1 kHz stereo), stripped embedded cover metadata, trimmed leading/trailing silence with edge fades for looping, uniform `-5.5 dB` loudness leveling (`-18.1 LUFS`) |
| `ui_click` | `assets/audio/sfx/ui_click.ogg` | *Interface Sounds* (`Audio/select_002.ogg`) | Kenney (`www.kenney.nl`) | `https://opengameart.org/content/interface-sounds` | CC0 1.0 | None |
| `target_switch` | `assets/audio/sfx/target_switch.ogg` | *Interface Sounds* (`Audio/pluck_001.ogg`) | Kenney (`www.kenney.nl`) | `https://opengameart.org/content/interface-sounds` | CC0 1.0 | None |
| `invalid_gesture` | `assets/audio/sfx/invalid_gesture.ogg` | *Interface Sounds* (`Audio/error_004.ogg`) | Kenney (`www.kenney.nl`) | `https://opengameart.org/content/interface-sounds` | CC0 1.0 | None |
| `ult_ready` | `assets/audio/sfx/ult_ready.ogg` | *Interface Sounds* (`Audio/confirmation_002.ogg`) | Kenney (`www.kenney.nl`) | `https://opengameart.org/content/interface-sounds` | CC0 1.0 | None |
| `spell_cast` | `assets/audio/sfx/spell_cast.ogg` | *80 CC0 RPG SFX* (`spell_02.ogg`) | rubberduck | `https://opengameart.org/content/80-cc0-rpg-sfx` | CC0 1.0 | None |
| `attack_impact` | `assets/audio/sfx/attack_impact.ogg` | *80 CC0 RPG SFX* (`blade_01.ogg`) | rubberduck | `https://opengameart.org/content/80-cc0-rpg-sfx` | CC0 1.0 | None |
| `enemy_hit` | `assets/audio/sfx/enemy_hit.ogg` | *80 CC0 RPG SFX* (`creature_hurt_01.ogg`) | rubberduck | `https://opengameart.org/content/80-cc0-rpg-sfx` | CC0 1.0 | None |
| `player_hit` | `assets/audio/sfx/player_hit.ogg` | *80 CC0 RPG SFX* (`wood_02.ogg`) | rubberduck | `https://opengameart.org/content/80-cc0-rpg-sfx` | CC0 1.0 | None |
| `heal` | `assets/audio/sfx/heal.ogg` | *Magic Spell SFX* (`magical_2.ogg`) | JaggedStone | `https://opengameart.org/content/magic-spell-sfx` | CC0 1.0 | None |
| `ultimate_attack` | `assets/audio/sfx/ultimate_attack.ogg` | *80 CC0 RPG SFX* (`spell_fire_01.ogg`) | rubberduck | `https://opengameart.org/content/80-cc0-rpg-sfx` | CC0 1.0 | None |
| `enemy_defeat` | `assets/audio/sfx/enemy_defeat.ogg` | *80 CC0 RPG SFX* (`creature_die_01.ogg`) | rubberduck | `https://opengameart.org/content/80-cc0-rpg-sfx` | CC0 1.0 | None |
| `victory` | `assets/audio/sfx/victory.ogg` | *Win Jingle* (`winfretless_0.ogg`) | Fupi | `https://opengameart.org/content/win-jingle` | CC0 1.0 | None |
| `game_over` | `assets/audio/sfx/game_over.ogg` | *Game over short jingle* (`Game over jingle_0.ogg`) | Kosmo The Cat | `https://opengameart.org/content/game-over-short-jingle` | CC0 1.0 | None |
