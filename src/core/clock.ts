export type Speed = 0 | 1 | 2 | 4;
export type FrameRate = 30 | 60 | 'native';
export const STEP = 1 / 60;

export class DualClock {
  speed: Speed = 1;
  rate: FrameRate = 'native';
  private previous: number | undefined;
  private accumulator = 0;
  private renderBudget = 0;
  private sincePresentation = 0;

  advance(now: number, simulate: (dt: number) => void,
    present: (dt: number, alpha: number) => void): number {
    const dt = this.previous === undefined ? 0 : Math.min(0.15, Math.max(0, (now - this.previous) / 1000));
    this.previous = now;
    this.accumulator = this.speed ? Math.min(this.accumulator + dt * this.speed, STEP * 8) : 0;
    let steps = 0;
    while (this.accumulator + 1e-10 >= STEP && steps < 8) {
      simulate(STEP);
      this.accumulator = Math.max(0, this.accumulator - STEP);
      steps++;
    }
    this.renderBudget += dt;
    this.sincePresentation += dt;
    const interval = this.rate === 'native' ? 0 : 1 / this.rate;
    if (this.renderBudget + 1e-8 >= interval) {
      present(this.sincePresentation, this.speed ? this.accumulator / STEP : 1);
      this.renderBudget = interval ? Math.max(0, this.renderBudget - interval * Math.floor((this.renderBudget + 1e-8) / interval)) : 0;
      this.sincePresentation = 0;
    }
    return steps;
  }
}
