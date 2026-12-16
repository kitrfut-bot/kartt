const redlineSpeeds = [14, 23, 33, 44, 56, 70] // m/s
const unit = value => Math.max(0, Math.min(1, value))

function gain(output, level) {
  const node = output.context.createGain()
  node.gain.value = level
  node.connect(output)
  return node
}

function layer(source, output) {
  const volume = gain(output, 0)
  source.connect(volume)
  return { frequency: source.frequency, level: volume.gain }
}

function tune(layer, now, frequency, level, response = 0.06) {
  layer.frequency.setTargetAtTime(frequency, now, response)
  layer.level.setTargetAtTime(level, now, response)
}

export class GameAudio {
  muted = false
  engine = 0.75
  effects = 0.8

  async unlock() {
    const Context = globalThis.AudioContext || globalThis.webkitAudioContext
    if (!Context) return
    try {
      if (!this.ctx) {
        const ctx = new Context()
        this.motor = gain(ctx.destination, this.muted ? 0 : this.engine)
        this.fx = gain(ctx.destination, this.muted ? 0 : this.effects)
        this.ctx = ctx
      }
      this.suspended = false
      if (this.ctx.state !== 'running') await this.ctx.resume()
    } catch {
      // Audio may be unavailable or require another user gesture.
    }
  }

  configure({ muted = this.muted, engine = this.engine, effects = this.effects }) {
    this.muted = muted
    this.engine = unit(engine)
    this.effects = unit(effects)
    if (!this.ctx) return
    const now = this.ctx.currentTime
    this.motor.gain.setTargetAtTime(muted ? 0 : this.engine, now, 0.012)
    this.fx.gain.setTargetAtTime(muted ? 0 : this.effects, now, 0.012)
    if (muted) this.#stopDrive()
  }

  suspend() {
    this.suspended = true
    this.#stopDrive()
    this.ctx?.suspend().catch(() => {})
  }

  #startDrive() {
    const ctx = this.ctx
    const sources = []
    const oscillator = harmonics => {
      const osc = ctx.createOscillator()
      osc.setPeriodicWave(ctx.createPeriodicWave(new Float32Array(harmonics.length), Float32Array.from(harmonics)))
      osc.frequency.value = 16
      sources.push(osc)
      return layer(osc, this.motor)
    }

    // One reusable mono noise bed feeds the different road and air bands.
    if (!this.noise) {
      this.noise = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate)
      const data = this.noise.getChannelData(0)
      for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1
    }
    const noise = ctx.createBufferSource()
    noise.buffer = this.noise
    noise.loop = true
    sources.push(noise)
    const band = (type, q, output = this.fx) => {
      const filter = ctx.createBiquadFilter()
      filter.type = type
      filter.Q.value = q
      noise.connect(filter)
      return layer(filter, output)
    }

    // Three firing pulses per revolution, with a brighter intake under load.
    const exhaust = oscillator([0, 0.45, 0.22, 1, 0.14, 0.08, 0.36, 0, 0, 0.13])
    const intake = oscillator([0, 0, 0.24, 0.4, 0.1, 0.14, 1, 0.06, 0.1, 0.55, 0, 0, 0.26])
    const growl = band('bandpass', 1.3, this.motor)
    const road = band('lowpass', 0)
    const wind = band('bandpass', 0.7)
    const skid = band('bandpass', 7)
    for (const source of sources) source.start()
    this.drive = {
      sources, exhaust, intake, growl, road, wind, skid,
      gear: 0, shiftUntil: 0, lastImpact: 0, nextBump: 0, nextUpdate: 0,
    }
  }

  #stopDrive() {
    if (!this.drive) return
    const now = this.ctx.currentTime
    const { sources, exhaust, intake, growl, road, wind, skid } = this.drive
    for (const voice of [exhaust, intake, growl, road, wind, skid]) {
      voice.level.setTargetAtTime(0, now, 0.01)
    }
    for (const source of sources) source.stop(this.suspended ? now : now + 0.07)
    this.drive = null
  }

  update({ speed = 0, gas, brake, handbrake, slip = 0, impact = 0, active }) {
    if (!this.ctx || this.suspended || this.muted || !active) {
      this.#stopDrive()
      return
    }
    if (!this.drive) this.#startDrive()
    const d = this.drive
    const now = this.ctx.currentTime
    if (impact > d.lastImpact + 0.05 && now >= d.nextBump) {
      this.#tone(now, 146, 0.22, 0.26 * impact, 42)
      d.road.level.setValueAtTime(d.road.level.value + 0.8 * impact, now)
      d.nextBump = now + 0.14
      d.nextUpdate = now
    }
    d.lastImpact = impact
    if (now < d.nextUpdate) return
    d.nextUpdate = now + 1 / 40

    const v = Math.abs(speed)
    const reverse = speed < 0
    const previous = d.gear
    if (reverse) d.gear = 0
    while (!reverse && d.gear < redlineSpeeds.length - 1 && v > redlineSpeeds[d.gear]) d.gear++
    while (d.gear > 0 && v < redlineSpeeds[d.gear - 1] * 0.78) d.gear--
    if (d.gear > previous) d.shiftUntil = now + 0.11
    const load = (reverse ? brake : gas) && now >= d.shiftUntil ? 1 : 0
    const revs = unit(v / redlineSpeeds[d.gear])
    const idle = 920 + 700 * load + 26 * Math.sin(now * 9)
    const rpm = Math.max(idle, 6300 * revs + 250 * load)
    const hz = rpm / 60
    tune(d.exhaust, now, hz, 0.105 + 0.055 * revs + 0.045 * load, 0.075)
    tune(d.intake, now, hz * 1.004, 0.015 + load * (0.06 + 0.045 * revs))
    tune(d.growl, now, 150 + hz * 4, 0.07 + 0.16 * load)

    const pace = unit(v / 46)
    const braking = reverse ? gas : brake
    const scrub = Math.max(slip, handbrake ? 1 : braking ? 0.34 : 0) * unit(v / 6)
    tune(d.road, now, 130 + 360 * pace, 0.38 * Math.sqrt(pace), 0.035)
    tune(d.wind, now, 620 + 800 * pace, 0.17 * pace * pace, 0.16)
    tune(d.skid, now, 850 + scrub * 420 + pace * 290 + 48 * Math.sin(now * 22), 0.72 * scrub, 0.035)
  }

  #tone(start, frequency, duration, level, endFrequency = frequency) {
    const osc = this.ctx.createOscillator()
    const volume = gain(this.fx, 0)
    osc.type = 'triangle'
    osc.frequency.setValueAtTime(frequency, start)
    osc.frequency.exponentialRampToValueAtTime(endFrequency, start + duration)
    volume.gain.setValueAtTime(0, start)
    volume.gain.linearRampToValueAtTime(level, start + 0.005)
    volume.gain.exponentialRampToValueAtTime(0.0001, start + duration)
    osc.connect(volume)
    osc.start(start)
    osc.stop(start + duration)
  }

  cue(name) {
    if (!this.ctx || this.suspended || this.muted || !this.effects) return
    const now = this.ctx.currentTime
    switch (name) {
      case 'click': this.#tone(now, 880, 0.065, 0.09, 460); break
      case 'tick': this.#tone(now, 554, 0.2, 0.15); break
      case 'go': this.#tone(now, 1108, 0.48, 0.2); break
      case 'checkpoint':
        this.#tone(now, 740, 0.24, 0.14)
        this.#tone(now + 0.08, 1108, 0.32, 0.13)
        break
      case 'finish':
        for (const [i, hz] of [554, 698, 831, 1108].entries()) {
          this.#tone(now + i * 0.12, hz, i === 3 ? 0.75 : 0.38, 0.16)
        }
    }
  }
}
