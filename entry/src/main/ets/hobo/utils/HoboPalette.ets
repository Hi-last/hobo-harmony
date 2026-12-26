export class HoboPalette {
  static fromHsv(hue: number, saturation: number, brightness: number): string {
    const h: number = ((hue % 360) + 360) % 360;
    const s: number = Math.max(0, Math.min(100, saturation)) / 100;
    const v: number = Math.max(0, Math.min(100, brightness)) / 100;
    const c: number = v * s;
    const x: number = c * (1 - Math.abs((h / 60) % 2 - 1));
    const m: number = v - c;
    let r: number = 0;
    let g: number = 0;
    let b: number = 0;
    if (h < 60) {
      r = c;
      g = x;
    } else if (h < 120) {
      r = x;
      g = c;
    } else if (h < 180) {
      g = c;
      b = x;
    } else if (h < 240) {
      g = x;
      b = c;
    } else if (h < 300) {
      r = x;
      b = c;
    } else {
      r = c;
      b = x;
    }
    return '#' + HoboPalette.hex(r + m) + HoboPalette.hex(g + m) + HoboPalette.hex(b + m);
  }

  static fromSettings(hue: number, saturation: number, brightness: number): string {
    return HoboPalette.fromHsv(hue, saturation, brightness);
  }

  private static hex(value: number): string {
    const n: number = Math.max(0, Math.min(255, Math.round(value * 255)));
    const text: string = n.toString(16);
    return text.length === 1 ? '0' + text : text;
  }
}
