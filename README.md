# Breakline — offline Practice

The updated project is in `fps-prototype/`. The original `sasta.zip` is unchanged. **No online play or server build**: see [SERVER_NOTES.md](SERVER_NOTES.md) for the missing source, compatibility gate and handoff. See [PROGRESS.md](PROGRESS.md), [TEST_REPORT.md](TEST_REPORT.md), [DECISIONS.md](DECISIONS.md) and [CREDITS.md](CREDITS.md).

## Run locally

1. Extract the **client** zip to a writable directory. In the official standard Godot 4.7.2 Project Manager, import `fps-prototype/project.godot`. Let assets finish importing; press F5. No account, server or internet connection is required to play.
2. Play starts Practice against bots. Configure the squads and rules from the lobby before starting. Use the buy phase to choose gear, then Ready. Esc pauses. Use Settings for controls, graphics and sound. F4 toggles the touch layout on desktop.
3. From the project directory, run `GODOT=/path/to/godot bash tools/run_tests.sh` for headless checks. To start from a terminal after import: `godot --path .`.

## Export locally

Install matching 4.7.2 export templates. In Project → Export use the existing Web or Android preset. Web needs a browser with WebGL 2 and HTTP(S) hosting of **all** export files together (not file://). Android needs the Godot Android SDK/JDK prerequisites. Do not point either preset at the existing racing service. This project uses Compatibility rendering.

## Phone-browser deployment gate — not an instruction to deploy this client

There is no server patch in this package. **Do not upload the client zip to Render or deploy a replacement service.** The steps below are for a later reviewed, backward-compatible Godot server revision, after the server-source gate and local racing regression tests pass.

1. In the phone browser, sign in to the Render dashboard. Open the existing service for `server189.onrender.com`. Use desktop site mode if controls are hidden. Verify its linked repository, production branch, previous successful commit and current health. Record the rollback target.
2. Confirm the reviewed server revision passed both games’ tests and is still the latest commit on the service’s linked branch. Check **Deploys** for an automatic deployment first. If a manual release is authorized and that exact tip has not deployed, choose **Manual Deploy → Deploy latest commit**. Stop if the branch has advanced, the service is not Git-backed, or its deployment path differs. Do not edit settings or clear caches.
3. Watch Deploys and Logs until the expected revision is live. Smoke-test both games. On failure, stop the rollout and request approval before any dashboard rollback: **Deploy a specific commit** and **Rollback** can both disable auto-deploys. With approval, go to Deploys, identify the previous successful revision, select Rollback → Rollback to this deploy, and retest racing. Do not re-enable auto-deploy without approval.

References: [Render deploys](https://render.com/docs/deploys) and [dashboard rollbacks](https://render.com/docs/rollbacks). These are conditional instructions only. The service, deployment settings and mobile dashboard were not accessed or tested.

### Release smoke checklist (future online build only)

- Compare root status with the pre-deploy response, allowing live player/room counters to vary. Join, race, finish and leave using an unchanged racing client.
- On two phones, check cold start, lobby, private join, Ready and host transfer. Verify a restart reports lost state instead of hanging.
- Buy, play and finish a round on separate connections. Check rejoin within 30 seconds and expiry outside it. Verify simultaneous rooms cannot interact and the configured capacity rejects excess matches.
- Repeat a race while Practice and an online match run. Check service logs, CPU and memory before increasing capacity. Stop on any racing regression.

## Practice rules and controls

The blue squad includes you. The other slots are bots. Select 1–4 per side, independently. Defaults: first to 4, 15-second buy, 120-second live, 1,000 credits. An empty standing squad loses; on timeout the higher standing HP total wins. Draws replay the same round. Kill rewards, headshot bonuses and round income carry over. Primaries, armor and supplies reset. Rebuy restores the last nonempty shopping list before any new purchase, only when you can afford it in full.

WASD/left stick moves, mouse/right stick looks, Shift sprints, Space jumps, left/right mouse buttons fire/aim, R reloads, wheel or 1/2 swaps, B toggles shopping during buy. The shop previews each item. Every player starts with a sidearm. Choose limited or unlimited reserve; both require reloading. A throwable purchase adds a single bonus charge for this round. For unlimited items use −1 in Practice Setup; the cooldown is one second.

- **G / D-pad left / round throwable icon:** hold for the arc, release to throw. Cover shields against the burst.
- **Q / D-pad right / wall icon:** place breakable cover. Occupied ground rejects placement without spending a charge.
- **E / gamepad B / cross icon:** hold near a downed ally for five seconds. Damage interrupts. The revived ally returns with 30 HP. Knocked squadmates can crawl and bleed out after 30 seconds.

## Tuning

In `fps-prototype/scripts/`, edit `practice_rules.gd` for defaults and bounds, `rewards.gd` for round income and elimination payouts, `round_simulation.gd` for the fixed tick and summary duration, and `catalog.gd` for armor and extra charge prices. The game balance resources are in `data/weapons/`; bot profiles live in `bot.gd`. Use the Practice Setup UI for per-session overrides. No server tuning or endpoint configuration is available.

**View:** V / D-pad up / eye switches between first person and over-the-shoulder if both are allowed. C / D-pad down / arrows swaps shoulder. Use Practice Setup → Kit + Map to choose Port 08 or Foundry and set starting supplies. Combat sets camera restrictions and aim assist. Assist applies only to touch and right-stick look input. Only Very High allows a small head snap. Mouse look is unassisted.

**Customize:** Settings → Controls → Edit HUD lets you move and resize touch buttons. Apply saves the layout locally; Reset restores defaults after Apply. The movement stick stays floating. The Audio tab separates Music, SFX, Ambience, UI and Voice. Practice rules, including the current assist choice, last for the current app session; graphics, sound, sensitivity and the touch layout persist locally. Use Low or Medium and a lower frame limit for slower devices. Real-phone performance is unverified.

## Architecture and release status

Each practice match has its own round simulation with no scene, UI, input-device or transport dependency. The scene adapter supplies standing counts and HP from the local world and applies gear to the actors. Physics, bots and aiming use Godot nodes in that world. This is not an authoritative online client: local controls, sound, screen navigation and pause still belong to one application. Do not treat the offline checks or profile as a production capacity test.

See SERVER_NOTES.md before any server work. The screenshots folder shows native desktop captures of scripted Practice sessions. The release zip includes this documentation and an importable **source project**, not an APK, browser build, exported executable, or Godot editor.
