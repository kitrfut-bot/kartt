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
2. Confirm that the reviewed revision is on the linked branch and passed both games' tests. Check Events first for an automatic deploy. If the revision is not already deploying and manual release is authorized, use Manual Deploy → Deploy a specific commit and select the verified commit. Do not edit Settings, add disks or services, clear caches or deploy an unreviewed branch tip.
3. Watch Events and Logs until the expected revision is live. If checks fail, use the prior successful deploy's rollback action where available and recheck racing. No live deployment or dashboard verification was performed here.

### Release smoke checklist (future online build only)

- Compare root status with the pre-deploy response, allowing live player/room counters to vary. Join, race, finish and leave using an unchanged racing client.
- On two phones, check cold start, lobby, private join, Ready and host transfer. Verify a restart reports lost state instead of hanging.
- Buy, play and finish a round on separate connections. Check rejoin within 30 seconds and expiry outside it. Verify simultaneous rooms cannot interact and the configured capacity rejects excess matches.
- Repeat a race while Practice and an online match run. Check service logs, CPU and memory before increasing capacity. Stop on any racing regression.
