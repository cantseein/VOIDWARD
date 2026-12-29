import type { Point } from './geometry';

export class SpatialHash<T extends Point> {
  private cells = new Map<number, T[]>();
  private spare: T[][] = [];
  constructor(readonly size = 96) {}

  clear(): void {
    for (const cell of this.cells.values()) {
      cell.length = 0;
      this.spare.push(cell);
    }
    this.cells.clear();
  }

  private key(x: number, y: number): number { return x + 65536 * y; }

  insert(value: T): void {
    const key = this.key(Math.floor(value.x / this.size), Math.floor(value.y / this.size));
    const current = this.cells.get(key);
    if (current) current.push(value);
    else {
      const cell = this.spare.pop() ?? [];
      cell.push(value);
      this.cells.set(key, cell);
    }
  }

  visit(left: number, top: number, right: number, bottom: number, callback: (value: T) => void): void {
    for (let y = Math.floor(top / this.size); y <= Math.floor(bottom / this.size); y++) {
      for (let x = Math.floor(left / this.size); x <= Math.floor(right / this.size); x++) {
        const cell = this.cells.get(this.key(x, y));
        if (cell) for (const value of cell) callback(value);
      }
    }
  }

  around(center: Point, radius: number, callback: (value: T, distanceSquared: number) => void): void {
    this.visit(center.x - radius, center.y - radius, center.x + radius, center.y + radius, (value) => {
      const squared = (value.x - center.x) ** 2 + (value.y - center.y) ** 2;
      if (squared <= radius * radius) callback(value, squared);
    });
  }
}
