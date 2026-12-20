# Breakline • Godot 4.7

Use GL Compatibility. Open project.godot and run the main scene. Choose **Play with Bots** to play offline; choose **Custom** for a server-hosted match. See the [phone-only deployment steps](../README.md).

## Controls

Open **Character** in the lobby to preview Ranger, Copper, Slate or Frost. Drag the preview to turn the operator, then choose **Equip**. The choice is saved locally for the lobby and the third-person player model. It does not change hitboxes or send your face to other players.

Matches start centered behind the player unless the host locks first person. In **Settings → Controls**, choose **Dynamic** to start the stick under your thumb or **Fixed** to keep it in place.

Touch: move with the left stick, drag on the right to look. Push forward at full sprint until the lock appears, or tap **Run** to keep moving. Tap it again or take over the stick to stop auto-run. Tap a gun or **Fists** in the upper right to draw or holster a weapon. Fists allow walking but not sprinting. Tap the medical bag to heal. You have one medkit per round; taking damage interrupts healing without spending it.

Tap the on-screen controls to aim, fire, reload, swap weapons, jump or change view. For free look, drag and hold the eye button while swiping the look area with another finger. In **Play with Bots**, drag Run sideways to lean, down to crouch, farther down to go prone, or up to stand. Hold the grenade button to start the fuse and see the arc; release to throw. Hold revive by a downed teammate. Use Settings to edit the touch layout.

Desktop: WASD, mouse look, left click fire, right click aim, R reload, Shift sprint, Space jump, 1/2 or wheel swap, 3 fists, H medkit, B shop, G grenade, E revive, V first/third person, hold Alt for free look, Escape menu. In **Play with Bots**, use Ctrl for crouch, Z for prone, and hold Q or F to lean left or right.

## Android

The Android preset enables INTERNET for Custom and targets ARM64. Use the matching 4.7 export templates, Android SDK and JDK 17. Select **Project → Export → Android**. Use debug signing for private testing; keep a release keystore and its passwords outside this repository. Both game modes are in the same build. For a Snapdragon 680 with 4 GB, start at Medium (reduced 3D resolution, no MSAA) or select Low and cap at 30 FPS if needed. The resolution and frame cap are adjustable, not a device-performance guarantee.

## Multiplayer

Godot runs one isolated 3D simulation per room. Clients send input and shop choices, predict their own view and movement, then reconcile with server state. The host is not the authority. The server advances movement, shot timing and ammo, collisions, damage, grenade fuses, rescues, purchases and round results. State snapshots use compressed Godot data; room commands, inputs and effects use JSON. Use the same Godot version and project revision on server and clients.

From this folder, run `godot --headless --import` first. Start a local server with `godot --headless -- --server --port=24771`. Launch each local client with `godot -- --url=ws://127.0.0.1:24771/breakline`. The internal game socket is loopback-only. Production uses Caddy behind Render TLS, never a public game port.

## Checks

Run `bash tools/run_tests.sh` for the headless game suite and `bash tools/test_online.sh` for a local server and two real headless clients. Set GODOT to the path of a Godot 4.7 executable if not on PATH. The network check opens Custom, creates and joins a room with Practice Mods, swaps teams, checks that changing mods resets readiness, verifies the active rules on both clients, buys different loadouts, reconnects, moves and shoots, and verifies a grenade elimination, score, round reset and return to lobby. To exercise a **local** packaged proxy instead, build and start it with `bash server/build.sh` then `PORT=10000 bash server/start.sh`; in another shell use `TEST_URL=ws://127.0.0.1:10000/breakline bash tools/test_online.sh`.
