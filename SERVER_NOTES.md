# Server evidence — Breakline server supplied, racing server still unidentified

## 17 Dec 2026 — free-fire-main.zip

Checked the archive added to main in revision 61c4107, under `free-fire-main/`. These findings apply **only to the uploaded Breakline project**, not to the deployed racing service or to the prior offline client. No game or server code was modified.

**Service compatibility blocker.** The uploaded `README.md` (Internet hosting, lines 63–86) says the hostname runs another application and proposes a **separate** service with persistent storage. `server/build.sh` pins Godot 4.7 and builds a dedicated pack and Caddy. `server/start.sh` launches only that pack and Caddy. `server/Caddyfile` forwards WebSocket upgrades at `/breakline` to the loopback game process (default 24771), responds at `/healthz` and returns **404 for every other request**, including the racing root. Replacing the current listener would not preserve the reported racing response. No racing handler, racing client or existing service routing configuration is in the upload. Do not use these scripts to replace server189 or provision another service.

### Protocol and clients in the new archive

- `project.godot` registers the shared `Net` autoload at `/root/Net` from `autoload/net.gd`. `scripts/main.gd` calls its startup logic for dedicated and interactive modes. The included Breakline client and the scripted clients in `tests/online.gd` use it. No evidence links any racing client to these RPCs.
- `autoload/net.gd` selects Godot high-level multiplayer over WebSocket or ENet. With a WSS host, the client appends the port and `/breakline`, checks the TLS certificate and verifies subprotocol `breakline-1`. Its configured default is `wss://server189.onrender.com:443/breakline`, **not a verified live route**. The connect deadline is 65 s, not the requested 90 s. Bare hosts select ENet (default UDP 24770), with DTLS for remote connections; plain ENet binds to loopback. `scripts/ui/lobby.gd` exposes server selection. Preferences are local, not a deployment manifest.
- `autoload/net.gd` lines 287–336: remote-only Godot RPCs, not a JSON HTTP API. Clients send reliable `_request(op: String, data: Dictionary)` and unreliable-ordered `_frame(data: Dictionary)` on channel 1 to peer 1. Only the authority sends reliable `_message(kind: String, data: Dictionary)` (profile, room, effect, notice, invite) and unreliable `_tracer(data: Dictionary)` on channel 2 for shots. The service uses the RPC sender ID. `scripts/networking/match_stream.gd` publishes DEFLATE-compressed Godot Variant bytes for each snapshot dictionary. A spawner creates `Matches/<room code>` under Net, with synchronizer `State`, interval 0.05 s and visibility limited to the room's connected peers.
- `server/service.gd` handles `hello` with name and token, maps connection peers to profile IDs, rejects duplicate connected identities and reserves a disconnected room slot for 30 seconds. The client stores the returned token per host and port in `user://breakline.cfg`. `scripts/economy/profile_store.gd` issues random tokens and indexes by hash. Profile files under `user://server/profiles` are not durable on ephemeral storage. The service limits requests and frames per peer separately.
- `server/service.gd`, `scripts/rooms/room.gd` and `resources/settings/room_rules.gd`: six-character uppercase hex room IDs, password checks, create/join/leave, invitations, ready, team assignments and owner-only configure/kick/transfer/start. Both teams must be full, everyone online and non-owners ready. Owner removal promotes a remaining member, preferring an online one. Empty rooms close. No racing game type is dispatched.
- `scripts/combat/match.gd` handles buy, live, result and final phases, match purchases, equipment changes, and 20 Hz snapshot scheduling. `scripts/combat/combat_space.gd` creates an independent SubViewport world for each match. At completion the service removes that match, resets readiness, awards profiles and broadcasts room state. The supplied rules and durations are not the requested Breakline defaults.

## Original client and reported racing service

The repository's input was a one-line README and `sasta.zip`. The archive contains **one client**: Breakline. Its `fps-prototype/project.godot` launches `scenes/lobby.tscn`. The original `scripts/lobby.gd` loads `scenes/main.tscn`; `scripts/main.gd` connects the local player, HUD, level and bot container to `scripts/match_manager.gd`. That controller starts rounds and spawns bots locally. `scripts/player.gd`, `scripts/bot.gd` and `scripts/weapon_controller.gd` implement local play. These are **not** server sources. No racing client, server project, service entry point or Render manifest was present. This describes the initial input before the 17 Dec upload.

The user reported that on **16 Dec 2026**, GET `https://server189.onrender.com/` returned:

```json
{"name":"turbo-apex-server","protocol":1,"rooms":0,"players":0,"tracks":["apex_circuit"]}
```

This is not an independent live test. It suggests a racing service; it does not identify an implementation language or prove Godot, WebSocket, any socket path, or a particular client. The root URL is not a verified game endpoint.

**For the racing service only — unknown / UNVERIFIED:** transport and TLS termination, WSS path (if any), encoding, framing, message types and fields, RPC declarations and node paths, identity and session lifecycle, room membership, matching and race lifecycle, clients and versions using the service. No racing server source files can be named. No changes to clients of that service, network code, service configuration or deployment have been made.

## Required to resume online work

1. The complete existing server source at the deployed revision, including project.godot if applicable, startup scene/scripts, room/match handlers, shared protocol, add-ons/dependencies and any proxy/routing files.
2. Source for the shipping racing clients at matching versions, their shared definitions and existing test fixtures or a repeatable local race flow. These establish the compatibility baseline **before** any server edits.
3. The existing Render service's linked repository/branch and root directory, build/start commands or Dockerfile, port and routing configuration and health path. Supply redacted configuration, not secret values. Deployment later requires authorized access to that same service and approval for any settings changes.

First confirm the server is Godot; if not, stop. If it is, replace unknowns with file-backed findings and run a racing regression test against the unchanged code. Stop if compatibility cannot be preserved. Do not infer a protocol from the status response.
