# Server evidence — no server source supplied

The repository's input was a one-line README and `sasta.zip`. The archive contains **one client**: Breakline. Its `fps-prototype/project.godot` launches `scenes/lobby.tscn`. The original `scripts/lobby.gd` loads `scenes/main.tscn`; `scripts/main.gd` connects the local player, HUD, level and bot container to `scripts/match_manager.gd`. That controller starts rounds and spawns bots locally. `scripts/player.gd`, `scripts/bot.gd` and `scripts/weapon_controller.gd` implement local play. These are **not** server sources. No racing client, server project, service entry point or Render manifest was present. No additional source was supplied as an attachment or on another advertised branch.

The user reported that on **16 Dec 2026**, GET `https://server189.onrender.com/` returned:

```json
{"name":"turbo-apex-server","protocol":1,"rooms":0,"players":0,"tracks":["apex_circuit"]}
```

This is not an independent live test. It suggests a racing service; it does not identify an implementation language or prove Godot, WebSocket, any socket path, or a particular client. The root URL is not a verified game endpoint.

**Unknown / UNVERIFIED:** transport and TLS termination, WSS path (if any), encoding, framing, message types and fields, RPC declarations and node paths, identity and session lifecycle, room membership, matching and race lifecycle, clients and versions using the service. No server source files can be named. No changes to clients of that service, network code, service configuration or deployment have been made.

## Required to resume online work

1. The complete existing server source at the deployed revision, including project.godot if applicable, startup scene/scripts, room/match handlers, shared protocol, add-ons/dependencies and any proxy/routing files.
2. Source for the shipping racing clients at matching versions, their shared definitions and existing test fixtures or a repeatable local race flow. These establish the compatibility baseline **before** any server edits.
3. The existing Render service's linked repository/branch and root directory, build/start commands or Dockerfile, port and routing configuration and health path. Supply redacted configuration, not secret values. Deployment later requires authorized access to that same service and approval for any settings changes.

First confirm the server is Godot; if not, stop. If it is, replace unknowns with file-backed findings and run a racing regression test against the unchanged code. Stop if compatibility cannot be preserved. Do not infer a protocol from the status response.
