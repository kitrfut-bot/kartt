# Offline continuation log

**17 Dec 2026:** Checked `free-fire-main.zip` from main (61c4107). This is a separate Godot Breakline game with working localhost multiplayer tests, not the missing Turbo Apex source. Its proxy would return 404 for the racing root. Do not deploy it in place of the existing service. No project merge or networking changes were made. See SERVER_NOTES.md and TEST_REPORT.md.

Source gate: **blocked for shared-service online work**. See SERVER_NOTES.md. Do not add networking, test the live service, produce a fictional server zip or deploy without the existing racing server and matching client code. No online phase is complete.

- Baseline: extracted `sasta.zip`, confirmed the original headless suite on official Godot 4.7.2.
- Phase 1 offline: server evidence recorded; Practice setup, slot counts, locked rules and UI tested. No remote lobby, sessions, passwords, host features or settings sync.
- Phase 2 offline: fixed-tick match rules, shop ledger, team scoring, ties and win conditions in an independent simulation. Existing local movement, weapon and bot paths retained. No snapshots, network authority, lag compensation, prediction or reconnect.
- Phase 3 offline: seven weapon resources, limited/unlimited reload, categorized shop, bonus stock, rebuy, arc, fuse, falloff, breakable Gloo Wall and equipment controls tested.
- Phase 4 offline: combat rules, knock/finish/bleed, player and bot rescue, kill feed, hit and damage feedback, recap, round MVP and cumulative results. Instant-elimination regression uses the off setting; downed scenarios cover the on setting.
- Phase 5 offline: shoulder view, collision and view lock, model poses, scoped transition, thumb and stick assist, and expanded touch inputs tested. Assist is local only.
- Phase 6 offline: both maps, AI navigation, local audio buses and generated cues, editable mobile HUD, settings and tutorial integrated. Clean-extraction Godot tests and native desktop screenshots completed. Physical phone performance remains UNVERIFIED.
- Phase 7 offline: invalid purchase, stock, phase, actor, damage, friendly-fire and world-boundary checks run locally. The README contains a conditional phone-browser deploy guide and smoke list. Two simultaneous local headless practice processes completed a short measured run; see TEST_REPORT.md. These are not network anti-cheat or server load results.

## Resume here

Start from `fps-prototype/`, not the original zip. The next online task is **phase 1**, not deployment. Obtain the exact server and racing client sources and service configuration listed in SERVER_NOTES.md. Confirm the server is Godot, document the actual protocol, then freeze existing behavior in a racing regression test before editing it. If not Godot or if racing compatibility cannot be preserved, stop. Reuse the offline simulation; do not infer a WSS path from the status response. No Render settings were changed.
