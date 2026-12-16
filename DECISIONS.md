# Implementation decisions

- The server is **missing**, not proven non-Godot. Follow the offline fallback. No invented transport, endpoint, messages, mock remote lobby, fake latency, server configuration, connection attempts or deployment. Online-only phases remain blocked, including the racing regression gate.
- Keep the original archive intact. Work in the extracted Breakline project and retain its art, touch controls, tutorial, offline Play entry and Compatibility renderer. Use the requested rules as Practice defaults where they supersede the archive.
- Blue includes the human; every other selected slot is a bot. Unequal squads are allowed. Practice setup lasts for the current application session; each match takes a private copy. Rematch uses the same setup. The free sidearm is available at zero credits.
