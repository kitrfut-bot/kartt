export class Sounds {
  constructor() {
    this.enabled = true;
    this.lastPlayed = new Map();
  }

  setEnabled(enabled) {
    this.enabled = Boolean(enabled);
    if (this.output) {
      this.output.gain.setTargetAtTime(this.enabled ? 1 : 0, this.context.currentTime, 0.004);
    }
  }

  async unlock() {
    const Audio = globalThis.AudioContext || globalThis.webkitAudioContext;
    if (!this.enabled || !Audio) return;
    try {
      if (!this.context || this.context.state === 'closed') {
        const ctx = new Audio();
        this.output = ctx.createGain();
        this.output.connect(ctx.destination);
        this.noise = ctx.createBuffer(1, Math.ceil(ctx.sampleRate * 0.3), ctx.sampleRate);
        const samples = this.noise.getChannelData(0);
        for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1;
        this.context = ctx;
        this.lastPlayed.clear();
      }
      if (this.context.state !== 'running') await this.context.resume();
    } catch {
      // A browser may deny audio until another user gesture.
    }
  }

  play(name) {
    const ctx = this.context;
    if (!this.enabled || ctx?.state !== 'running') return;
    const now = ctx.currentTime;
    const cooldown = name === 'step' ? 0.15 : 0.055;
    if (now - (this.lastPlayed.get(name) ?? -Infinity) < cooldown) return;

    const pitch = 0.96 + Math.random() * 0.08;
    const shape = (node, start, duration, volume, attack) => {
      const amp = ctx.createGain();
      amp.gain.setValueAtTime(0, start);
      amp.gain.linearRampToValueAtTime(volume, start + attack);
      amp.gain.linearRampToValueAtTime(volume * 0.4, start + duration * 0.4);
      amp.gain.exponentialRampToValueAtTime(0.0001, start + duration);
      node.connect(amp);
      amp.connect(this.output);
    };
    const tap = (from, to, duration, volume) => {
      const tone = ctx.createOscillator();
      tone.frequency.setValueAtTime(from * pitch, now);
      tone.frequency.exponentialRampToValueAtTime(to * pitch, now + duration);
      shape(tone, now, duration, volume, 0.003);
      tone.start(now);
      tone.stop(now + duration);
    };
    const rustle = (from, to, duration, volume, delay = 0) => {
      const start = now + delay;
      const source = ctx.createBufferSource();
      source.buffer = this.noise;
      const band = ctx.createBiquadFilter();
      band.type = 'bandpass';
      band.frequency.setValueAtTime(from * pitch, start);
      band.frequency.exponentialRampToValueAtTime(to * pitch, start + duration);
      source.connect(band);
      shape(band, start, duration, volume, 0.009);
      source.start(start, Math.random() * (this.noise.duration - duration));
      source.stop(start + duration);
    };

    switch (name) {
      case 'select':
        tap(640, 860, 0.065, 0.05);
        break;
      case 'place':
        tap(300, 115, 0.11, 0.11);
        rustle(1400, 4200, 0.075, 0.15);
        rustle(3000, 950, 0.085, 0.1, 0.035);
        break;
      case 'break':
        rustle(3500, 1100, 0.11, 0.18);
        rustle(1500, 5000, 0.14, 0.15, 0.042);
        break;
      case 'jump':
        tap(230, 590, 0.17, 0.065);
        rustle(900, 2500, 0.13, 0.075);
        break;
      case 'step':
        tap(155, 95, 0.065, 0.04);
        rustle(1700, 850, 0.085, 0.07);
        break;
      case 'open':
        rustle(700, 3200, 0.2, 0.13);
        tap(395, 660, 0.14, 0.042);
        break;
      case 'close':
        rustle(2600, 700, 0.17, 0.12);
        tap(530, 285, 0.12, 0.04);
        break;
      default:
        return;
    }
    this.lastPlayed.set(name, now);
  }
}
