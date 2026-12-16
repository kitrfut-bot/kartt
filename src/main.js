import '@fontsource/barlow/latin-600.css'
import '@fontsource/barlow/latin-700.css'
import '@fontsource/barlow/latin-800.css'
import '@fontsource/barlow/latin-900-italic.css'
import '@fontsource/barlow-condensed/latin-700.css'
import '@fontsource/barlow-condensed/latin-800-italic.css'
import '@fontsource-variable/cairo'
import { createScene } from './scene.js'
import { Vehicle } from './physics.js'
import { route } from './route.js'
import { GameAudio } from './audio.js'
import { controls } from './input.js'
import { createUI } from './ui.js'
import { loadPrefs, savePrefs } from './strings.js'

const root = document.querySelector('#game')
const canvas = document.querySelector('#world')
const touch = navigator.maxTouchPoints > 0 || matchMedia('(any-pointer: coarse)').matches
const prefs = loadPrefs(touch)
const audio = new GameAudio()
const ui = createUI(root, prefs, touch)
const v = new Vehicle(route)
const run = {}
const step = 1 / 120
let screen = 'menu',
  previous = 'menu',
  pausedFrom,
  hood = false,
  request,
  last,
  accumulator
const active = () => screen === 'race' || screen === 'countdown'
const input = controls(root, active, action)

await document.fonts.load('italic 900 40px "Barlow"')
const scene = await createScene(canvas)
scene.graphics(prefs.graphics)
audio.configure(prefs)

function draw(dt = 0) {
  const menu = screen === 'menu' || (['settings', 'controls', 'tutorial'].includes(screen) && previous === 'menu')
  const keys = input.read(prefs.sensitivity)
  scene.draw(v, { menu, hood, brake: keys.brake || keys.handbrake, dt })
}

function show(next) {
  cancelAnimationFrame(request)
  if (!active() || (next !== 'race' && next !== 'countdown')) input.release()
  if (next === 'menu') {
    v.reset()
    hood = false
  }
  screen = next
  ui.render(screen, run)
  if (active()) {
    ui.update(run, v)
    last = performance.now()
    request = requestAnimationFrame(frame)
  } else {
    audio.update({ active: false })
    if (next === 'menu') draw()
  }
}

function startRun() {
  v.reset()
  input.release()
  accumulator = 0
  Object.assign(run, { gates: 0, elapsed: 0, remaining: 3, message: '3', notice: 0, record: false })
  show('countdown')
  audio.cue('tick')
}

function pause() {
  if (!active()) return
  pausedFrom = screen
  show('paused')
}

function action(name) {
  audio.unlock()
  if (name !== 'sound') audio.cue('click')
  switch (name) {
    case 'start':
      previous = 'menu'
      if (!prefs.tutored) show('tutorial')
      else startRun()
      break
    case 'ready':
      prefs.tutored = true
      savePrefs(prefs)
      startRun()
      break
    case 'restart':
      startRun()
      break
    case 'pause':
      pause()
      break
    case 'resume':
      show(pausedFrom)
      break
    case 'menu':
      show('menu')
      break
    case 'escape':
      if (active()) pause()
      else if (screen === 'paused') show(pausedFrom)
      else if (screen === 'results') show('menu')
      else if (screen !== 'menu') show(previous)
      break
    case 'close':
      show(previous)
      break
    case 'controls':
    case 'settings':
      previous = screen
      show(name)
      break
    case 'reset':
      v.reset(v.s)
      if (screen === 'race') notify(ui.t('recovered'))
      break
    case 'camera':
      hood = !hood
      break
    case 'language':
      prefs.lang = prefs.lang === 'ar' ? 'en' : 'ar'
      savePrefs(prefs)
      ui.render(screen, run)
      break
    case 'sound':
      prefs.muted = !prefs.muted
      audio.configure(prefs)
      savePrefs(prefs)
      ui.soundIcon()
      audio.cue('click')
      break
  }
}

root.addEventListener('click', (e) => {
  const button = e.target.closest('button')
  if (!button) return
  const { action: name, option, value } = button.dataset
  if (name) action(name)
  else if (option) {
    prefs[option] = value
    savePrefs(prefs)
    audio.cue('click')
    if (option === 'graphics') {
      scene.graphics(value)
      draw()
    }
    for (const el of button.parentElement.children) el.setAttribute('aria-pressed', el === button)
  }
})
root.addEventListener('input', (e) => {
  const key = e.target.dataset.slider
  if (!key) return
  prefs[key] = e.target.valueAsNumber / 100
  audio.configure(prefs)
  savePrefs(prefs)
})

function notify(message) {
  run.notice = 1.08
  run.message = message
}

function progress(keys, dt) {
  accumulator += Math.min(dt, 0.25)
  run.notice -= dt
  if (run.notice <= 0) run.message = ''
  while (accumulator >= step) {
    accumulator -= step
    v.step(step, keys)
    run.elapsed += step
    if (v.s >= route.gates[run.gates]) {
      run.gates++
      if (run.gates === route.gates.length) {
        run.record = !prefs.best || run.elapsed < prefs.best
        if (run.record) {
          prefs.best = run.elapsed
          savePrefs(prefs)
        }
        audio.cue('finish')
        return true
      }
      audio.cue('checkpoint')
      notify(ui.t('gate') + ' ' + run.gates + ' / ' + route.gates.length)
    }
  }
  // A slow render must not give a faster recorded time.
  run.elapsed += Math.max(0, dt - 0.25)
  return false
}

function frame(now) {
  let dt = Math.max(0, (now - last) / 1000)
  last = now
  const keys = input.read(prefs.sensitivity)
  if (screen === 'countdown') {
    const before = Math.ceil(run.remaining)
    run.remaining -= dt
    if (run.remaining <= 0) {
      screen = 'race'
      dt = -run.remaining
      notify(ui.t('go'))
      audio.cue('go')
    } else if (Math.ceil(run.remaining) !== before) {
      run.message = String(Math.ceil(run.remaining))
      audio.cue('tick')
    }
  }
  const finished = screen === 'race' && progress(keys, dt)
  audio.update({
    speed: v.speed,
    gas: keys.gas,
    brake: keys.brake,
    handbrake: keys.handbrake,
    active: true,
    slip: v.slip,
    impact: v.impact,
  })
  ui.update(run, v)
  draw(dt)
  if (finished) show('results')
  else request = requestAnimationFrame(frame)
}

window.addEventListener('resize', () => {
  scene.resize()
  if (!active()) draw()
})
document.addEventListener('visibilitychange', () => {
  if (document.hidden) {
    pause()
    audio.suspend()
  }
})
canvas.addEventListener('webglcontextlost', () => {
  pause()
  const loading = document.querySelector('#loading')
  loading.querySelector('span').textContent = ui.t('lost')
  const reload = loading.querySelector('button')
  reload.textContent = ui.t('reload')
  reload.hidden = false
  loading.hidden = false
})
show('menu')
document.querySelector('#loading').hidden = true
