export const labels = {
  start: 'Start Run',
  controls: 'Controls',
  settings: 'Settings',
  location: 'Fayfa, Jazan',
  country: 'Saudi Arabia',
  trial: 'Time trial',
  km: 'km',
  speed: 'km/h',
  checkpoints: 'Checkpoints',
  gate: 'Checkpoint',
  best: 'Personal best',
  resume: 'Resume',
  paused: 'Run paused',
  restart: 'Restart run',
  menu: 'Main menu',
  reset: 'Reset car',
  camera: 'Change camera',
  mute: 'Mute sound',
  unmute: 'Enable sound',
  pause: 'Pause',
  retry: 'Retry',
  gas: 'Accelerate',
  brake: 'Brake / reverse',
  handbrake: 'Handbrake',
  steer: 'Steer',
  left: 'Left',
  right: 'Right',
  layout: 'Steering side',
  sensitivity: 'Steering sensitivity',
  graphics: 'Graphics',
  high: 'High',
  medium: 'Medium',
  low: 'Low',
  sound: 'Sound',
  engine: 'Engine',
  effects: 'Effects',
  close: 'Back',
  drive: 'Ready to drive?',
  guide: 'Pass every gate and reach the finish as fast as you can.',
  touchGuide: 'Hold a pedal and steer at the same time. Turn your phone sideways for a wider view.',
  go: 'Go!',
  rec: 'REC',
  split: 'Run time',
  done: 'Run complete',
  record: 'New personal best',
  ready: 'Let’s go',
  recovered: 'Back on track',
  reverse: 'Reverse',
  lost: 'The 3D display stopped. Reload to restore the course.',
  reload: 'Reload',
}

export function time(value) {
  if (!Number.isFinite(value)) return '--:--.---'
  const ms = Math.floor(value * 1000)
  const pad = (n, d = 2) => String(n).padStart(d, '0')
  return pad(Math.floor(ms / 60000)) + ':' + pad(Math.floor(ms / 1000) % 60) + '.' + pad(ms % 1000, 3)
}

export function loadPrefs(touch) {
  const prefs = {
    graphics: touch ? 'medium' : 'high',
    muted: false,
    engine: 0.62,
    effects: 0.76,
    sensitivity: 1,
    layout: 'left',
    tutored: false,
    best: null,
  }
  try {
    const saved = JSON.parse(localStorage.getItem('fayfa.v1'))
    if (!saved) return prefs
    for (const key of ['engine', 'effects', 'sensitivity', 'muted', 'tutored']) {
      if (typeof saved[key] === typeof prefs[key]) prefs[key] = saved[key]
    }
    if (saved.best > 0 && Number.isFinite(saved.best)) prefs.best = saved.best
    if (['low', 'medium', 'high'].includes(saved.graphics)) prefs.graphics = saved.graphics
    if (saved.layout === 'right') prefs.layout = 'right'
  } catch {
    /* Storage is optional in private browsing. */
  }
  return prefs
}
export function savePrefs(prefs) {
  try {
    localStorage.setItem('fayfa.v1', JSON.stringify(prefs))
  } catch {
    /* Keep session preferences. */
  }
}
