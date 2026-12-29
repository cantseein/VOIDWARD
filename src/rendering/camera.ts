import { clamp } from '../core/geometry';
import type { Point } from '../core/geometry';

export class Camera {
  x = 0;
  y = 0;
  zoom = 1;
  width = 1;
  height = 1;
  menu = false;
  get scale(): number { return Math.min(this.width / 1200, this.height / 930) * this.zoom; }
  get center(): Point { return { x: this.width * (this.menu ? 0.72 : 0.54), y: this.height * (this.menu ? 0.49 : 0.48) }; }

  world(screen: Point): Point {
    const center = this.center;
    return { x: this.x + (screen.x - center.x) / this.scale, y: this.y + (screen.y - center.y) / this.scale };
  }

  screen(world: Point): Point {
    const center = this.center;
    return { x: center.x + (world.x - this.x) * this.scale, y: center.y + (world.y - this.y) * this.scale };
  }

  pan(dx: number, dy: number): void {
    this.x = clamp(this.x + dx, -1250, 1250);
    this.y = clamp(this.y + dy, -1250, 1250);
  }

  zoomAt(screen: Point, amount: number): void {
    const before = this.world(screen);
    this.zoom = clamp(this.zoom * Math.exp(amount), 0.55, 2.65);
    const after = this.world(screen);
    this.pan(before.x - after.x, before.y - after.y);
  }

  reset(): void { this.x = 0; this.y = 0; this.zoom = 1; }
}
