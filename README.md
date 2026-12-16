# Fayfa Rush

A single-player mountain time trial for desktop and Android browsers. Drive an original sports coupe through a 1.71 km course inspired by Fayfa in Jazan, Saudi Arabia. Pass all six gates (including the finish) to record a time. The scenery is fictional, not a surveyed road.

## Run locally

Use Node.js 22.12+ and npm. A modern browser with WebGL 2 and hardware acceleration is recommended.

```sh
npm ci
npm run dev
```

Open the URL printed by Vite. The server listens on all interfaces so you can also use its network URL on a phone connected to the same trusted network. For a production build:

```sh
npm run build
npm run preview
```

Serve the contents of `dist/` over HTTP at the site root. No API keys, external asset services, or backend are needed.

## Play

Select **Start Run**, read the first-run guide, then hold the accelerator during the countdown. Brake before tight bends; short steering taps work at speed. The guardrails slow and redirect the car. Reset centers it at the current distance without resetting the clock.

- **W / ↑** accelerate · **S / ↓** brake, then hold to reverse
- **A / D** or **← / →** steer · **Space** handbrake
- **C** switch chase/hood view · **R** reset car · **Esc** pause/resume
- **Touch:** landscape is recommended. Steer with the arrows while holding the accelerator or brake with another finger. The circular brake control is the handbrake. The camera, car reset, restart, audio and pause buttons are at the top.

The interface is English only. Settings include steering sensitivity, left/right steering placement, audio mute, independent engine/effect levels, and Low/Medium/High graphics. Low drops dynamic shadows and reduces detail. Render resolution adapts to frame times. Use Low on slower phones. Switching to another tab pauses a run.

## Project layout

- `index.html`, `src/main.js` — loading and recovery, game state, fixed-step driving loop, timing and gate progression.
- `src/physics.js`, `src/input.js` — bicycle model with tire slip, yaw, suspension, collision handling, keyboard and multi-touch input.
- `src/scene.js`, `src/car.js` — Three.js renderer, cameras, lighting, adaptive graphics and procedural car geometry.
- `src/route.js`, `src/road.js`, `src/terrain.js`, `src/scenery.js` — road geometry, barriers, gates, elevation field, villages and batched vegetation.
- `src/audio.js` — Web Audio engine, road, wind, skid, UI and race cues synthesized after user interaction.
- `src/ui.js`, `src/icons.js`, `src/strings.js`, `src/style.css` — responsive HUD, dialogs, English labels, preferences and best time.
- `public/` — original SVG branding and generated WebP scenery textures. Barlow and Barlow Condensed are bundled via Fontsource.

## Scope

One car and one course. REC indicates that the run timer is recording a time, not video or a replay. Best time and preferences are saved in this browser's local storage; clearing site data removes them. With storage disabled they last only for the session. No accounts, multiplayer, remote leaderboard or cloud saves. Frame rate depends on the device and GPU; software WebGL can be very slow.
