import { icon } from './icons.js'
import { route } from './route.js'
import { time, translate } from './strings.js'

const total = route.gates.length

export function createUI(root, prefs, touch) {
  const t = (key) => translate(prefs.lang, key)
  const svg = (name) => icon(name)
  const sound = () => (prefs.muted ? 'mute' : 'sound')
  const soundText = () => (prefs.muted ? 'unmute' : 'mute')
  const number = (n) => `<bdi dir="ltr">${n}</bdi>`
  const btn = (action, key, image, cls = 'secondary', label = true) =>
    `<button class="${cls}" data-action="${action}" aria-label="${t(key)}" title="${t(key)}">
      ${image ? svg(image) : ''}${label ? '<span>' + t(key) + '</span>' : ''}
    </button>`
  const tool = (action, key = action, image = action) => btn(action, key, image, 'tool', false)
  const audioButton = () => tool('sound', soundText(), sound())
  const langButton = () => `<button data-action="language" class="tool language">${svg('globe')}
    <span lang="${prefs.lang === 'en' ? 'ar' : 'en'}">${prefs.lang === 'en' ? 'العربية' : 'English'}</span></button>`
  const best = () => `<div class="best">${svg('trophy')} ${t('best')} ${number(time(prefs.best))}</div>`

  function menu() {
    return `<section class="home">
      <header><div class="location">${svg('pin')}<span>${t('location')}<i></i>${t('country')}</span></div>
        <nav>${langButton()}${audioButton()}</nav></header>
      <div class="launch">
        <h1><img src="/title.svg" alt="Fayfa Rush"></h1>
        <div class="course"><span>${svg('clock')}${t('trial')}</span><i></i>
          <span>${(route.length / 1000).toFixed(2)} ${t('km')}</span><i></i>
          <span>${total} ${t('checkpoints')}</span>
        </div>
        <button class="primary start" data-action="start">${svg('play')}<span>${t('start')}</span><em aria-hidden="true"></em></button>
        <div class="options">${btn('controls', 'controls', 'controls')}${btn('settings', 'settings', 'settings')}</div>
      </div>
      <footer>${best()}</footer>
    </section>`
  }

  function guide(first) {
    const rows = touch
      ? [
          ['steer', 'left', 'right'],
          ['gas', 'gas'],
          ['brake', 'brake'],
          ['handbrake', 'handbrake'],
          ['camera', 'camera'],
          ['reset', 'reset'],
          ['pause', 'pause'],
        ]
      : [
          ['gas', 'W', '↑'],
          ['brake', 'S', '↓'],
          ['steer', 'A', 'D', '←', '→'],
          ['handbrake', 'Space'],
          ['camera', 'C'],
          ['reset', 'R'],
          ['pause', 'Esc'],
        ]
    return `<p>${t('guide')} ${touch ? t('touchGuide') : ''}</p>
      <div class="guide">${rows
        .map(
          ([key, ...keys]) => `
        <div class="row">${t(key)}<div class="keys" dir="ltr">
        ${keys.map((k) => '<kbd>' + (touch ? svg(k) : k) + '</kbd>').join('')}</div></div>`,
        )
        .join('')}</div>
      ${first ? btn('ready', 'ready', 'play', 'primary') : ''}`
  }

  function settings() {
    const tabs = (key, options) => `<div class="row"><span>${t(key)}</span><div class="segment">
      ${options.map((value) => `<button data-option="${key}" data-value="${value}" aria-pressed="${prefs[key] === value}">${t(value)}</button>`).join('')}
    </div></div>`
    const slider = (key, min = 0, max = 100) => `<label class="row">${t(key)}
      <input type="range" dir="ltr" data-slider="${key}" value="${Math.round(100 * prefs[key])}" min="${min}" max="${max}" step="1"></label>`
    return `<div class="row">${t('language')}${langButton()}</div>
      ${tabs('graphics', ['low', 'medium', 'high'])}
      <div class="row">${t('sound')}${audioButton()}</div>
      ${slider('engine')}${slider('effects')}${slider('sensitivity', 50, 150)}
      ${tabs('layout', ['left', 'right'])}`
  }

  function overlay(screen, run) {
    let title, content
    if (screen === 'tutorial' || screen === 'controls') {
      title = screen === 'tutorial' ? 'drive' : 'controls'
      content = guide(screen === 'tutorial')
    } else if (screen === 'settings') {
      title = 'settings'
      content = settings()
    } else if (screen === 'paused') {
      title = 'paused'
      content = `<div class="pauseActions">
        ${btn('resume', 'resume', 'play', 'primary')}
        ${btn('restart', 'restart', 'restart')}
        ${btn('settings', 'settings', 'settings')}
        ${btn('menu', 'menu', 'menu')}</div>`
    } else {
      title = 'done'
      content = `<div class="results">
        <div class="resultTime">${number(time(run.elapsed))}</div>
        ${run.record ? '<div class="record">' + svg('trophy') + t('record') + '</div>' : ''}
        <div class="row">${t('checkpoints')} ${number(run.gates + ' / ' + total)}</div>
        <div class="row">${t('best')} ${number(time(prefs.best))}</div>
        ${btn('restart', 'retry', 'restart', 'primary')}
        ${btn('menu', 'menu', 'menu')}</div>`
    }
    const dismiss = !['paused', 'results'].includes(screen) ? tool('close') : ''
    return `<div class="shade"><section class="panel" role="dialog" aria-modal="true" aria-labelledby="panelTitle">
      <div class="panelTop"><h2 id="panelTitle">${t(title)}</h2>${dismiss}</div>${content}</section></div>`
  }

  function pedals() {
    const hold = (key) => `<button class="hold ${key}" data-hold="${key}" aria-label="${t(key)}">${svg(key)}</button>`
    return `<div class="pedals ${prefs.layout === 'right' ? 'mirrored' : ''}" dir="ltr">
      <div class="steer">${hold('left')}${hold('right')}</div>
      <div class="feet">${hold('handbrake')}${hold('brake')}${hold('gas')}</div>
    </div>`
  }

  function hud() {
    return `<section class="hud ${touch ? 'touch' : ''}">
      <div class="raceBar">
        <div class="timing"><div class="live"><bdi id="timer" dir="ltr"></bdi><small>${t('rec')}</small></div>${best()}</div>
        <div class="checkpoints">${svg('flag')}<bdi dir="ltr"><span id="gates"></span> / ${total}</bdi></div>
        <nav>${tool('camera')}${tool('reset')}${tool('restart')}${audioButton()}${tool('pause')}</nav>
      </div>
      <div class="progress"><i id="distance"></i></div>
      <div class="speed"><bdi id="speed" dir="ltr"></bdi><span>${t('speed')}</span></div>
      <div class="message" role="status" hidden></div>
      ${touch ? pedals() : ''}
    </section>`
  }

  let refs
  function render(screen, run) {
    document.documentElement.dir = prefs.lang === 'ar' ? 'rtl' : 'ltr'
    document.documentElement.lang = prefs.lang
    const racing = screen === 'race' || screen === 'countdown'
    root.innerHTML = screen === 'menu' ? menu() : racing ? hud() : overlay(screen, run)
    if (racing) {
      refs = {
        timer: root.querySelector('#timer'),
        speed: root.querySelector('#speed'),
        gates: root.querySelector('#gates'),
        message: root.querySelector('.message'),
        distance: root.querySelector('#distance'),
      }
    }
  }
  function soundIcon() {
    const el = root.querySelector('[data-action="sound"]')
    el.innerHTML = svg(sound())
    el.title = t(soundText())
    el.setAttribute('aria-label', el.title)
  }
  function update(run, vehicle) {
    refs.timer.textContent = time(run.elapsed)
    refs.speed.textContent = (vehicle.speed < -0.1 ? 'R ' : '') + Math.round(Math.abs(vehicle.speed) * 3.6)
    refs.gates.textContent = run.gates
    refs.distance.style.transform = 'scaleX(' + Math.max(0, vehicle.s / route.length) + ')'
    refs.message.hidden = !run.message
    if (run.message) {
      refs.message.textContent = run.message
      refs.message.classList.toggle('big', run.message.length <= 5)
    }
  }
  return { render, update, t, soundIcon }
}
