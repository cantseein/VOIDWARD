export interface Point { x: number; y: number }
export const TAU = Math.PI * 2;
export const clamp = (value: number, low: number, high: number): number => Math.min(high, Math.max(low, value));
export const distanceTo = (a: Point, b: Point): number => Math.hypot(a.x - b.x, a.y - b.y);
export const angleTo = (a: Point, b: Point): number => Math.atan2(b.y - a.y, b.x - a.x);
export const polar = (radius: number, angle: number): Point => ({ x: radius * Math.cos(angle), y: radius * Math.sin(angle) });

/** Earliest intersection parameter on the closed segment, or Infinity if it misses. */
export function sweptCircle(from: Point, to: Point, target: Point, radius: number): number {
  const x = from.x - target.x;
  const y = from.y - target.y;
  const dx = to.x - from.x;
  const dy = to.y - from.y;
  const c = x * x + y * y - radius * radius;
  if (c <= 0) return 0;
  const a = dx * dx + dy * dy;
  const b = x * dx + y * dy;
  const discriminant = b * b - a * c;
  if (a === 0 || b >= 0 || discriminant < 0) return Infinity;
  const t = (-b - Math.sqrt(discriminant)) / a;
  return t <= 1 ? t : Infinity;
}
