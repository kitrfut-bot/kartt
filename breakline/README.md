# Breakline

Original round-based, team-only 3D arena shooter. Godot **4.7 stable**, GDScript,
Mobile renderer. The Android client is native. Online matches run inside separate
Godot physics worlds in a dedicated process; the clients never host rooms.

## Offline vs bots

Choose **Offline vs Bots** in the lobby, even while the connection indicator
says Connecting. Set the Orange and Cyan slot counts, choose Easy, Normal or
Hard, and tap **Start Offline**. You occupy the first Orange slot; every other
slot is a labeled bot. Both maps, the round shop, team revives and the same
configurable rules are available without a server. Offline play starts with
the free UMP and uses match coins only. It neither grants online rewards nor
changes account purchases. Leave via the match menu, or finish the series to
return to the lobby. Use Connect to resume online play.

## Play online locally

Import once with the official Godot 4.7 editor (or `godot --headless --import`).
Run the following commands in different terminals from the project directory:

```sh
godot --headless -- --server
XDG_DATA_HOME="$PWD/build/player-a" godot -- --host=127.0.0.1 --name=Nova
XDG_DATA_HOME="$PWD/build/player-b" godot -- --host=127.0.0.1 --name=Ember
```

These examples use Linux data directories so that each client gets a different
account. Plain ENet is **loopback only**, UDP 24770. Use the secure transports
below for different devices. Each installation has its own server-issued
credential in `user://breakline.cfg` for each host/port. Don't share this file.
A second login with the same identity is rejected. There is no email-based
recovery if the app's data is erased.

1. In the lobby, tap the network button to select a server. Use the same
   address and port on every device. Tap the profile to set a name or copy an ID.
2. Create a room, choose team sizes (one to four per side), rules and arena.
   Rooms are private by ID; optionally require a password. Share the six-character
   code, or exchange player IDs under Friends and send an invitation from the room.
3. Fill both teams. Everyone except the owner taps Ready. The owner can move
   players, transfer the crown, remove a player and start the match. Reconnecting
   with the same account within 30 seconds restores a reserved room slot.
4. Spend match coins during the buy countdown. Your profile loadout is available
   each match in addition to the UMP. In a live round, eliminate the other team
   or lead at timeout. Hold revive near a downed teammate. A team with no
   standing players loses. A best-of series can draw.
5. The lobby shop unlocks permanent equipment. Room starting coins and purchases
   apply only to that match; they cannot fund permanent unlocks.

On touchscreens, drag the left pad to move, drag the right side or the fire
control to look, tap the ammo panel to cycle weapons, and hold Revive when
near a downed teammate. Use the perspective button to switch between first
and third person. Open Settings from the lobby for camera, aim and scope
sensitivities, assist, graphics and audio.

For desktop testing use WASD, Shift to sprint, Space to jump, C to crouch,
mouse buttons to fire/aim, F for scope, V for perspective, R to reload, X or
1–6 for equipment, Q for wall, G for grenade, E to revive, B to buy and Esc
for the menu. Opening a menu does not pause an online round.

## Internet hosting

The configured client default is **wss://server189.onrender.com:443**. The
client appends **/breakline**, negotiates WebSocket subprotocol **breakline-1**
and verifies the server certificate. A bare hostname selects ENet instead.
The public hostname alone does **not** install the server. It currently serves
a different application. Do not replace that service or point its root at this game.

### On Render, alongside the existing service

Deploy this checkout as a **separate** Linux x86-64 service, one instance.
Use `bash server/build.sh` for the build and `bash server/start.sh` to start.
The build checks the pinned Godot release digest, imports resources, and exports
a dedicated server pack. A checksum-pinned Caddy listener accepts upgrades on
`/breakline` behind Render's TLS edge, forwarding only game connections to the
loopback Godot process. The public listener uses Render's `PORT`; set the health
check path to `/healthz`. Mount
persistent storage and set `XDG_DATA_HOME` to that writable mount. Without a
persistent disk, redeploys can erase profiles. Back up the disk with the service
stopped. Keep one writer per profile store; horizontal scaling requires separate
coordination and storage. Live matches do not survive a process restart.

To keep the configured hostname, its operator must forward **only** the
`/breakline` WebSocket upgrade to the separate game service. Preserve the
WebSocket subprotocol and binary frames. Do not forward normal HTTP requests or
other game traffic. For example, in an existing NGINX reverse proxy, use a
location like the following, substituting the actual **private** service address:

```nginx
location = /breakline {
    proxy_pass http://breakline-internal:10000;
    proxy_http_version 1.1;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_set_header Sec-WebSocket-Protocol $http_sec_websocket_protocol;
    proxy_read_timeout 90s;
}
```

Render does not automatically route different paths to different services.
If the existing app cannot be changed, give the new service its own public URL
instead, and enter `wss://your-new-host` and port `443` in the game. Do not
include a path in the host field. No change to the original app is required for
this alternative. See [Render WebSockets](https://render.com/docs/websocket)
and [persistent disks](https://render.com/docs/disks).

### Direct hosting

Use a public DNS name with a trusted certificate matching that name. Keep keys
outside the repository. Give the process a persistent, private user data directory.
For lower latency on a UDP-capable host, allow inbound UDP 24770 and run:

```sh
godot --headless -- --server --port=24770 --cert=/etc/breakline/fullchain.crt --key=/etc/breakline/private.key
```

Enter the bare DNS name and port 24770 in the app. To serve WSS directly, add
`--websocket` and use an appropriate TCP port and the `wss://` prefix instead.
Use `--behind-proxy` **only** for a WebSocket listener on a protected network
whose public edge enforces TLS. The deployment scripts do not alter a running host.

## Android

Install the **matching 4.7 stable** export templates, Java 17 and the Android
SDK in Godot's editor settings. Export the Android preset for ARM64; use the
Emulator preset for x86-64. The game uses the Internet permission and landscape
orientation. Low graphics mode reduces internal resolution, shadow atlas and
frame-rate target. Balanced and High target 60 FPS where hardware permits.

```sh
mkdir -p build
godot --headless --import
godot --headless --export-debug Android build/Breakline.apk
adb install -r build/Breakline.apk
```

Debug APKs are for testing only. For distribution, configure your own release
keystore in Godot's local export credentials, use `--export-release` and run
device, latency and capacity testing on the actual deployment. Never commit
signing material. A server account file, local credential or signing key does
not belong in this repository.

## Verification

```sh
godot --headless --import
godot --headless --script res://tests/service.gd
godot --headless --script res://tests/controls.gd
godot --headless --fixed-fps 60 --script res://tests/combat.gd
tests/online.sh
tests/online.sh --websocket
```

The online tests require Bash, OpenSSL, GNU timeout and Godot on PATH.
They start a temporary dedicated server with a short-lived local certificate
and four real Godot clients in two rooms. They check wrong-password handling,
start readiness, room isolation, reconnection, movement, shots, ammunition and
match completion. They do not connect to or modify the public service.

The original models, map art and gameplay are included in this project.
Barlow Condensed and Inter are distributed under the SIL Open Font License;
Lucide icons use the license included with the icons. See `assets/fonts` and
`assets/icons` for the respective notices.
