# lone — Project Context for AI Agents

Read this file first to get oriented before making changes. It describes what the
project is, how the game loop works, where things live, and the conventions to follow.

## What this is

`lone` is a small 2D arcade space shooter built with **Godot 4.7.1** (mobile renderer).
It is a new game built with idiomatic Godot nodes, prioritizing smooth, time-based
visuals and data-driven gameplay.

- Engine: Godot 4.7.1 (features `4.7`, `Mobile`)
- Entry scenes: `res://scenes/title.tscn` (default) → `res://scenes/main.tscn` (gameplay)
- Viewport: 1280 x 720 (16:9), stretch mode `canvas_items`, aspect `keep`. Playfield: 720x720 centered (unit = 40px).
- Window override 1280x720
- Everything is drawn from code; there are almost no editor-authored resources.

## How to run / verify

Godot binary used on this machine (adjust if different):

```sh
GODOT="$HOME/Downloads/Godot.app/Contents/MacOS/Godot"

# Run the game
"$GODOT" --path .

# Parse/type-check scripts
"$GODOT" --headless --check-only --script res://scripts/main.gd --path .
"$GODOT" --headless --check-only --script res://scripts/levels.gd --path .
"$GODOT" --headless --check-only --script res://scripts/paths.gd --path .

# Headless smoke test (loads gameplay scene, drives ticks, quits)
"$GODOT" --headless --path . res://_t3.tscn
```

`_t3.tscn` / `_t3.gd` is a throwaway smoke harness: instantiate `main.tscn`, call
`_on_tick()` manually, print state, then `get_tree().quit()`. `main.gd` auto-starts
level 1 via `start_level(INITIAL_LEVEL)` in `_ready()`.
Temporary `_*_check.gd` harnesses are created for verification and deleted afterward.

`level_editor.html` is a standalone browser editor for level/wave/ambient JSON;
`README.md` documents the motion paths. Check its inline JS with `node -e ...` after edits.

Do not commit unless explicitly asked.

## Controls

Input actions are defined in `project.godot` (`[input]`), not in code:

- Move: Arrow keys **or** WASD (`move_left` = Left/A, `move_right` = Right/D,
  `move_up` = Up/W, `move_down` = Down/S)
- Shot: **X** (`shot`) — each press fires a 3-shot burst spaced `HERO_SHOT_GAP_SEC = 0.1` s (`C.HERO_SHOT_BURST = 3`), driven by `_update_hero_burst(delta)` in `_process` and canceled on death/level clear.
- Debug HUD: **F2** (`debug_hud`) toggles the development-only HUD in gameplay; it does not pause/block the game. It is on by default during development.
- Title menu: Up/Down (`move_up`/`move_down`) moves the `> ... <` cursor; **Enter**
  (`start_pause`) or **X** (`shot`) activates the selected button. Options panel uses
  the same cursor/keys; `BACK` closes it.
- Enter / pause: **Enter** (`start_pause`) — toggles pause in action, advances
  level-complete / game-over screens (game-over returns to `title.tscn`)

Key events use `physical_keycode` (layout independent): A=65, D=68, W=87, S=83,
X=88, Enter=4194309, arrows 4194319..4194322.

## Scene trees

`scenes/title.tscn`:

```
Title (Node2D, script scripts/title.gd)
├─ Background (Node2D)
│  ├─ BG (ColorRect, black)
│  └─ Playfield (Node2D)
│     ├─ PlayBG (ColorRect, black)
│     └─ Stars (Starfield instance, script scripts/starfield.gd)
├─ SidePanels (CanvasLayer)     # black masks at x<280 and x>=1000
├─ HUD (CanvasLayer)
│  ├─ GameName (AnimatedSprite2D)
│  ├─ StartButton (Button), Copyr (Label)
│  └─ OptionsButton (Button), OptionsPanel/VBox/{Title (Label),MusicButton,FxButton,BackButton (Button)}
```

`scenes/main.tscn` (gameplay only):

```
Main (Node2D, script scripts/main.gd)
├─ Background (Node2D)
│  ├─ BG (ColorRect, black)
│  ├─ Playfield (Node2D)
│  │  ├─ PlayBG (ColorRect, black)
│  │  ├─ Stars (Starfield instance)  # pooled Sprite2D stars
│  │  ├─ Terrain (Sprite2D)          # scrolling map texture from data/maps.json
│  │  └─ Ambients (Node2D)           # runtime ambient Sprite2D objects
├─ World (Node2D)
│  ├─ Enemies (Node2D)               # runtime AnimatedSprite2D enemies
│  ├─ Powerups (Node2D)              # runtime AnimatedSprite2D powerups
│  ├─ PlayerShots (Node2D)           # runtime AnimatedSprite2D
│  ├─ EnemyShots (Node2D)            # runtime AnimatedSprite2D
│  ├─ Explosions (Node2D)            # runtime AnimatedSprite2D, self-freeing
│  └─ Hero (AnimatedSprite2D)        # the player ship
├─ SidePanels (CanvasLayer)
├─ HUD (CanvasLayer)
│  └─ Level, Kills, Power, Speed, Time, HitsTaken, CenterTop, CenterMid,
│     CenterBottom, PressEnter, Copyr (Label)
│     # Level/Kills/Power/Speed/Time/HitsTaken = debug HUD outside playfield
├─ TickTimer (Timer)                 # wait_time = 0.045
└─ TimeTimer (Timer)                 # wait_time = 0.5
```

Hero and GameName are `AnimatedSprite2D` scene nodes. Everything else animated
(enemies, both bullet types, explosions) is created at runtime as `AnimatedSprite2D`.
Stars, Terrain and ambient objects remain plain `Sprite2D`. Audio is via the
`/root/audio_manager` autoload, not scene nodes.

## Scripts

| File | Responsibility |
| --- | --- |
| `scripts/title.gd` | Title screen: logo, slow stars, Enter, options, `stop_bgm()` |
| `scripts/main.gd` | Gameplay: state machine, spawning, movement, collisions, rendering setup |
| `scripts/config.gd` | Global constants, limits, collision/random helpers (`C`) |
| `scripts/enemy_defs.gd` | Enemy def loader/cache (`E`), reads `data/enemies.json` |
| `data/enemies.json` | Enemy type definitions (texture, frames, size, hp, speed, class, path/routine, shot) |
| `scripts/levels.gd` | Level registry/loader/wave expander + spawn index (`L`), reads `data/levels.json` |
| `data/levels.json` | Manual registry of level files |
| `data/levels/` | Individual level definitions (`nivel1.json`, ...) |
| `scripts/powerup_defs.gd` | Powerup def loader/cache (`PW`), reads `data/powerups.json` |
| `data/powerups.json` | Powerup type definitions (texture, frames, size) |
| `scripts/paths.gd` | Path registry/builders returning `Array[Vector3]` (`P`) |
| `scripts/hit_tint.gd` | Reusable HP pulse tint (`HT`) for enemies |
| `scripts/map_defs.gd` | Map/terrain def loader/cache (`MAP`), reads `data/maps.json` |
| `data/maps.json` | Scrollable map definitions (tile_size, speed_px, folder, legend, rows of token arrays) |
| `scripts/sprite_anim.gd` | Shared `SpriteFrames`/`AnimatedSprite2D` builders (`SpriteAnim`) |
| `scripts/ui_styles.gd` | Shared label/flat menu button theming (`UIStyles`) |
| `scripts/starfield.gd` | Shared pooled starfield motion (`scenes/starfield.tscn`) |
| `scripts/projectiles.gd` | Player/enemy shot spawn, movement and free helpers |
| `scripts/powerups.gd` | Powerup spawn, movement and free helpers |
| `scripts/player_motion.gd` | Hero movement/banking helper (`PlayerMotion`) |
| `scripts/hero_bank.gdshader` | Shader for visual hero banking |
| `scripts/ambient_defs.gd` | Ambient def loader/cache (`A`), reads `data/ambient.json` |
| `data/ambient.json` | Ambient object definitions (texture, w/h, origin/target, path, speed) |
| `scripts/snake.gd` | Snake trail/group helpers (`Snake`) |
| `level_editor.html` | Standalone browser editor for level/wave/ambient JSON |
| `README.md` | Documentation of motion paths and wave syntax |

`main.gd` preloads `C`, `P`, `L`, `E`, `A`, `PW`, `HT`, `MAP`, `SpriteAnim`, `UIStyles`,
`Projectiles`, `Powerups`, `PlayerMotion`, `Snake`;
`title.gd` preloads `C`, `SpriteAnim`, `UIStyles`; `starfield.gd` preloads `C`.

## Two clocks: logic tick vs continuous motion

This is the most important architectural detail.

1. **Logic tick** — `_process` accumulates `delta` and fires `_on_tick()` every
   `LOGIC_TICK = 0.045` s. Drives screen state transitions, spawning, collisions,
   hit resolution, HUD, and level/game-over timing. `TimeTimer` fires every 0.5 s
   and advances `global_time` (except during action while paused).
2. **Continuous motion** — `_process(delta)` moves things in **pixels per second**:
   stars, terrain, hero, enemies, ambient objects, and both bullet types. This is independent of the
   tick, so movement is smooth.
3. **Sprite animation** — `AnimatedSprite2D` nodes animate on their own internal
   clock at `C.ANIM_FPS` (15 fps). There is no manual frame stepping anymore.

Movement uses px/s constants from `config.gd` (e.g. `PLAYER_SPEED_PX`, `SHOT_SPEED_PX`).
Enemy path sampling uses `PATH_SAMPLE_PX` spacing and enemies advance by `speed_px * delta`.

`_process` outline:

```gdscript
_update_debug_time(delta)
if pause: return
if screen == action: stars_node.step_motion(delta)
if screen == action:
    _update_ambients(delta)
    _update_terrain(delta)
    _update_enemy_shots(delta)
    _update_enemies(delta)
    _update_powerups(delta)
    _update_player_shots(delta)
    if not game_over:
        _update_hero(delta)
_tick_state_machine()
```

`title.gd._process(delta)` only calls `stars_node.step_motion(delta)`.

Pausing (`pause == true`) stops `_process` logic and `TimeTimer`. Because `AnimatedSprite2D`
keeps animating on its own, `_set_anim_paused()` sets `speed_scale` to 0/1 on every
`AnimatedSprite2D` found via `find_children()` when pause is toggled.

## Screens / state machine

`main.gd` starts gameplay in `_ready()` with `start_level(INITIAL_LEVEL)`
(`INITIAL_LEVEL = 1`, no save-manager dependency). `start_level(level)` resolves
through `L.resolve_level` and completion advances through `L.next_level`; it is
the seam for a future level selector.

`screen_name` holds one of: `action`, `gameOver`, `levelCompleted`.
`_on_tick` dispatches to `_action_screen`, `_game_over_screen`,
`_level_completed_screen`.

- **title** (`title.tscn`): animated logo, slow stars, `> start <` / `> options <`
  buttons with Up/Down cursor; Enter/X activates. Options panel uses the same
  cursor/keys for `MUSIC`, `FX`, `BACK`. Starting changes to `main.tscn`.
- **action**: begins with an integrated level-intro phase (`level_intro_active`):
  `_new_game()` builds level + spawn index on first tick, shows "LEVEL n / GET READY!"
  over active gameplay (debug TIME/HUD and level JSON spawns/maps run immediately
  from tick 0), and hides the banner after 3.0 s of `global_time` without resetting
  time (Enter does not pause during intro). Then: collisions, HUD, spawning, free/cleanup. Debug HUD (top-right,
  outside the playfield, F2 toggle) shows LEVEL, KILLS, POWER, SPEED and real
  TIME in seconds (starts when action begins, freezes on pause); `HitsTaken`
  shows `KILLED` (`hero_hits_taken`); no LIVES legend. `god_mode := true` keeps
  the hero visible on hit (`lives` stays 1). Hero has 1 life; on hit it explodes and is
  hidden, `lives` -> 0. When `global_time - mark_time == 5.0` after
  death -> `gameOver`. When `global_time > level.time` and no enemies remain ->
  `levelCompleted`. Enter toggles pause. Powerups collide with hero and update
  `hero_power`/`hero_energy`/`hero_speed` (speed scales hero movement).
- **gameOver**: shows text; Enter -> `title.tscn`.
- **levelCompleted**: shows kills/accuracy; Enter -> next registered level or
  `title.tscn` after the last one.

`global_time` step size is 0.5 s. `L.time_key(t) = round(t * 2)` converts a time to an
integer bucket used to look up spawns.

## Coordinate conventions

- Origin is top-left. All sprites keep `centered = false`; positions are top-left and
  collision rects use `(x, y, w, h)` directly.
- z-order (single 0-based axis, higher draws on top): stars/ambients/maps default `0` (wave `z` overrides), lasers `4`, hero and enemies (plus shots/powerups) `5`, explosions `10`, HUD via CanvasLayer. A wave with `z: 6` covers hero/enemies.
- `C.UNIT = 40` is the base gameplay unit. Hero is 80x72; enemies default to 40x40, but
  bosses can be much larger (e.g. 200x172 / 200x250). `C.HUD_MARGIN = 10` for playfield padding.
- `scale` (wave or def, positive uniform) multiplies an enemy/ambient's `w`, `h`,
  collision rect, explosion and sprite scale. Rotating ambient nodes set
  `node.offset = Vector2(-base_w / 2.0, -base_h / 2.0)` to pivot at their center.

## Enemies (data-driven)

`data/enemies.json` maps `type -> {texture, frames, w, h, hp, speed, class, path}`
plus optional `anim_fps`, and boss `routine`/`routines`.
`texture` is the filename only; `enemy_defs.gd` prepends `res://assets/images/`
(`E.texture_path`). `frames` = number of vertical slices in the PNG strip.
`E.get_def(type)` returns a deep copy. Enemy type keys are data-only: GDScript
must not hardcode any type name. Unknown types are warned once and skipped;
`enemy2.png` is only a texture filename, not a type key.

- `class`: `"creep"` (default) uses `path` with `loops`. `"boss"` plays `path`
  once as its entry, then cycles the paths in `routine`/`routines`/`rutines`
  from its current position.
- `rotation_mode`: optional. `"movement"` converts path direction into sprite rotation via `P.apply_movement_rotations`: right = -90°, down = 0°, left = +90°, up = 180°. Only `snake_head` uses it.

Registered types are defined in `data/enemies.json`; bosses use the same schema
(currently 32 types, including 6 bosses: `boss1`, `boss2`, `boss25`, `gorrion`,
`medusa`, `snake_head`). Large bosses (`gorrion` 200x172, `medusa` 200x250) are
why enemy hit explosions stay fixed at 40x40 and spawn at the shot impact point.
`snake_body` is the 40x40 creep segment of `snake_head`.

### Add a new enemy

1. Put a **vertical strip** PNG in `assets/images/` (frame width = texture width,
   frame height = texture height / frames).
2. Add an entry in `data/enemies.json`:
   ```json
   "enemyNew": {
     "class": "creep",
     "texture": "enemyNew.png",
     "frames": 3,
     "w": 40, "h": 40,
      "hp": 1, "speed": 6,
      "path": "top_down",
      "origin_x": -40, "origin_y": 40
    }
    ```
     Wave spawns take their origin from `origin_x`/`origin_y` on the enemy def
     (a wave can override these plus `target_x`/`target_y`).
    For a boss, use `"class": "boss"` with an entry `"path"` and `"routine": ["pathA", "pathB"]`.

3. Reference `"enemyNew"` from a wave in any registered file under `data/levels/` (see below).

No editor resource work is needed; `SpriteFrames` are built at runtime from the strip.

### Snake formation

A wave can spawn a head plus a trailing body using `formation`:

```json
{
  "at": 3,
  "type": "snake_head",
  "formation": {
    "kind": "snake",
    "body_type": "snake_body",
    "length": 6,
    "spacing": 40
  }
}
```

Level 1 uses this setup. The head follows `lawnmower_sweep_down` (entry path,
sampled at ~speed spacing): horizontal run to a border, down by `spacing`,
reverse, repeat until below the playfield, then the whole group is removed.
Bodies follow the recorded head trail at `slot * spacing`; destroying a body
compacts later slots and eases their follow distance to the new slot. Destroying
the head starts the boss death sequence for every remaining segment.

## Sprite / animation system

`main.gd` builds shared `SpriteFrames` once in `_load_assets`:

- `SpriteAnim.frames(tex, frames, fps = C.ANIM_FPS, loop = true)` creates the
  `"move"` animation and one `AtlasTexture` per vertical slice. It warns if
  `tex.height % frames != 0`. `frames == 1` uses the whole texture (boss).
- `SpriteAnim.node(sprite_frames, pos, z, size=Vector2.ZERO)` creates an
  `AnimatedSprite2D` (`play("move")`). When `size` is given it centers the node
  (pivot = `size/2`) so rotation stays visually centered; collisions still use
  top-left `x/y/w/h`.
- Shared per-type `SpriteFrames` live in `enemy_tex_cache` (enemies) and
  `sf_hero`/`sf_shot`/`sf_shot2`/`sf_explosion`; `title.gd` owns `sf_title`.
- `sf_explosion` is `loop = false`; `_spawn_explosion(pos, size)` scales the explosion
  node by `size / 40.0` and connects `animation_finished` to
  `_on_explosion_finished()`, which `queue_free()`s the node. Explosions are not stored
  in an array.

Sprite strips currently in use: `shipHero.png` (6 frames), `gamename.png` (3),
`explosion1.png` (5), `shot.png` (2), `shot2.png` (2), plus 23 enemy strips
listed in `data/enemies.json` and `jupiter.png` / `asteroid1.png` for ambients.
Several other images exist but are not wired yet (`enemy3`, `enemy5`, `enemy6`,
`boss22-24`, `asteroid2-4`, `blackhole`, `explosion0`).

## Levels

`data/levels.json` is a manual registry keyed by level number:
`{ "1": "nivel1.json", "2": "nivel2.json", "3": "nivel3.json", "22": "nivel22.json", "111": "nivel111.json" }`.
Values are filenames under `data/levels/` or explicit `res://` paths. Each registered file holds
`{ "time": 70, "music": "...", "waves": [...] }`. There is no directory
auto-discovery: to add a level, create its file and register it manually.

Each wave:

```json
{ "at": 5, "gap": 0.5, "count": 5, "type": "enemyNew", "loops": 2, "path": "optional_override" }
{ "at": 3, "type": "enemyNew", "lines": [{ "from": [100, 200], "to": [600, 200], "count": 6 }] }
```

- `at/gap/count` expand to spawns at `at + i*gap` (`count` default 1, `gap` default 0).
- Spawn origin comes from `origin_x`/`origin_y` on the enemy/ambient def; waves no longer define `origin`.
- `target` (optional): `[x, y]`. Without a `path` override, the enemy uses `quiet` at that position; with a `path` override (e.g. `"origin_to_target"`), it spawns at the enemy origin, travels the path to `target`, then runs `routine`/`quiet`.
- `targets`: `[[x, y], ...]` expands one spawn per target; `count` is ignored when present.
- `lines`: `[{ "from": [x,y], "to": [x,y], "count": n }, ...]` generates `n` targets interpolated from `from` to `to` (inclusive). Combined with `targets` in order. With `lines` (no `targets`/`target`), enemies stay in formation at those positions (`forced_path = "quiet"`).
- With `targets`/`lines`, `gap` applies across the final list and `wave_count` is the expanded total.
- Inside enemy/ambient `origin_x`/`origin_y`/`target_x`/`target_y` or wave `target`, each value accepts a number, `null` (type-based default), `rand`, `max`, `rand_half` (y), `mid`, or `[base, offset]`. `_wave_or_def()` gives the wave priority over the def.
- `mid` resolves to `max_x / 2.0` for `x` and `max_y / 2.0` for `y`, where `max_x = max(0, PLAY_W - w)` and `max_y = max(0, PLAY_H - h)` (not `PLAY_W/2` / `PLAY_H/2` directly).
- `scale` (optional, on wave or def): uniform multiplier `> 0` (invalid `<= 0` -> `1.0`) applied to enemy/ambient `w`, `h`, collision rect, explosion and sprite scale.
- Waves with `kind: "ambient"` spawn `Sprite2D` objects from `data/ambient.json` and additionally accept `rotation` (`-1` CCW, `0` none, `1` CW), `rotation_speed` (deg/s), `speed` (px/s, via `_wave_or_def()` so the wave overrides the def) and `z` (wave-only `z_index`, default `0`, so one ambient can be drawn above another); ambient `origin_x/y` and `target_x/y` use the same resolvers as enemies.
- `type` is a key from `data/enemies.json` (or `data/ambient.json` for ambient waves); `path` optionally overrides the def's path.
- `loops` = total path passes/repetitions (default 1); enemy is freed when passes complete.
- `powerup` (optional): `"speed"|"power"|"energy"`. When the last enemy in that wave is destroyed, that powerup spawns at its position.
- `shot`/`shoot_every` (optional): shot paths and seconds between firing events. `shoot_once` (optional, default `false`) limits each spawned enemy to one firing event.

`levels.gd` loads the registry, caches each raw level body, then expands it into
spawn dicts and groups them with `build_spawn_index` / `L.time_key(spawnAt)`.
`L.level_numbers()` returns registered numeric ids in order; `L.next_level(id)`
returns the next id or `0` after the last. Wave enemies carry
`wave_id/wave_count/powerup` for runtime drop tracking.

## Maps / terrain

`data/maps.json` is an object keyed by level number, like `"1"`. Each map has
`tile_size`, `speed_px`, `folder`, `legend` and `rows`.

- `rows` is an array of rows; each row is an array of string tokens, e.g.
  `["01", "vein", ".", "core"]`. Rows may have different lengths.
- `legend` maps each non-empty token to a PNG filename or `null`.
- Tokens `"", ".", "none", "null"` (case-insensitive) and tokens mapped to `null`
  in `legend` are transparent. `"."` does not need to be declared in `legend`.
- `map_w = max_cols * tile_size` where `max_cols` is the longest row length;
  `map_h = rows.size() * tile_size`.
- `map_defs.gd` caches map definitions and tile `Image`s, composites an RGBA8
  `Image` and returns an `ImageTexture` plus `size`, `speed_px` and `tile_size`.
- Unknown non-empty tokens or failed tile loads emit `push_warning` and leave that
  cell transparent; the rest of the map still builds.
- `main.gd` calls `_setup_terrain()` in `_new_game()`, scrolls `Terrain` with
  `_update_terrain(delta)` only in `action` and when `pause == false`, and clears
  it in `_clear_world()`.
- Map waves (`kind: "map"` / `"map": ...`) accept wave-only `z` (`z_index`,
  default `0`) propagated via `_expand_map_wave()` to `_spawn_map()`, so maps
  stack with stars and ambients (both default `0`) on the same Z axis.

## Paths

`paths.gd` returns `Array[Vector3]` where `Vector3(x, y, r_degrees)`;
`r = NAN` means "no rotation". `P.build_path(name, ctx)` looks the name up in
`path_registry()`. `ctx = {x, y, w, h, s, type}` (`s` = enemy speed).
`P.apply_movement_rotations(points, down_rotation)` is opt-in post-processing;
paths and enemies keep their existing rotations unless they request it.

Registry names: `right_curve_down_left`, `left_curve_up_right`, `quiet`, `top_down`,
`top_down_random`, `vertical_point`, `vertical_to_target`, `origin_to_target`,
`z_path`,
`lawnmower_sweep_down`, `go_back_mid`, `border_clock`,
`border_counter_clock`, `border_diamond`, `border_counter_diamond`,
`zigzag_down_right`, `zigzag_down_left`, `up_down_right`, `up_down_left`,
`up_down_right_short`, `up_down_left_short`, `angular_left`, `angular_right`,
`left_to_right`, `right_to_left`, `left_to_right_perpen`, `right_to_left_perpen`,
`left_to_right_loop`, `right_to_left_loop`, `small_circle`/`path_small_circle`, `small_circle_counter`/`path_small_circle_counter`. To add one, write a
`static func path_x(ctx) -> Array[Vector3]` and register it in `path_registry()`.

`right_curve_down_left` / `left_curve_up_right` are the train hairpins: a straight
run, a tangent semicircular 180° turn, then a straight return. They are sampled at
~`s` spacing along the whole path (`_train_hairpin` / `_append_straight`), so speed
stays constant through the turn. Geometry is tunable via `C.TRAIN_RUN` and
`C.TRAIN_TURN_RADIUS` (return lane offset = `2 * radius`).

`angular_left` / `angular_right` are 45° descents that reflect off the left/right
screen border with an equal, opposite angle, then continue to the bottom
(`_angular_bounce`, also sampled with `_append_straight`).

`vertical_point` moves vertically from the spawn `y` to `PLAY_H / 5.0`.
`vertical_to_target` keeps `target.x` and moves from the spawn `y` to `target.y`.
`origin_to_target` moves in a straight line from `origin` to `target`.
`z_path` draws a Z from `origin` to `target` (opposite corners): a horizontal run of `(|dx| + |dy|) / 2`, a 45° diagonal spanning `|dy|` vertically and horizontally back, then a matching horizontal run to `target`.
`lawnmower_sweep_down` runs horizontally to a border, drops by `step_down`
(the snake `spacing`), reverses, and repeats until below the playfield.
`go_back_mid` treats spawn `x` as the center and sweeps right/center/left/center.
`border_clock` / `border_counter_clock` traverse the rectangular playfield border
in opposite directions. `border_diamond` / `border_counter_diamond` are their
45° diagonal counterparts: a border-to-border loop that closes at the spawn point.

`up_down_*` paths oscillate horizontally with smooth parabolic arcs inside a vertical
band (`_sube_baja_horizontal`); `_short` variants limit amplitude to ~1/4 screen height.
`small_circle` travels from `origin` to `target`, then draws a counterclockwise circle of radius = body size (diameter = 2x body) starting up-right, returning to `target` with `r = NAN` (no body rotation). `small_circle_counter` mirrors it horizontally (clockwise, starting up-left). `larger_circle`/`larger_circle_counter` start at the bottom of the circumference (angle `PI/2`), rise up-right to the top point at the same `x`, descend left and close at the start, with radius `Vector2(PLAY_W/2, PLAY_H/2).length()` (playfield center to corner, so a center-started circle circumscribes the borders); `big_circle`/`big_circle_counter` use the same geometry with `/ 3.0` radius. All loop **only the circle segment** from `P.loop_segment_start()` (not back to `origin`): `P.is_infinite_loop_path` sets `loops = 0` by default unless a positive `loops` is specified; `_update_enemies` wraps `f` at `loop_start_f` for `loops <= 0` and, after `loops` complete circles, replaces the path with a stationary one at `target` so the enemy stays in place instead of being freed.
`left_to_right`/`right_to_left` cross diagonally to a random target Y;
`*_perpen` keep origin Y. `*_loop` do a straight run to mid-screen, a full upward
circular loop (diameter = half screen width), then continue to exit.

## Movement and lifetime details

- **Hero**: `_update_hero` moves at `PLAYER_SPEED_PX`, clamped by
  `C.top_limit/left_limit/right_limit/bottom_limit`. With `HERO_BANKING := true`,
  `PlayerMotion.update_bank()` drives the `hero_bank.gdshader` `bank_angle` uniform
  from horizontal input (`BANK_MAX = 0.55`, `BANK_RESPONSE = 4.0`,
  `PERSPECTIVE_STRENGTH = 0.3`); no node `rotation_degrees`/`scale` banking.
- **Enemies**: `_update_enemies` advances by `speed_px * delta` along sampled paths
  (`PATH_SAMPLE_PX` spacing), samples with `_sample_path` (linear position +
  `lerp_angle` rotation), sets `node.position`/`rotation_degrees`, then loops creeps
  while on screen. On each full path wrap it increments pass count; when
  `current_loop >= max(1, loops)` the creep is freed. Bosses switch from the entry
  `path` to `routine` paths instead of using `loops`.
- **Enemy shots:** driven by `shot` (string or array of shot-path names) on a time cooldown (`shoot_every` seconds, `delta`). `shot`/`shoot_every`/`shoot_once`/`shot_type`/`laser_duration`/`laser_rotation_speed` come from the enemy def in `data/enemies.json` and can be overridden per wave (`_wave_or_def()`). The cooldown starts when the enemy spawns, so the first shot happens after one full `shoot_every` interval rather than immediately. With `shoot_once: true`, each enemy fires one volley and then stops. Each shot resolves via `P.build_shot_path(...)` (e.g. `shot_path_to_hero`, `shot_path_double_down`, `shot_path_triple_down`, `shot_path_septuple_down`, `shot_path_octuple_radial`, `shot_path_quindecuple_radial`); paths may return multiple shots. If the enemy def or wave sets `"shot_type": "laser"` (or `shot` is `"laser_down"`/`"laser_top"`/`"laser_right"`/`"laser_left"`), the firing event calls `spawn_laser(origin, dir, "enemy", 1)` instead of creating bullets, anchored `C.LASER_ORIGIN_INSET_PX` (10px) inside the corresponding enemy edge toward its center (`_laser_origin_for()`) so the beam appears to emerge from within the body.
- **Player shots**: each press triggers a 3-shot burst (`C.HERO_SHOT_BURST = 3`) spaced `C.HERO_SHOT_GAP_SEC = 0.1` s via `_update_hero_burst(delta)` in `_process`; shots move up at `SHOT_SPEED_PX`, freed at `y < 0`.
- **Enemy shots**: spawn with a normalized direction toward the hero, move at
  `ENEMY_SHOT_SPEED_PX`, freed when far off-screen.
- **Collisions** (`_check_collisions`): enemy vs player shot (`kill_count++`, mark
  `hit` and store `e.hit_pos` = shot center), enemy vs hero (stores enemy center as
  `e.hit_pos`), enemy shot vs hero. `hits` accumulate until `hp`; creeps are freed
  on death with an explosion, while bosses stay visible for a 5 s sequence of
  20 random explosions before being freed. `hit_tint.gd` pulses red once hits reach
  half of `hp`, then doubles pulse speed when remaining `hp` is one fifth or less.
- **Explosions**: enemy hit/death explosions stay fixed at `C.ENEMY_SIZE` (`40x40`)
  and spawn centered on `e.hit_pos` (`hit_pos - Vector2(20, 20)` since explosions
  keep `centered = false`), so large bosses show the blast at the shot impact point
  instead of their corner. Boss death booms are 20 random `40x40` blasts within the
  boss rect; hero death uses `hero_size`.
- **Stars**: `scenes/starfield.tscn` / `scripts/starfield.gd` owns all star state
  and tuning: `speed` (default `DEFAULT_SPEED = 1`, set via `set_speed()` /
  `reset_speed()`), `intensity` (default `DEFAULT_INTENSITY = 0.10`, probability
  per cell, set via `set_intensity()`), `field_size` (passed to `setup(texture,
  size, density)`, default `Vector2(720, 720)`), `STAR_TEXTURE_PATH` (loaded by
  `setup()`), `SPEED_UNIT_PX = 30`, `cell_w = 10`, `line_spacing = 100`,
  `depth_levels = 8`, `depth_step = 10`. Row strings are generated adaptively
  across `field_size` (no fixed 720x720 pattern or screen-size constants in `C`);
  `step_motion(delta)` scrolls them at `speed * SPEED_UNIT_PX` px/s, spawns rows
  by distance and recycles pooled `Sprite2D`s at sub-pixel positions. Level
  `star_speed`/`star_intensity` event waves call `stars_node.set_speed()` /
  `stars_node.set_intensity()`; `star_speed` waves also accept wave-only `z`
  (default `0`) via `stars_node.set_z()` so stars can be stacked among ambient
  layers. `_new_game()` calls `stars_node.reset_speed()` / `reset_z()` and
  `start_level()` calls `stars_node.reset()`. Both title and main call `setup()` with the playfield
  size and `step_motion(delta)`.
- **Laser beam**: `spawn_laser(origin_pos, dir, owner_kind, damage, duration = 0.0, rotation_speed = 0.0, source = null)` creates a `Sprite2D` under `World/Lasers` (`z_index = 4`) using `res://assets/images/laser.png` (safe load with `push_warning` + procedural fallback). `dir` accepts a cardinal `Vector2` (`laser_down`, `laser_top`, `laser_right`, `laser_left`, `laser_spin_cw`) or a float `dir_y` (-1 up, 1 down); horizontal beams rotate ±90° with `node.offset = Vector2(-w/2, -len/2)` to pivot at their center while keeping `centered = false`. `_update_lasers(delta)` runs in `_process` only during `action` and `not pause`: `WARN` shows a thin blinking amber guide for `C.LASER_WARN_SEC` without damage, then `ACTIVE` grows at `C.LASER_EXTEND_PX_PER_SEC` up to `C.LASER_MAX_LEN_PX` for `C.LASER_ACTIVE_SEC` with bright `modulate`, and `_update_laser_damage()` in `_on_tick()` hits every `C.LASER_DAMAGE_EVERY_SEC` using `_laser_rect()` + `hit_pos`/`40x40` explosions (`hit_pos - Vector2(20, 20)`). `_clear_world()` clears `lasers` and `lasers_node`.
  - Continuous / rotating lasers: enemy defs and waves accept `laser_duration` (or `laserduration`) in seconds and `laser_rotation_speed` in deg/s (positive = clockwise from initial vertical up). With `laser_duration > 0`, the beam starts directly `ACTIVE` at full length, is never cut short by `C.LASER_ACTIVE_SEC` or off-screen rect checks, follows its source enemy via `source`, and ends when `active_age >= laser_duration` or the source enemy is freed (`e.removed`). `laser_spin_cw` defaults to 90 deg/s when `laser_rotation_speed` is omitted.
- **Ambient objects**: data-driven `Sprite2D` objects from `data/ambient.json`
  (`AmbientDefs`, `A`), spawned by level waves (`kind: "ambient"`) and moved by path
  at px/s. `rotation` (`-1`/`0`/`1`) + `rotation_speed` (deg/s) spin around the
  object center via `node.offset = Vector2(-base_w/2, -base_h/2)`; `scale` scales
  both texture and dimensions; `z` (wave-only, default `0`) sets `node.z_index`.
  `_clear_world()` / screen transitions clear `ambients_node` and `ambients`.

## Key constants (`config.gd`)

```
UNIT = 40        PLAY_W = 720       PLAY_H = 720
LOGIC_TICK = 0.045      ENEMY_SPEED_PX = 133   PLAYER_SPEED_PX = 178
SHOT_SPEED_PX = 444    ENEMY_SHOT_SPEED_PX = 222 ENEMY_SIZE = 40
HERO_W = 80  HERO_H = 72  ANIM_FPS = 15
POWERUP_SPEED_PX = 67    PATH_SAMPLE_PX = 4    SHOT_SIZE = 10
LASER_WARN_SEC = 0.55    LASER_EXTEND_PX_PER_SEC = 2200   LASER_ACTIVE_SEC = 0.9
LASER_WIDTH_PX = 24      LASER_MAX_LEN_PX = 720   LASER_DAMAGE_EVERY_SEC = 0.12
LASER_ORIGIN_INSET_PX = 10
```

Helpers: `rects_collide`, `top_limit`, `right_limit`, `bottom_limit`, `left_limit`,
`randi_limit`.

## Gotchas / conventions

- `AnimatedSprite2D` is **not** a `Sprite2D`. Use `AnimatedSprite2D` (or `Node2D`) for
  typed variables that point at animated nodes; a `Sprite2D` annotation will fail at
  runtime.
- Keep `centered = false`; collisions and spawn positions assume top-left.
- Motion belongs in `_process` in px/s; spawning/collisions/state changes belong in
  `_on_tick`. Don't reintroduce manual frame stepping.
- Shared `SpriteFrames` resources are safe to reuse across instances.
- Deleting nodes that are still referenced in `shots`/`enemys`/`enemy_shots`
  arrays requires removing the matching dict entry (see `_free_*` helpers).
- `_clear_world()` frees all runtime nodes, clears the arrays and clears the terrain texture/state (restart/level switch).
- Explosions keep `centered = false`: pass `hit_pos - Vector2(C.ENEMY_SIZE / 2.0, C.ENEMY_SIZE / 2.0)` to center a fixed `40x40` blast on a shot impact; always `e.erase("hit_pos")` after consuming it.
- `.godot/` is generated; ignore it. Stray `.DS_Store` files exist and are noise.
- No tests framework; verify with `--check-only` and headless harness scenes.

## Fast file map

- Title scene: `scenes/title.tscn` / `scripts/title.gd`
- Gameplay: `scripts/main.gd` / `scenes/main.tscn`
- Shared sprite builders: `scripts/sprite_anim.gd`
- Shared UI styles: `scripts/ui_styles.gd`
- Shared starfield: `scenes/starfield.tscn` / `scripts/starfield.gd`
- Projectiles/powerups/hero: `scripts/projectiles.gd`, `scripts/powerups.gd`, `scripts/player_motion.gd`, `scripts/hero_bank.gdshader`
- Snake trail/group helpers: `scripts/snake.gd`
- Ambient objects: `scripts/ambient_defs.gd` / `data/ambient.json`
- Level editor: `level_editor.html`
- Motion path docs: `README.md`
- Tunables & math helpers: `scripts/config.gd`
- Enemy catalog: `scripts/enemy_defs.gd`
- Waves/levels: `scripts/levels.gd`, `data/levels.json`, `data/levels/`
- Motion paths: `scripts/paths.gd`
- Hit tint: `scripts/hit_tint.gd`
- Map loader: `scripts/map_defs.gd` / `data/maps.json`
- Smoke harness: `_t3.gd` / `_t3.tscn`
- Art: `assets/images/` (vertical strips), Fonts: `assets/fonts/`,
  Audio: `assets/sounds/`
