const icons = {
  globe: '<circle cx="12" cy="12" r="9.3"/><ellipse cx="12" cy="12" rx="4.2" ry="9.3"/><path d="M3 12h18"/>',
  sound: '<path d="M3 9h4l5-5v16l-5-5H3zM16 8q4 4 0 8m3-11q7 7 0 14"/>',
  mute: '<path d="M3 9h4l5-5v16l-5-5H3zM16 9l6 6m0-6-6 6"/>',
  play: '<path stroke="none" fill="currentColor" d="M5 3.5Q5 1 7.5 2.5L21 11q1.6 1 0 2L7.5 21.5Q5 23 5 20.5Z"/>',
  controls:
    '<path d="M8 6h8q4 0 5 6l1 5a2.6 2.6 0 0 1-4.5 2L15 16H9l-2.5 3A2.6 2.6 0 0 1 2 17l1-5q1-6 5-6Z"/><path d="M6 11h4m-2-2v4m7-1h.3m2.3-2h.3"/>',
  settings:
    '<path d="m10 2-.6 2.4-2.2 1.2L5 5l-2 3.8L4.7 11v2L3 15.2 5 19l2.2-.6 2.2 1.2L10 22h4l.6-2.4 2.2-1.2 2.2.6 2-3.8-1.7-2.2v-2L21 8.8 19 5l-2.2.6-2.2-1.2L14 2Z"/><circle cx="12" cy="12" r="3.4"/>',
  pin: '<path d="M20 10c0 5-8 12-8 12S4 15 4 10a8 8 0 1 1 16 0Z"/><circle cx="12" cy="10" r="2.8"/>',
  clock: '<circle cx="12" cy="14" r="8.5"/><path d="M10 2h4m-2 0v3m7 1 1.5-1.5M12 14l3-4"/>',
  flag: '<path d="M4 22V4q4-3 8-.5t9-.5v11q-5 3-9 .5T4 15"/><path d="M9 3v10m7-8v10M4 9q4-3 8-.5t9-.5" stroke-width="1.5"/>',
  trophy: '<path d="M6 3h12v6a6 6 0 0 1-12 0zM6 5H2q0 7 6 7m10-7h4q0 7-6 7m-4 3v6m-4 0h8"/>',
  camera: '<path d="M3 7h4l2-3h6l2 3h4v13H3z"/><circle cx="12" cy="13" r="4"/>',
  pause: '<path d="M8 5v14m8-14v14" stroke-width="4.6" stroke-linecap="square"/>',
  restart: '<path d="M3.5 4v6H10M4 9a9 9 0 1 1-.2 6"/>',
  reset: '<path d="M4 17v3m16-3v3M3 17v-5l3-6h12l3 6v5H3ZM6 13h2m8 0h2M4 10h16"/>',
  close: '<path d="m5 5 14 14M19 5 5 19"/>',
  menu: '<path d="M3 11 12 3l9 8v10h-6v-7H9v7H3Z"/>',
  left: '<path d="M16 4 8 12l8 8" stroke-width="3"/>',
  right: '<path d="m8 4 8 8-8 8" stroke-width="3"/>',
  gas: '<rect x="6" y="2" width="12" height="20" rx="3"/><path d="M10 6v12m4-12v12"/>',
  brake: '<rect x="3" y="4" width="18" height="16" rx="3"/><path d="M7 8h10M7 12h10M7 16h10"/>',
  handbrake: '<circle cx="12" cy="12" r="7"/><path d="M4 5Q-2 12 4 19M20 5q6 7 0 14M12 9v3m0 3v.3"/>',
}
export function icon(name) {
  return (
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
    icons[name] +
    '</svg>'
  )
}
