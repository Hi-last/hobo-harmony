import { HoboFileStore } from './HoboFileStore';

export class HoboCache {
  private static readonly TTL_MS: number = 5 * 60 * 1000;

  static read(key: string, ignoreTtl: boolean = false): string {
    const name: string = 'cache_' + HoboCache.hash(key) + '.json';
    const raw: string = HoboFileStore.readText(name);
    if (raw.length === 0) {
      return '';
    }
    const split: number = raw.indexOf('\n');
    if (split <= 0) {
      return '';
    }
    const time: number = Number.parseInt(raw.substring(0, split), 10);
    if (Number.isNaN(time)) {
      return '';
    }
    if (!ignoreTtl && Date.now() - time > HoboCache.TTL_MS) {
      return '';
    }
    return raw.substring(split + 1);
  }

  static write(key: string, value: string): void {
    const name: string = 'cache_' + HoboCache.hash(key) + '.json';
    HoboFileStore.writeText(name, Date.now().toString() + '\n' + value);
  }

  static clear(): void {
    return;
  }

  private static hash(value: string): string {
    let hash: number = 0x811c9dc5;
    for (let index = 0; index < value.length; index++) {
      hash = hash ^ value.charCodeAt(index);
      hash = Math.imul(hash, 0x01000193);
    }
    return (hash >>> 0).toString(16);
  }
}
