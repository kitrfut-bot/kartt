# Implementation decisions

- The server is **missing**, not proven non-Godot. Follow the offline fallback. No invented transport, endpoint, messages, mock remote lobby, fake latency, server configuration, connection attempts or deployment. Online-only phases remain blocked, including the racing regression gate.
- Keep the original archive intact. Work in the extracted Breakline project and retain its art, touch controls, tutorial, offline Play entry and Compatibility renderer. Use the requested rules as Practice defaults where they supersede the archive.
- Blue includes the human; every other selected slot is a bot. Unequal squads are allowed. Practice setup lasts for the current application session; each match takes a private copy. Rematch uses the same setup. The free sidearm is available at zero credits.
- The match clock, buy lock, scoring and payouts run at 30 ticks/second. Preserve the original local controller and physics cadence for input, movement and visuals. This is not a claim of network synchronization. State is memory-only. A tie, including a simultaneous wipe, pays the archive's draw income, clears round gear and replays the same round number.
