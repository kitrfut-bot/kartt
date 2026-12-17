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
- Phase 6 and packaging: `GODOT=/path/to/godot bash tools/run_tests.sh` passed on a fresh extraction without the editor cache. The imported main scene also booted headlessly. Tests cover both arenas' spawns, elevated and flat navigation endpoints, patrol routes, bot movement, lobby-to-Foundry launch, actual rematch and return to Port 08, settings from lobby and pause, HUD drag/resize/save/reset and cancellation. The Dummy audio driver registered output on all five buses; gain, mute, persistence, routing and non-overlapping callouts were tested. Subjective sound quality was not evaluated.
- Native captures exercised the lobby, rules, guide, loadout, both camera modes, touch preview, wall placement, both arenas, scoreboard and Settings. These are Linux desktop renders with scripted game inputs, not phone or browser screenshots.

## Offline load sample — not Render capacity

Two concurrent, separate Linux Godot processes ran the default Port 08 4v4 Practice scene, one idle player and seven bots per process. Each started with the normal buy timer. Ran the following twice in parallel in the clean, imported client, without reaching the live service:

```sh
/usr/bin/time -f '%e %U %S %P %M %x' godot --headless --max-fps 60 --quit-after 2400 res://scenes/main.tscn -- --test-defaults
```

| Offline process | Elapsed | CPU time (user + system) | Mean cores used | Peak RSS | Exit |
| --- | ---: | ---: | ---: | ---: | ---: |
| A | 42.65 s | 1.52 + 0.54 s | 0.048 | 286,916 KiB | 0 |
| B | 42.50 s | 1.96 + 0.72 s | 0.063 | 287,228 KiB | 0 |

Mean cores = CPU time / elapsed time. Both logs were free of script errors. The peaks include separate editors running in game mode, client UI, scripts and assets. Pages may be shared. This measures neither marginal server room cost nor an entire match. Do **not** size a Render service, claim a two-match limit is safe, or infer phone performance from these values.

## Failures found during development

A setup test selected the hidden options Back action instead of the visible setup Back action. A match smoke diagnostic referred to a moved reward constant. Both were corrected and rerun successfully. A stale integration run launched while a map helper was incomplete; the completed scene passed on re-import. Port 08 had two unreachable ramp-edge patrol markers: both were moved to flat approaches and the endpoint checks passed. The touch fixture now transforms events to the actual viewport. A SceneTree test that loaded autoload-dependent classes too early was corrected to use the running scene; the already-running stale test was stopped. The corrected test and complete fresh-extraction run passed. Native captures now release mixer voices before exit; the replay fixture waits for the reloaded scene to draw before teardown, clearing the observed GL texture warnings. A nonlethal follow-up hit could misattribute a bleed-out; a match regression now checks the original downer receives the payout.

**Outstanding failed checks:** none in the final offline suite. Passing offline checks do not imply that the online game exists.

## 17 Dec 2026 — separate uploaded project, unchanged

In an isolated extraction of `free-fire-main.zip` (main, 61c4107), official Godot 4.7.2 imported the project and ran its own `tests/service.gd` (91 checks, zero failures), `tests/controls.gd` (multitouch PASS) and `tests/combat.gd` (52 checks, zero failures) headlessly at fixed 60 FPS. Both `bash tests/online.sh` (ENet DTLS) and `bash tests/online.sh --websocket` (WSS) passed on localhost, each with a dedicated process and four scripted clients in two simultaneous rooms. Each run logged two owner and two guest passes. These tests cover incorrect-password rejection, join/ready/start, room-scoped snapshots, initial coins, guest reconnect, movement, firing and leaving with a final result. They use temporary credentials and a local certificate, not Render or Caddy.

These results are **not** tests of the previous offline ZIP, the racing backend, a combined server or public play. No Render or racing regression test was run.

## Original offline build — NOT TESTED / UNVERIFIED

For the original offline project, no matching server or racing sources: no server startup, regression against racing clients, protocol, online lobby, session, reconnect, room isolation over the network, settings synchronization, input validation, latency handling, authoritative hit registration, headless run with 2–8 network clients, concurrent match load, CPU/RAM per server match, free-plan limits, sleep/restart, Render or live service tests. No real internet latency, real phones, physical gamepads, browser or Android export, store builds, battery, heat or device performance tests. Offline bots and synthetic input are not substitutes for network clients.
