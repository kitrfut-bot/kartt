# Breakline · Port 08

A landscape, offline 4v4 squad FPS for Godot 4.7.2. The original archive in the parent
directory is a reference snapshot. This directory is the playable, editable game.

## Run

1. Godot 4.7.2 -> Project Manager -> **Import** -> select `project.godot`.
2. Press **F5**. Choose **Play** in the lobby or **Settings** to adjust the device profile.
   The same settings are available while paused. Changes take effect immediately and are
   stored locally in `user://breakline.cfg` when you leave Settings.

### Graphics and sound

- **Low** renders the 3D scene at 65% per axis and removes dynamic shadows, fog and secondary scenery.
- **Medium**, the mobile and browser default, uses 82% resolution and short-range shadows.
- **High** uses full resolution, more detail and 2× MSAA.
- **Ultra HDR** adds ACES tone mapping, color adjustments, longer shadows and richer effects.
  The Compatibility renderer outputs SDR, not an HDR display signal.
- **Extreme** adds four shadow splits, 4× MSAA and the largest effects budget.
- Frame caps are 30, 60, 90 or 120 FPS, not performance guarantees. Use a lower cap or preset
  if the device heats up. The interface stays at display resolution on all tiers.
- Music, game effects and harbor ambience have separate controls. The speaker icon in the
  lobby mutes the whole mix. Camera shake, look sensitivity and field of view are adjustable.


## How a match works

- **Buy phase (20 s):** everyone is frozen at their spawn. Spend coins on one primary weapon and armor.
  You always keep the free pistol. Press **READY** to start early.
- **Live phase (100 s):** eliminate the other squad. If the clock runs out, the squad with more total
  health wins. A round that ends level in health is a draw (nobody scores).
- **Coins:** start with 1000. Kills pay 200 (+50 for a headshot). Each round pays 1100 for a win or
  700 for a loss. Coins carry over; weapons and armor do not, so you buy again every round.
- **Dead?** You spectate a living teammate until the round ends.
- **Victory/defeat** screen at 4 round wins, with Play Again and Main Menu.

| Item | Price | Notes |
|---|---|---|
| AK-47 | 900 | Primary |
| UMP | 450 | Primary |
| AWM | 1200 | Primary |
| Pistol | free | Included sidearm |
| Armor | 350 | absorbs half of damage until 50 points are gone |

Round 1 coins (1000) buy an AK-47, or a UMP plus armor. All four items have original game art and use fictional gameplay values.

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move / look | WASD / mouse | Left stick / right stick |
| Jump | Space | A |
| Sprint | Shift (forward only; not while aiming or firing) | Left stick click |
| Fire | Left mouse | Right trigger |
| Aim down sights | Right mouse | Left trigger |
| Reload | R | X |
| Switch weapon | 1, 2, mouse wheel | Bumpers |
| Buy menu (buy phase) | B | Y |
| Pause | Esc | Start |
| Debug overlay (FPS, every bot's AI state) | F3 | (none) |
| Toggle touch controls | F4 | (none) |

## Touch controls (phones and tablets)

On-screen controls appear automatically on touch devices, on the first real touch, or when you launch
with `-- --touch`. On a desktop, press **F4** to toggle them for testing.

- **Left side:** drag anywhere to get a floating move stick. Push it to the rim, mostly forward, to sprint.
- **Right side:** drag to look, including while holding the primary action button.
- **Buttons:** FIRE (hold), ADS (tap to toggle aim), JUMP, R (reload), SWAP, II (pause).
- The buy menu opens by itself at the start of each round; tap an item, select **Buy** and then **Ready**.
- While the controls are live, Godot's "touch counts as a mouse click" is switched off (otherwise every
  touch would fire the gun); it comes back on for menus so their buttons work.
- Adjust look speed under **Settings → Controls**.

## Builds

Install the **4.7.2 stable** export templates. The Android preset targets 64-bit ARM
and sensor landscape. For Android, configure JDK 17 and the Android SDK in Godot's
editor settings. From this directory:

```sh
mkdir -p ../build/web ../build/android
godot --headless --import
godot --headless --export-release Web ../build/web/index.html
godot --headless --export-debug Android ../build/android/Breakline.apk
```

The APK is for development, not store distribution. Keep release credentials outside
version control. For a browser build, serve the web directory over HTTP rather than
opening the HTML as a local file. Use landscape on phones. The single-threaded WebGL 2
export doesn't require cross-origin isolation. On Linux x86-64, the repository's
`.hoplite/setup.sh` installs the pinned editor and templates, and `.hoplite/run.sh`
exports and serves the browser build.

## Where things live

| File | What it does |
|---|---|
| `scripts/match_manager.gd` | All match rules: phases, timers, economy, bot shopping, scoring. One place, so a networked version has a single authority to port. |
| `scripts/bot.gd`, `scenes/bot.tscn` | Squad AI used for allies and enemies (only `team` differs): sight, noise, awareness, FSM, navmesh pathing. |
| `scripts/player.gd`, `weapon_controller.gd` | First-person controller; hitscan weapons with spread, recoil, falloff, headshots, four in-game models. |
| `data/weapons/*.tres` | One file per gun: damage, rate, spread, recoil, ammo, price. Add a gun: copy a `.tres`, add its id to `Catalog.WEAPON_IDS`, give bots a profile in `bot.gd`. |
| `scripts/hud.gd`, `reticle.gd`, `touch_controls.gd` | Scoreboard, kill feed, crosshair, scope, touch layer. |
| `scripts/level.gd` | Port 08 art, lighting, collision, team spawns and navigation. |
| `scripts/lobby.gd`, `options.gd`, `settings.gd` | Title, local preferences and device profiles. |
| `scripts/loadout_menu.gd`, `viewmodel_*.gd` | Item previews and animated first-person models. |
| `scripts/sfx.gd`, `fx.gd` | Pooled spatial voices, music, ambient sound and visual effects. |
| `art/fonts` | Barlow, Barlow Condensed and the Anton wordmark, with SIL Open Font licenses. |

## Tuning

Match numbers are constants at the top of `match_manager.gd` (round counts, times, coins). Bot
difficulty: `PROFILES` in `bot.gd` (damage, fire rate, telegraph time, accuracy per weapon) and
`reaction_time`. Gun feel: the `.tres` files. Camera shake is a saved player preference.

## Tests

```
GODOT=/path/to/godot-4.7.2 tools/run_tests.sh
```

Runs headless: ballistics, weapon and catalog checks; an input-map audit (every action has keyboard
and gamepad bindings); and an end-to-end smoke test that drives the real game with scripted input:
movement, all four weapons, armor, friendly fire, bot AI (including bots fighting each other),
touch controls, then whole matches: buy phase, economy, winning and losing rounds, spectating, time
over, victory, defeat, and a full bots-only round. `tools/capture.gd` saves screenshots if you have a
renderer (see its header).

## Art credits

The lobby combines original matte painting with cropped and color-graded public domain
landscape and rear-view imagery. See [art credits and notices](art/field/credits.txt).
The appearance of U.S. Department of Defense visual information does not imply or
constitute DoD endorsement.

## Scope

One arena and one bot difficulty. Matches are single-player, with no online services.
The headless checks exercise synthetic multi-touch, graphics presets, pause isolation,
and match rules. They don't measure physical device frame rates, battery use or heat.
