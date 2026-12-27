import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x0104;

export class HoboFileStore {
  private static baseDir: string = '';

  static init(context: common.Context): void {
    if (HoboFileStore.baseDir.length > 0) {
      return;
    }
    const dir: string = context.filesDir + '/hobo';
    try {
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir);
      }
    } catch (error) {
      hilog.warn(DOMAIN, 'HoboFileStore', 'mkdir failed');
    }
    HoboFileStore.baseDir = dir;
  }

  static isReady(): boolean {
    return HoboFileStore.baseDir.length > 0;
  }

  static writeText(name: string, value: string): boolean {
    if (HoboFileStore.baseDir.length === 0) {
      return false;
    }
    const path: string = HoboFileStore.baseDir + '/' + name;
    let file: fs.File | null = null;
    try {
      file = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, value);
      return true;
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(DOMAIN, 'HoboFileStore', 'write failed: %{public}s', err.message);
      return false;
    } finally {
      if (file !== null) {
        try {
          fs.closeSync(file);
        } catch (closeError) {
          hilog.warn(DOMAIN, 'HoboFileStore', 'close failed');
        }
      }
    }
  }

  static readText(name: string): string {
    if (HoboFileStore.baseDir.length === 0) {
      return '';
    }
    const path: string = HoboFileStore.baseDir + '/' + name;
    try {
      if (!fs.accessSync(path)) {
        return '';
      }
      return fs.readTextSync(path);
    } catch (error) {
      return '';
    }
  }

  static remove(name: string): void {
    if (HoboFileStore.baseDir.length === 0) {
      return;
    }
    const path: string = HoboFileStore.baseDir + '/' + name;
    try {
      if (fs.accessSync(path)) {
        fs.unlinkSync(path);
      }
    } catch (error) {
      return;
    }
  }

  static clearAll(): void {
    if (HoboFileStore.baseDir.length === 0) {
      return;
    }
    try {
      const files: string[] = fs.listFileSync(HoboFileStore.baseDir);
      for (let index = 0; index < files.length; index++) {
        fs.unlinkSync(HoboFileStore.baseDir + '/' + files[index]);
      }
    } catch (error) {
      return;
    }
  }

  static sanitize(value: string): string {
    let result: string = '';
    for (let index = 0; index < value.length; index++) {
      const char: string = value.charAt(index);
      if (char === '/' || char === '\\' || char === ':' || char === '*' ||
        char === '?' || char === '"' || char === '<' || char === '>' || char === '|') {
        result += '_';
      } else {
        result += char;
      }
    }
    return result;
  }
}
