# Test report — offline only

Environment: Linux x86-64, official Godot 4.7.2.stable.official.ed1daf0bf. The Linux editor zip's SHA-256 matched the digest on the official godotengine/godot-builds release. Headless scene tests use fixed time; native captures use Xvfb and Mesa, not a phone.

## Passed

- Original supplied project before edits: unit tests, binding audit, sandbox and full match smoke suites.
- Phase 1: original checks (live-clock expectation changed from the archive's 100 seconds to the requested 120); practice setup, discard/apply/reset, custom uneven squads, bounds, locked match, zero-credit purchase rejection, first-to-one and launch from lobby. Rendered the lobby and setup.
- Phase 2: pure simulation tick timing, late/invalid/unaffordable purchase rejection, distinct instance balances and scores, timeout tie and replay, team and headshot payouts. Replayed the scene tests for local input, shots, buy phase, bots, pause, round progression and match end.

- Phase 2 isolation: two local SubViewports with independent physics and navigation maps; ray visibility, perception, separation, waypoint choice, player/bot alerts and cross-world bot damage. This does not establish multiplayer or independent session/UI/pause behavior.
- Phase 3: integrated Godot suite passed with seven equipment resources, both reserve modes and timed reloads, viewmodel and wall hit checks, armor, shop categories, stat previews, rebuy failure/success, purchase lock, charge reset, arc, fuse, cover, falloff, destructible wall and unlimited cooldown checks. Inspected native screenshots. Some concurrent headless runs logged a Jolt job-pool warning and waited for jobs; not a performance measurement.

- Phase 4: full suite, including damage after armor, no hits during buy/summary, locked combat settings, friendly fire, bullet-only headshot restrictions, standing-team wins, timers, range and cover checks, interruption on either participant, revive HP, finishing, crawling and bleed-out. Headless results scenes covered round and final stats, MVP, feedback, replay, pause and menu actions. Rendered an actual match victory and the results fixtures. The legacy immediate-death scenarios deliberately exercise knock OFF; separate default-mode tests exercise knock ON.

- Phase 5: camera lock modes, shoulder swap, near-plane collision sweep, sightline obstruction, scope and spectate transitions, respawn, animation poses, touch and stick assist, unchanged raw look, all four levels, visibility and cone checks. Verified actual input-to-HUD flow for switching views and throwing and deploying equipment. Rendered FPP, TPP, arc and cover with the native Compatibility renderer.

## Failures found during development

A setup test selected the hidden options Back action instead of the visible setup Back action. A match smoke diagnostic referred to a moved reward constant. Both were corrected and rerun successfully.

## NOT TESTED / UNVERIFIED

No server or racing sources: no server startup, regression against racing clients, protocol, online lobby, session, reconnect, room isolation over the network, settings synchronization, input validation, latency handling, authoritative hit registration, headless run with 2–8 network clients, concurrent match load, CPU/RAM per server match, free-plan limits, sleep/restart, Render or live service tests. No real internet latency, real phones, physical gamepads, Android export, store builds, battery, heat or device performance tests. Offline bots and synthetic input are not substitutes for network clients.
