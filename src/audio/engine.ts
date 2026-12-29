import { clamp } from '../core/geometry';
import { Random } from '../core/random';
import type { TowerKind } from '../data/combatConfig';
import type { Effect } from '../game/model';
import type { Settings } from '../persistence/storage';

type Voice = 'weapon' | 'impact' | 'event' | 'ui';
const LIMIT: Record<Voice, number> = { weapon: 7, impact: 5, event: 3, ui: 2 };
const GAP: Record<Voice, number> = { weapon: 0.033, impact: 0.052, event: 0.065, ui: 0.045 };
type Tone = readonly [OscillatorType, number, number, number, number];
const WEAPONS: Record<TowerKind, Tone> = {
  pulse: ['triangle', 395, 145, 0.095, 0.16], rail: ['sawtooth', 168, 47, 0.38, 0.17],
  plasma: ['sine', 135, 273, 0.28, 0.21], tesla: ['square', 628, 253, 0.105, 0.08],
  gravity: ['triangle', 142, 56, 0.64, 0.13], missile: ['sawtooth', 234, 81, 0.31, 0.13],
  drone: ['triangle', 340, 495, 0.105, 0.1], singularity: ['sine', 80, 440, 0.77, 0.25],
};

export class VoidAudio {
  private readonly random = new Random(0x8eb60d);
  private readonly music: GainNode;
  private readonly sfx: GainNode;
  private readonly master: GainNode;
  private readonly combat: GainNode;
  private readonly noise: AudioBuffer;
  private readonly voices: Record<Voice, number[]> = { weapon: [], impact: [], event: [], ui: [] };
  private readonly last: Record<Voice, number> = { weapon: -1, impact: -1, event: -1, ui: -1 };
  private readonly ambient: OscillatorNode[] = [];
  private beat = 0;
  private note = 0;

  constructor(private readonly ctx: BaseAudioContext) {
    this.music = ctx.createGain();
    this.sfx = ctx.createGain();
    this.master = ctx.createGain();
    this.combat = ctx.createGain();
    this.combat.gain.value = 0;
    this.music.gain.value = 0;
    this.sfx.gain.value = 0;
    this.master.gain.value = 0;
    const compressor = ctx.createDynamicsCompressor();
    compressor.threshold.value = -16;
    compressor.knee.value = 14;
    compressor.ratio.value = 10;
    compressor.attack.value = 0.004;
    compressor.release.value = 0.13;
    const peakStop = ctx.createWaveShaper();
    const curve = new Float32Array(4097);
    for (let i = 0; i < curve.length; i++) curve[i] = 0.94 * Math.tanh((i / (curve.length - 1) * 2 - 1) * 1.36);
    peakStop.curve = curve;
    this.combat.connect(this.music);
    this.music.connect(this.master); this.sfx.connect(this.master);
    this.master.connect(compressor); compressor.connect(peakStop); peakStop.connect(ctx.destination);
    this.noise = ctx.createBuffer(1, Math.ceil(ctx.sampleRate * 1.35), ctx.sampleRate);
    const channel = this.noise.getChannelData(0);
    let low = 0;
    for (let i = 0; i < channel.length; i++) { low = low * 0.73 + this.random.between(-0.27, 0.27); channel[i] = low * 1.7; }
  }

  configure(settings: Settings): void {
    const now = this.ctx.currentTime;
    this.master.gain.setTargetAtTime(settings.mute ? 0 : settings.master, now, 0.035);
    this.music.gain.setTargetAtTime(settings.music * 0.65, now, 0.065);
    this.sfx.gain.setTargetAtTime(settings.sfx * 0.85, now, 0.035);
  }

  startMusic(): void {
    if (this.ambient.length) return;
    const drift = this.ctx.createBiquadFilter();
    drift.type = 'lowpass'; drift.frequency.value = 385; drift.Q.value = 0.3;
    drift.connect(this.music);
    for (const [index, pitch] of [55, 82.41, 110.4, 130.81].entries()) {
      const osc = this.ctx.createOscillator();
      const gain = this.ctx.createGain();
      osc.type = index === 1 ? 'sine' : 'triangle';
      osc.frequency.value = pitch;
      gain.gain.value = [0.07, 0.05, 0.026, 0.018][index] ?? 0.01;
      osc.connect(gain); gain.connect(drift); osc.start(); this.ambient.push(osc);
    }
    const mod = this.ctx.createOscillator();
    const amount = this.ctx.createGain();
    mod.frequency.value = 0.071; amount.gain.value = 109;
    mod.connect(amount); amount.connect(drift.frequency); mod.start(); this.ambient.push(mod);
  }

  update(intensity: number): void {
    const now = this.ctx.currentTime;
    if (now < this.beat) return;
    this.combat.gain.setTargetAtTime(clamp(intensity, 0, 1) * 0.47, now, 0.5);
    this.beat = now + 0.38;
    if (intensity > 0.02) {
      const phrase = [55, 55, 82.41, 65.4, 55, 98, 73.42, 65.4];
      const pitch = phrase[this.note++ % phrase.length] ?? 55;
      this.tone(['triangle', pitch * 1.8, pitch * 0.9, 0.35, 0.27], now + 0.025, this.combat);
    }
  }

  private allow(category: Voice, time: number, duration: number): boolean {
    const running = this.voices[category];
    for (let i = running.length - 1; i >= 0; i--) if ((running[i] ?? 0) <= time) running.splice(i, 1);
    if (running.length >= LIMIT[category] || time - this.last[category] < GAP[category]) return false;
    running.push(time + duration);
    this.last[category] = time;
    return true;
  }

  private tone(shape: Tone, start: number, destination = this.sfx): void {
    const [wave, pitch, endPitch, duration, volume] = shape;
    const osc = this.ctx.createOscillator();
    const envelope = this.ctx.createGain();
    const filter = this.ctx.createBiquadFilter();
    filter.type = 'lowpass'; filter.frequency.value = Math.min(3200, Math.max(220, pitch * 3.9)); filter.Q.value = 0.35;
    osc.type = wave;
    osc.frequency.setValueAtTime(Math.max(24, pitch), start);
    osc.frequency.exponentialRampToValueAtTime(Math.max(24, endPitch), start + duration);
    envelope.gain.setValueAtTime(0.0001, start);
    envelope.gain.linearRampToValueAtTime(volume, start + Math.min(0.02, duration * 0.18));
    envelope.gain.exponentialRampToValueAtTime(0.0001, start + duration);
    osc.connect(filter); filter.connect(envelope); envelope.connect(destination);
    osc.start(start); osc.stop(start + duration + 0.025);
    osc.onended = () => { osc.disconnect(); filter.disconnect(); envelope.disconnect(); };
  }

  private burst(frequency: number, volume: number, duration: number, start: number): void {
    const source = this.ctx.createBufferSource();
    const filter = this.ctx.createBiquadFilter();
    const envelope = this.ctx.createGain();
    source.buffer = this.noise;
    filter.type = 'lowpass'; filter.frequency.value = frequency; filter.Q.value = 0.7;
    envelope.gain.setValueAtTime(0.0001, start);
    envelope.gain.linearRampToValueAtTime(volume, start + 0.013);
    envelope.gain.exponentialRampToValueAtTime(0.0001, start + duration);
    source.connect(filter); filter.connect(envelope); envelope.connect(this.sfx);
    source.start(start, this.random.between(0, 0.1)); source.stop(start + duration + 0.015);
    source.onended = () => { source.disconnect(); filter.disconnect(); envelope.disconnect(); };
  }

  click(): void {
    const time = this.ctx.currentTime;
    if (this.allow('ui', time, 0.07)) this.tone(['sine', 440, 275, 0.072, 0.12], time);
  }

  play(effects: readonly Effect[], time = this.ctx.currentTime): void {
    for (const effect of effects) {
      if (effect.kind === 'singularity') {
        if (this.allow('event', time, 1.8)) {
          this.tone(WEAPONS.singularity, time);
          this.tone(['triangle', 338, 47, 1.10, 0.16], time + 0.64);
          this.burst(620, 0.19, 0.97, time + 0.39);
        }
      } else if (effect.kind === 'boss' || effect.kind === 'victory' || effect.kind === 'defeat') {
        if (this.allow('event', time, 1.4)) {
          const pitches = effect.kind === 'victory' ? [130.81, 164.81, 196, 261.62] : [82.4, 69.3, 55, 41.2];
          pitches.forEach((pitch, index) => this.tone(['triangle', pitch, pitch * (effect.kind === 'victory' ? 1 : 0.81), 0.72, 0.15], time + index * 0.12));
        }
      } else if (effect.kind === 'destroy' || effect.kind === 'blast') {
        const heavy = (effect.size ?? 0) >= 80;
        const duration = heavy ? 0.85 : 0.32;
        if (this.allow(heavy ? 'event' : 'impact', time, duration)) {
          this.burst(heavy ? 690 : 980, heavy ? 0.36 : 0.21, duration, time);
          this.tone(['sine', heavy ? 101 : 146, 34, duration, 0.18], time);
        }
      } else if (effect.kind === 'shield' || effect.kind === 'impact') {
        if (this.allow('impact', time, 0.31)) {
          if (effect.kind === 'shield') this.tone(['sine', 263, 535, 0.29, 0.15], time);
          else this.burst(1260, 0.09, 0.12, time);
        }
      } else if (effect.tower) {
        const tone = WEAPONS[effect.tower];
        if (this.allow('weapon', time, tone[3])) {
          const jitter = this.random.between(0.94, 1.06);
          this.tone([tone[0], tone[1] * jitter, tone[2], tone[3], tone[4]], time);
          if (effect.tower === 'rail' || effect.tower === 'missile') this.burst(1550, 0.105, 0.22, time);
        }
      } else if (effect.kind === 'build' || effect.kind === 'upgrade' || effect.kind === 'wave') this.click();
    }
  }

  destroy(): void {
    this.ambient.forEach((osc) => { osc.stop(); osc.disconnect(); });
    this.ambient.length = 0;
    this.master.disconnect();
    this.sfx.disconnect();
    this.music.disconnect();
    this.combat.disconnect();
  }
}
