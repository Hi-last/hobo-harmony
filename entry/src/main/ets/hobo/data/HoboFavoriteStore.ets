import { HoboFileStore } from './HoboFileStore';
import { HoboStatus } from './HoboModels';
import { HoboSession } from './HoboSession';

export class HoboFavoriteStore {
  private static fileName(): string {
    const uid: string = HoboSession.uid().length > 0 ? HoboSession.uid() : 'guest';
    return 'favorites_' + HoboFileStore.sanitize(uid) + '.json';
  }

  static list(): HoboStatus[] {
    const raw: string = HoboFileStore.readText(HoboFavoriteStore.fileName());
    if (raw.length === 0) {
      return [];
    }
    try {
      return JSON.parse(raw) as HoboStatus[];
    } catch (error) {
      return [];
    }
  }

  static contains(id: string): boolean {
    if (id.length === 0) {
      return false;
    }
    const items: HoboStatus[] = HoboFavoriteStore.list();
    for (let index = 0; index < items.length; index++) {
      if (items[index].id === id) {
        return true;
      }
    }
    return false;
  }

  static toggle(status: HoboStatus): boolean {
    if (status.id.length === 0) {
      return false;
    }
    const items: HoboStatus[] = HoboFavoriteStore.list();
    const next: HoboStatus[] = [];
    let added: boolean = false;
    let existed: boolean = false;
    for (let index = 0; index < items.length; index++) {
      if (items[index].id === status.id) {
        existed = true;
      } else {
        next.push(items[index]);
      }
    }
    if (!existed) {
      next.unshift(status);
      added = true;
    }
    HoboFileStore.writeText(HoboFavoriteStore.fileName(), JSON.stringify(next));
    return added;
  }

  static set(status: HoboStatus, favorited: boolean): void {
    if (status.id.length === 0) {
      return;
    }
    const exists: boolean = HoboFavoriteStore.contains(status.id);
    if (favorited && !exists) {
      HoboFavoriteStore.toggle(status);
    } else if (!favorited && exists) {
      HoboFavoriteStore.remove(status.id);
    }
  }

  static remove(id: string): void {
    const items: HoboStatus[] = HoboFavoriteStore.list();
    const next: HoboStatus[] = [];
    for (let index = 0; index < items.length; index++) {
      if (items[index].id !== id) {
        next.push(items[index]);
      }
    }
    HoboFileStore.writeText(HoboFavoriteStore.fileName(), JSON.stringify(next));
  }

  static clear(): void {
    HoboFileStore.writeText(HoboFavoriteStore.fileName(), '[]');
  }
}
