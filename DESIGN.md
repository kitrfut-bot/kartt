# Fayfa Rush — Game Design Document

## 1. Game Overview
**Working title:** Fayfa Rush  
**Genre:** 3D mountain-road driving / time-trial racing  
**Platform:** Web first, responsive desktop and Android browsers  
**Core fantasy:** Drive a performance car through the dramatic mountain roads and green highlands inspired by Fayfa, Jazan, Saudi Arabia.

This document describes an original game inspired by the reference experience. It should not copy its branding, exact assets, or proprietary implementation.

## 2. Design Pillars
1. **Scenic driving:** A memorable mountain environment with steep slopes, valleys, cliffs, winding roads, and distant scenery.
2. **Responsive handling:** Steering, acceleration, braking, and handbrake should feel understandable and satisfying.
3. **Fast restart loop:** Start driving quickly, record a run, see the result, and retry.
4. **Accessible controls:** Keyboard on desktop and touch controls on phones.
5. **Performance first:** Stable frame rate and scalable visual quality on mid-range Android devices.

## 3. Core Gameplay Loop
1. Load into the mountain-road start area.
2. Choose or enter the available car.
3. Start a timed driving run.
4. Follow the road and pass checkpoint gates.
5. Complete the route or restart the run.
6. Show elapsed time, checkpoints, and best time.
7. Allow the player to replay immediately.

## 4. Environment and Level Design
- Build a continuous winding mountain road with hairpin turns, elevation changes, bridges, tunnels where appropriate, and safe roadside barriers.
- Surround the road with layered mountain terrain, valleys, trees, shrubs, rocks, and distant atmospheric scenery.
- Use a clear road surface, visible lane markings, reflective signs, and readable checkpoint gates.
- Add a start/finish zone and a sequence of checkpoints.
- Keep the drivable route readable from the driver's camera.
- Use collision barriers to prevent the vehicle from falling out of the playable area.

## 5. Vehicle and Driving
### Required vehicle behaviour
- Four-wheel vehicle with acceleration, braking, reverse, steering, and handbrake.
- Speed-sensitive steering: reduce steering response at high speed.
- Smooth acceleration and braking rather than instant speed changes.
- Grip and controlled drift tuned for an arcade racing feel.
- Suspension movement and wheel rotation.
- Collision response that slows or redirects the car without trapping it easily.
- Reset-to-road option if the car becomes stuck or leaves the route.

### Camera
- Third-person chase camera behind and slightly above the car.
- Smooth follow, gentle damping, and speed-aware field of view.
- Avoid severe camera shake; use subtle effects only.
- Optional camera toggle between chase and hood view.

## 6. Controls
### Desktop
- W / Up Arrow: accelerate
- S / Down Arrow: brake / reverse
- A / Left Arrow: steer left
- D / Right Arrow: steer right
- Space: handbrake
- Shift: boost, if enabled
- C: change camera
- R: reset vehicle
- Esc: pause

### Mobile
- Left and right steering buttons, or a configurable virtual steering wheel.
- Large accelerator and brake pedals on the right.
- Handbrake button.
- Camera and reset buttons placed away from the main driving controls.
- Multi-touch support so steering and acceleration can be used together.
- Buttons should have pressed-state feedback and safe spacing from screen edges.

## 7. HUD and Menus
### In-game HUD
- Current speed with clear units.
- Run timer.
- Checkpoint progress (for example, 2/6).
- Recording indicator when a run is being recorded.
- Best time and current-run time.
- Pause, restart, camera, and audio controls.
- Language toggle with English and Arabic support; use correct right-to-left layout for Arabic.

### Main menu
- Game title and a scenic mountain background.
- Play / Start Run.
- Controls help.
- Graphics and audio settings.
- Language selection.

### Results panel
- Completion time.
- Best-time indicator.
- Checkpoints completed.
- Retry and return-to-menu actions.

## 8. Visual Direction
- Stylized-realistic 3D mountain landscape.
- Warm daylight, readable shadows, atmospheric distance haze, and a natural palette.
- Detailed road materials with restrained surface variation.
- A polished sports car with clean reflections and readable wheel motion.
- UI should be minimal, high-contrast, and legible over the scenery.
- Do not use real-world brand logos or unlicensed vehicle badges.

## 9. Audio
- Layered engine sound that changes with speed and throttle.
- Tire and road sounds during turns and braking.
- Subtle wind ambience at higher speeds.
- UI click and checkpoint sounds.
- Independent volume sliders and mute controls.

## 10. Technical Direction
**Suggested engine:** Three.js with JavaScript/TypeScript for a browser-based implementation.

- Use a modular project structure: scene, terrain, road, vehicle, physics, camera, controls, HUD, audio, and game state.
- Use a suitable vehicle-physics approach; do not fake all movement by translating the car sideways.
- Use instancing or merged geometry for repeated scenery.
- Use level-of-detail, frustum culling, compressed textures, and efficient shadows.
- Provide graphics presets: Low, Medium, High.
- Pause or reduce rendering when the page is hidden.
- Save settings and best time locally.
- Keep gameplay functional without a backend. Do not claim multiplayer unless a real networking service is implemented.

## 11. Accessibility and UX
- Support keyboard and touch without requiring a controller.
- Offer adjustable sensitivity and steering layout.
- Keep essential HUD text large enough for phone screens.
- Avoid placing touch controls under browser gesture areas.
- Include a quick tutorial overlay on the first run.

## 12. MVP Scope
The first complete milestone must include:
- One playable mountain route.
- One drivable car.
- Working acceleration, braking, steering, handbrake, and reset.
- Chase camera.
- Desktop and mobile controls.
- Checkpoints and a timer.
- Start, pause, results, and retry flow.
- Low/Medium/High graphics settings.
- Stable performance and no blocking errors.

## 13. Later Expansion
- More routes and weather conditions.
- Additional cars and cosmetic customization.
- Ghost replay of the player's best run.
- Time-trial leaderboards, only after a secure backend is available.
- Optional online multiplayer, implemented as a separate milestone with authoritative server validation.

## 14. Acceptance Criteria
- A player can start, drive, finish, and retry a complete run.
- Mobile users can steer and accelerate simultaneously.
- The car stays aligned with road direction and responds consistently.
- Checkpoints and timer update correctly.
- The game adapts to portrait/landscape if both are supported, with landscape recommended.
- Low graphics mode remains playable on mid-range Android hardware.
- No placeholder buttons, fake leaderboard entries, or nonfunctional menu options.
