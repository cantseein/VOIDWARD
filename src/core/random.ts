export class Random {
  constructor(public state: number) { this.state >>>= 0; }

  next(): number {
    this.state = (this.state + 0x6d2b79f5) >>> 0;
    let mixed = Math.imul(this.state ^ (this.state >>> 15), this.state | 1);
    mixed ^= mixed + Math.imul(mixed ^ (mixed >>> 7), mixed | 61);
    return ((mixed ^ (mixed >>> 14)) >>> 0) / 4294967296;
  }

  between(low: number, high: number): number { return low + this.next() * (high - low); }
  index(length: number): number { return Math.floor(this.next() * length); }
}
