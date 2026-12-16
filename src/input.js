const keys = {
  KeyW: 'gas',
  ArrowUp: 'gas',
  KeyS: 'brake',
  ArrowDown: 'brake',
  KeyA: 'left',
  ArrowLeft: 'left',
  KeyD: 'right',
  ArrowRight: 'right',
  Space: 'handbrake',
}

export function controls(root, active, action) {
  const down = new Set()
  const pointers = new Map()
  const held = (key) => {
    for (const code of down) if (keys[code] === key) return true
    for (const button of pointers.values()) if (button.dataset.hold === key) return true
    return false
  }
  const input = {}
  function read(sensitivity) {
    input.gas = held('gas')
    input.brake = held('brake')
    input.handbrake = held('handbrake')
    input.steer = Number(held('right')) - Number(held('left'))
    input.sensitivity = sensitivity
    return input
  }

  function release() {
    down.clear()
    for (const el of pointers.values()) el.classList.remove('pressed')
    pointers.clear()
  }
  window.addEventListener('keydown', (event) => {
    if (event.metaKey || event.ctrlKey || event.altKey) return
    const code = event.code
    if (code === 'Escape') {
      if (!event.repeat) action('escape')
      return
    }
    if (!active()) return
    if (keys[code]) {
      event.preventDefault()
      down.add(code)
    } else if (!event.repeat && (code === 'KeyC' || code === 'KeyR')) {
      action(code === 'KeyC' ? 'camera' : 'reset')
    }
  })
  window.addEventListener('keyup', (event) => down.delete(event.code))
  window.addEventListener('blur', release)
  root.addEventListener('pointerdown', (event) => {
    const el = event.target.closest('[data-hold]')
    if (!el || !active()) return
    event.preventDefault()
    el.setPointerCapture(event.pointerId)
    el.classList.add('pressed')
    pointers.set(event.pointerId, el)
    if (event.pointerType === 'touch') navigator.vibrate?.(10)
  })
  function up(event) {
    const el = pointers.get(event.pointerId)
    pointers.delete(event.pointerId)
    if (el && !held(el.dataset.hold)) el.classList.remove('pressed')
  }
  for (const type of ['pointerup', 'pointercancel', 'lostpointercapture']) root.addEventListener(type, up)
  root.addEventListener('contextmenu', (event) => event.preventDefault())
  return { read, release }
}
